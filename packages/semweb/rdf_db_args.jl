# UPSTREAM: swipl-devel packages/semweb/rdf_db.c @ 273ae2b588c1
# CLASS: code
# COPYRIGHT: Copyright (c)  2003-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13RDF19: rdf_db.c from get_lit_atom_ex to rdf_assert3: the arguments, unification with a triple, the marking
# of duplicates, transactions and assert.

# PORT: rdf_db.c LIT_TYPED
const LIT_TYPED = 0x1
# PORT: rdf_db.c LIT_NOERROR
const LIT_NOERROR = 0x2
# PORT: rdf_db.c LIT_PARTIAL
const LIT_PARTIAL = 0x4

# PORT: rdf_db.c get_lit_atom_ex
# DIVERGES: returns the atom word, 0 for a partial variable, or `nothing` where C returns false.
"The atom of a literal's type, language or text (rdf_db.c)."
function get_lit_atom_ex(
    ld::PL_local_data{T}, t::term_t, flags::UInt8
)::Union{Nothing, word} where {T}
    a = PL_get_atom(ld, t)
    a === nothing || return _atom_word!(ld, a)
    (flags & LIT_PARTIAL) != 0 && PL_is_variable(ld, t) && return word(0)
    PL_type_error(ld, "atom", t)
    return nothing
end

# PORT: rdf_db.c get_literal
# DIVERGES: the engine is an argument. An external record is its bytes, whose length is the vector's.
"Fill `lit` from the argument of a `literal/1` term (rdf_db.c)."
function get_literal(
    ld::PL_local_data{T}, db::rdf_db, litt::term_t, lit::literal, flags::UInt8
)::Bool where {T}
    a0 = PL_get_atom(ld, litt)
    if a0 !== nothing
        lit.string = _atom_word!(ld, a0)
        lit.objtype = OBJ_STRING
        return true
    end
    if PL_is_integer(ld, litt)
        i = PL_get_int64(ld, litt)
        if i !== nothing
            lit.integer = i
            lit.objtype = OBJ_INTEGER
            return true
        end
    end
    f = PL_get_float(ld, litt)
    if f !== nothing
        lit.real = f
        lit.objtype = OBJ_DOUBLE
    elseif PL_is_functor(ld, litt, mk_sym(T, :lang), 2)
        a = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, litt, a)
        tol = get_lit_atom_ex(ld, a, flags)
        tol === nothing && return false
        lit.type_or_lang = ATOM_ID(tol)
        _PL_get_arg(ld, 2, litt, a)
        s = get_lit_atom_ex(ld, a, flags)
        s === nothing && return false
        lit.string = s
        lit.qualifier = Q_LANG
        lit.objtype = OBJ_STRING
    elseif PL_is_functor(ld, litt, mk_sym(T, :type), 2) && (flags & LIT_TYPED) == 0  # avoid recursion
        a = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, litt, a)
        tol = get_lit_atom_ex(ld, a, flags)
        tol === nothing && return false
        lit.type_or_lang = ATOM_ID(tol)
        lit.qualifier = Q_TYPE
        _PL_get_arg(ld, 2, litt, a)
        return get_literal(ld, db, a, lit, LIT_TYPED | flags)
    elseif !PL_is_ground(ld, litt)
        if (flags & LIT_PARTIAL) == 0
            PL_type_error(ld, "rdf_object", litt)
            return false
        end
        if !PL_is_variable(ld, litt)
            lit.objtype = OBJ_TERM
        end
    else
        rec = PL_record_external(ld, litt)
        rec === nothing && return false
        lit.record = rec
        lit.objtype = OBJ_TERM
    end
    return true
end

# PORT: rdf_db.c get_object
"Set the object of `t` from the term `object` (rdf_db.c)."
function get_object(
    ld::PL_local_data{T}, db::rdf_db, object::term_t, t::triple
)::Bool where {T}
    a0 = PL_get_atom(ld, object)
    if a0 !== nothing
        t.object_resource = _atom_word!(ld, a0)
        @assert !t.object_is_literal
    elseif PL_is_functor(ld, object, mk_sym(T, :literal), 1)
        a = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, object, a)
        alloc_literal_triple(db, t)
        return get_literal(ld, db, a, t.object_literal::literal, 0x00)
    else
        uri = get_prefixed_iri(ld, db, object)
        if uri === nothing
            PL_type_error(ld, "rdf_object", object)
            return false
        end
        t.object_resource = uri
        @assert !t.object_is_literal
    end
    return true
end

# PORT: rdf_db.c get_src
"Set the graph and line of the pattern `t` from `src`, which may be a variable or absent (rdf_db.c)."
function get_src(ld::PL_local_data{T}, src::term_t, t::triple)::Bool where {T}
    if src != 0 && !PL_is_variable(ld, src)
        at = PL_get_atom(ld, src)
        if at !== nothing
            t.graph_id = ATOM_ID(_atom_word!(ld, at))
            t.line = UInt32(NO_LINE)
        elseif PL_is_functor(ld, src, mk_sym(T, Symbol(":")), 2)
            a = PL_new_term_ref(ld)
            _PL_get_arg(ld, 1, src, a)
            g = get_atom_or_var_ex(ld, a)
            g === nothing && return false
            t.graph_id = ATOM_ID(g)
            _PL_get_arg(ld, 2, src, a)
            line = PL_get_long(ld, a)
            if line !== nothing
                t.line = line % UInt32
            elseif !PL_is_variable(ld, a)
                PL_type_error(ld, "integer", a)
                return false
            end
        else
            PL_type_error(ld, "rdf_graph", src)
            return false
        end
    end
    return true
end

# PORT: rdf_db.c get_existing_predicate
# DIVERGES: returns `(rc, p)`, where C writes `*p`.
"The predicate `t` names if the database knows it: rc -1 exception, 0 none, 1 found (rdf_db.c)."
function get_existing_predicate(
    ld::PL_local_data{T}, db::rdf_db, t::term_t
)::Tuple{Int, Union{Nothing, predicate}} where {T}
    a = PL_get_atom(ld, t)
    if a !== nothing
        name = _atom_word!(ld, a)
    else
        PL_is_functor(ld, t, mk_sym(T, :literal), 1) && return (0, nothing)  # rdf(_, literal(_), _)
        uri = get_prefixed_iri(ld, db, t)
        if uri === nothing
            PL_type_error(ld, "rdf_predicate", t)
            return (-1, nothing)
        end
        name = uri
    end
    p = existing_predicate(db, name)
    p === nothing || return (1, p)

    rdf_debuglevel(db) >= 5 &&
        _rdf_dprintf(ld, "No predicate %s\n", _rdf_atom_chars(ld, name))
    return (0, nothing)                                         # no predicate
end

# PORT: rdf_db.c get_predicate
# DIVERGES: returns the predicate or `nothing`, where C writes `*p`.
"The predicate `t` names, made if it is new (rdf_db.c)."
function get_predicate(
    ld::PL_local_data{T}, db::rdf_db, t::term_t, q::Q
)::Union{Nothing, predicate} where {T, Q}
    name = get_iri_ex(ld, db, t)
    name === nothing && return nothing
    return lookup_predicate(ld, db, name)
end

# PORT: rdf_db.c get_triple
"Fill the triple `t` from a subject, predicate and object to be stored (rdf_db.c)."
function get_triple(
    ld::PL_local_data{T},
    db::rdf_db,
    subject::term_t,
    pred::term_t,
    object::term_t,
    t::triple,
    q::Q,
)::Bool where {T, Q}
    at = get_iri_ex(ld, db, subject)
    at === nothing && return false
    p = get_predicate(ld, db, pred, q)
    p === nothing && return false
    t.predicate_r = p
    get_object(ld, db, object, t) || return false
    t.subject_id = ATOM_ID(at)
    return true
end

# PORT: rdf_db.c get_partial_triple
# DIVERGES: the `between` end is a literal of its own, where C's is part of the triple.
"Fill a pattern: 1 ok, 0 nothing can match, -1 error; 0 and -1 as C's (rdf_db.c)."
function get_partial_triple(
    ld::PL_local_data{T},
    db::rdf_db,
    subject::term_t,
    pred::term_t,
    object::term_t,
    src::term_t,
    t::triple,
)::Int where {T}
    ipat = 0

    if subject != 0
        at = get_resource_or_var_ex(ld, db, subject)
        at === nothing && return 0
        t.subject_id = ATOM_ID(at)
    end
    if !PL_is_variable(ld, pred)
        rc, p = get_existing_predicate(ld, db, pred)
        rc != 1 && return rc
        t.predicate_r = p
    end
    # the object
    if object != 0 && !PL_is_variable(ld, object)
        a0 = PL_get_atom(ld, object)
        if a0 !== nothing
            t.object_resource = _atom_word!(ld, a0)
            @assert !t.object_is_literal
        elseif PL_is_functor(ld, object, mk_sym(T, :literal), 1)
            a = PL_new_term_ref(ld)
            _PL_get_arg(ld, 1, object, a)
            alloc_literal_triple(db, t)
            get_literal(ld, db, a, t.object_literal::literal, LIT_PARTIAL) || return 0
        elseif PL_is_functor(ld, object, mk_sym(T, :literal), 2)
            a = PL_new_term_ref(ld)
            alloc_literal_triple(db, t)
            lit = t.object_literal::literal

            _PL_get_arg(ld, 1, object, a)
            if PL_is_functor(ld, a, mk_sym(T, :exact), 1)
                t.match_ = STR_MATCH_ICASE
            elseif PL_is_functor(ld, a, mk_sym(T, :icase), 1)
                t.match_ = STR_MATCH_ICASE
            elseif PL_is_functor(ld, a, mk_sym(T, :plain), 1)
                t.match_ = STR_MATCH_PLAIN
            elseif PL_is_functor(ld, a, mk_sym(T, :substring), 1)
                t.match_ = STR_MATCH_SUBSTRING
            elseif PL_is_functor(ld, a, mk_sym(T, :word), 1)
                t.match_ = STR_MATCH_WORD
            elseif PL_is_functor(ld, a, mk_sym(T, :prefix), 1)
                t.match_ = STR_MATCH_PREFIX
            elseif PL_is_functor(ld, a, mk_sym(T, :like), 1)
                t.match_ = STR_MATCH_LIKE
            elseif PL_is_functor(ld, a, mk_sym(T, :lt), 1)
                t.match_ = STR_MATCH_LT
            elseif PL_is_functor(ld, a, mk_sym(T, :le), 1)
                t.match_ = STR_MATCH_LE
            elseif PL_is_functor(ld, a, mk_sym(T, :eq), 1)
                t.match_ = STR_MATCH_EQ
            elseif PL_is_functor(ld, a, mk_sym(T, :ge), 1)
                t.match_ = STR_MATCH_GE
            elseif PL_is_functor(ld, a, mk_sym(T, :gt), 1)
                t.match_ = STR_MATCH_GT
            elseif PL_is_functor(ld, a, mk_sym(T, :between), 2)
                e = PL_new_term_ref(ld)
                _PL_get_arg(ld, 2, a, e)
                t.tp_end = new_literal(db)
                get_literal(ld, db, e, t.tp_end::literal, 0x00) || return 0
                t.match_ = STR_MATCH_BETWEEN
            else
                PL_domain_error(ld, "match_type", a)
                return 0
            end

            _PL_get_arg(ld, 1, a, a)
            if t.match_ >= STR_MATCH_LT
                get_literal(ld, db, a, lit, 0x00) || return 0
            else
                s = PL_get_atom_ex(ld, a)
                s === nothing && return 0
                lit.string = _atom_word!(ld, s)
                lit.objtype = OBJ_STRING
            end
        else
            PL_type_error(ld, "rdf_object", object)
            return 0
        end
    end
    # the graph
    get_src(ld, src, t) || return 0

    if t.subject_id != 0
        ipat |= BY_S
    end
    if t.predicate_r !== nothing
        ipat |= BY_P
    end
    if t.object_is_literal
        lit = t.object_literal::literal
        if lit.objtype == OBJ_UNTYPED
        elseif lit.objtype == OBJ_STRING
            if lit.string != 0 && t.match_ <= STR_MATCH_ICASE
                ipat |= BY_O
            end
        elseif lit.objtype == OBJ_INTEGER || lit.objtype == OBJ_DOUBLE
            ipat |= BY_O
        elseif lit.objtype == OBJ_TERM
            if PL_is_ground(ld, object)
                ipat |= BY_O
            end
        else
            error("get_partial_triple: objtype $(lit.objtype)")
        end
    elseif t.object_resource != 0
        ipat |= BY_O
    end
    if t.graph_id != 0
        ipat |= BY_G
    end

    db.indexed[ipat + 1] += 1                                   # statistics
    t.indexed = alt_index[ipat + 1]

    return 1
end

# PORT: rdf_db.c inverse_partial_triple
"Swap subject and object of a pattern and take the inverse predicate; false if that cannot be done (rdf_db.c)."
function inverse_partial_triple(t::triple)::Bool
    i::Union{Nothing, predicate} = nothing
    p = t.predicate_r
    if !t.inversed &&
        (p === nothing || (i = p.inverse_of) !== nothing) &&
        !t.object_is_literal
        o = t.object_resource

        t.object_resource = t.subject_id != 0 ? ID_ATOM(t.subject_id) : word(0)
        t.subject_id = o != 0 ? ATOM_ID(o) : atom_id(0)

        if p !== nothing
            t.predicate_r = i
        end

        t.indexed = by_inverse[t.indexed + 1]
        t.inversed = true

        return true
    end

    return false
end

# PORT: rdf_db.c get_graph
"Set the graph and line of a triple to be stored from `src` (rdf_db.c)."
function get_graph(ld::PL_local_data{T}, src::term_t, t::triple)::Bool where {T}
    at = PL_get_atom(ld, src)
    if at !== nothing
        t.line = UInt32(NO_LINE)
        t.graph_id = ATOM_ID(_atom_word!(ld, at))
        return true
    end

    if PL_is_functor(ld, src, mk_sym(T, Symbol(":")), 2)
        a = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, src, a)
        g = PL_get_atom_ex(ld, a)
        g === nothing && return false
        t.graph_id = ATOM_ID(_atom_word!(ld, g))
        _PL_get_arg(ld, 2, src, a)
        line = PL_get_long_ex(ld, a)
        line === nothing && return false
        t.line = line % UInt32
        return true
    end

    PL_type_error(ld, "rdf_graph", src)
    return false
end

# PORT: rdf_db.c unify_graph
"Unify `src` with the graph of `t`, or with `Graph:Line` if it has a line (rdf_db.c)."
function unify_graph(ld::PL_local_data{T}, src::term_t, t::triple)::Bool where {T}
    type = PL_term_type(ld, src)
    if type == PL_ATOM
        a = PL_get_atom(ld, src)
        return a !== nothing && _atom_word!(ld, a) == ID_ATOM(t.graph_id)
    end
    if type == PL_VARIABLE
        t.line == NO_LINE &&
            return PL_unify_atom(ld, src, atomValue(ld.atoms, ID_ATOM(t.graph_id)))
    elseif type == PL_TERM
        if t.line == NO_LINE
            return PL_unify_term(
                _query_gd(ld), ld, src, PL_FUNCTOR_CHARS, codeunits(":"), 2,
                PL_ATOM, atomValue(ld.atoms, ID_ATOM(t.graph_id)),
                PL_VARIABLE)
        end
    else
        PL_type_error(ld, "rdf_graph", src)
        return false
    end
    return PL_unify_term(                                       # full_term
        _query_gd(ld), ld, src, PL_FUNCTOR_CHARS, codeunits(":"), 2,
        PL_ATOM, atomValue(ld.atoms, ID_ATOM(t.graph_id)),
        PL_INT64, Int(t.line))                                  # line is uint32_t
end

# PORT: rdf_db.c same_graph
"Whether two triples have the same graph and line (rdf_db.c)."
function same_graph(t1::triple, t2::triple)::Bool
    return t1.line == t2.line && t1.graph_id == t2.graph_id
end

# PORT: rdf_db.c put_literal_value
"Make `v` hold the value of `lit` (rdf_db.c)."
function put_literal_value(ld::PL_local_data{T}, v::term_t, lit::literal)::Bool where {T}
    if lit.objtype == OBJ_STRING
        PL_put_atom(ld, v, atomValue(ld.atoms, lit.string))
    elseif lit.objtype == OBJ_INTEGER
        PL_put_variable(ld, v)
        return PL_unify_int64(ld, v, Int(lit.integer))
    elseif lit.objtype == OBJ_DOUBLE
        return PL_put_float(ld, v, lit.real)
    elseif lit.objtype == OBJ_TERM
        return PL_recorded_external(ld, lit.record, v)
    else
        error("put_literal_value: objtype $(lit.objtype)")
    end
    return true
end

# PORT: rdf_db.c unify_literal
"Unify the term `lit`, the argument of `literal/1`, with the literal `l` (rdf_db.c)."
function unify_literal(ld::PL_local_data{T}, lit::term_t, l::literal)::Bool where {T}
    v = PL_new_term_ref(ld)

    put_literal_value(ld, v, l) || return false

    if l.qualifier != 0
        @assert l.type_or_lang != 0

        qf = l.qualifier == Q_LANG ? "lang" : "type"

        PL_unify_term(
            _query_gd(ld), ld, lit, PL_FUNCTOR_CHARS, codeunits(qf), 2,
            PL_ATOM, atomValue(ld.atoms, ID_ATOM(l.type_or_lang)),
            PL_TERM, v) && return true

        PL_exception(ld, 0) != 0 && return false

        return PL_unify(ld, lit, v)                             # allow rdf(X, Y, literal(foo))
    elseif PL_unify(ld, lit, v)
        return true
    elseif PL_is_functor(ld, lit, mk_sym(T, :lang), 2) && l.objtype == OBJ_STRING
        a = PL_new_term_ref(ld)
        _PL_get_arg(ld, 2, lit, a)
        return PL_unify(ld, a, v)
    elseif PL_is_functor(ld, lit, mk_sym(T, :type), 2)
        a = PL_new_term_ref(ld)
        _PL_get_arg(ld, 2, lit, a)
        return PL_unify(ld, a, v)
    end
    return false
end

# PORT: rdf_db.c unify_object
"Unify `object` with the object of `t` (rdf_db.c)."
function unify_object(ld::PL_local_data{T}, object::term_t, t::triple)::Bool where {T}
    if t.object_is_literal
        lit = PL_new_term_ref(ld)

        if PL_unify_functor(ld, object, mk_sym(T, :literal), 1)
            _PL_get_arg(ld, 1, object, lit)
        elseif PL_is_functor(ld, object, mk_sym(T, :literal), 2)
            _PL_get_arg(ld, 2, object, lit)
        else
            return false
        end

        return unify_literal(ld, lit, t.object_literal::literal)
    else
        return PL_unify_atom(ld, object, atomValue(ld.atoms, t.object_resource))
    end
end

# PORT: rdf_db.c unify_triple
# DIVERGES: C's TRUE, FALSE and ERROR are 1, 0 and -1.
"Unify the arguments of rdf/3,4 with the triple `t`: 1 ok, 0 failure, -1 error (rdf_db.c)."
function unify_triple(
    ld::PL_local_data{T},
    subject::term_t,
    pred::term_t,
    object::term_t,
    src::term_t,
    t::triple,
    inversed::Bool,
)::Int where {T}
    p = t.predicate_r::predicate
    fid = PL_open_foreign_frame(ld)
    local rc::Bool

    if inversed
        object, subject = subject, object

        rc = pred == 0 || PL_unify_term(
            _query_gd(ld), ld, pred, PL_FUNCTOR_CHARS, codeunits("inverse_of"), 1,
            PL_ATOM, atomValue(ld.atoms, p.name))
    else
        rc = pred == 0 || PL_unify_atom(ld, pred, atomValue(ld.atoms, p.name))
    end

    if !rc ||
        !PL_unify_atom(ld, subject, atomValue(ld.atoms, ID_ATOM(t.subject_id))) ||
        !unify_object(ld, object, t) ||
        (src != 0 && !unify_graph(ld, src, t))
        if PL_exception(ld, 0) != 0
            PL_close_foreign_frame(ld, fid)
            return -1
        end

        PL_discard_foreign_frame(ld, fid)
        return 0
    else
        PL_close_foreign_frame(ld, fid)
        return 1
    end
end

                 #=******************************
                 *      DUPLICATE HANDLING      *
                 ******************************=#

# PORT: rdf_db.c mark_duplicate
"Mark `t` and the earlier visible triples equal to it as duplicates (rdf_db.c)."
function mark_duplicate(
    ld::PL_local_data{T}, db::rdf_db, t::triple, q::Q
)::Nothing where {T, Q <: Union{Nothing, rdf_query}}
    indexed = BY_SPO

    if q !== nothing
        ls = lifespan(queryWriteGen(db, q) + 1, query_max_gen(q))
    else
        ls = t.lifespan
    end

    tw = triple_walker(0, 0, 0, nothing, nothing, nothing)
    init_triple_walker(ld, tw, db, t, indexed)
    while true
        d = next_triple(tw)
        (d === nothing || d === t) && break
        d = deref_triple(db, d)
        if rdf_debuglevel(db) >= 3
            _rdf_dprintf(ld, "Possible duplicate: ")
            print_triple(ld, d, PRT_NL | PRT_ADR)
        end

        overlap_lifespan(d.lifespan, ls) || continue

        if match_triples(ld, db, d, t, q, MATCH_DUPLICATE)
            if !t.is_duplicate
                t.is_duplicate = true
                @atomic db.duplicates += 1
            end
            if !d.is_duplicate
                d.is_duplicate = true
                @atomic db.duplicates += 1
            end
        end
    end
    destroy_triple_walker(db, tw)
    return nothing
end

# PORT: rdf_db.c update_duplicates
"Mark the duplicates of the whole database again; false when a signal or a reset stops it (rdf_db.c)."
function update_duplicates(ld::PL_local_data{T}, db::rdf_db)::Bool where {T}
    count = 0

    lock(db.lock_duplicates)
    try
        db.duplicates_up_to_date = false
        db.maintain_duplicates = false

        if (@atomic db.duplicates) != 0
            enter_scan(db.defer_all)
            t = fetch_triple(db.triple_array, @atomic db.by_none.head)
            while t !== nothing
                count += 1
                if count % 10240 == 0 && (PL_handle_signals(ld) < 0 || db.resetting)
                    exit_scan(db.defer_all, ld, db)
                    return false                                # aborted
                end
                t.is_duplicate = false
                t = triple_follow_hash(db.triple_array, t, index_col[BY_NONE + 1])
            end
            exit_scan(db.defer_all, ld, db)
            @atomic db.duplicates = 0
        end

        db.maintain_duplicates = true

        enter_scan(db.defer_all)
        t = fetch_triple(db.triple_array, @atomic db.by_none.head)
        while t !== nothing
            count += 1
            if count % 1024 == 0 && PL_handle_signals(ld) < 0
                exit_scan(db.defer_all, ld, db)
                db.maintain_duplicates = false                  # no point anymore
                return false
            end
            mark_duplicate(ld, db, t, nothing)
            t = triple_follow_hash(db.triple_array, t, index_col[BY_NONE + 1])
        end
        exit_scan(db.defer_all, ld, db)

        db.duplicates_up_to_date = true

        return true
    finally
        unlock(db.lock_duplicates)
    end
end

# PORT: rdf_db.c start_duplicate_admin
"Keep duplicates marked from now on and start the thread that marks the existing ones (rdf_db.c)."
function start_duplicate_admin(ld::PL_local_data{T}, db::rdf_db)::Nothing where {T}
    db.maintain_duplicates = true
    PL_call_predicate(
        _query_gd(ld), ld, nothing, UInt32(PL_Q_NORMAL),
        PL_predicate(ld, "rdf_update_duplicates_thread", 0, "rdf_db"), term_t(0))
    return nothing
end

                 #=******************************
                 *         TRANSACTIONS         *
                 ******************************=#

# PORT: rdf_db.c put_begin_end
# DIVERGES: the functor is its name, "begin" or "end", of arity 1.
"Make `t` hold `begin(Level)` or `end(Level)` (rdf_db.c)."
function put_begin_end(
    ld::PL_local_data{T}, t::term_t, be::String, level::Int
)::Bool where {T}
    av = PL_new_term_ref(ld)
    av != 0 || return false
    PL_put_integer(ld, av, level) || return false
    fd = PL_new_functor(ld, PL_new_atom(ld, codeunits(be)), 1)
    return PL_cons_functor_v(ld, t, fd, av)
end

# PORT: rdf_db.c transaction_depth
"How many transactions `q` is nested in (rdf_db.c)."
function transaction_depth(q::rdf_query)::Int
    depth = 0
    tr = q.transaction
    while tr !== nothing
        depth += 1
        tr = tr.transaction
    end
    return depth
end

# PORT: rdf_db.c transaction_options as rdf_transaction_options
# DIVERGES: pl-transaction.c has a table of the same name in this module.
const rdf_transaction_options = (PL_option_t(:snapshot, OPT_TERM),)

# PORT: rdf_db.c rdf_transaction
# DIVERGES: only a live snapshot is taken as one; a released one raises `type_error(rdf_snapshot, S)`.
# When the `begin` event fails (a monitor raised) the transaction stays open, as in C
# (test/library/test_s13rdfmon_wb.jl).
# (PL_register_foreign("rdf_transaction", 3, rdf_transaction, META))
"`rdf_transaction(:Goal, +Id, +Options)`: run `Goal` as a transaction on the database (rdf_db.c)."
function rdf_transaction(
    ld::PL_local_data{T}, goal::term_t, id::term_t, options::term_t
)::foreign_t where {T}
    db = rdf_current_db(ld)
    added = triple_buffer()
    deleted = triple_buffer()
    updated = triple_buffer()
    ss::Union{Nothing, snapshot} = nothing

    vals = PL_scan_options(
        ld, options, 0, "rdf_transaction_option", rdf_transaction_options)
    vals === nothing && return FFALSE
    if vals[1] !== nothing
        ss_opt = vals[1]::Int
        rc, found = get_snapshot(ld, db, ss_opt)
        if rc == 1
            ss = found
            ss_tid = snapshot_thread(found::snapshot)
            if ss_tid != 0 && ss_tid != PL_thread_self(ld)
                PL_permission_error(ld, "access", "rdf-snapshot", ss_opt)
            end
        else
            a = PL_get_atom(ld, ss_opt)
            if a !== nothing && sym_text(a) == "true"
                ss = SNAPSHOT_ANONYMOUS
            else
                PL_type_error(ld, "rdf_snapshot", ss_opt)
                return FFALSE
            end
        end
    end

    q = open_transaction(ld, db, added, deleted, updated, ss)
    q === nothing && return FFALSE

    q.transaction_data.prolog_id = id
    rc = PL_call_predicate(
        _query_gd(ld), ld, nothing, UInt32(PL_Q_PASS_EXCEPTION),
        PL_predicate(ld, "call", 1, "system"), goal)

    if rc
        if !empty_transaction(q)
            if ss !== nothing
                discard_transaction(ld, db, q)
            else
                depth = transaction_depth(q)

                be = PL_new_term_ref(ld)
                if be == 0 ||
                    !put_begin_end(ld, be, "begin", depth) ||
                    !rdf_broadcast(ld, db, EV_TRANSACTION, id, be) ||
                    !put_begin_end(ld, be, "end", depth)
                    return FFALSE
                end
                commit_transaction(ld, db, q)
                rdf_broadcast(ld, db, EV_TRANSACTION, id, be) || return FFALSE
            end
        else
            close_transaction(ld, db, q)
        end
    else
        discard_transaction(ld, db, q)
    end

    return rc ? FTRUE : FFALSE
end

                 #=******************************
                 *          PREDICATES          *
                 ******************************=#

# PORT: rdf_db.c rdf_active_transactions
# (PL_register_foreign("rdf_active_transactions_", 1, rdf_active_transactions, 0))
"`rdf_active_transactions_(-List)`: the Ids of the calling thread's open transactions (rdf_db.c)."
function rdf_active_transactions(
    ld::PL_local_data{T}, list::term_t
)::foreign_t where {T}
    db = rdf_current_db(ld)
    q = open_query(ld, db)
    tail = PL_copy_term_ref(ld, list)
    head = PL_new_term_ref(ld)

    q === nothing && return FFALSE

    t = q.transaction
    while t !== nothing
        if !PL_unify_list(ld, tail, head, tail) ||
            !PL_unify(ld, head, t.transaction_data.prolog_id)
            close_query(ld, db, q)
            return FFALSE
        end
        t = t.transaction
    end
    close_query(ld, db, q)

    return PL_unify_nil(ld, tail) ? FTRUE : FFALSE
end

# PORT: rdf_db.c rdf_assert4
# (PL_register_foreign("rdf_assert", 4, rdf_assert4, 0))
"`rdf_assert(S, P, O, G)`: add a triple unless exactly that quintuple is visible (rdf_db.c); `src` 0 is `user`."
function rdf_assert4(
    ld::PL_local_data{T},
    subject::term_t,
    pred::term_t,
    object::term_t,
    src::term_t,
)::foreign_t where {T}
    db = rdf_current_db(ld)
    q = open_query(ld, db)

    q === nothing && return FFALSE

    t = new_triple(db)
    if !get_triple(ld, db, subject, pred, object, t, q) ||
        (src != 0 && !get_graph(ld, src, t))
        free_triple(ld, db, t, false)                           # error:
        close_query(ld, db, q)
        return FFALSE
    end
    if src == 0
        t.graph_id = ATOM_ID(_atom_word!(ld, mk_sym(T, :user)))
        t.line = UInt32(NO_LINE)
    end

    tw = triple_walker(0, 0, 0, nothing, nothing, nothing)
    init_triple_walker(ld, tw, db, t, BY_SPO)
    while true
        d = next_triple(tw)
        d === nothing && break
        a = alive_triple(db, q, d)
        if a !== nothing && !a.erased                           # (*)
            if match_triples(ld, db, a, t, q, MATCH_DUPLICATE | MATCH_SRC) && a.line == t.line
                destroy_triple_walker(db, tw)
                free_triple(ld, db, t, false)
                close_query(ld, db, q)
                return FTRUE
            end
        end
    end
    destroy_triple_walker(db, tw)

    lock_atoms(ld, db, t)
    add_triples(ld, db, q, triple[t], 1)
    close_query(ld, db, q)

    return FTRUE
end

# PORT: rdf_db.c rdf_assert3
# (PL_register_foreign("rdf_assert", 3, rdf_assert3, 0))
"`rdf_assert(S, P, O)` (rdf_db.c)."
function rdf_assert3(
    ld::PL_local_data{T}, subject::term_t, pred::term_t, object::term_t
)::foreign_t where {T}
    return rdf_assert4(ld, subject, pred, object, term_t(0))
end
