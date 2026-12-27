# UPSTREAM: swipl-devel packages/semweb/rdf_db.c @ 273ae2b588c1
# CLASS: code
# COPYRIGHT: Copyright (c)  2003-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13RDF24: of rdf_db.c the query predicates rdf/3,4 and rdf_has/3,4, rdf_estimate_complexity/4 and
# rdf_current_literal/1.

                 #=******************************
                 *              QUERY           *
                 ******************************=#

# ORIGINAL: C's state is `q->state.search`; here it is a record of `db.search_states`, its index the context.
"The pool of the search states of `db`."
function _search_states(db::rdf_db)::foreign_state_pool{search_state}
    return db.search_states::foreign_state_pool{search_state}
end

# PORT: rdf_db.c rdf
# DIVERGES: takes the engine; the context address is the index of the state in its pool, and the memset() of the
# state is a new record.
"The search behind rdf/3,4 and rdf_has/3,4: one solution per call, `flags` the kind of matching (rdf_db.c)."
function rdf(
    ld::PL_local_data{T},
    subject::term_t,
    predicate_::term_t,
    object::term_t,
    src::term_t,
    realpred::term_t,
    h::control_t{T},
    flags::Int,
)::foreign_t where {T}
    db = rdf_current_db(ld)
    pool = _search_states(db)
    k = 0

    ctl = PL_foreign_control(h)
    if ctl == FRG_FIRST_CALL
        q = open_query(ld, db)
        q === nothing && return FFALSE

        k = alloc_foreign_state!(pool)
        state = search_state()                          # memset() of the rest
        pool.states[k] = state
        state.context = k
        state.query = q
        state.db = db
        state.subject = subject
        state.object = object
        state.predicate = predicate_
        state.src = src
        state.realpred = realpred
        state.flags = UInt8(flags)

        if !init_search_state(ld, state)                # it frees the state
            free_foreign_state!(pool, k)
            return FFALSE
        end
    elseif ctl == FRG_REDO
        k = PL_foreign_context_address(h)
        state = pool.states[k]
        @assert state.subject == subject
    else                                                # FRG_CUTTED
        k = PL_foreign_context_address(h)
        free_search_state(ld, pool.states[k])
        free_foreign_state!(pool, k)
        return FTRUE
    end

    rc = next_search_state(ld, state)                   # search:
    if rc
        state.prefetched !== nothing && return allow_retry_state(state)
    end

    free_search_state(ld, state)
    free_foreign_state!(pool, k)
    return rc ? FTRUE : FFALSE
end

# PORT: rdf_db.c rdf3
"`rdf(?Subject, ?Predicate, ?Object)` (rdf_db.c)."
function rdf3(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return rdf(
        ld, PL__t0, PL__t0 + 1, PL__t0 + 2, term_t(0), term_t(0), PL__ctx,
        MATCH_EXACT | MATCH_NUMERIC,
    )
end

# PORT: rdf_db.c rdf4
"`rdf(?Subject, ?Predicate, ?Object, ?Src)` (rdf_db.c)."
function rdf4(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return rdf(
        ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3, term_t(0), PL__ctx,
        MATCH_EXACT | MATCH_NUMERIC | MATCH_SRC,
    )
end

# PORT: rdf_db.c rdf_has3
"`rdf_has(?Subject, ?Predicate, ?Object)` (rdf_db.c)."
function rdf_has3(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return rdf(
        ld, PL__t0, PL__t0 + 1, PL__t0 + 2, term_t(0), term_t(0), PL__ctx,
        MATCH_EXACT | MATCH_NUMERIC | MATCH_SUBPROPERTY | MATCH_INVERSE,
    )
end

# PORT: rdf_db.c rdf_has4
"`rdf_has(?Subject, ?Predicate, ?Object, -RealPredicate)` (rdf_db.c)."
function rdf_has4(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return rdf(
        ld, PL__t0, PL__t0 + 1, PL__t0 + 2, term_t(0), PL__t0 + 3, PL__ctx,
        MATCH_EXACT | MATCH_NUMERIC | MATCH_SUBPROPERTY | MATCH_INVERSE,
    )
end

                 #=******************************
                 *          COMPLEXITY          *
                 ******************************=#

# PORT: rdf_db.c rdf_estimate_complexity
"`rdf_estimate_complexity(+S, +P, +O, -C)`: the length of the chain a search would walk (rdf_db.c)."
function rdf_estimate_complexity(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    subject, predicate_, object, complexity = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3
    t = triple()
    db = rdf_current_db(ld)

    rc = get_partial_triple(ld, db, subject, predicate_, object, term_t(0), t)
    if rc != 1
        rc == -1 && return FFALSE                       # error
        return PL_unify_integer(ld, complexity, 0) ? FTRUE : FFALSE    # no predicate
    end

    c = 0
    if t.indexed == BY_NONE
        c = db.created - db.erased                      # = total triple count
    else
        key = triple_hash_key(ld, t, Int(t.indexed))
        icol = index_col[t.indexed + 1]
        hash = db.hash[icol + 1]

        hash.created || create_triple_hashes(ld, db, 1, [icol])

        count = hash.bucket_count_epoch
        while count <= (@atomic hash.bucket_count)
            entry = Int(unsigned(key) % unsigned(count))    # size_t
            bucket = triple_hash_bucket(hash, entry)

            c += @atomic bucket.count                   # TBD: compensate for resize
            count *= 2
        end
    end

    ok = PL_unify_int64(ld, complexity, c)
    free_triple(ld, db, t, false)

    return ok ? FTRUE : FFALSE
end

                 #=******************************
                 *       CURRENT LITERAL        *
                 ******************************=#

# PORT: rdf_db.c indexedLiteral
"True if the value of the pattern `lit` is known, so the table is searched from it (rdf_db.c)."
function indexedLiteral(lit::literal)::Bool
    lit.objtype == OBJ_STRING && return lit.string != 0
    return lit.objtype != OBJ_UNTYPED
end

# PORT: rdf_db.c rdf_current_literal
"`rdf_current_literal(?Literal)`: the literals of the database, in standard order (rdf_db.c)."
function rdf_current_literal(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    t = PL__t0
    db = rdf_current_db(ld)

    ctl = PL_foreign_control(PL__ctx)
    if ctl == FRG_FIRST_CALL
        k = alloc_foreign_state!(db.cl_states)
        state = db.cl_states.states[k]
        state.indexed = false                           # memset()
        state.lit = new_literal(db)
        state.lit_ex = literal_ex(state.lit, rdf_atom_info(word(0)))
        state.sl_state.current = nothing

        if PL_is_variable(ld, t)
            data = skiplist_find_first(db.literals, nothing, state.sl_state)
        else
            if !get_literal(ld, db, t, state.lit, LIT_PARTIAL)
                free_foreign_state!(db.cl_states, k)
                return FFALSE
            end
            if indexedLiteral(state.lit)
                prepare_literal_ex(state.lit_ex)
                data = skiplist_find_first(
                    db.literals, literal_key(ld, state.lit_ex), state.sl_state
                )
                state.indexed = true
            else
                data = skiplist_find_first(db.literals, nothing, state.sl_state)
            end
        end
    elseif ctl == FRG_REDO
        k = PL_foreign_context_address(PL__ctx)
        state = db.cl_states.states[k]
        data = skiplist_find_next(state.sl_state)
    else                                                # FRG_CUTTED
        k = PL_foreign_context_address(PL__ctx)
        free_literal(ld, db, db.cl_states.states[k].lit)    # cleanup:
        free_foreign_state!(db.cl_states, k)
        return FTRUE
    end

    fid = PL_open_foreign_frame(ld)                     # next:

    while data !== nothing
        lit = data.payload

        if unify_literal(ld, t, lit)
            PL_close_foreign_frame(ld, fid)
            return PL_retry_address(k)
        elseif PL_exception(ld, 0) != 0
            break
        elseif state.indexed && compare_literals(ld, state.lit_ex, lit) > 0
            break
        else
            PL_rewind_foreign_frame(ld, fid)
        end
        data = skiplist_find_next(state.sl_state)
    end
    PL_close_foreign_frame(ld, fid)

    free_literal(ld, db, state.lit)                     # cleanup:
    free_foreign_state!(db.cl_states, k)

    return FFALSE
end
