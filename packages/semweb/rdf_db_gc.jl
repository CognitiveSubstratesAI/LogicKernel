# UPSTREAM: swipl-devel packages/semweb/rdf_db.c @ 273ae2b588c1
# CLASS: code
# COPYRIGHT: Copyright (c)  2003-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13RDF17: of rdf_db.c the current database, the making, linking and erasing of triples, finalize_triple, and the
# matching of a triple against a pattern. Called here and ported by another step: mark_duplicate, unlock_atoms.
# new_db, triple_hash_key and the four hash functions are in rdf_db.jl.

                 #=******************************
                 *        CURRENT DATABASE      *
                 ******************************=#

# PORT: rdf_db.c rdf_current_db
# DIVERGES: the engine is an argument: an atom word belongs to one atom table, so the database is one per
# PL_global_data (in `rdf_dbs`), where C has one for the process; the test for it is made under the lock.
"The database of this global data, made at the first call (rdf_db.c)."
function rdf_current_db(ld::PL_local_data)::rdf_db
    gd = _query_gd(ld)
    lock(rdf_lock)
    try
        isempty(gd.rdf_dbs) && push!(gd.rdf_dbs, new_db())
        return gd.rdf_dbs[1]::rdf_db
    finally
        unlock(rdf_lock)
    end
end

                 #=******************************
                 *          MAKE AND FREE       *
                 ******************************=#

# PORT: rdf_db.c new_triple
"A new, allocated triple (rdf_db.c)."
function new_triple(db::rdf_db)::triple
    t = alloc_triple()
    t.allocated = true
    return t
end

# PORT: rdf_db.c free_unallocated_triple
# DIVERGES: the engine is an argument.
"Release what a temporary triple holds (rdf_db.c)."
function free_unallocated_triple(ld::PL_local_data, db::rdf_db, t::triple)::Nothing
    ending = t.tp_end
    t.match_ == STR_MATCH_BETWEEN && ending !== nothing &&
        free_literal_value(ld, db, ending)
    unlock_atoms(ld, db, t)
    lit = t.object_literal
    if t.object_is_literal && lit !== nothing
        free_literal(ld, db, lit)
        t.object_is_literal = false
    end
    return nothing
end

# PORT: rdf_db.c free_triple
# DIVERGES: the engine is an argument.
"Release the triple `t`; `linger` if a reader may still hold it (rdf_db.c)."
function free_triple(ld::PL_local_data, db::rdf_db, t::triple, linger::Bool)::Nothing
    if !t.allocated
        free_unallocated_triple(ld, db, t)
        return nothing
    end
    ending = t.tp_end
    t.match_ == STR_MATCH_BETWEEN && ending !== nothing &&
        free_literal_value(ld, db, ending)
    unalloc_triple(ld, db, t, linger)
    return nothing
end

# PORT: rdf_db.c finalize_triple as finalize_deferred
# DIVERGES: the engine is an argument; C's SECURE() memset and TMAGIC() are for debugging builds.
"Release what the deleted triple `t` holds, once no reader can see it (rdf_db.c)."
function finalize_deferred(ld::PL_local_data, db::rdf_db, t::triple)::Nothing
    if !db.resetting
        unlock_atoms(ld, db, t)
        lit = t.object_literal
        t.object_is_literal && lit !== nothing && free_literal(ld, db, lit)
        unregister_triple(db, t)                    # #ifdef COMPACT
    end
    @atomic db.lingering -= 1
    return nothing
end

                 #=******************************
                 *            LINKING           *
                 ******************************=#

# PORT: rdf_db.c append_triple_bucket
"Put `t` at the end of the chain of `bucket` of the index column `icol` (rdf_db.c)."
function append_triple_bucket(
    db::rdf_db, bucket::triple_bucket, icol::Int, t::triple
)::Nothing
    tail = @atomic bucket.tail
    if tail != TRIPLE_NO_ID
        last = fetch_triple(db.triple_array, tail)
        last === nothing && throw(ErrorException("append_triple_bucket: no tail triple"))
        @atomic last.tp_next[icol + 1] = T_ID(t)
    else
        @atomic bucket.head = T_ID(t)
    end
    @atomic bucket.tail = T_ID(t)
    @atomic bucket.count += 1
    return nothing
end

# PORT: rdf_db.c create_triple_hashes
# DIVERGES: the engine is an argument, for triple_hash_key; the array of 16 tables is a vector.
"Make the hashes of the `count` index columns `ic` that do not exist yet (rdf_db.c)."
function create_triple_hashes(
    ld::PL_local_data, db::rdf_db, count::Int, ic::Vector{Int}
)::Nothing
    hashes = triple_hash[]
    for i in 1:count
        h = db.hash[ic[i] + 1]
        if !h.created
            initial_size_triple_hash(ld, db, h.icol)
            push!(hashes, h)
        end
    end

    isempty(hashes) && return nothing
    lock(db.queries.write_lock)
    try
        i = 1
        while i <= length(hashes)
            if hashes[i].created
                deleteat!(hashes, i)
            elseif rdf_debuglevel(db) >= 1
                _rdf_dprintf(ld, "Creating hash %s\n", col_name[hashes[i].icol + 1])
            end
            i += 1
        end
        if !isempty(hashes)
            t = fetch_triple(db.triple_array, @atomic db.by_none.head)
            while t !== nothing
                for h in hashes
                    which = col_index[h.icol + 1]
                    key = triple_hash_key(ld, t, which) % (@atomic h.bucket_count)
                    append_triple_bucket(db, triple_hash_bucket(h, key), h.icol, t)
                    t.linked += 1
                end
                t = triple_follow_hash(db.triple_array, t, index_col[BY_NONE + 1])
            end
            for h in hashes
                h.created = true
            end
        end
    finally
        unlock(db.queries.write_lock)
    end
    return nothing
end

# PORT: rdf_db.c link_triple_hash
# DIVERGES: the engine is an argument. The caller holds the write lock.
"Put `t` in the plain list and in every hash that exists (rdf_db.c)."
function link_triple_hash(ld::PL_local_data, db::rdf_db, t::triple)::Nothing
    linked = 1
    append_triple_bucket(db, db.by_none, index_col[BY_NONE + 1], t)
    for ic in 1:(INDEX_TABLES - 1)
        h = db.hash[ic + 1]
        if h.created
            key = triple_hash_key(ld, t, col_index[ic + 1]) % (@atomic h.bucket_count)
            append_triple_bucket(db, triple_hash_bucket(h, key), ic, t)
            linked += 1
        end
    end
    t.linked = linked                               # safe: never garbage
    return nothing
end

# PORT: rdf_db.c prelink_triple
# DIVERGES: the engine is an argument.
"The part of loading a triple that needs no lock (rdf_db.c)."
function prelink_triple(
    ld::PL_local_data, db::rdf_db, t::triple, q::Q
)::Bool where {Q}
    register_triple(db, t)

    if t.resolve_pred
        t.predicate_r = lookup_predicate(ld, db, t.predicate_u)
        t.resolve_pred = false
    end

    lit = t.object_literal
    if t.object_is_literal && lit !== nothing
        t.object_literal = share_literal(ld, db, lit)
    end

    db.maintain_duplicates && mark_duplicate(ld, db, t, q)

    return true
end

# ORIGINAL: the test `t->predicate.r->name == ATOM_subPropertyOf && !t->object_is_literal` that
# add_triple_consequences and del_triple_consequences share.
"Whether `t` states that a predicate is a sub property of another."
function _is_sub_property_triple(ld::PL_local_data{T}, t::triple)::Bool where {T}
    return (t.predicate_r::predicate).name ==
           _atom_word!(ld, mk_sym(T, Symbol(URL_subPropertyOf))) &&
           !t.object_is_literal
end

# PORT: rdf_db.c add_triple_consequences
# DIVERGES: the engine is an argument.
"Record what adding `t` changes in the predicate hierarchy (rdf_db.c)."
function add_triple_consequences(
    ld::PL_local_data, db::rdf_db, t::triple, q::Q
)::Nothing where {Q}
    _is_sub_property_triple(ld, t) && addSubPropertyOf(ld, db, t, q)
    return nothing
end

# PORT: rdf_db.c link_triple
# DIVERGES: the engine is an argument; C's TMAGIC() is for a debugging build.
"Put `t` in the database (rdf_db.c)."
function link_triple(ld::PL_local_data, db::rdf_db, t::triple, q::Q)::Bool where {Q}
    t.linked == 0 || throw(ErrorException("link_triple: the triple is linked"))

    link_triple_hash(ld, db, t)
    add_triple_consequences(ld, db, t, q)
    db.created += 1

    return true
end

# PORT: rdf_db.c postlink_triple
# DIVERGES: the engine is an argument.
"Count `t` for its predicate and its graph (rdf_db.c)."
function postlink_triple(
    ld::PL_local_data, db::rdf_db, t::triple, q::Q
)::Bool where {Q}
    register_predicate(db, t)
    register_graph(ld, db, t)

    return true
end

# PORT: rdf_db.c del_triple_consequences
# DIVERGES: the engine is an argument.
"Undo what `t` added to the predicate hierarchy (rdf_db.c)."
function del_triple_consequences(
    ld::PL_local_data, db::rdf_db, t::triple, q::Q
)::Nothing where {Q}
    _is_sub_property_triple(ld, t) && delSubPropertyOf(ld, db, t, q)
    return nothing
end

# PORT: rdf_db.c erase_triple
# DIVERGES: the engine is an argument. The caller holds the write lock.
"Mark `t` erased and take it out of the counts (rdf_db.c)."
function erase_triple(ld::PL_local_data, db::rdf_db, t::triple, q::Q)::Nothing where {Q}
    t.erased && return nothing

    lock(db.lock_erase)
    if !t.erased
        db.erased += 1                              # before setting erased,
        t.erased = true                             # so that #garbage >= 0
        unlock(db.lock_erase)

        unregister_graph(ld, db, t)                 # updates count and MD5
        unregister_predicate(db, t)                 # updates count

        t.is_duplicate && (@atomic db.duplicates -= 1)
    else
        unlock(db.lock_erase)
    end
    return nothing
end

                 #=******************************
                 *            MATCHING          *
                 ******************************=#

# PORT: rdf_db.c match_literals
# DIVERGES: the engine is an argument.
"Whether the literal `v` stands in the relation `how` to `p`, up to `e` for between (rdf_db.c)."
function match_literals(
    ld::PL_local_data, how::UInt8, p::literal, e::Union{Nothing, literal}, v::literal
)::Bool
    lex = literal_ex(p, rdf_atom_info(word(0)))
    prepare_literal_ex(lex)

    if rdf_debuglevel(ld) >= 2
        _rdf_dprintf(ld, "match_literals(")
        print_literal(ld, p)
        _rdf_dprintf(ld, ", ")
        print_literal(ld, v)
        _rdf_dprintf(ld, ")\n")
    end

    how == STR_MATCH_LT && return compare_literals(ld, lex, v) > 0
    how == STR_MATCH_LE && return compare_literals(ld, lex, v) >= 0
    how == STR_MATCH_EQ && return compare_literals(ld, lex, v) == 0
    how == STR_MATCH_GE && return compare_literals(ld, lex, v) <= 0
    how == STR_MATCH_GT && return compare_literals(ld, lex, v) < 0
    if how == STR_MATCH_BETWEEN
        if compare_literals(ld, lex, v) <= 0
            e === nothing && throw(ErrorException("match_literals: between without an end"))
            lex.literal = e
            prepare_literal_ex(lex)
            compare_literals(ld, lex, v) >= 0 && return true
        end
        return false
    end
    return match_atoms(ld, how, p.string, v.string)
end

# PORT: rdf_db.c match_numerical
# DIVERGES: the engine is an argument.
"As match_literals(), comparing the numeric values of typed literals (rdf_db.c)."
function match_numerical(
    ld::PL_local_data, how::UInt8, p::literal, e::Union{Nothing, literal}, v::literal
)::Bool
    nv = is_numerical_string(ld, v)
    nv == XSD_NONNUMERIC && return false
    p.string == 0 && return true                    # literal(eq(type(<numeric>,_)),_)
    np = is_numerical_string(ld, p)
    np == XSD_NONNUMERIC &&
        throw(ErrorException("match_numerical: the pattern is not numeric"))
    lex = literal_ex(p, rdf_atom_info(word(0)))
    prepare_literal_ex(lex)

    how == STR_MATCH_LT && return cmp_xsd_info(ld, np, lex.atom, nv, v.string) > 0
    how == STR_MATCH_LE && return cmp_xsd_info(ld, np, lex.atom, nv, v.string) >= 0
    how == STR_MATCH_GE && return cmp_xsd_info(ld, np, lex.atom, nv, v.string) <= 0
    how == STR_MATCH_GT && return cmp_xsd_info(ld, np, lex.atom, nv, v.string) < 0
    if how == STR_MATCH_BETWEEN
        if cmp_xsd_info(ld, np, lex.atom, nv, v.string) <= 0
            e === nothing && throw(ErrorException("match_numerical: between without an end"))
            lex.literal = e
            prepare_literal_ex(lex)
            cmp_xsd_info(ld, np, lex.atom, nv, v.string) >= 0 && return true
        end
        return false
    end
    return cmp_xsd_info(ld, np, lex.atom, nv, v.string) == 0    # STR_MATCH_EQ and default
end

# PORT: rdf_db.c match_object
# DIVERGES: the engine is an argument.
"Whether the object of `t` matches the object of the pattern `p` (rdf_db.c)."
function match_object(ld::PL_local_data, t::triple, p::triple, flags::UInt8)::Bool
    if p.object_is_literal
        if t.object_is_literal
            plit = p.object_literal
            tlit = t.object_literal
            (plit === nothing || tlit === nothing) &&
                throw(ErrorException("match_object: no literal"))

            plit.objtype == 0 && plit.qualifier == 0 && return true
            plit.objtype != 0 && plit.objtype != tlit.objtype && return false

            if plit.objtype == 0
                ID_ATOM(plit.type_or_lang) == _xsd_string_atom(ld) &&
                    tlit.qualifier == Q_NONE && return true
                plit.qualifier != 0 && tlit.qualifier != plit.qualifier && return false
                plit.type_or_lang != 0 && tlit.type_or_lang != plit.type_or_lang &&
                    return false
                return true
            elseif plit.objtype == OBJ_STRING
                # numeric match
                (flags & MATCH_NUMERIC) != 0 &&
                    return match_numerical(ld, p.match_, plit, p.tp_end, tlit)
                # qualifier match
                if !(ID_ATOM(plit.type_or_lang) == _xsd_string_atom(ld) &&
                     tlit.qualifier == Q_NONE)
                    if (flags & MATCH_QUAL) != 0 || p.match_ == STR_MATCH_PLAIN
                        tlit.qualifier != plit.qualifier && return false
                    else
                        plit.qualifier != 0 && tlit.qualifier != 0 &&
                            tlit.qualifier != plit.qualifier && return false
                    end
                    plit.type_or_lang != 0 && tlit.type_or_lang != plit.type_or_lang &&
                        return false
                end
                # lexical match
                if plit.string != 0
                    if tlit.string != plit.string ||
                       p.match_ == STR_MATCH_LT || p.match_ == STR_MATCH_GT
                        p.match_ >= STR_MATCH_ICASE &&
                            return match_literals(ld, p.match_, plit, p.tp_end, tlit)
                        return false
                    end
                end
                return true
            elseif plit.objtype == OBJ_INTEGER
                p.match_ >= STR_MATCH_LT &&
                    return match_literals(ld, p.match_, plit, p.tp_end, tlit)
                return tlit.integer == plit.integer
            elseif plit.objtype == OBJ_DOUBLE
                p.match_ >= STR_MATCH_LT &&
                    return match_literals(ld, p.match_, plit, p.tp_end, tlit)
                return tlit.real == plit.real
            elseif plit.objtype == OBJ_TERM
                p.match_ >= STR_MATCH_LT &&
                    return match_literals(ld, p.match_, plit, p.tp_end, tlit)
                !isempty(plit.record) && length(plit.record) != length(tlit.record) &&
                    return false
                isempty(plit.record) && return true
                return tlit.record == plit.record
            end
            throw(ErrorException("match_object: object type $(plit.objtype)"))
        end
        return false
    else
        if p.object_resource != 0
            (t.object_is_literal || p.object_resource != t.object_resource) && return false
        end
    end
    return true
end

# PORT: rdf_db.c match_triples
# DIVERGES: the engine is an argument.
"Whether the triple `t` matches the pattern `p`; its visibility is not looked at (rdf_db.c)."
function match_triples(
    ld::PL_local_data, db::rdf_db, t::triple, p::triple, q::Q, flags::UInt8
)::Bool where {Q}
    p.subject_id != 0 && t.subject_id != p.subject_id && return false
    match_object(ld, t, p, flags) || return false
    if (flags & MATCH_SRC) != 0
        p.graph_id != 0 && t.graph_id != p.graph_id && return false
        p.line != 0 && t.line != p.line && return false
    end
    # last; may be expensive
    pp = p.predicate_r
    if pp !== nothing && t.predicate_r !== pp
        if (flags & MATCH_SUBPROPERTY) != 0
            sub = t.predicate_r
            sub === nothing && throw(ErrorException("match_triples: no predicate"))
            return isSubPropertyOf(ld, db, sub, pp, q)
        end
        return false
    end
    return true
end
