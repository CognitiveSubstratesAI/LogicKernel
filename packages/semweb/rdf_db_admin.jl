# UPSTREAM: swipl-devel packages/semweb/rdf_db.c @ b8907abd09d8
# CLASS: code
# COPYRIGHT: Copyright (c)  2003-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13RDF21: of rdf_db.c the predicate properties, the reachability, the statistics, the settings and the reset.
# Called here and ported by other steps: get_predicate, get_partial_triple, the record search_state,
# next_sub_property, inverse_partial_triple. Nothing is registered here.
# alloc_node_agenda (rdf_db.c): a node is a Julia object made in append_agenda.

#=******************************
                 *     PREDICATE PROPERTIES     *
                 ******************************=#

# PORT: rdf_db.c rdf_set_predicate
# (PL_register_foreign("rdf_set_predicate", 2, rdf_set_predicate, 0))
"`rdf_set_predicate(+Predicate, +Option)` (rdf_db.c)."
function rdf_set_predicate(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    pred = PL__t0
    option = PL__t0 + 1
    db = rdf_current_db(ld)
    q = open_query(ld, db)
    q === nothing && return FFALSE

    rc = _set_predicate_option(ld, db, pred, option, q)
    rc === nothing && return FFALSE                 # `q` stays open, as in C
    close_query(ld, db, q)
    return rc ? FTRUE : FFALSE
end

# ORIGINAL: the body of rdf_set_predicate between open_query and close_query (C's `goto out`).
function _set_predicate_option(
    ld::PL_local_data{T}, db::rdf_db, pred::term_t, option::term_t, q::rdf_query
)::Union{Nothing, Bool} where {T}
    p = get_predicate(ld, db, pred, q)
    p === nothing && return false

    if PL_is_functor(ld, option, mk_sym(T, :symmetric), 1)
        val = get_bool_arg_ex(ld, 1, option)
        val === nothing && return false
        p.inverse_of = val ? p : nothing
        return true
    elseif PL_is_functor(ld, option, mk_sym(T, :inverse_of), 1)
        a = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, option, a)
        if PL_get_nil(ld, a)
            inverse = p.inverse_of
            if inverse !== nothing
                inverse.inverse_of = nothing
                p.inverse_of = nothing
            end
        else
            i = get_predicate(ld, db, a, q)
            i === nothing && return false
            p.inverse_of = i
            i.inverse_of = p
        end
        return true
    elseif PL_is_functor(ld, option, mk_sym(T, :transitive), 1)
        val = get_bool_arg_ex(ld, 1, option)
        val === nothing && return nothing
        p.transitive = val
        return true
    end

    return PL_type_error(ld, "predicate_option", option)
end

# PORT: rdf_db.c predicate_key
# DIVERGES: the names of the functors, all of arity 1, where C fills an array of functor_t on the first call.
const predicate_key = (
    :symmetric,
    :inverse_of,
    :transitive,
    :triples,
    :rdf_subject_branch_factor,
    :rdf_object_branch_factor,
    :rdfs_subject_branch_factor,
    :rdfs_object_branch_factor
)

# PORT: rdf_db.c unify_predicate_property
# DIVERGES: takes the engine; the functor is the name of its entry in `predicate_key`.
"Unify `option` with the property `f` of the predicate `p` (rdf_db.c)."
function unify_predicate_property(
    ld::PL_local_data{T},
    db::rdf_db,
    p::predicate,
    option::term_t,
    f::Symbol,
    q::rdf_query
)::Bool where {T}
    gd = _query_gd(ld)
    functor = PL_new_functor(ld, mk_sym(T, f), 1)
    if f === :symmetric
        return PL_unify_term(
            gd, ld, option, PL_FUNCTOR, functor, PL_BOOL, p.inverse_of === p
        )
    elseif f === :inverse_of
        inverse = p.inverse_of
        inverse === nothing && return false
        return PL_unify_term(
            gd, ld, option, PL_FUNCTOR, functor, PL_ATOM, _atom_value(ld, inverse.name)
        )
    elseif f === :transitive
        return PL_unify_term(gd, ld, option, PL_FUNCTOR, functor, PL_BOOL, p.transitive)
    elseif f === :triples
        n = @atomic p.triple_count
        return PL_unify_term(gd, ld, option, PL_FUNCTOR, functor, PL_LONG, n)
    elseif f === :rdf_subject_branch_factor
        bf = subject_branch_factor(ld, db, p, q, DISTINCT_DIRECT)
    elseif f === :rdf_object_branch_factor
        bf = object_branch_factor(ld, db, p, q, DISTINCT_DIRECT)
    elseif f === :rdfs_subject_branch_factor
        bf = subject_branch_factor(ld, db, p, q, DISTINCT_SUB)
    else
        @assert f === :rdfs_object_branch_factor
        bf = object_branch_factor(ld, db, p, q, DISTINCT_SUB)
    end
    return PL_unify_term(gd, ld, option, PL_FUNCTOR, functor, PL_FLOAT, bf)
end

# PORT: rdf_db.c rdf_current_predicate
# DIVERGES: the state is a record of `db.pred_enums`, its index the context (`PL_retry_address`).
# (PL_register_foreign("rdf_current_predicate", 1, rdf_current_predicate, PL_FA_NONDETERMINISTIC))
"`rdf_current_predicate(?Predicate)` (rdf_db.c)."
function rdf_current_predicate(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    name = PL__t0
    db = rdf_current_db(ld)
    k = 0

    ctl = PL_foreign_control(PL__ctx)
    if ctl == FRG_FIRST_CALL
        if PL_is_variable(ld, name)
            k = alloc_foreign_state!(db.pred_enums)
            ep = rdf_state(db.pred_enums, k)
            ep.i = 0
            ep.p = nothing
        else
            a = PL_get_atom(ld, name)
            if a !== nothing
                p = existing_predicate(db, _atom_word!(ld, a))
                return p !== nothing ? FTRUE : FFALSE
            elseif PL_is_functor(ld, name, mk_sym(T, :literal), 1)
                return FFALSE
            end
            PL_type_error(ld, "atom", name)
            return FFALSE
        end
    elseif ctl == FRG_REDO
        k = PL_foreign_context_address(PL__ctx)
    else                                            # FRG_CUTTED
        free_foreign_state!(db.pred_enums, PL_foreign_context_address(PL__ctx))
        return FTRUE
    end

    ep = rdf_state(db.pred_enums, k)
    p = ep.p
    while p === nothing
        if ep.i >= (@atomic db.predicates.bucket_count)
            free_foreign_state!(db.pred_enums, k)
            return FFALSE
        end
        block, slot = pred_hash_slot(db.predicates, ep.i)
        p = block[slot]
        p === nothing && (ep.i += 1)
    end

    if !PL_unify_atom(ld, name, _atom_value(ld, p.name))
        free_foreign_state!(db.pred_enums, k)
        return FFALSE
    end

    ep.p = @atomic p.next
    if ep.p === nothing
        ep.i += 1
        if ep.i >= (@atomic db.predicates.bucket_count)
            free_foreign_state!(db.pred_enums, k)
            return FTRUE
        end
    end
    return PL_retry_address(k)
end

# PORT: rdf_db.c rdf_predicate_property
# DIVERGES: the state is a record of `db.predprops`, its index the context (`PL_retry_address`).
# (PL_register_foreign("rdf_predicate_property", 2, rdf_predicate_property, PL_FA_NONDETERMINISTIC))
"`rdf_predicate_property(+Predicate, ?Property)` (rdf_db.c)."
function rdf_predicate_property(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    pred = PL__t0
    option = PL__t0 + 1
    db = rdf_current_db(ld)
    k = 0

    ctl = PL_foreign_control(PL__ctx)
    if ctl == FRG_FIRST_CALL
        q = open_query(ld, db)
        q === nothing && return FFALSE
        if PL_is_variable(ld, option)
            p = get_predicate(ld, db, pred, q)
            if p === nothing
                close_query(ld, db, q)
                return FFALSE
            end
            k = alloc_foreign_state!(db.predprops)
            state = rdf_state(db.predprops, k)
            state.q = q
            state.prop = 0
            state.pred = p
        else
            rc = false
            f = PL_get_functor(ld, option)
            if f === nothing
                PL_type_error(ld, "rdf_predicate_property", option)
            else
                known = false
                for key in predicate_key
                    if _sym_is(f[1], Symbol(key)) && f[2] == 1
                        known = true
                        p = get_predicate(ld, db, pred, q)
                        p === nothing && return FFALSE  # `q` stays open, as in C
                        rc = unify_predicate_property(ld, db, p, option, key, q)
                        break
                    end
                end
                known || PL_domain_error(ld, "rdf_predicate_property", option)
            end
            close_query(ld, db, q)
            return rc ? FTRUE : FFALSE
        end
    elseif ctl == FRG_REDO
        k = PL_foreign_context_address(PL__ctx)
    else                                            # FRG_CUTTED
        j = PL_foreign_context_address(PL__ctx)
        close_query(ld, db, rdf_state(db.predprops, j).q::rdf_query)
        free_foreign_state!(db.predprops, j)
        return FTRUE
    end

    # C closes the query only when it is pruned: after the last solution, or none, `q` stays open.
    state = rdf_state(db.predprops, k)
    q = state.q::rdf_query
    p = state.pred::predicate
    while state.prop < length(predicate_key)
        key = predicate_key[state.prop + 1]
        if unify_predicate_property(ld, db, p, option, key, q)
            state.prop += 1
            state.prop < length(predicate_key) && return PL_retry_address(k)
            free_foreign_state!(db.predprops, k)
            return FTRUE
        end
        state.prop += 1
    end
    free_foreign_state!(db.predprops, k)
    return FFALSE
end

#=******************************
                 *     TRANSITIVE RELATIONS     *
                 ******************************=#

# PORT: rdf_db.c empty_agenda
# DIVERGES: takes the engine, to close the query; the nodes and the table are dropped, not freed.
"Forget the visited resources of `a` and close its query (rdf_db.c)."
function empty_agenda(ld::PL_local_data, db::rdf_db, a::agenda)::Nothing
    a.head = nothing
    a.tail = nothing
    a.to_expand = nothing
    a.to_return = nothing
    a.hash = Union{Nothing, rdf_visited}[]
    a.hash_size = 0
    a.size = 0
    q = a.query
    q === nothing || close_query(ld, db, q)
    a.query = nothing
    return nothing
end

# ORIGINAL: C's `atom_hash(resource, MURMUR_SEED)&(size-1)`, counted from 1.
_agenda_bucket(resource::word, size::Int)::Int =
    (Int(rdf_atom_hash(resource, UInt32(MURMUR_SEED))) & (size - 1)) + 1

# PORT: rdf_db.c hash_agenda
"Give the agenda a hash table of `size` buckets over its list (rdf_db.c)."
function hash_agenda(db::rdf_db, a::agenda, size::Int)::Nothing
    if size > 0
        a.hash = Vector{Union{Nothing, rdf_visited}}(nothing, size)
        a.hash_size = size

        v = a.head
        while v !== nothing
            key = _agenda_bucket(v.resource, size)
            v.hash_link = a.hash[key]
            a.hash[key] = v
            v = v.next
        end
    end
    return nothing
end

# PORT: rdf_db.c in_agenda
"Whether `resource` is in the agenda (rdf_db.c)."
function in_agenda(a::agenda, resource::word)::Bool
    if a.hash_size > 0
        v = a.hash[_agenda_bucket(resource, a.hash_size)]
        while v !== nothing
            v.resource == resource && return true
            v = v.hash_link
        end
    else
        v = a.head
        while v !== nothing
            v.resource == resource && return true
            v = v.next
        end
    end
    return false
end

# PORT: rdf_db.c append_agenda
"Add `res` at distance `d`; `nothing` when it is there already (rdf_db.c)."
function append_agenda(
    db::rdf_db, a::agenda, res::word, d::UInt
)::Union{Nothing, rdf_visited}
    in_agenda(a, res) && return nothing

    db.agenda_created += 1                          # statistics

    a.size += 1
    if a.hash_size == 0 && a.size > 32
        hash_agenda(db, a, 64)
    elseif a.size > a.hash_size * 4
        hash_agenda(db, a, a.hash_size * 4)
    end

    v = rdf_visited(nothing, nothing, res, d)
    tail = a.tail
    if tail !== nothing
        tail.next = v
        a.tail = v
    else
        a.head = v
        a.tail = v
    end

    if a.hash_size > 0
        key = _agenda_bucket(res, a.hash_size)
        v.hash_link = a.hash[key]
        a.hash[key] = v
    end

    return v
end

# ORIGINAL: C's structure copy `state.pattern = a->pattern`.
function _copy_pattern(t::triple)::triple
    c = triple()
    c.subject_id = t.subject_id
    c.graph_id = t.graph_id
    c.predicate_r = t.predicate_r
    c.predicate_u = t.predicate_u
    c.object_literal = t.object_literal
    c.object_resource = t.object_resource
    c.tp_end = t.tp_end
    c.line = t.line
    c.object_is_literal = t.object_is_literal
    c.resolve_pred = t.resolve_pred
    c.indexed = t.indexed
    c.match_ = t.match_
    c.inversed = t.inversed
    return c
end

# PORT: rdf_db.c can_reach_target
# DIVERGES: takes the engine, for the walker.
"Whether one step of the pattern leads from the current resource to the target (rdf_db.c)."
function can_reach_target(
    ld::PL_local_data, db::rdf_db, a::agenda, q::rdf_query
)::Bool
    tw = triple_walker(0, 0, 0, nothing, nothing, nothing)
    indexed = Int(a.pattern.indexed)
    rc = false

    if (indexed & BY_S) != 0                        # subj --->
        a.pattern.object_resource = a.target
        indexed |= BY_O
    else
        a.pattern.subject_id = ATOM_ID(a.target)
        indexed |= BY_S
    end

    init_triple_walker(ld, tw, db, a.pattern, indexed)
    p = next_triple(tw)
    while p !== nothing
        if match_triples(ld, db, p, a.pattern, q, UInt8(MATCH_SUBPROPERTY))
            rc = true
            break
        end
        p = next_triple(tw)
    end

    if (Int(a.pattern.indexed) & BY_S) != 0
        a.pattern.object_resource = 0
    else
        a.pattern.subject_id = 0
    end

    return rc
end

# PORT: rdf_db.c bf_expand
# DIVERGES: takes the engine. TBD (upstream): owl:sameAs.
"Add the resources one step from `resource`; the first one added (rdf_db.c)."
function bf_expand(
    ld::PL_local_data, db::rdf_db, a::agenda, resource::word, d::UInt, q::rdf_query
)::Union{Nothing, rdf_visited}
    rc = nothing
    aquery = a.query::rdf_query

    state = search_state()
    state.pattern = _copy_pattern(a.pattern)
    state.flags = MATCH_SUBPROPERTY | MATCH_INVERSE
    state.p_cloud = nothing
    state.query = q
    state.db = db

    if (Int(state.pattern.indexed) & BY_S) != 0     # subj --->
        state.pattern.subject_id = ATOM_ID(resource)
    else
        state.pattern.object_resource = resource
    end

    if a.target != 0 && can_reach_target(ld, db, a, q)
        return append_agenda(db, a, a.target, d)
    end

    while true
        indexed = Int(state.pattern.indexed)
        tw = state.cursor                           # next_sub_property() rewinds it

        init_triple_walker(ld, tw, db, state.pattern, indexed)
        p = next_triple(tw)
        while p !== nothing
            if alive_triple(db, aquery, p) !== nothing &&
                match_triples(ld, db, p, state.pattern, aquery, UInt8(MATCH_SUBPROPERTY))
                if (indexed & BY_S) != 0
                    if p.object_is_literal
                        p = next_triple(tw)
                        continue
                    end
                    found = p.object_resource
                else
                    found = ID_ATOM(p.subject_id)
                end

                v = append_agenda(db, a, found, d)
                rc === nothing && (rc = v)
                found == a.target && return rc
            end
            p = next_triple(tw)
        end
        next_sub_property(ld, state) && continue
        if inverse_partial_triple(state.pattern)
            state.p_cloud = nothing
            continue
        end
        break
    end
    return rc
end

# PORT: rdf_db.c peek_agenda
# DIVERGES: takes the engine.
"Whether there is a resource to answer, expanding until there is one (rdf_db.c)."
function peek_agenda(ld::PL_local_data, db::rdf_db, a::agenda)::Bool
    a.to_return !== nothing && return true

    while true
        e = a.to_expand
        e === nothing && return false
        next_d = e.distance + 1

        next_d > a.max_d && return false

        a.to_return = bf_expand(ld, db, a, e.resource, next_d, a.query::rdf_query)
        a.to_expand = e.next

        a.to_return !== nothing && return true
    end
end

# PORT: rdf_db.c next_agenda
# DIVERGES: takes the engine.
"The next resource to answer, or `nothing` (rdf_db.c)."
function next_agenda(
    ld::PL_local_data, db::rdf_db, a::agenda
)::Union{Nothing, rdf_visited}
    if peek_agenda(ld, db, a)
        v = a.to_return::rdf_visited
        a.to_return = v.next
        return v
    end
    return nothing
end

# PORT: rdf_db.c directly_attached
"rdf_reachable/3 of a predicate or resource the database does not know (rdf_db.c)."
function directly_attached(
    ld::PL_local_data, pred::term_t, from::term_t, to::term_t
)::Bool
    if PL_is_atom(ld, pred) && PL_is_atom(ld, from)
        return PL_unify(ld, to, from)
    end
    return false
end

# PORT: rdf_db.c unify_distance
"Unify `d`, when given, with the distance (rdf_db.c)."
function unify_distance(ld::PL_local_data, d::term_t, dist::UInt)::Bool
    d != 0 && return PL_unify_integer(ld, d, Int(dist))
    return true
end

# ORIGINAL: C's `empty_agenda` at an end of rdf_reachable, with the record given back to `db.agendas`.
function _end_agenda(ld::PL_local_data, db::rdf_db, k::Int)::Nothing
    empty_agenda(ld, db, rdf_state(db.agendas, k))
    free_foreign_state!(db.agendas, k)
    return nothing
end

# ORIGINAL: the body of the first call of rdf_reachable from `open_query` to the first answers; `a` is the
# record `k` of `db.agendas` and holds the query.
function _reachable_first(
    ld::PL_local_data{T},
    db::rdf_db,
    k::Int,
    subj::term_t,
    pred::term_t,
    obj::term_t,
    max_d::term_t,
    d::term_t
)::foreign_t where {T}
    a = rdf_state(db.agendas, k)
    if max_d != 0
        inf = PL_get_atom(ld, max_d)
        if inf !== nothing && _sym_is(inf, :infinite)
            a.max_d = typemax(UInt)
        else
            md = PL_get_long_ex(ld, max_d)
            if md === nothing || md < 0
                _end_agenda(ld, db, k)
                return FFALSE
            end
            a.max_d = UInt(md)
        end
    else
        a.max_d = typemax(UInt)
    end

    is_det = false
    if !PL_is_variable(ld, subj)                    # subj .... obj
        found = get_partial_triple(ld, db, subj, pred, term_t(0), term_t(0), a.pattern)
        if found == 0
            _end_agenda(ld, db, k)
            return if directly_attached(ld, pred, subj, obj) &&
                unify_distance(ld, d, UInt(0))
                FTRUE
            else
                FFALSE
            end
        elseif found == -1
            _end_agenda(ld, db, k)
            return FFALSE
        end
        is_det = PL_is_ground(ld, obj)
        if a.pattern.object_is_literal              # rdf_reachable(literal(...),?,?)
            _end_agenda(ld, db, k)
            return FFALSE
        end
        target_term = obj
    elseif !PL_is_variable(ld, obj)                 # obj .... subj
        found = get_partial_triple(ld, db, term_t(0), pred, obj, term_t(0), a.pattern)
        if found == 0
            _end_agenda(ld, db, k)
            return directly_attached(ld, pred, obj, subj) ? FTRUE : FFALSE
        elseif found == -1
            _end_agenda(ld, db, k)
            return FFALSE
        end
        if a.pattern.object_is_literal              # rdf_reachable(-,+,literal(...))
            _end_agenda(ld, db, k)
            return FFALSE
        end
        target_term = subj
    else
        _end_agenda(ld, db, k)
        PL_instantiation_error(ld, subj)
        return FFALSE
    end

    if (Int(a.pattern.indexed) & BY_S) != 0         # subj ...
        append_agenda(db, a, ID_ATOM(a.pattern.subject_id), UInt(0))
    else
        append_agenda(db, a, a.pattern.object_resource, UInt(0))
    end
    a.to_return = a.head
    a.to_expand = a.head

    v = next_agenda(ld, db, a)
    while v !== nothing
        if PL_unify_atom(ld, target_term, _atom_value(ld, v.resource))
            if is_det                               # mode(+, +, +)
                rc = unify_distance(ld, d, v.distance)
                _end_agenda(ld, db, k)
                return rc ? FTRUE : FFALSE
            elseif unify_distance(ld, d, v.distance)    # mode(+, +, -) or mode(-, +, +)
                peek_agenda(ld, db, a) && return PL_retry_address(k)
                _end_agenda(ld, db, k)
                return FTRUE
            end
        end
        v = next_agenda(ld, db, a)
    end
    _end_agenda(ld, db, k)
    return FFALSE
end

# PORT: rdf_db.c rdf_reachable
# DIVERGES: the state is a record of `db.agendas`, its index the context; `max_d` and `d` are 0 when absent.
"`rdf_reachable(+Subject, +Predicate, -Object)` or `(-Subject, +Predicate, +Object)` (rdf_db.c)."
function rdf_reachable(
    ld::PL_local_data{T},
    subj::term_t,
    pred::term_t,
    obj::term_t,
    max_d::term_t,
    d::term_t,
    PL__ctx::control_t{T}
)::foreign_t where {T}
    db = rdf_current_db(ld)
    ctl = PL_foreign_control(PL__ctx)

    if ctl == FRG_FIRST_CALL
        if PL_is_variable(ld, pred)
            PL_instantiation_error(ld, pred)
            return FFALSE
        end
        q = open_query(ld, db)
        q === nothing && return FFALSE
        k = alloc_foreign_state!(db.agendas)
        a = rdf_state(db.agendas, k)
        empty_agenda(ld, db, a)                     # C's memset
        a.pattern = triple()
        a.target = 0
        a.max_d = UInt(0)
        a.query = q
        return _reachable_first(ld, db, k, subj, pred, obj, max_d, d)
    elseif ctl == FRG_REDO
        k = PL_foreign_context_address(PL__ctx)
        a = rdf_state(db.agendas, k)
        target_term = !PL_is_variable(ld, subj) ? obj : subj   # +, +, - or -, +, +

        v = next_agenda(ld, db, a)
        while v !== nothing
            if PL_unify_atom(ld, target_term, _atom_value(ld, v.resource)) &&
                unify_distance(ld, d, v.distance)
                peek_agenda(ld, db, a) && return PL_retry_address(k)
                _end_agenda(ld, db, k)
                return FTRUE
            end
            v = next_agenda(ld, db, a)
        end

        _end_agenda(ld, db, k)
        return FFALSE
    else                                            # FRG_CUTTED
        k = PL_foreign_context_address(PL__ctx)
        rdf_debuglevel(db) >= 9 &&
            _rdf_dprintf(
                ld, "Cutted; agenda = %p\n", _rdf_address(rdf_state(db.agendas, k))
            )
        _end_agenda(ld, db, k)
        return FTRUE
    end
end

# PORT: rdf_db.c rdf_reachable3
# (PL_register_foreign("rdf_reachable", 3, rdf_reachable3, PL_FA_NONDETERMINISTIC))
"`rdf_reachable(?Subject, +Predicate, ?Object)` (rdf_db.c)."
function rdf_reachable3(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return rdf_reachable(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, term_t(0), term_t(0), PL__ctx)
end

# PORT: rdf_db.c rdf_reachable5
# (PL_register_foreign("rdf_reachable", 5, rdf_reachable5, PL_FA_NONDETERMINISTIC))
"`rdf_reachable(?Subject, +Predicate, ?Object, +MaxD, -D)` (rdf_db.c)."
function rdf_reachable5(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return rdf_reachable(
        ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3, PL__t0 + 4, PL__ctx
    )
end
