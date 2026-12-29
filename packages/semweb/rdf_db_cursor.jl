# UPSTREAM: swipl-devel packages/semweb/rdf_db.c @ 7b58a7354258
# UPSTREAM: swipl-devel packages/semweb/rdf_db.h @ 7b58a7354258
# CLASS: code
# COPYRIGHT: Copyright (c)  2003-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# S13RDF23: packages/semweb/rdf_db.c, the state of a search of rdf/3 and its steps: the literal cursor, the
# retry of the alternative hashes, the inverse match and the answers (rdf_db.c init_cursor_from_literal to
# next_search_state).
#
# DIVERGES (the file): the state takes no memory of its own: rdf() keeps it in a pool and `context` is its index there.

# PORT: rdf_db.h search_state
# DIVERGES: `context` is the index of the state in the pool of rdf(), which C's address is; `lit_ex` is nothing
# until init_search_state() makes it.
"The state of one search of rdf/3 and its relatives (rdf_db.h)."
mutable struct search_state
    query::Union{Nothing, rdf_query}             # Associated query
    db::Union{Nothing, rdf_db}                   # our database
    subject::term_t                              # Prolog term references
    object::term_t
    predicate::term_t
    src::term_t
    realpred::term_t
    flags::UInt8                                 # Misc flags controlling search
    cursor::triple_walker                        # Pointer in triple DB
    pattern::triple                              # Pattern triple
    prefix::word                                 # prefix and like search
    alt_hash_cursor::Int                         # Index in alternative hashes
    has_literal_state::Bool                      # Literal state is present
    literal_cursor::Union{Nothing, literal}      # pointer in current literal
    restart_lit::Union{Nothing, literal}         # for restarting literal search
    literal_state::skiplist_enum{literal}        # Literal search state
    restart_lit_state::skiplist_enum{literal}    # for restarting literal search
    p_cloud::Union{Nothing, predicate_cloud{predicate}} # Searched predicate cloud
    prefetched::Union{Nothing, triple}           # Prefetched triple (retry)
    lit_ex::Union{Nothing, literal_ex}           # extended literal for fast compare
    dup_answers::tripleset                       # possible duplicate answers
    context::Int
end

# ORIGINAL: C's memset() of a search_state.
"A search state with nothing set."
function search_state()
    return search_state(
        nothing, nothing, term_t(0), term_t(0), term_t(0), term_t(0), term_t(0), 0x00,
        triple_walker(0, 0, 0, nothing, nothing, nothing), triple(), word(0), 0, false,
        nothing,
        nothing, skiplist_enum{literal}(nothing), skiplist_enum{literal}(nothing), nothing,
        nothing,
        nothing, tripleset(Union{Nothing, triple_cell}[], 0, 0), 0
    )
end

# ORIGINAL: C's ATOM_ID(ATOM_xsdDouble). The search pattern keeps the id without a reference, as C's: there the static atom has the one
# of PL_new_atom for ever, here the atom gets one where it has none.
"The id of the atom of the type xsd:double."
function _xsd_double_id(ld::PL_local_data)::atom_id
    a = _atom_word!(
        ld, PL_new_atom(ld, codeunits("http://www.w3.org/2001/XMLSchema#double"))
    )
    if ATOM_REF_COUNT(@atomic atomValue(ld.atoms, a).references) == 0
        PL_register_atom(ld.atoms, a, ld)
    end
    return ATOM_ID(a)
end

# ORIGINAL: C's structure copy `lit = *p->object.literal`.
"A copy of the record of `lit`."
function _copy_literal(lit::literal)::literal
    return literal(
        lit.string, lit.integer, lit.real, lit.record, lit.type_or_lang, lit.hash,
        lit.references,
        lit.objtype, lit.qualifier, lit.shared, lit.term_loaded, lit.atoms_locked
    )
end

# PORT: rdf_db.c init_cursor_from_literal
# DIVERGES: takes the engine, for the hashes.
"Set the triple walker of `state` to the triples with the literal `cursor`; false for a by-subject walk (rdf_db.c)."
function init_cursor_from_literal(
    ld::PL_local_data, state::search_state, cursor::literal
)::Bool
    p = state.pattern
    db = state.db::rdf_db

    if rdf_debuglevel(db) >= 3
        _rdf_dprintf(ld, "Trying literal search for ")
        print_literal(ld, cursor)
        _rdf_dprintf(ld, "\n")
    end

    p.indexed |= UInt8(BY_O)
    p.indexed &= ~UInt8(BY_G)                                 # No graph indexing supported
    if p.indexed == BY_SO
        p.indexed = UInt8(BY_S)                               # we do not have index BY_SO
        init_triple_walker(ld, state.cursor, db, p, Int(p.indexed))
        return false
    end

    iv = literal_hash(ld, cursor)                             # see also triple_hash_key()
    (p.indexed & BY_S) != 0 && (iv ⊻= subject_hash(p))
    (p.indexed & BY_P) != 0 && (iv ⊻= predicate_hash(p.predicate_r::predicate))

    init_triple_literal_walker(ld, state.cursor, db, p, Int(p.indexed), Int(iv % UInt32))
    state.has_literal_state = true
    state.literal_cursor = cursor

    return true
end

# PORT: rdf_db.c init_search_state
# DIVERGES: takes the engine; the unused `query` argument is left out.
"Make the pattern of `state` from its terms and set its cursor; false, freeing the state, if nothing matches (rdf_db.c)."
function init_search_state(ld::PL_local_data, state::search_state)::Bool
    p = state.pattern
    db = state.db::rdf_db

    if get_partial_triple(
        ld, db, state.subject, state.predicate, state.object, state.src, p
    ) != 1
        free_search_state(ld, state)
        return false
    end

    if p.object_is_literal &&
        is_numerical_string(ld, p.object_literal::literal) == XSD_NONNUMERIC
        state.flags &= ~UInt8(MATCH_NUMERIC)
    end

    if (p.match_ == STR_MATCH_PREFIX || p.match_ == STR_MATCH_LIKE) && p.indexed != BY_SP &&
        (state.prefix = first_atom(ld, (p.object_literal::literal).string, p.match_)) != 0
        lit = _copy_literal(p.object_literal::literal)
        lit.string = state.prefix
        lex = literal_ex(lit, rdf_atom_info(word(0)))
        state.lit_ex = lex
        prepare_literal_ex(lex)
        rlitp = skiplist_find_first(db.literals, literal_key(ld, lex), state.literal_state)
        if rlitp !== nothing
            _init_literal_restart(ld, state, rlitp.payload)
        else
            free_search_state(ld, state)
            return false
        end
    elseif p.indexed != BY_SP && p.match_ >= STR_MATCH_LT
        lex = literal_ex(p.object_literal::literal, rdf_atom_info(word(0)))
        state.lit_ex = lex
        prepare_literal_ex(lex)

        if p.match_ == STR_MATCH_LT || p.match_ == STR_MATCH_LE
            rlitp = skiplist_find_first(db.literals, nothing, state.literal_state)
        elseif p.match_ == STR_MATCH_GT
            rlitp = skiplist_find_first(
                db.literals, literal_key(ld, lex), state.literal_state
            )
        elseif p.match_ == STR_MATCH_GE || p.match_ == STR_MATCH_EQ
            if (state.flags & MATCH_NUMERIC) != 0             # xsd:double is lowest type
                (p.object_literal::literal).type_or_lang = _xsd_double_id(ld)
            end
            rlitp = skiplist_find_first(
                db.literals, literal_key(ld, lex), state.literal_state
            )
        elseif p.match_ == STR_MATCH_BETWEEN
            if (state.flags & MATCH_NUMERIC) != 0
                (p.object_literal::literal).type_or_lang = _xsd_double_id(ld)
            end
            rlitp = skiplist_find_first(
                db.literals, literal_key(ld, lex), state.literal_state
            )
            lex.literal = p.tp_end::literal
            prepare_literal_ex(lex)
        else
            throw(AssertionError("init_search_state: unknown match"))
        end

        if rlitp !== nothing
            _init_literal_restart(ld, state, rlitp.payload)
        else
            free_search_state(ld, state)
            return false
        end
    else
        init_triple_walker(ld, state.cursor, db, p, Int(p.indexed))
    end

    return true
end

# ORIGINAL: the lines the two branches of init_search_state share.
"Set the cursor to `lit` and, if it is a literal walk, remember where to restart."
function _init_literal_restart(
    ld::PL_local_data, state::search_state, lit::literal
)::Nothing
    if init_cursor_from_literal(ld, state, lit)
        state.restart_lit = lit
        state.restart_lit_state = skiplist_enum{literal}(state.literal_state.current)
    end
    return nothing
end

# PORT: rdf_db.c free_search_state
# DIVERGES: takes the engine; the state stays in its pool, which rdf() gives it back to.
"Release what the search `state` holds (rdf_db.c)."
function free_search_state(ld::PL_local_data, state::search_state)::Nothing
    db = state.db::rdf_db
    state.query === nothing || close_query(ld, db, state.query::rdf_query)

    free_unallocated_triple(ld, db, state.pattern)
    destroy_triple_walker(db, state.cursor)
    if !db.maintain_duplicates && state.dup_answers.count > db.duplicate_admin_threshold
        start_duplicate_admin(ld, db)
    end
    destroy_tripleset(state.dup_answers)

    _rdf_unregister(ld, state.prefix)
    return nothing
end

# PORT: rdf_db.c allow_retry_state
"Leave a choice point that comes back to `state` (rdf_db.c)."
allow_retry_state(state::search_state)::foreign_t = PL_retry_address(state.context)

# PORT: rdf_db.c new_answer
# DIVERGES: takes the engine, for the set of the duplicates.
"Whether `t` is an answer not given before (rdf_db.c)."
function new_answer(ld::PL_local_data, state::search_state, t::triple)::Bool
    db = state.db::rdf_db
    !t.is_duplicate && db.duplicates_up_to_date && return true

    return add_tripleset(ld, db, state.query, state.dup_answers, t)
end

# PORT: rdf_db.c is_candidate
# DIVERGES: takes the engine.
"The version of `t` the search `state` answers with, or `nothing` (rdf_db.c)."
function is_candidate(
    ld::PL_local_data, state::search_state, t::triple
)::Union{Nothing, triple}
    db = state.db::rdf_db
    a = alive_triple(db, state.query::rdf_query, t)
    a === nothing && return nothing
    # hash-collision, skip
    if state.has_literal_state
        (a.object_is_literal && a.object_literal === state.literal_cursor) || return nothing
    end

    match_triples(ld, db, a, state.pattern, state.query, state.flags) || return nothing

    if state.src == 0                                         # with source, we report
        new_answer(ld, state, a) || return nothing            # duplicates
    end

    return a
end

# PORT: rdf_db.c hash_holds_candidates
# DIVERGES: takes the engine.
"Whether a member of `pc` with the hash `hash` is a sub property of `p` (rdf_db.c)."
function hash_holds_candidates(
    ld::PL_local_data, db::rdf_db, hash::UInt32, p::predicate,
    pc::predicate_cloud{predicate},
    q::rdf_query
)::Bool
    for i in 1:(pc.size)
        p2 = pc.members[i]
        if p2.hash == hash && isSubPropertyOf(ld, db, p2, p, q)
            rdf_debuglevel(db) >= 1 &&
                _rdf_dprintf(ld, "\thash 0x%x: <%s rdfs:subPropertyOf %s>\n",
                    Int(hash), pname(ld, p2), pname(ld, p))
            return true
        end
    end

    return false
end

# PORT: rdf_db.c next_sub_property
# DIVERGES: takes the engine.
"Set the walker of `state` to the next hash of the predicate's cloud that holds sub properties (rdf_db.c)."
function next_sub_property(ld::PL_local_data, state::search_state)::Bool
    (state.flags & MATCH_SUBPROPERTY) != 0 || return false
    p = state.pattern
    tw = state.cursor
    db = state.db::rdf_db
    pc = state.p_cloud

    if pc === nothing
        pred = p.predicate_r
        pred === nothing && return false                      # no pred on rdf_has(?,-,?)
        is_leaf_predicate(ld, db, pred, state.query::rdf_query) && return false

        cloud = pred.cloud::predicate_cloud{predicate}
        cloud.alt_hash_count != 0 || return false             # Cloud has only one hash
        pc = state.p_cloud = cloud
        rdf_debuglevel(db) >= 1 &&
            _rdf_dprintf(ld, "%zd alt hashes; first was 0x%zx\n",
                cloud.alt_hash_count, Int(predicate_hash(pred)))
        tw.unbounded_hash ⊻= Int(predicate_hash(pred))
        state.alt_hash_cursor = 0
    else
        tw.unbounded_hash ⊻= Int(pc.alt_hashes[state.alt_hash_cursor + 1])
        state.alt_hash_cursor += 1
    end

    pred = p.predicate_r::predicate
    while state.alt_hash_cursor < pc.alt_hash_count
        new_hash = pc.alt_hashes[state.alt_hash_cursor + 1]

        if new_hash != predicate_hash(pred) &&
            hash_holds_candidates(ld, db, new_hash, pred, pc, state.query::rdf_query)
            rdf_debuglevel(db) >= 1 &&
                _rdf_dprintf(ld, "Retrying with alt-hash %d (0x%x)\n",
                    state.alt_hash_cursor, Int(new_hash))
            tw.unbounded_hash ⊻= Int(new_hash)
            rewind_triple_walker(tw)

            return true
        end
        state.alt_hash_cursor += 1
    end

    return false
end

# PORT: rdf_db.c next_pattern
# DIVERGES: takes the engine.
"Advance the pattern of `state` to the next literal, alternative hash or inverse; false when there is none (rdf_db.c)."
function next_pattern(ld::PL_local_data, state::search_state)::Bool
    tw = state.cursor
    p = state.pattern
    db = state.db::rdf_db

    if state.has_literal_state
        litp = skiplist_find_next(state.literal_state)
        if litp !== nothing
            lit = litp.payload
            how = state.pattern.match_

            if rdf_debuglevel(db) >= 2
                _rdf_dprintf(ld, "next: ")
                print_literal(ld, lit)
                _rdf_dprintf(ld, "\n")
            end

            if how == STR_MATCH_PREFIX
                if !match_atoms(ld, UInt8(STR_MATCH_PREFIX), state.prefix, lit.string)
                    if rdf_debuglevel(db) >= 1
                        _rdf_dprintf(ld, "PREFIX: terminated literal iteration from ")
                        print_literal(ld, lit)
                        _rdf_dprintf(ld, "\n")
                    end
                    return false                              # no longer a prefix
                end
            elseif how == STR_MATCH_LT || how == STR_MATCH_EQ || how == STR_MATCH_LE ||
                how == STR_MATCH_BETWEEN
                lex = state.lit_ex::literal_ex
                how == STR_MATCH_LT && compare_literals(ld, lex, lit) <= 0 && return false
                if (state.flags & MATCH_NUMERIC) != 0
                    nt = is_numerical_string(ld, lit)
                    nt != XSD_NONNUMERIC || return false
                    np = is_numerical_string(ld, lex.literal)
                    cmp_xsd_info(ld, np, lex.atom, nt, lit.string) < 0 &&
                        return false                          # no longer smaller/equal
                else
                    if compare_literals(ld, lex, lit) < 0
                        if rdf_debuglevel(db) >= 1
                            _rdf_dprintf(ld, "LE/BETWEEN(")
                            print_literal(ld, lex.literal)
                            _rdf_dprintf(ld, "): terminated literal iteration from ")
                            print_literal(ld, lit)
                            _rdf_dprintf(ld, "\n")
                        end
                        return false                          # no longer smaller/equal
                    end
                end
            end

            init_cursor_from_literal(ld, state, lit)
            return true
        end
    end

    if next_sub_property(ld, state)                           # redo search with alternative hash
        restart = state.restart_lit
        if restart !== nothing
            state.literal_state = skiplist_enum{literal}(state.restart_lit_state.current)
            init_cursor_from_literal(ld, state, restart)
        end

        return true
    end

    if (state.flags & MATCH_INVERSE) != 0 && inverse_partial_triple(p)
        if rdf_debuglevel(db) >= 1
            _rdf_dprintf(ld, "Retrying inverse: ")
            print_triple(ld, p, PRT_NL)
        end
        state.p_cloud = nothing
        init_triple_walker(ld, tw, db, p, Int(p.indexed))

        return true
    end

    return false
end

# PORT: rdf_db.c next_search_state
# DIVERGES: takes the engine; C's `goto retry` into the loop is the flag `retry`.
"""
Unify the next answer of `state`; `state.prefetched` is set if another one follows. False if there is none, or on an
error (rdf_db.c).
"""
function next_search_state(ld::PL_local_data, state::search_state)::Bool
    tw = state.cursor
    p = state.pattern
    db = state.db::rdf_db
    local retpred::term_t

    if (state.flags & MATCH_SUBPROPERTY) != 0
        retpred = state.realpred
        if retpred != 0
            if p.predicate_r === nothing                      # state->predicate is unbound
                PL_unify(ld, state.predicate, retpred) || return false
            end
        elseif p.predicate_r === nothing
            retpred = state.predicate
        end
    else
        retpred = p.predicate_r === nothing ? state.predicate : term_t(0)
    end

    t2 = state.prefetched
    retry = t2 !== nothing                                    # retrying; no need to check
    state.prefetched = nothing

    while true
        while true
            if !retry
                t = next_triple(tw)
                t === nothing && break
                if rdf_debuglevel(db) >= 3
                    _rdf_dprintf(ld, "Search: ")
                    print_triple(ld, t, PRT_SRC | PRT_GEN | PRT_NL | PRT_ADR)
                end
                t2 = is_candidate(ld, state, t)
                t2 === nothing && continue
            end
            retry = false

            rc = unify_triple(
                ld, state.subject, retpred, state.object, state.src, t2::triple, p.inversed
            )
            rc == 0 && continue
            rc == -1 && return false                          # makes rdf/3 return FALSE

            while true
                while true
                    u = next_triple(tw)
                    u === nothing && break
                    if rdf_debuglevel(db) >= 3
                        _rdf_dprintf(ld, "Search (prefetch): ")
                        print_triple(ld, u, PRT_SRC | PRT_GEN | PRT_NL | PRT_ADR)
                    end
                    u2 = is_candidate(ld, state, u)
                    if u2 !== nothing
                        state.prefetched = u2

                        return true                           # non-deterministic
                    end
                end
                next_pattern(ld, state) || break
            end

            return true                                       # deterministic
        end
        next_pattern(ld, state) || break
    end

    return false
end
