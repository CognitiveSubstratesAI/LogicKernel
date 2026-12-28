# UPSTREAM: swipl-devel packages/semweb/rdf_db.c @ b8907abd09d8
# CLASS: code
# COPYRIGHT: Copyright (c)  2003-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13RDF16: of rdf_db.c the named graphs, the literals, the literal table, the triples and the triple hash.
# init_graph_table, init_triple_hash, init_pred_table and init_tables are in rdf_db.jl.
# Called here and ported by other steps: rdf_broadcast, md5_triple, sum_digest, dec_digest, md5_unify_digest,
# unlock_atoms, rdf_create_gc_thread, invalidate_distinct_counts.
# NOT PORTED: sl_check (SL_CHECK is not defined); sl_rdf_malloc (the allocator is Julia's).

#=******************************
                 *          NAMED GRAPHS        *
                 ******************************=#

# ORIGINAL: C's blocks are offset pointers; here the entry's place in its block is computed.
"The block of the graph table that holds `entry`, and its place in it."
function _graph_bucket(db::rdf_db, entry::Int)::Tuple{Vector{Union{Nothing, graph}}, Int}
    m = rdf_MSB(entry)
    block = db.graphs.blocks[m + 1]
    block === nothing && throw(ErrorException("_graph_bucket: no block for entry $entry"))
    first_entry = (entry < db.graphs.bucket_count_epoch || m == 0) ? 0 : 1 << (m - 1)
    return (block, entry - first_entry + 1)
end

# PORT: rdf_db.c resize_graph_table
# DIVERGES: the allocation does not answer NULL, so nothing is answered.
"Double the number of buckets of the graph table (rdf_db.c)."
function resize_graph_table(db::rdf_db)::Nothing
    count = @atomic db.graphs.bucket_count
    i = rdf_MSB(count)
    db.graphs.blocks[i + 1] = Vector{Union{Nothing, graph}}(nothing, count)
    @atomic db.graphs.bucket_count = count * 2
    rdf_debuglevel(db) >= 1 &&
        _rdf_dprintf(db, "Resized graph table to %ld\n", count * 2)
    return nothing
end

# PORT: rdf_db.c graph_walker
# DIVERGES: the database is an argument of next_graph, not a field.
"A walk over the graphs that may carry one name (rdf_db.c)."
mutable struct graph_walker
    name::word
    unbounded_hash::Int
    bcount::Int
    current::Union{Nothing, graph}
end

# PORT: rdf_db.c init_graph_walker
# DIVERGES: answers the walker, where C writes `*gw`.
"A walker for the graph `name` (rdf_db.c)."
function init_graph_walker(db::rdf_db, name::word)::graph_walker
    return graph_walker(
        name, Int(rdf_atom_hash(name, UInt32(MURMUR_SEED))), db.graphs.bucket_count_epoch,
        nothing
    )
end

# PORT: rdf_db.c next_graph
"The next graph of the walk, or `nothing` (rdf_db.c)."
function next_graph(db::rdf_db, gw::graph_walker)::Union{Nothing, graph}
    g = gw.current
    if g !== nothing
        gw.current = @atomic g.next
    elseif gw.bcount <= (@atomic db.graphs.bucket_count)
        while true
            entry = gw.unbounded_hash % gw.bcount
            block, at = _graph_bucket(db, entry)
            g = block[at]
            gw.bcount *= 2
            (g === nothing && gw.bcount <= (@atomic db.graphs.bucket_count)) || break
        end
        if g !== nothing
            gw.current = @atomic g.next
        end
    else
        return nothing
    end
    return g
end

# PORT: rdf_db.c existing_graph
"The graph named `name`, erased or not, or `nothing` (rdf_db.c)."
function existing_graph(db::rdf_db, name::word)::Union{Nothing, graph}
    gw = init_graph_walker(db, name)
    g = next_graph(db, gw)
    while g !== nothing
        g.name == name && return g
        g = next_graph(db, gw)
    end
    return g
end

# PORT: rdf_db.c lookup_graph
# DIVERGES: the engine is an argument, for PL_register_atom; the allocation does not answer NULL.
"The graph named `name`, made or revived if needed (rdf_db.c)."
function lookup_graph(ld::PL_local_data, db::rdf_db, name::word)::graph
    g = existing_graph(db, name)
    g !== nothing && !g.erased && return g

    lock(db.lock_misc)                            # LOCK_MISC
    try
        g = existing_graph(db, name)
        if g !== nothing
            if g.erased
                fill!(g.digest, 0x00)
                fill!(g.unmodified_digest, 0x00)
                g.md5 = true
                g.erased = false
                db.graphs.erased -= 1
            end
            return g
        end

        g = graph(
            nothing, name, word(0), 0.0, 0, false, true, zeros(UInt8, 16), zeros(UInt8, 16)
        )
        PL_register_atom(ld.atoms, name)
        if db.graphs.count > (@atomic db.graphs.bucket_count)
            resize_graph_table(db)
        end
        entry =
            Int(rdf_atom_hash(name, UInt32(MURMUR_SEED))) %
            (@atomic db.graphs.bucket_count)
        block, at = _graph_bucket(db, entry)
        @atomic g.next = block[at]
        block[at] = g
        db.graphs.count += 1
        return g
    finally
        unlock(db.lock_misc)
    end
end

# PORT: rdf_db.c erase_graphs
# DIVERGES: the engine is an argument, for PL_unregister_atom.
"Remove all graphs (rdf_db.c)."
function erase_graphs(ld::PL_local_data, db::rdf_db)::Nothing
    for i in 0:((@atomic db.graphs.bucket_count) - 1)
        block, at = _graph_bucket(db, i)
        g = block[at]
        block[at] = nothing
        while g !== nothing
            n = @atomic g.next
            g.name != 0 && PL_unregister_atom(ld.atoms, g.name, ld)
            g.source != 0 && PL_unregister_atom(ld.atoms, g.source, ld)
            g = n
        end
    end
    db.graphs.count = 0
    db.graphs.erased = 0
    db.last_graph = nothing
    return nothing
end

# PORT: rdf_db.c gc_graphs
# DIVERGES: the generation is not used, as in C.
"Unlink the erased graphs that hold no triple; answers their number (rdf_db.c)."
function gc_graphs(db::rdf_db, gen::gen_t)::Int
    reclaimed = 0
    if db.graphs.erased > 10 + db.graphs.count ÷ 2
        lock(db.lock_misc)                        # LOCK_MISC
        try
            for i in 0:((@atomic db.graphs.bucket_count) - 1)
                block, at = _graph_bucket(db, i)
                p = nothing
                g = block[at]
                while g !== nothing
                    n = @atomic g.next
                    if g.erased && (@atomic g.triple_count) == 0
                        if p !== nothing
                            @atomic p.next = n
                        else
                            block[at] = n
                        end
                        db.last_graph === g && (db.last_graph = nothing)
                        db.graphs.count -= 1
                        db.graphs.erased -= 1
                        reclaimed += 1
                        deferred_finalize(db.defer_all, g)    # finalize_graph
                    else
                        p = g
                    end
                    g = n
                end
            end
        finally
            unlock(db.lock_misc)
        end
    end
    return reclaimed
end

# PORT: rdf_db.c register_graph
# DIVERGES: the engine is an argument.
"Count the triple `t` in its graph (rdf_db.c)."
function register_graph(ld::PL_local_data, db::rdf_db, t::triple)::Nothing
    t.graph_id == 0 && return nothing

    src = db.last_graph
    if !(src !== nothing && src.name == ID_ATOM(t.graph_id))
        src = lookup_graph(ld, db, ID_ATOM(t.graph_id))
        db.last_graph = src
    end
    @atomic src.triple_count += 1
    if src.md5                                    # WITH_MD5
        digest = zeros(UInt8, 16)
        md5_triple(ld, t, digest)
        sum_digest(src.digest, digest)
    end
    return nothing
end

# PORT: rdf_db.c unregister_graph
# DIVERGES: the engine is an argument.
"Take the triple `t` out of the count of its graph (rdf_db.c)."
function unregister_graph(ld::PL_local_data, db::rdf_db, t::triple)::Nothing
    t.graph_id == 0 && return nothing

    last_graph = db.last_graph
    src = if last_graph !== nothing && last_graph.name == ID_ATOM(t.graph_id)
        last_graph
    else
        existing_graph(db, ID_ATOM(t.graph_id))
    end

    if src !== nothing
        @atomic src.triple_count -= 1
        if src.md5                                # WITH_MD5
            digest = zeros(UInt8, 16)
            md5_triple(ld, t, digest)
            dec_digest(src.digest, digest)
        end
    end
    return nothing
end

# PORT: rdf_db.c advance_graph_enum
"Step `eg` to the next graph that is not erased and empty, or `nothing` (rdf_db.c)."
function advance_graph_enum(db::rdf_db, eg::enum_graph)::Union{Nothing, graph}
    g = eg.g
    g !== nothing && (g = @atomic g.next)

    while g === nothing || (g.erased && (@atomic g.triple_count) == 0)
        if g === nothing
            while (eg.i += 1) < (@atomic db.graphs.bucket_count)
                block, at = _graph_bucket(db, eg.i)
                g = block[at]
                g === nothing || break
            end
            if g === nothing
                eg.g = nothing
                return nothing
            end
        else
            g = @atomic g.next
        end
    end

    eg.g = g
    return g
end

# PORT: rdf_db.c rdf_graph
# DIVERGES: the state is a record of `db.graph_enums`, its index the context (`PL_retry_address`).
# (PL_register_foreign("rdf_graph_", 2, rdf_graph, PL_FA_NONDETERMINISTIC))
"`rdf_graph_(?Graph, ?TripleCount)` (rdf_db.c)."
function rdf_graph(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    name = PL__t0
    triple_count = PL__t0 + 1
    db = rdf_current_db(ld)
    k = 0

    ctl = PL_foreign_control(PL__ctx)
    if ctl == FRG_FIRST_CALL
        if PL_is_variable(ld, name)
            k = alloc_foreign_state!(db.graph_enums)
            eg = rdf_state(db.graph_enums, k)
            eg.i = -1
            eg.g = nothing
            advance_graph_enum(db, eg)
        else
            a = PL_get_atom_ex(ld, name)
            if a !== nothing
                g = existing_graph(db, _atom_word!(ld, a))
                if g !== nothing && !(g.erased && (@atomic g.triple_count) == 0)
                    n = @atomic g.triple_count
                    return PL_unify_int64(ld, triple_count, n) ? FTRUE : FFALSE
                end
            end
            return FFALSE
        end
    elseif ctl == FRG_REDO
        k = PL_foreign_context_address(PL__ctx)
    else                                            # FRG_CUTTED
        free_foreign_state!(db.graph_enums, PL_foreign_context_address(PL__ctx))
        return FTRUE
    end

    eg = rdf_state(db.graph_enums, k)
    g = eg.g
    if g === nothing ||
        !PL_unify_atom(ld, name, _atom_value(ld, g.name)) ||
        !PL_unify_int64(ld, triple_count, @atomic g.triple_count)
        free_foreign_state!(db.graph_enums, k)
        return FFALSE
    end
    if advance_graph_enum(db, eg) !== nothing
        return PL_retry_address(k)
    end
    free_foreign_state!(db.graph_enums, k)
    return FTRUE
end

# PORT: rdf_db.c rdf_graph_source
# (PL_register_foreign("rdf_graph_source_", 3, rdf_graph_source, 0))
"`rdf_graph_source_(?Graph, ?Source, ?Modified)` (rdf_db.c)."
function rdf_graph_source(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    graph_name = PL__t0
    source = PL__t0 + 1
    modified = PL__t0 + 2
    db = rdf_current_db(ld)

    gn = get_atom_or_var_ex(ld, graph_name)
    gn === nothing && return FFALSE
    if gn != 0
        s = existing_graph(db, gn)
        if s !== nothing && !(s.erased && (@atomic s.triple_count) == 0) && s.source != 0
            return if PL_unify_atom(ld, source, _atom_value(ld, s.source)) &&
                PL_unify_float(ld, modified, s.modified)
                FTRUE
            else
                FFALSE
            end
        end
    else
        a = PL_get_atom_ex(ld, source)
        if a !== nothing
            src = _atom_word!(ld, a)
            for i in 0:((@atomic db.graphs.bucket_count) - 1)
                block, at = _graph_bucket(db, i)
                g = block[at]
                while g !== nothing
                    if g.source == src
                        return if PL_unify_atom(ld, graph_name, _atom_value(ld, g.name)) &&
                            PL_unify_float(ld, modified, g.modified)
                            FTRUE
                        else
                            FFALSE
                        end
                    end
                    g = @atomic g.next
                end
            end
        end
    end
    return FFALSE
end

# PORT: rdf_db.c rdf_set_graph_source
# (PL_register_foreign("rdf_set_graph_source", 3, rdf_set_graph_source, 0))
"`rdf_set_graph_source(+Graph, +Source, +Modified)` (rdf_db.c)."
function rdf_set_graph_source(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    db = rdf_current_db(ld)
    a = PL_get_atom_ex(ld, PL__t0)
    a === nothing && return FFALSE
    b = PL_get_atom_ex(ld, PL__t0 + 1)
    b === nothing && return FFALSE
    mtime = PL_get_float_ex(ld, PL__t0 + 2)
    mtime === nothing && return FFALSE
    gn = _atom_word!(ld, a)
    src = _atom_word!(ld, b)

    s = lookup_graph(ld, db, gn)
    lock(db.lock_misc)                            # LOCK_MISC
    try
        if s.source != src
            s.source != 0 && PL_unregister_atom(ld.atoms, s.source, ld)
            s.source = src
            PL_register_atom(ld.atoms, src)
        end
        s.modified = mtime
    finally
        unlock(db.lock_misc)
    end
    return FTRUE
end

# PORT: rdf_db.c rdf_create_graph
# (PL_register_foreign("rdf_create_graph", 1, rdf_create_graph, 0))
"`rdf_create_graph(+Graph)` (rdf_db.c)."
function rdf_create_graph(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    db = rdf_current_db(ld)
    a = PL_get_atom_ex(ld, PL__t0)
    a === nothing && return FFALSE
    gn = _atom_word!(ld, a)

    g = existing_graph(db, gn)
    g !== nothing && !g.erased && return FTRUE    # already exists

    g = lookup_graph(ld, db, gn)
    rdf_broadcast(ld, db, EV_CREATE_GRAPH, g, nothing)
    return FTRUE
end

# PORT: rdf_db.c clean_atom
# DIVERGES: answers 0, which the caller puts where C writes `*ap`.
"Give up the atom `old` if there is one (rdf_db.c)."
function clean_atom(ld::PL_local_data, old::word)::word
    old != 0 && PL_unregister_atom(ld.atoms, old, ld)
    return word(0)
end

# PORT: rdf_db.c finalize_graph as finalize_deferred
"Give up the name of a graph that no reader can hold (rdf_db.c)."
function finalize_deferred(ld::PL_local_data, db::rdf_db, g::graph)::Nothing
    g.name = clean_atom(ld, g.name)
    return nothing
end

# PORT: rdf_db.c rdf_destroy_graph
# (PL_register_foreign("rdf_destroy_graph", 1, rdf_destroy_graph, 0))
"`rdf_destroy_graph(+Graph)` (rdf_db.c)."
function rdf_destroy_graph(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    db = rdf_current_db(ld)
    a = PL_get_atom_ex(ld, PL__t0)
    a === nothing && return FFALSE

    g = existing_graph(db, _atom_word!(ld, a))
    if g !== nothing
        lock(db.lock_misc)                        # LOCK_MISC
        try
            g.md5 = false
            fill!(g.digest, 0x00)
            fill!(g.unmodified_digest, 0x00)
            g.source = clean_atom(ld, g.source)
            g.modified = 0.0
            g.erased = true
            db.graphs.erased += 1
            db.last_graph === g && (db.last_graph = nothing)
        finally
            unlock(db.lock_misc)
        end
    end
    return FTRUE
end

# PORT: rdf_db.c rdf_graph_modified_
# (PL_register_foreign("rdf_graph_modified_", 3, rdf_graph_modified_, 0))
"`rdf_graph_modified_(+Graph, -IsModified, -UnmodifiedHash)` (rdf_db.c)."
function rdf_graph_modified_(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    db = rdf_current_db(ld)
    a = PL_get_atom_ex(ld, PL__t0)
    a === nothing && return FFALSE

    g = lookup_graph(ld, db, _atom_word!(ld, a))
    ismod = g.digest != g.unmodified_digest
    return if PL_unify_bool(ld, PL__t0 + 1, ismod) &&
        rdf_md5_unify_digest(ld, PL__t0 + 2, g.unmodified_digest)
        FTRUE
    else
        FFALSE
    end
end

# PORT: rdf_db.c clear_modified
"Take the present digest of `g` as the unmodified one (rdf_db.c)."
function clear_modified(g::graph)::Bool
    if g.md5
        copyto!(g.unmodified_digest, g.digest)
        return true
    end
    return false
end

# PORT: rdf_db.c rdf_graph_clear_modified_
# (PL_register_foreign("rdf_graph_clear_modified_", 1, rdf_graph_clear_modified_, 0))
"`rdf_graph_clear_modified_(+Graph)` (rdf_db.c)."
function rdf_graph_clear_modified_(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    db = rdf_current_db(ld)
    a = PL_get_atom_ex(ld, PL__t0)
    a === nothing && return FFALSE

    g = lookup_graph(ld, db, _atom_word!(ld, a))
    return clear_modified(g) ? FTRUE : FFALSE
end

#=******************************
                 *            LITERALS          *
                 ******************************=#

# PORT: rdf_db.c prepare_literal_ex
"Set the text information of `lex` from its literal (rdf_db.c)."
function prepare_literal_ex(lex::literal_ex)::Nothing
    if lex.literal.objtype == OBJ_STRING
        lex.atom.handle = lex.literal.string
        lex.atom.resolved = false
    end
    return nothing
end

# PORT: rdf_db.c new_literal
"A new literal with one reference (rdf_db.c)."
function new_literal(db::rdf_db)::literal
    return literal(
        word(0), 0, 0.0, UInt8[], atom_id(0), UInt32(0), UInt32(1), 0x00, 0x00, false,
        false,
        false
    )
end

# PORT: rdf_db.c finalize_literal_ptr as finalize_deferred
# DIVERGES: the deferred object is the literal, where C's is the cell of the skiplist that points to it.
"Free the value of a literal that no scan can hold (rdf_db.c)."
function finalize_deferred(ld::PL_local_data, db::rdf_db, lit::literal)::Nothing
    free_literal_value(ld, db, lit)
    return nothing
end

# ORIGINAL: C's compare gets the engine of the calling thread; ours is carried by the search key.
"The search key of the literal table: the literal looked for and the engine."
struct literal_key{L <: PL_local_data}
    ld::L
    lex::literal_ex
end

# ORIGINAL: the payload of a `literal_key` is its literal (C copies the first word of the key).
_skip_payload(key::literal_key)::literal = key.lex.literal

# PORT: rdf_db.c unlink_literal
"Take the shared literal `lit` out of the literal table; answers it, or `nothing` (rdf_db.c)."
function unlink_literal(
    ld::PL_local_data, db::rdf_db, lit::literal
)::Union{Nothing, literal}
    if lit.shared && !db.resetting
        lit.shared = false
        if rdf_debuglevel(db) >= 2
            _rdf_dprintf(ld, "Delete %p from literal table: ", _rdf_address(lit))
            print_literal(ld, lit)
            _rdf_dprintf(ld, "\n")
        end

        lex = literal_ex(lit, rdf_atom_info(word(0)))
        prepare_literal_ex(lex)

        data = skiplist_delete(db.literals, literal_key(ld, lex))
        data === nothing || return data.payload

        _rdf_dprintf(
            ld,
            "Failed to delete %p (size=%ld): ",
            _rdf_address(lit),
            @atomic db.literals.count
        )
        print_literal(ld, lit)
        _rdf_dprintf(ld, "\n")
        throw(ErrorException("unlink_literal: literal not in the table"))
    end
    return nothing
end

# PORT: rdf_db.c free_literal_value
"Give up the atoms or the record that are the value of `lit` (rdf_db.c)."
function free_literal_value(ld::PL_local_data, db::rdf_db, lit::literal)::Nothing
    unlock_atoms_literal(ld, lit)
    if lit.objtype == OBJ_TERM && !isempty(lit.record)
        lit.term_loaded || PL_erase_external(lit.record)
        lit.record = UInt8[]
    end
    lit.objtype = OBJ_UNTYPED                     # debugging: trap errors early
    return nothing
end

# PORT: rdf_db.c free_literal
"Drop a reference to `lit`, freeing it on the last one (rdf_db.c)."
function free_literal(ld::PL_local_data, db::rdf_db, lit::literal)::Bool
    rc = true

    if lit.shared
        data = nothing
        last_reference = false
        lock(db.lock_literal)
        try
            lit.references -= UInt32(1)
            if lit.references == 0
                last_reference = true
                data = unlink_literal(ld, db, lit)
            end
        finally
            unlock(db.lock_literal)
        end
        if last_reference
            if data !== nothing                   # unlinked
                rc = rdf_broadcast(ld, db, EV_OLD_LITERAL, lit, nothing)
                deferred_finalize(db.defer_all, data)    # finalize_literal_ptr
            else
                free_literal_value(ld, db, lit)
            end
        end
    else                                          # not shared; no locking needed
        lit.references -= UInt32(1)
        if lit.references == 0
            free_literal_value(ld, db, lit)
        end
    end

    return rc
end

# PORT: rdf_db.c copy_literal
"One more reference to `lit` (rdf_db.c)."
function copy_literal(db::rdf_db, lit::literal)::literal
    lit.references += UInt32(1)
    @assert lit.references != 0
    return lit
end

# PORT: rdf_db.c alloc_literal_triple
"Give the triple `t` a literal object if it has none (rdf_db.c)."
function alloc_literal_triple(db::rdf_db, t::triple)::Nothing
    if !t.object_is_literal
        t.object_literal = new_literal(db)
        t.object_is_literal = true
    end
    return nothing
end

# PORT: rdf_db.c lock_atoms_literal
"Count the atoms of `lit` as used, once (rdf_db.c)."
function lock_atoms_literal(ld::PL_local_data, lit::literal)::Nothing
    if !lit.atoms_locked
        lit.atoms_locked = true
        if lit.objtype == OBJ_STRING
            PL_register_atom(ld.atoms, lit.string)
            if lit.qualifier != Q_NONE
                PL_register_atom(ld.atoms, ID_ATOM(lit.type_or_lang))
            end
        end
    end
    return nothing
end

# PORT: rdf_db.c unlock_atoms_literal
"Give up the atoms of `lit` (rdf_db.c)."
function unlock_atoms_literal(ld::PL_local_data, lit::literal)::Nothing
    if lit.atoms_locked
        lit.atoms_locked = false
        if lit.objtype == OBJ_STRING
            PL_unregister_atom(ld.atoms, lit.string, ld)
            if lit.qualifier != Q_NONE
                PL_unregister_atom(ld.atoms, ID_ATOM(lit.type_or_lang), ld)
            end
        end
    end
    return nothing
end

#=******************************
                 *           LITERAL DB         *
                 ******************************=#

# ORIGINAL: rdf_db.c's static atom ATOM_XSDString, made where it is used.
"The atom word of the URL of xsd:string."
function _xsd_string_atom(ld::PL_local_data)::word
    return _atom_word!(
        ld, PL_new_atom(ld, codeunits("http://www.w3.org/2001/XMLSchema#string"))
    )
end

# PORT: rdf_db.c cmp_qualifier
# DIVERGES: the engine is an argument, to compare atoms.
"Order two literals of equal value by their type or language (rdf_db.c)."
function cmp_qualifier(ld::PL_local_data, l1::literal, l2::literal)::Int
    q1 = Int(l1.qualifier)
    q2 = Int(l2.qualifier)
    tl1 = ID_ATOM(l1.type_or_lang)
    tl2 = ID_ATOM(l2.type_or_lang)

    if q1 == Q_NONE
        q1 = Int(Q_TYPE)
        tl1 = _xsd_string_atom(ld)
    end
    if q2 == Q_NONE
        q2 = Int(Q_TYPE)
        tl2 = _xsd_string_atom(ld)
    end

    if q1 == q2
        tl1 != 0 && return cmp_atoms(ld, tl1, tl2)
        return -1
    end

    return q1 - q2
end

# PORT: rdf_db.c is_numerical_string
"The XSD numeric type of the typed string `lit`, or `XSD_NONNUMERIC` (rdf_db.c)."
function is_numerical_string(ld::PL_local_data, lit::literal)::Int
    if lit.objtype == OBJ_STRING && lit.qualifier == Q_TYPE
        return is_numeric_type(ld, ID_ATOM(lit.type_or_lang))
    end
    return XSD_NONNUMERIC
end

# PORT: rdf_db.c same_type
"Whether two type ids name one type, none being xsd:string (rdf_db.c)."
function same_type(ld::PL_local_data, id1::atom_id, id2::atom_id)::Bool
    id1 == id2 && return true
    id2 == 0 && ID_ATOM(id1) == _xsd_string_atom(ld) && return true
    id1 == 0 && ID_ATOM(id2) == _xsd_string_atom(ld) && return true
    return false
end

# PORT: rdf_db.c compare_literals
# DIVERGES: the engine is an argument.
"The order of the literal looked for, `lex`, and `l2` in the literal table (rdf_db.c)."
function compare_literals(ld::PL_local_data, lex::literal_ex, l2::literal)::Int
    l1 = lex.literal

    if l1.objtype == l2.objtype
        local rc::Int
        if l1.objtype == OBJ_INTEGER
            v1 = l1.integer
            v2 = l2.integer
            rc = if v1 < v2
                -1
            elseif v1 > v2
                1
            else
                0
            end
        elseif l1.objtype == OBJ_DOUBLE
            d1 = l1.real
            d2 = l2.real
            rc = if d1 < d2
                -1
            elseif d1 > d2
                1
            else
                0
            end
        elseif l1.objtype == OBJ_STRING
            if lex.atom.handle == l2.string &&
                same_type(ld, l1.type_or_lang, l2.type_or_lang)
                rc = 0
            else
                nt1 = is_numerical_string(ld, l1)
                nt2 = is_numerical_string(ld, l2)

                if nt1 != XSD_NONNUMERIC || nt2 != XSD_NONNUMERIC
                    if nt1 != XSD_NONNUMERIC && nt2 != XSD_NONNUMERIC
                        rc = cmp_xsd_info(ld, nt1, lex.atom, nt2, l2.string)
                        if rc == 0 && nt1 != nt2
                            rc = nt1 < nt2 ? 1 : -1
                        end
                    else
                        rc = nt1 != XSD_NONNUMERIC ? -1 : 1
                    end
                else
                    rc = cmp_atom_info(ld, lex.atom, l2.string)
                end
            end
        elseif l1.objtype == OBJ_TERM
            fid = PL_open_foreign_frame(ld)
            t1 = PL_new_term_ref(ld)
            t2 = PL_new_term_ref(ld)
            PL_recorded_external(ld, l1.record, t1)   # can also be handled in literal_ex
            PL_recorded_external(ld, l2.record, t2)
            rc = PL_compare(ld, t1, t2)
            PL_discard_foreign_frame(ld, fid)
        else
            throw(ErrorException("compare_literals: objtype $(l1.objtype)"))
        end

        rc != 0 && return rc

        return cmp_qualifier(ld, l1, l2)
    elseif l1.objtype == OBJ_INTEGER && l2.objtype == OBJ_DOUBLE
        a1 = Float64(l1.integer)
        a2 = l2.real
        return if a1 < a2
            -1
        elseif a1 > a2
            1
        else
            -1
        end
    elseif l1.objtype == OBJ_DOUBLE && l2.objtype == OBJ_INTEGER
        b1 = l1.real
        b2 = Float64(l2.integer)
        return if b1 < b2
            -1
        elseif b1 > b2
            1
        else
            1
        end
    else
        return Int(l1.objtype) - Int(l2.objtype)
    end
end

# PORT: rdf_db.c sl_compare_literals
"The comparison of the literal table: the search key against a stored literal (rdf_db.c)."
function sl_compare_literals(key::literal_key, l2::literal, cd::Nothing)::Int
    @assert l2.objtype != OBJ_UNTYPED
    return compare_literals(key.ld, key.lex, l2)
end

# PORT: rdf_db.c init_literal_table
# DIVERGES: answers the table, which the constructor puts in the database; no allocator is given.
"The sorted table of the literals of a new database (rdf_db.c)."
function init_literal_table()::skiplist{
    literal, Nothing, typeof(sl_compare_literals), Nothing
}
    return skiplist_init(literal, nothing, sl_compare_literals, nothing)
end

# PORT: rdf_db.c existing as _share_existing
# How often share_literal found its literal, decaying (a static of rdf_db.c).
const _share_existing = Ref{Float32}(0.0f0)

# PORT: rdf_db.c new as _share_new
# How often share_literal added its literal, decaying (a static of rdf_db.c).
const _share_new = Ref{Float32}(0.0f0)

# PORT: rdf_db.c share_literal
# DIVERGES: the engine is an argument.
"The literal of the literal table equal to `from`, which is added if there is none (rdf_db.c)."
function share_literal(ld::PL_local_data, db::rdf_db, from::literal)::literal
    from.shared && return from                    # already shared

    lex = literal_ex(from, rdf_atom_info(word(0)))
    prepare_literal_ex(lex)
    key = literal_key(ld, lex)

    if _share_existing[] * 2 > _share_new[]
        data = skiplist_find(db.literals, key)
        if data !== nothing
            shared = nothing
            lock(db.lock_literal)
            try
                _share_existing[] = _share_existing[] * 0.99f0 + 1.0f0
                if !skiplist_erased_payload(data)
                    shared = data.payload
                    shared.references += UInt32(1)
                    @assert shared.references != 0
                end
            finally
                unlock(db.lock_literal)
            end
            if shared !== nothing
                free_literal(ld, db, from)
                return shared
            end
        end
    end

    local shared_literal::literal
    local is_new::Bool
    lock(db.lock_literal)
    try
        data, is_new = skiplist_insert(db.literals, key)

        if is_new
            _share_new[] = _share_new[] * 0.99f0 + 1.0f0

            from.shared = true
            shared_literal = from

            @assert from.references == 1
            @assert from.atoms_locked
        else
            _share_existing[] = _share_existing[] * 0.99f0 + 1.0f0

            shared_literal = data.payload
            shared_literal.references += UInt32(1)
            @assert shared_literal.references != 0
        end
    finally
        unlock(db.lock_literal)
    end

    if !is_new
        if rdf_debuglevel(db) >= 2
            _rdf_dprintf(
                ld, "Replace %p by %p:\n", _rdf_address(from), _rdf_address(shared_literal))
            _rdf_dprintf(ld, "\tfrom: ")
            print_literal(ld, from)
            _rdf_dprintf(ld, "\n\tto: ")
            print_literal(ld, shared_literal)
            _rdf_dprintf(ld, "\n")
        end

        free_literal(ld, db, from)
    else
        if rdf_debuglevel(db) >= 2
            _rdf_dprintf(ld, "Insert %p into literal table: ", _rdf_address(from))
            print_literal(ld, from)
            _rdf_dprintf(ld, "\n")
        end

        rdf_broadcast(ld, db, EV_NEW_LITERAL, from, nothing)
    end

    return shared_literal
end

#=******************************
                 *            TRIPLES           *
                 ******************************=#

# PORT: rdf_db.c alloc_triple
# DIVERGES: the allocation does not answer NULL.
"A new triple with nothing set (rdf_db.c)."
alloc_triple()::triple = triple()

# PORT: rdf_db.c unalloc_triple
# DIVERGES: the engine is an argument; a triple that does not linger is freed by dropping the last reference.
"Release the triple `t`; `linger` if a reader may still hold it (rdf_db.c)."
function unalloc_triple(
    ld::PL_local_data, db::rdf_db, t::Union{Nothing, triple}, linger::Bool
)::Nothing
    t === nothing && return nothing
    if linger
        if (@atomic t.id) != TRIPLE_NO_ID
            deferred_finalize(db.defer_all, t)    # finalize_triple
        end
        @atomic db.lingering += 1
    else
        unlock_atoms(ld, db, t)
        lit = t.object_literal
        if t.object_is_literal && lit !== nothing
            free_literal(ld, db, lit)
        end
    end
    return nothing
end

#=******************************
                 *          TRIPLE HASH         *
                 ******************************=#

# PORT: rdf_db.c size_triple_hash
# DIVERGES: the engine is an argument, for rdf_create_gc_thread; a new block is its own vector, where C offsets its pointer; the allocation does not answer NULL.
"Grow the hash of the index column `index` to `size` buckets (rdf_db.c)."
function size_triple_hash(
    ld::PL_local_data, db::rdf_db, index::Int, size::Int
)::Bool
    hash = db.hash[index + 1]

    hash.created && rdf_create_gc_thread(ld, db)

    lock(db.queries.write_lock)
    try
        extra = rdf_MSB(size) - rdf_MSB(@atomic hash.bucket_count)
        while extra > 0
            extra -= 1
            count = @atomic hash.bucket_count
            i = rdf_MSB(count)
            hash.blocks[i + 1] = [triple_bucket() for _ in 1:count]
            @atomic hash.bucket_count = count * 2
            if !hash.created
                hash.bucket_count_epoch = count * 2
            end
            rdf_debuglevel(db) >= 1 &&
                _rdf_dprintf(ld, "Resized triple index %s=%d to %ld at %d\n",
                    col_name[index + 1], index, count * 2, i)
        end
    finally
        unlock(db.queries.write_lock)
    end

    return true
end

# PORT: rdf_db.c reset_triple_hash
"Empty the hash and give it its first size again (rdf_db.c)."
function reset_triple_hash(db::rdf_db, hash::triple_hash)::Nothing
    first_block = hash.blocks[1]
    if first_block !== nothing
        for b in first_block                      # clear first block
            @atomic b.head = TRIPLE_NO_ID
            @atomic b.tail = TRIPLE_NO_ID
            @atomic b.count = 0
        end
    end

    for i in rdf_MSB(hash.bucket_preinit):(MAX_TBLOCKS - 1)
        hash.blocks[i + 1] === nothing && break
        hash.blocks[i + 1] = nothing
    end
    @atomic hash.bucket_count = hash.bucket_preinit
    hash.bucket_count_epoch = hash.bucket_preinit
    hash.created = false
    return nothing
end

# PORT: rdf_db.c COUNT_DIFF_NOHASH
const COUNT_DIFF_NOHASH = 5

# PORT: rdf_db.c count_different
# DIVERGES: takes the engine, for triple_hash_key; answers `(different, count)`, where C writes `*count`.
"How many unbounded hashes the bucket `tb` holds, and how many triples (rdf_db.c)."
function count_different(
    ld::PL_local_data, db::rdf_db, tb::triple_bucket, index::Int
)::Tuple{Int, Int}
    n = @atomic tb.count
    if n < COUNT_DIFF_NOHASH
        n <= 1 && return (n, n)

        hashes = zeros(Int, COUNT_DIFF_NOHASH)
        different = 0
        found = 0
        t = fetch_triple(db.triple_array, @atomic tb.head)
        while t !== nothing && different < COUNT_DIFF_NOHASH  # be careful with concurrently
            hash = triple_hash_key(ld, t, index)              # added triples
            found += 1
            if !(hash in view(hashes, 1:different))
                different += 1
                hashes[different] = hash
            end
            t = triple_follow_hash(db.triple_array, t, index_col[index + 1])
        end
        return (different, found)
    end

    c = 0
    hash_set = atomset(Union{Nothing, atom_cell}[], 0, 0)
    init_atomset(hash_set)
    t = fetch_triple(db.triple_array, @atomic tb.head)
    while t !== nothing
        c += 1
        add_atomset(hash_set, triple_hash_key(ld, t, index) % word)
        t = triple_follow_hash(db.triple_array, t, index_col[index + 1])
    end
    rc = hash_set.count
    # destroy_atomset(hash_set): the set is dropped (rdf_db.jl, at init_atomset).
    return (rc, c)
end

# PORT: rdf_db.c triple_hash_quality
# DIVERGES: takes the engine, for count_different. print_triple_hash is in debug.jl.
"1.0 if each bucket holds one unbounded hash, less if a resize would split some (rdf_db.c)."
function triple_hash_quality(
    ld::PL_local_data, db::rdf_db, index::Int, sample::Int
)::Float32
    hash = db.hash[index + 1]
    q = 0.0f0
    total = 0

    index == 0 && return 1.0f0

    bucket_count = @atomic hash.bucket_count
    step = sample > 0 ? (bucket_count + sample) ÷ sample : 1     # step >= 1

    for i in 0:step:(bucket_count - 1)
        tb = triple_hash_bucket(hash, i)
        different, count = count_different(ld, db, tb, col_index[index + 1])

        # inconsistency is normal due to concurrency
        if rdf_debuglevel(db) >= 1 && count != (@atomic tb.count)
            _rdf_dprintf(ld, "Inconsistent count in index=%d, bucket=%d, %zd != %zd\n",
                index, i, count, @atomic tb.count)
        end

        if count != 0
            q += Float32(count) / Float32(different)
            total += count
        end
    end

    return total == 0 ? 1.0f0 : q / Float32(total)
end

# PORT: rdf_db.c consider_triple_rehash
# DIVERGES: the engine is an argument, for size_triple_hash.
"Resize the triple hashes, `extra` triples being about to be added (rdf_db.c)."
function consider_triple_rehash(ld::PL_local_data, db::rdf_db, extra::Int)::Nothing
    triples = db.created - db.erased
    spo = db.hash[index_col[BY_SPO + 1] + 1]

    if (extra + triples) ÷ Int(spo.avg_chain_len) > (@atomic spo.bucket_count)
        resized = 0
        factor = ((extra + triples + 100000) * 16) ÷ (triples + 100000)

        for i in 1:(INDEX_TABLES - 1)
            resize = 0
            hash = db.hash[i + 1]
            sizenow = @atomic hash.bucket_count
            scale = (n::Int) -> (n * factor) ÷ (16 * Int(hash.avg_chain_len))

            (hash.user_size != 0 || !hash.created) && continue    # user set size

            byx = col_index[i + 1]
            if byx == BY_S || byx == BY_SG || byx == BY_SP
                while scale(db.resources.hash.count) > sizenow << resize
                    resize += 1
                end
            elseif byx == BY_P
                while scale(db.predicates.count) > sizenow << resize
                    resize += 1
                end
            elseif byx == BY_O || byx == BY_PO
                setsize = scale(db.resources.hash.count + (@atomic db.literals.count))
                setsize > triples && (setsize = triples)
                while setsize > sizenow << resize
                    resize += 1
                end
            elseif byx == BY_SPO
                while (extra + triples) ÷ Int(spo.avg_chain_len) > sizenow << resize
                    resize += 1
                end
            elseif byx == BY_G
                while scale(db.graphs.count) > sizenow << resize
                    resize += 1
                end
            elseif byx == BY_PG
                s = if db.graphs.count < db.predicates.count
                    db.predicates.count
                else
                    db.graphs.count
                end
                while scale(s) > sizenow << resize
                    resize += 1
                end
            else
                throw(ErrorException("consider_triple_rehash: index $byx"))
            end

            if resize != 0
                resized += 1
                size_triple_hash(ld, db, i, sizenow << resize)
            end
        end

        resized != 0 && invalidate_distinct_counts(db)
    end
    return nothing
end

# PORT: rdf_db.c distinct_hash_values
# DIVERGES: takes the engine, for triple_hash_key.
"The number of different hashes the stored triples have on the column `icol` (rdf_db.c)."
function distinct_hash_values(ld::PL_local_data, db::rdf_db, icol::Int)::Int
    byx = col_index[icol + 1]
    hash_set = atomset(Union{Nothing, atom_cell}[], 0, 0)

    init_atomset(hash_set)
    t = fetch_triple(db.triple_array, @atomic db.by_none.head)
    while t !== nothing
        add_atomset(hash_set, triple_hash_key(ld, t, byx) % word)
        t = triple_follow_hash(db.triple_array, t, index_col[BY_NONE + 1])
    end
    count = hash_set.count
    # destroy_atomset(hash_set): the set is dropped (rdf_db.jl, at init_atomset).

    return count
end

# PORT: rdf_db.c initial_size_triple_hash
# DIVERGES: takes the engine, for distinct_hash_values.
"Size the hash of the column `icol` before it is first filled (rdf_db.c)."
function initial_size_triple_hash(ld::PL_local_data, db::rdf_db, icol::Int)::Nothing
    hash = db.hash[icol + 1]
    byx = col_index[icol + 1]

    size = if byx == BY_S
        db.resources.hash.count
    elseif byx == BY_P
        db.predicates.count
    elseif byx == BY_O
        db.resources.hash.count + (@atomic db.literals.count)
    elseif byx == BY_SPO
        db.created - db.erased
    elseif byx == BY_G
        db.graphs.count
    elseif byx == BY_PO || byx == BY_SG || byx == BY_SP || byx == BY_PG
        distinct_hash_values(ld, db, icol)
    else
        throw(ErrorException("initial_size_triple_hash: index $byx"))
    end

    size ÷= Int(hash.avg_chain_len)
    size_triple_hash(ld, db, icol, size)
    return nothing
end
