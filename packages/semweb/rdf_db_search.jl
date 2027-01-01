# UPSTREAM: swipl-devel packages/semweb/rdf_db.c @ b8907abd09d8
# CLASS: code
# COPYRIGHT: Copyright (c)  2003-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13RDF20: of rdf_db.c the search, the update and retract predicates, and the monitors.

#=******************************
                 *             MONITOR          *
                 ******************************=#

# PORT: rdf_db.c do_broadcast
# DIVERGES: C's `callback_list` is one list of the process; here each database has its own.
"Call every monitor of `db` whose mask takes `mask` with `term`; false when one of them raised (rdf_db.c)."
function do_broadcast(
    ld::PL_local_data{T}, db::rdf_db, term::term_t, mask::Int
)::Bool where {T}
    gd = _query_gd(ld)
    cb = db.callback_list
    cb === nothing && return true                       # if ( callback_list )
    av = PL_new_term_refs(ld, 2)                        # SYNC: 11.1.3 7b58a73
    av == 0 && return false
    while cb !== nothing
        if (cb.mask & mask) != 0
            pred = PL_pred(ld, cb.functor, gd.modules[cb.module_])
            qid = PL_open_query(gd, ld, nothing, PL_Q_CATCH_EXCEPTION, pred, term)
            qid == 0 && return false
            ex = term_t(0)
            if PL_next_solution(gd, ld, qid) == 0 && (ex = PL_exception(ld, qid)) != 0
                # ex lives in the frame of the query: copy before cutting it (SYNC: 11.1.3 7b58a73)
                rc =
                    PL_put_atom(ld, av + 0, mk_sym(T, :error)) &&
                    PL_put_term(ld, av + 1, ex)
                PL_cut_query(ld, qid)

                if rc
                    PL_call_predicate(
                        gd, ld, nothing, PL_Q_NORMAL,
                        PL_predicate(ld, "print_message", 2, "user"), av
                    )
                end
                return false
            else
                PL_close_query(ld, qid)
            end
        end
        cb = cb.next
    end

    return true
end

# PORT: rdf_db.c rdf_is_broadcasting
"True when a monitor of `db` takes one of the events of `mask` (rdf_db.c)."
function rdf_is_broadcasting(db::rdf_db, mask::UInt32)::Bool
    return (db.joined_mask & Int(mask)) != 0
end

# ORIGINAL (S13PKGFIXC): the `goto out` of rdf_db.c rdf_broadcast (SYNC: 11.1.3 7b58a73).
"Discard the frame of `rdf_broadcast` and answer `rc`."
function _rdf_broadcast_out(ld::PL_local_data{T}, fid::Int, rc::Bool)::Bool where {T}
    PL_discard_foreign_frame(ld, fid)
    return rc
end

# PORT: rdf_db.c rdf_broadcast
# `a1` and `a2` are C's `void*`: what they are follows from `id`. `@nospecializeinfer`: the function is inferred once for them, as
# `PL_unify_termv` (src/pl-fli.jl).
"Tell the monitors of `db` the event `id` about `a1` (and `a2`) (rdf_db.c)."
Base.@constprop :none Base.@nospecializeinfer function rdf_broadcast(
    ld::PL_local_data{T},
    db::rdf_db,
    id::broadcast_id,
    @nospecialize(a1::Union{Nothing, triple, literal, graph, term_t}),
    @nospecialize(a2::Union{Nothing, triple, term_t})
)::Bool where {T}
    rc = true

    if (db.joined_mask & Int(UInt32(id))) != 0
        fid = PL_open_foreign_frame(ld)
        fid == 0 && return false
        term = PL_new_term_ref(ld)
        term == 0 && return _rdf_broadcast_out(ld, fid, false)

        if id == EV_ASSERT || id == EV_ASSERT_LOAD || id == EV_RETRACT
            funct = _nt_functor(ld, id == EV_RETRACT ? :retract : :assert, 4)
            t = a1::triple
            tmp = PL_new_term_refs(ld, 4)
            if tmp == 0 ||
                !PL_put_atom_api(ld, tmp + 0, ID_ATOM(t.subject_id)) ||
                !PL_put_atom_api(ld, tmp + 1, (t.predicate_r::predicate).name) ||
                !unify_object(ld, tmp + 2, t) ||
                !unify_graph(ld, tmp + 3, t) ||
                !PL_cons_functor_v(ld, term, funct, tmp)
                return _rdf_broadcast_out(ld, fid, false)
            end
        elseif id == EV_UPDATE
            t = a1::triple
            new = a2::triple
            tmp = PL_new_term_refs(ld, 5)
            a = tmp == 0 ? term_t(0) : PL_new_term_ref(ld)
            if tmp == 0 || a == 0 ||
                !PL_put_atom_api(ld, tmp + 0, ID_ATOM(t.subject_id)) ||
                !PL_put_atom_api(ld, tmp + 1, (t.predicate_r::predicate).name) ||
                !unify_object(ld, tmp + 2, t) ||
                !unify_graph(ld, tmp + 3, t)
                return _rdf_broadcast_out(ld, fid, false)
            end

            if t.subject_id != new.subject_id
                action = _nt_functor(ld, :subject, 1)
                ok = PL_put_atom_api(ld, a, ID_ATOM(new.subject_id))
            elseif t.predicate_r !== new.predicate_r
                action = _nt_functor(ld, :predicate, 1)
                ok = PL_put_atom_api(ld, a, (new.predicate_r::predicate).name)
            elseif !match_object(ld, t, new, MATCH_QUAL)
                action = _nt_functor(ld, :object, 1)
                ok = unify_object(ld, a, new)
            elseif !same_graph(t, new)
                action = _nt_functor(ld, :graph, 1)
                ok = unify_graph(ld, a, new)
            else
                return _rdf_broadcast_out(ld, fid, true)    # no change
            end

            if !ok ||
                !PL_cons_functor_v(ld, tmp + 4, action, a) ||
                !PL_cons_functor_v(ld, term, _nt_functor(ld, :update, 5), tmp)
                return _rdf_broadcast_out(ld, fid, false)
            end
        elseif id == EV_NEW_LITERAL || id == EV_OLD_LITERAL
            lit = a1::literal
            funct = _nt_functor(ld, id == EV_NEW_LITERAL ? :new_literal : :old_literal, 1)
            tmp = PL_new_term_refs(ld, 1)
            if tmp == 0 ||
                !unify_literal(ld, tmp, lit) ||
                !PL_cons_functor_v(ld, term, funct, tmp)
                return _rdf_broadcast_out(ld, fid, false)
            end
        elseif id == EV_LOAD || id == EV_TRANSACTION
            ctx = a1::term_t
            be = a2::term_t                             # begin/end(graphs), begin/end
            funct = _nt_functor(ld, id == EV_LOAD ? :load : :transaction, 2)
            tmp = PL_new_term_refs(ld, 2)
            if tmp == 0 ||
                !PL_put_term(ld, tmp + 0, be) ||
                !PL_put_term(ld, tmp + 1, ctx) ||
                !PL_cons_functor_v(ld, term, funct, tmp)
                return _rdf_broadcast_out(ld, fid, false)
            end
        elseif id == EV_RESET
            PL_put_atom(ld, term, mk_sym(T, :reset))
        elseif id == EV_CREATE_GRAPH
            g = a1::graph
            tmp = PL_new_term_refs(ld, 1)
            if tmp == 0 ||
                !PL_put_atom_api(ld, tmp, g.name) ||
                !PL_cons_functor_v(ld, term, _nt_functor(ld, :create_graph, 1), tmp)
                return _rdf_broadcast_out(ld, fid, false)
            end
        else
            @assert false
        end

        rc = do_broadcast(ld, db, term, Int(UInt32(id)))

        PL_discard_foreign_frame(ld, fid)
    end

    return rc
end

# PORT: rdf_db.c rdf_monitor
# DIVERGES: a monitor is found again by its functor and module, which name its predicate_t (broadcast_callback).
"`rdf_monitor(:Goal, +Mask)` (rdf_db.c)."
function rdf_monitor(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    db = rdf_current_db(ld)
    goal = PL__t0
    mask = PL__t0 + 1

    ok, m = PL_strip_module(_query_gd(ld), ld, goal, 0, goal)
    ok || return FFALSE
    name = PL_get_atom_ex(ld, goal)
    name === nothing && return FFALSE
    msk = PL_get_long_ex(ld, mask)
    msk === nothing && return FFALSE

    p = PL_new_functor(ld, name, 1)

    cb = db.callback_list
    while cb !== nothing
        if cb.functor == p && cb.module_ == m
            cb.mask = msk

            db.joined_mask = 0
            cb2 = db.callback_list
            while cb2 !== nothing
                db.joined_mask |= cb2.mask
                cb2 = cb2.next
            end
            rdf_debuglevel(db) >= 2 &&
                _rdf_dprintf(ld, "Set mask to 0x%zx\n", db.joined_mask)

            return FTRUE
        end
        cb = cb.next
    end

    cb = broadcast_callback(nothing, msk, p, m)
    tail = db.callback_tail
    if db.callback_list !== nothing && tail !== nothing
        tail.next = cb
        db.callback_tail = cb
    else
        db.callback_list = cb
        db.callback_tail = cb
    end
    db.joined_mask |= msk

    return FTRUE
end

#=******************************
                 *      UPDATE AND RETRACT      *
                 ******************************=#

# PORT: rdf_db.c update_triple
# DIVERGES: C's `tmp`, a copy of `*t` changed before the new triple is made, is one local per changed field; the
# out parameter `*updated` is the second of the answer.
"""
The triple that replaces `t` under `action`, as `(ok, new)`: `new` is `nothing` when `action` changes nothing
(rdf_db.c).
"""
function update_triple(
    ld::PL_local_data{T}, db::rdf_db, action::term_t, t::triple, q::rdf_query
)::Tuple{Bool, Union{Nothing, triple}} where {T}
    a = PL_new_term_ref(ld)
    subject_id = t.subject_id
    graph_id = t.graph_id
    predicate_r = t.predicate_r
    object_is_literal = t.object_is_literal
    object_literal = t.object_literal
    object_resource = t.object_resource
    line = t.line

    PL_get_arg(ld, 1, action, a) ||
        return (PL_type_error(ld, "rdf_action", action), nothing)

    if PL_is_functor(ld, action, mk_sym(T, :subject), 1)
        s = PL_get_atom_ex(ld, a)
        s === nothing && return (false, nothing)
        w = _atom_word!(ld, s)
        subject_id == w && return (true, nothing)       # no change

        subject_id = w
    elseif PL_is_functor(ld, action, mk_sym(T, :predicate), 1)
        p = get_predicate(ld, db, a, q)
        p === nothing && return (false, nothing)
        predicate_r === p && return (true, nothing)     # no change

        predicate_r = p
    elseif PL_is_functor(ld, action, mk_sym(T, :object), 1)
        t2 = triple()

        if !get_object(ld, db, a, t2)
            free_unallocated_triple(ld, db, t2)
            return (false, nothing)
        end
        if match_object(ld, t2, t, MATCH_QUAL)
            free_unallocated_triple(ld, db, t2)
            return (true, nothing)
        end

        object_is_literal = t2.object_is_literal
        if object_is_literal
            object_literal = t2.object_literal
        else
            object_resource = t2.object_resource
        end
    elseif PL_is_functor(ld, action, mk_sym(T, :graph), 1)
        t2 = triple()

        get_graph(ld, a, t2) || return (false, nothing)
        t2.graph_id == t.graph_id && t2.line == t.line && return (true, nothing)

        graph_id = t2.graph_id
        line = t2.line
    else
        return (PL_domain_error(ld, "rdf_action", action), nothing)
    end

    new_ = new_triple(db)
    new_.subject_id = subject_id
    new_.predicate_r = predicate_r
    new_.object_is_literal = object_is_literal
    if object_is_literal
        lit = object_literal::literal
        if lit.shared
            lock(db.lock_literal)
            new_.object_literal = copy_literal(db, lit)
            unlock(db.lock_literal)
        else
            new_.object_literal = lit
        end
    else
        new_.object_resource = object_resource
    end
    new_.graph_id = graph_id
    new_.line = line

    lock_atoms(ld, db, new_)

    return (true, new_)
end

# ORIGINAL: the body of rdf_update5 (rdf_db.c), which rdf_update also calls, with `src` 0; a foreign predicate here
# takes its arguments as one block, so the body takes the five term references.
"Update the triples that match `subject`, `predicate`, `object` and `src` by `action` (rdf_db.c)."
function _rdf_update5(
    ld::PL_local_data{T}, subject::term_t, predicate_::term_t, object::term_t,
    src::term_t, action::term_t
)::foreign_t where {T}
    indexed = BY_SPO
    db = rdf_current_db(ld)
    rc = true
    q = open_query(ld, db)

    q === nothing && return FFALSE
    t = triple()

    if !get_src(ld, src, t) ||
        !get_triple(ld, db, subject, predicate_, object, t, q)
        close_query(ld, db, q)
        return FFALSE
    end

    matches = triple_buffer()
    init_triple_buffer(matches)
    tw = triple_walker(0, 0, 0, nothing, nothing, nothing)
    init_triple_walker(ld, tw, db, t, Int(indexed))
    while true
        p = next_triple(tw)
        p === nothing && break
        p = alive_triple(db, q, p)
        p === nothing && continue

        if match_triples(ld, db, p, t, q, UInt8(MATCH_EXACT))
            buffer_triple(matches, p)
        end
    end

    count = 0
    if !isempty(matches.items)
        count = length(matches.items)
        replacements = Union{Nothing, triple}[]
        for tp in matches.items
            ok, new_ = update_triple(ld, db, action, tp, q)
            if !ok
                rc = false
                break
            end

            push!(replacements, new_)
        end

        rc && update_triples(ld, db, q, matches.items, replacements, count)
    end

    close_query(ld, db, q)
    free_triple_buffer(matches)
    free_unallocated_triple(ld, db, t)

    return (rc && count > 0) ? FTRUE : FFALSE
end

# PORT: rdf_db.c rdf_update5
"`rdf_update(+Subject, +Predicate, +Object, +Src, +Action)` (rdf_db.c)."
function rdf_update5(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return _rdf_update5(
        ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3, PL__t0 + 4
    )
end

# PORT: rdf_db.c rdf_update
"`rdf_update(+Subject, +Predicate, +Object, +Action)`: erase and assert (rdf_db.c)."
function rdf_update(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return _rdf_update5(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, term_t(0), PL__t0 + 3)
end

# ORIGINAL: the body of rdf_retractall4 (rdf_db.c), which rdf_retractall3 also calls, with `src` 0.
"Erase every triple that matches `subject`, `predicate`, `object` and `src` (rdf_db.c)."
function _rdf_retractall4(
    ld::PL_local_data{T}, subject::term_t, predicate_::term_t, object::term_t, src::term_t
)::foreign_t where {T}
    db = rdf_current_db(ld)
    t = triple()

    rc = get_partial_triple(ld, db, subject, predicate_, object, src, t)
    rc == 0 && return FTRUE                             # no such predicate
    rc == -1 && return FFALSE                           # error

    if t.graph_id != 0                                  # speedup for rdf_retractall(_,_,_,DB)
        gr = existing_graph(db, ID_ATOM(t.graph_id))

        (gr === nothing || (@atomic gr.triple_count) == 0) && return FTRUE
    end

    q = open_query(ld, db)
    q === nothing && return FFALSE
    buf = triple_buffer()
    init_triple_buffer(buf)
    tw = triple_walker(0, 0, 0, nothing, nothing, nothing)
    init_triple_walker(ld, tw, db, t, Int(t.indexed))
    while true
        p = next_triple(tw)
        p === nothing && break
        p = alive_triple(db, q, p)
        p === nothing && continue

        if match_triples(ld, db, p, t, q, UInt8(MATCH_EXACT | MATCH_SRC))
            if t.object_is_literal && (t.object_literal::literal).objtype == OBJ_TERM
                fid = PL_open_foreign_frame(ld)
                same = unify_object(ld, object, p)
                PL_discard_foreign_frame(ld, fid)
                same || continue
            end

            buffer_triple(buf, p)
        end
    end
    free_unallocated_triple(ld, db, t)
    del_triples(ld, db, q, buf.items, length(buf.items))
    close_query(ld, db, q)
    free_triple_buffer(buf)

    return FTRUE
end

# PORT: rdf_db.c rdf_retractall4
"`rdf_retractall(?Subject, ?Predicate, ?Object, ?Src)` (rdf_db.c)."
function rdf_retractall4(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return _rdf_retractall4(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3)
end

# PORT: rdf_db.c rdf_retractall3
"`rdf_retractall(?Subject, ?Predicate, ?Object)` (rdf_db.c)."
function rdf_retractall3(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return _rdf_retractall4(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, term_t(0))
end
