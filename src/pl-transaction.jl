# UPSTREAM: swipl-devel src/pl-transaction.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-trie.h @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  2020-2024, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# PORTED FROM pl-transaction.c (TX1): the transaction state's operations (TX1a: retract and assert inside a transaction,
# visibility, the last-modified table, commit, discard, the merge of a nested transaction's tables, the list of updates)
# and the Prolog connection (TX1b: `$transaction/2,3`, `$snapshot/1`, `transaction_updates/1`). The data structures
# (`tr_stack`, `ld_transaction`, the `TR_*` flags and the `GEN_*` marks) are in src/pl-incl.jl, where `index_context` can
# name them. The generation space: 1..GEN_TRANSACTION_BASE is globally visible; a thread starting a transaction takes
# the 2^32 generations from GEN_TRANSACTION_BASE+TID*GEN_TRANSACTION_SIZE (pl-transaction.c:68-100).
#
# The tables' share of a transaction (`table_trail`, `transaction_commit_tables`, `transaction_rollback_tables`,
# `merge_tabling_trail`) is in src/pl-tabling.jl (TAB1 TB9), where its pl-tabling.c functions are.
#
# Left to the named owners (docs/architecture.md TX1):
#   * `tr_erased_no` — `transaction_visible_clause` always looks the clause up in the tables where upstream skips that when
#     `tr_erased_no` is 0, the same answer.
#   * the debug predicate `pred_generations/1` (`O_DEBUG`): the oracle's release build has none (see `PL_predicates_from_transaction`).

# allow-new-artifact: a port of src/pl-transaction.c, read with git show at the pin 18168e629eab (the reference corpus is the pin)

# PORT: pl-transaction.c IS_ASSERT_GEN
"True for the table values of a clause asserted in the transaction (pl-transaction.c)."
IS_ASSERT_GEN(g::tr_gen_t)::Bool = g == GEN_ASSERTA || g == GEN_ASSERTZ

# PORT: pl-transaction.c tr_clause_table
# DIVERGES: the table of `tr` is made on demand as upstream's; its `free_symbol` is called by `tr_destroy_clause_table`.
"The changed-clauses table of the transaction `tr`, made when it has none (pl-transaction.c)."
function tr_clause_table(tr::ld_transaction{T})::Dict{Clause{T}, tr_gen_t} where {T}
    t = tr.clauses
    if t === nothing
        t = Dict{Clause{T}, tr_gen_t}()
        tr.clauses = t
    end
    return t
end

# Loading a file inside a transaction updates static code and the administration that the file is loaded globally, while its clauses
# for dynamic predicates are part of the transaction. The files that changed dynamic predicates are kept, to be marked `outdated` on
# rollback (11.1.4, 160ced419).

# ORIGINAL: upstream's own function of this name in pl-transaction.c after our target (11.1.4, 160ced419), taken with the repair it belongs to.
# SYNC: 11.1.4 160ced419
"Record that `sf` changed a dynamic predicate in the running transaction, holding a reference to it (pl-transaction.c)."
function transaction_changed_source(
    ld::PL_local_data{T}, sf::SourceFile{T}
)::Nothing where {T}
    tr = ld.transaction
    sources = tr.sources
    if sources === nothing
        sources = Int[]
        tr.sources = sources
    end
    sf.index in sources && return nothing
    acquireSourceFile(sf)
    push!(sources, sf.index)
    return nothing
end

# ORIGINAL: upstream's own function of this name in pl-transaction.c after our target (11.1.4, 160ced419), taken with the repair it belongs to.
# SYNC: 11.1.4 160ced419
"Drop the level's changed files, marking them outdated on a rollback (pl-transaction.c)."
function finish_sources(
    gd::PL_global_data{T}, ld::PL_local_data{T}, rollback::Bool
)::Nothing where {T}
    sources = ld.transaction.sources
    sources === nothing && return nothing
    ld.transaction.sources = nothing
    for index in sources
        sf = indexToSourceFile(gd, index)::SourceFile{T}
        rollback && setOutdatedSourceFile(sf, true)
        releaseSourceFile(gd, ld, sf)
    end
    return nothing
end

# ORIGINAL: upstream's own function of this name in pl-transaction.c after our target (11.1.4, 160ced419), taken with the repair it belongs to.
# SYNC: 11.1.4 160ced419
"Give the parent level the files the nested one changed (pl-transaction.c)."
function merge_sources(
    parent::tr_stack{T}, sources::Union{Nothing, Vector{Int}}
)::Nothing where {T}
    sources === nothing && return nothing
    mine = parent.sources
    if mine === nothing
        parent.sources = sources
    else
        append!(mine, sources)
    end
    return nothing
end

# PORT: pl-transaction.c tr_free_clause_symbol
# DIVERGES: the database and the engine are arguments; the value, which upstream ignores, is not passed.
"The `free_symbol` of the changed-clauses table: release the clause `cl` (pl-transaction.c)."
tr_free_clause_symbol(
    gd::PL_global_data{T}, ld::PL_local_data{T}, cl::Clause{T}
) where {T} =
    release_clause!(gd, cl, ld)

# ORIGINAL (S13HOLD): `destroyHTablePW` of a changed-clauses table, which calls the table's `free_symbol` for each entry.
"Release the clauses of the changed-clauses table `clauses`, which is not used any more."
function tr_destroy_clause_table(
    gd::PL_global_data{T}, ld::PL_local_data{T}, clauses::Dict{Clause{T}, tr_gen_t}
)::Nothing where {T}
    for cl in keys(clauses)
        tr_free_clause_symbol(gd, ld, cl)
    end
    return nothing
end

# PORT: pl-transaction.c transaction_retract_clause
# DIVERGES: `rc` is 1 (true), 0 (false) or -1 (an error: upstream's `PL_representation_error` is raised in `ld`); no
# `ATOMIC_INC(&clause->tr_erased_no)`; `next_generation(clause->predicate)` is `next_generation!`'s
# transaction branch: the generation after the transaction's own, or 0 when its space is used up.
"""
    transaction_retract_clause(gd, ld, clause) -> Int

Record in the transaction that `clause` is retracted (pl-transaction.c): 1 when the transaction keeps the record and the
caller is done; 0 when the clause was asserted by this very transaction and the caller retracts it as any clause; -1
when the generation space of the transaction is used up (the error is raised).
"""
function transaction_retract_clause(
    gd::PL_global_data{T}, ld::PL_local_data{T}, clause::Clause{T}
)::Int where {T}
    tr = ld.transaction
    if clause.generation_created < tr.gen_base
        lgen = next_generation!(gd, ld, clause.predicate) - tr.gen_base
        acquire_clause(clause)
        get!(tr_clause_table(tr), clause, lgen)             # addHTablePW(tr_clause_table(), clause, lgen): the first one stays
        return 1
    elseif clause.generation_created <= tr.gen_nest
        egen = next_generation!(gd, ld, clause.predicate)
        if egen == 0
            PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :transaction_generations))   # PL_representation_error("transaction_generations")
            return -1
        end
        clause.generation_erased = egen
        acquire_clause(clause)
        get!(tr_clause_table(tr), clause, GEN_NESTED_RETRACT)
        return 1
    end
    return 0
end

# PORT: pl-transaction.c transaction_assert_clause
"Record in the transaction that `clause` was asserted at `where_` (pl-transaction.c)."
function transaction_assert_clause(
    ld::PL_local_data{T}, clause::Clause{T}, where_::Union{Int, ClauseRef{T}}
)::Bool where {T}
    lgen = where_ === CL_START ? GEN_ASSERTA : GEN_ASSERTZ
    acquire_clause(clause)
    get!(tr_clause_table(ld.transaction), clause, lgen)
    return true
end

# PORT: pl-transaction.c transaction_visible_clause
# DIVERGES: takes the transaction state, not the thread's: `index_context` holds it for the searches (src/pl-index.jl); no
# `tr_erased_no` test (see the header). The table value `lgen+gen_base` wraps in 64 bits as upstream's `GEN_NESTED_RETRACT`
# does (`Base.:+` on `UInt64` wraps).
"True when `cl` is visible to generation `gen` of the transaction `tr` (pl-transaction.c)."
function transaction_visible_clause(
    tr::ld_transaction{T}, cl::Clause{T}, gen::gen_t
)::Bool where {T}
    if cl.generation_created <= tr.gen_start && cl.generation_erased > tr.gen_start
        tbl = tr.clauses
        stack = tr.stack
        while true
            if tbl !== nothing
                lgen = get(tbl, cl, tr_gen_t(0))
                if lgen != 0 && !IS_ASSERT_GEN(lgen)
                    if lgen + tr.gen_base <= gen
                        return false
                    end
                end
            end
            stack === nothing && break
            tbl = stack.clauses
            stack = stack.parent
        end
        return true
    end
    return false
end

# PORT: pl-transaction.c LGEN
"A global generation as an offset from the transaction's base (pl-transaction.c `LGEN`)."
LGEN(tr::ld_transaction, gen::gen_t)::tr_gen_t = gen - tr.gen_base
# PORT: pl-transaction.c LGEN_FLAGS_VAL
"The value of a changed-predicates entry: the local generation, shifted left by two, with the flags (pl-transaction.c)."
LGEN_FLAGS_VAL(tr::ld_transaction, gen::gen_t, flags::UInt32)::tr_gen_t =
    (LGEN(tr, gen) << 2) | tr_gen_t(flags)
# PORT: pl-transaction.c VAL_LGEN
"The local generation of a changed-predicates entry (pl-transaction.c)."
VAL_LGEN(ptr::tr_gen_t)::tr_gen_t = ptr >> 2
# PORT: pl-transaction.c VAL_GEN_FLAGS
"The `TWF_*` flags of a changed-predicates entry (pl-transaction.c)."
VAL_GEN_FLAGS(ptr::tr_gen_t)::UInt32 = UInt32(ptr & 0x3)
# PORT: pl-transaction.c VAL_ADD_FLAGS
"A changed-predicates entry with `flags` added (pl-transaction.c)."
VAL_ADD_FLAGS(ptr::tr_gen_t, flags::UInt32)::tr_gen_t = ptr | tr_gen_t(flags)

# PORT: pl-transaction.c transaction_last_modified_predicate
# DIVERGES: `last_modified` (`def->last_modified`) is passed by the caller (`def.last_modified`, since THR-A29).
"The last modification of `def` as seen inside the transaction (pl-transaction.c): `last_modified` is the global one."
function transaction_last_modified_predicate(
    ld::PL_local_data{T}, def::Definition{T}, last_modified::gen_t
)::gen_t where {T}
    tr = ld.transaction
    table = tr.predicates
    if table !== nothing
        lgen = get(table, def, tr_gen_t(0))
        if lgen != 0
            return tr.gen_start + VAL_LGEN(lgen)
        end
    end
    return last_modified > tr.gen_start ? tr.gen_start : last_modified
end

# PORT: pl-transaction.c transaction_set_last_modified
"Record that `def` was modified at transaction generation `gen` (pl-transaction.c)."
function transaction_set_last_modified(
    ld::PL_local_data{T}, def::Definition{T}, gen::gen_t, flags::UInt32
)::Nothing where {T}
    tr = ld.transaction
    table = tr.predicates
    if table === nothing
        table = Dict{Definition{T}, tr_gen_t}()
        tr.predicates = table
    end
    lgen0 = get(table, def, tr_gen_t(0))
    oflags = VAL_GEN_FLAGS(lgen0)
    table[def] = LGEN_FLAGS_VAL(tr, gen, oflags | flags)
    return nothing
end

# PORT: pl-transaction.c set_modified
"Give every predicate the transaction changed the generation `gen` of the commit as its last modification (pl-transaction.c)."
function set_modified(
    gd::PL_global_data{T}, ld::PL_local_data{T}, gen::gen_t
)::Nothing where {T}
    tr = ld.transaction
    table = tr.predicates
    if table !== nothing
        for (def, v) in table
            setLastModifiedPredicate!(gd, ld, def, gen, VAL_GEN_FLAGS(v))
        end
        tr.predicates = nothing
    end
    return nothing
end

# PORT: pl-transaction.c retract_clause_gen
"Lower the erased generation of `clause` to `generation` (pl-transaction.c)."
function retract_clause_gen(clause::Clause{T}, generation::gen_t)::Nothing where {T}
    if clause.generation_erased > generation
        clause.generation_erased = generation
    end
    return nothing
end

# PORT: pl-transaction.c transaction_commit
# (pl-transaction.c:302-359 at the pin) The commit runs under `L_GENERATION` (pl-transaction.c:308-343), a try/finally (DIVERGES,
# forced: a Julia exception inside it would leave the C lock held); the final `MEMORY_RELEASE(); GD->_generation = ...` is a
# release store. DIVERGES: the debug messages are not kept;
# the branches for `GEN_NESTED_RETRACT` and the erased clause do the same here (no `tr_erased_no` to decrement).
"Make the changes of the outermost transaction global, from one new generation of the database on (pl-transaction.c)."
function transaction_commit(gd::PL_global_data{T}, ld::PL_local_data{T})::Bool where {T}
    tr = ld.transaction
    clauses = tr.clauses
    if clauses !== nothing
        PL_LOCK(gd, L_GENERATION)
        gen_commit = gen_t(0)
        try
            gen_commit = global_generation(gd) + 1
            for (cl, lgen) in clauses
                if IS_ASSERT_GEN(lgen)
                    if (cl.flags & CL_ERASED) == 0
                        cl.generation_erased = GEN_MAX
                        MEMORY_RELEASE()
                        cl.generation_created = gen_commit
                    else
                        cl.generation_erased = GEN_TR_ASSERT_ERASE
                        MEMORY_RELEASE()
                        cl.generation_created = GEN_TR_ASSERT_ERASE
                    end
                else
                    retract_clause_gen(cl, gen_commit)
                end
            end
            @atomic :release gd._generation = gen_commit
        finally
            PL_UNLOCK(gd, L_GENERATION)
        end

        try                                                 # a listener of the erase event may raise a Julia error: committed it is (S13HOLD7)
            for (cl, lgen) in collect(clauses)              # collect: see transaction_discard
                if !IS_ASSERT_GEN(lgen)
                    retract_clause!(gd, ld, cl, cl.generation_erased)
                end
            end

            set_modified(gd, ld, gen_commit)
        finally
            tr_destroy_clause_table(gd, ld, clauses)
            tr.clauses = nothing
        end
    end
    return true
end

# PORT: pl-transaction.c transaction_discard
# SYNC: 11.1.4 160ced419
# DIVERGES: the debug messages are not kept; `predicate_update_event` takes `gd` and `ld` and the action as the atom of its name.
# The walk goes over the entries the table has when it starts (upstream's enumeration: the table it was started on): a listener's own changes
# go into the table of a nested transaction, not into the walk. The outermost transaction (`generation` is 0 by now) sets its tables
# apart for the walk, so a transaction a listener runs has tables of its own. A Julia error of a listener, which the C has no exit for, puts
# them back: `_transaction_unwind!` discards the rest; what was discarded already is left as it is by a second time (S13HOLD7).
"Undo the changes of the (innermost) transaction, raising the rollback events of the predicates that have listeners (pl-transaction.c)."
function transaction_discard(gd::PL_global_data{T}, ld::PL_local_data{T})::Bool where {T}
    rc = true
    tr = ld.transaction
    clauses = tr.clauses
    if clauses !== nothing
        gen_max = tr.gen_max
        trail = tr.table_trail
        apart = tr.generation == 0
        if apart
            tr.clauses = nothing
            tr.predicates = nothing
            tr.table_trail = nothing
        end
        try
            for (cl, lgen) in collect(clauses)
                def = cl.predicate
                action = nothing
                if IS_ASSERT_GEN(lgen)
                    if (cl.flags & CL_ERASED) == 0
                        cl.generation_erased = GEN_TR_DISCARD_ASSERT
                        MEMORY_RELEASE()
                        cl.generation_created = GEN_TR_DISCARD_ASSERT
                        retract_clause!(gd, ld, cl, cl.generation_created)
                        action = lgen == GEN_ASSERTA ? :asserta : :assertz
                    else
                        cl.generation_erased = GEN_TR_DISCARD_ASSERT_ERASE
                        MEMORY_RELEASE()
                        cl.generation_created = GEN_TR_DISCARD_ASSERT_ERASE
                    end
                elseif lgen == GEN_NESTED_RETRACT
                    cl.generation_erased = gen_max
                    action = :retract
                else
                    action = :retract
                end

                if def.events !== nothing && action !== nothing && (tr.flags & TR_BULK) == 0
                    if !predicate_update_event(
                        gd, ld, def, mk_sym(T, action), cl, P_EVENT_ROLLBACK
                    )
                        rc = false
                    end
                end
            end
        catch
            tr.clauses = clauses
            apart && (tr.table_trail = trail)
            rethrow()
        end
        apart && (tr.table_trail = trail)
        tr_destroy_clause_table(gd, ld, clauses)
        tr.clauses = nothing
        tr.predicates = nothing
    end
    finish_sources(gd, ld, true)                            # SYNC: 11.1.4 160ced419
    return rc
end

# PORT: pl-transaction.c merge_clause_tables
# SYNC: 11.1.4 34cfa8828
# A clause the parent asserted and the nested transaction retracted keeps the parent's assertion entry; the local erase is
# finished as for retract/1 while the nested transaction's state is still the current one.
"Merge the changed clauses of a nested transaction into its parent's table (pl-transaction.c)."
function merge_clause_tables(
    gd::PL_global_data{T}, ld::PL_local_data{T}, into::Dict{Clause{T}, tr_gen_t},
    from::Dict{Clause{T}, tr_gen_t}
)::Nothing where {T}
    for (cl, v) in from
        old = get!(into, cl, v)
        if old == v
            acquire_clause(cl)                              # new in outer table
        elseif v == GEN_NESTED_RETRACT && IS_ASSERT_GEN(old)
            retract_clause!(gd, ld, cl, cl.generation_erased)
        else
            into[cl] = v                                    # already in outer table
        end
    end
    return nothing
end

# PORT: pl-transaction.c merge_pred_tables
"Merge the changed predicates of a nested transaction into its parent's table, adding the flags it had (pl-transaction.c)."
function merge_pred_tables(
    into::Dict{Definition{T}, tr_gen_t}, from::Dict{Definition{T}, tr_gen_t}
)::Nothing where {T}
    for (def, lgen) in from
        lgen0 = get(into, def, tr_gen_t(0))
        oflags = VAL_GEN_FLAGS(lgen0)
        into[def] = VAL_ADD_FLAGS(lgen, oflags)
    end
    return nothing
end

# PORT: pl-transaction.c tr_update
"An update of the transaction: the clause and the action, a symbol: `asserta`, `assertz` or `erased` (pl-transaction.c)."
struct tr_update{T}
    clause::Clause{T}
    update::Symbol
end

# PORT: pl-transaction.c update_gen
"The generation an update was made at (pl-transaction.c)."
update_gen(u::tr_update)::gen_t =
    u.update === :erased ? u.clause.generation_erased : u.clause.generation_created

# PORT: pl-transaction.c cmp_updates
"Order two updates by their generation (pl-transaction.c)."
cmp_updates(u1::tr_update, u2::tr_update)::Bool = update_gen(u1) < update_gen(u2)

# PORT: pl-trie.h is_trie_clause
# SYNC: 10.1.21 93a1afc0c
# (in pl-transaction.c at 10.1.20)
# DIVERGES: the database is an argument (`GD->procedures`).
"True when `cl` is a clause that stands for a trie: a clause of `trie_gen_compiled/2,3` (pl-trie.h)."
function is_trie_clause(gd::PL_global_data{T}, cl::Clause{T})::Bool where {T}
    return cl.predicate === gd.procedures_trie_gen_compiled3.definition ||
           cl.predicate === gd.procedures_trie_gen_compiled2.definition
end

# PORT: pl-transaction.c transaction_updates
# DIVERGES: returns the updates, sorted by generation, where upstream fills a `Buffer`; `sort!` is stable where `qsort` is not,
# which no result sees: the generations of the updates are different.
"The updates (asserts and erases) of the transaction, in the order they were made (pl-transaction.c)."
function transaction_updates(
    gd::PL_global_data{T}, ld::PL_local_data{T}
)::Vector{tr_update{T}} where {T}
    b = tr_update{T}[]
    clauses = ld.transaction.clauses
    if clauses !== nothing
        for (cl, lgen) in clauses
            if IS_ASSERT_GEN(lgen)
                if (cl.flags & CL_ERASED) == 0
                    push!(b, tr_update{T}(cl, lgen == GEN_ASSERTA ? :asserta : :assertz))
                end
            elseif !is_trie_clause(gd, cl)
                push!(b, tr_update{T}(cl, :erased))
            end
        end
        sort!(b; lt=cmp_updates)
    end
    return b
end

# PORT: pl-transaction.c announce_updates
"Raise the update events of the listed updates in order; false when a listener raised (pl-transaction.c)."
function announce_updates(
    gd::PL_global_data{T}, ld::PL_local_data{T}, updates::Vector{tr_update{T}}
)::Bool where {T}
    for u in updates
        def = u.clause.predicate
        if !predicate_update_event(gd, ld, def, mk_sym(T, u.update), u.clause, UInt32(0))
            return false
        end
    end
    return true
end


# ── the Prolog connection (TX1b) ────────────────────────────────────────────────────────────────

# PORT: pl-transaction.c setTransactionStart
# SYNC: 11.1.0 0e32701c4
# DIVERGES: the database is an argument; `MEMORY_BARRIER()` is `Threads.atomic_fence()`.
"""
    setTransactionStart(gd, ld)

Set the start generation of the transaction (pl-transaction.c). It pins the global view of its goal: clause GC marks it for every dirty predicate
(see `markPredicatesInEnvironments`). A clause GC that read the global generation before our store became visible may not see the store when it marks.
We therefore store, execute a full barrier and read the global generation again until it is unchanged, which pairs with the barrier clause GC
executes after reading the start generation.
"""
function setTransactionStart(gd::PL_global_data{T}, ld::PL_local_data{T})::Nothing where {T}
    while true
        gen = global_generation(gd)
        ld.transaction.gen_start = gen
        Threads.atomic_fence()                              # MEMORY_BARRIER()
        gen == global_generation(gd) && return nothing
    end
end

# PORT: pl-transaction.c transaction
# DIVERGES: `constraint` and `lock` are 0 for upstream's NULL. The tables'
# trail (`table_trail`: TAB1 TB9) is saved, merged and rolled back where upstream does; when `announce_updates` fails after the
# merge, `tr.table_trail` still names the merged trail, now empty (upstream's names the freed one): the parent's trail rolls
# its answers back. The outermost transaction
# does not set `LD->transaction.flags` (upstream's does not either, pl-transaction.c:620-630): `bulk(true)` there only
# makes the commit announce the updates.
"""
    transaction(gd, ld, goal, constraint, lock, flags) -> Bool

Run `goal` in a transaction (pl-transaction.c): nested inside the running one when there is one, else in a new generation
space. `flags` is `TR_TRANSACTION` (commit when `goal` — and `constraint`, when not 0 — succeed), `TR_SNAPSHOT` (always
discard), with `TR_BULK` (raise the update events when the transaction commits, in generation order).
"""
function transaction(
    gd::PL_global_data{T}, ld::PL_local_data{T}, goal::term_t, constraint::term_t,
    lock::term_t, flags::UInt32
)::Bool where {T}
    tr = ld.transaction
    updates = tr_update{T}[]

    if tr.generation != 0                                   # nested transaction
        parent = tr_stack{T}(
            tr.stack, tr.gen_nest, tr.generation, tr.clauses, tr.predicates, tr.table_trail,
            tr.sources,
            tr.id, tr.flags
        )

        tr.clauses = nothing
        tr.predicates = nothing
        tr.id = goal
        tr.stack = parent
        tr.gen_nest = tr.generation
        tr.flags = flags
        tr.table_trail = nothing
        tr.sources = nothing                                # SYNC: 11.1.4 160ced419
        rc = callProlog(gd, ld, 0, goal, PL_Q_PASS_EXCEPTION)
        if rc && constraint != 0
            rc = callProlog(gd, ld, 0, constraint, PL_Q_PASS_EXCEPTION)
        end
        discard = true                                      # (the `nested_discard:` label)
        if rc && (flags & TR_TRANSACTION) != 0
            discard = false
            tr_ttrail = tr.table_trail                      # a field read twice is not narrowed: bind it first
            if tr_ttrail !== nothing
                parent_ttrail = parent.table_trail
                if parent_ttrail !== nothing
                    merge_tabling_trail(parent_ttrail, tr_ttrail)
                else
                    parent.table_trail = tr_ttrail
                end
            end
            tr_clauses = tr.clauses
            if tr_clauses !== nothing
                parent_clauses = parent.clauses
                if parent_clauses !== nothing
                    if (flags & TR_BULK) != 0
                        updates = transaction_updates(gd, ld)
                        if !announce_updates(gd, ld, updates)
                            discard = true                  # goto nested_discard
                        end
                    end
                    if !discard
                        merge_clause_tables(gd, ld, parent_clauses, tr_clauses)
                        tr_destroy_clause_table(gd, ld, tr_clauses)
                    end
                else
                    parent.clauses = tr_clauses
                end
            end

            # Finishing a local erase above can update the predicate table (SYNC: 11.1.4 34cfa8828). The C's
            # `goto nested_discard` of a refused bulk update passes this by.
            if !discard
                tr_preds = tr.predicates                        # a field read twice is not narrowed: bind it first
                if tr_preds !== nothing
                    parent_preds = parent.predicates
                    if parent_preds !== nothing
                        merge_pred_tables(parent_preds, tr_preds)
                    else
                        parent.predicates = tr_preds
                    end
                end
                merge_sources(parent, tr.sources)           # SYNC: 11.1.4 160ced419
            end
        end
        if discard
            rc = transaction_discard(gd, ld) && rc
            rc = transaction_rollback_tables(ld) && rc
            tr.generation = parent.generation
        end
        tr.gen_nest = parent.gen_nest
        tr.clauses = parent.clauses
        tr.predicates = parent.predicates
        tr.table_trail = parent.table_trail
        tr.sources = parent.sources                         # SYNC: 11.1.4 160ced419
        tr.stack = parent.parent
        tr.id = parent.id
        tr.flags = parent.flags
    else
        tid = gen_t(PL_thread_self(ld))                     # each thread has its own generation space
        mutex::Union{Nothing, pl_mutex{T}} = nothing
        if lock != 0
            mutex = get_mutex(ld, lock, true)
            mutex === nothing && return false
        end
        setTransactionStart(gd, ld)                         # (SYNC: 11.1.0 0e32701c4)
        tr.gen_base = GEN_TRANSACTION_BASE + tid * GEN_TRANSACTION_SIZE
        tr.gen_max = tr.gen_base + GEN_TRANSACTION_SIZE - gen_t(6)
        tr.generation = tr.gen_base
        tr.id = goal
        rc = _transaction_goal(gd, ld, goal, mutex, false)
        if rc && (flags & TR_TRANSACTION) != 0
            locked = false
            if constraint != 0
                if mutex !== nothing                        # TR_LOCK()
                    rc = PL_mutex_lock(ld, mutex)
                    locked = rc
                end
                if rc
                    setTransactionStart(gd, ld)
                    rc = _transaction_goal(gd, ld, constraint, mutex, locked)
                end
            end
            if rc && (flags & TR_BULK) != 0
                updates = transaction_updates(gd, ld)
                rc = announce_updates(gd, ld, updates)
            end
            if rc
                rc = transaction_commit_tables(ld) && transaction_commit(gd, ld)
                locked && PL_mutex_unlock(ld, mutex::pl_mutex{T})
            else
                locked && PL_mutex_unlock(ld, mutex::pl_mutex{T})
                tr.generation = 0                           # avoid recording the rollback
                transaction_discard(gd, ld)
                transaction_rollback_tables(ld)
            end
        else
            tr.generation = 0                               # avoid recording the rollback
            rc = transaction_discard(gd, ld) && rc
            rc = transaction_rollback_tables(ld) && rc
        end
        tr.id = 0
        tr.generation = 0
        finish_sources(gd, ld, false)                       # committed. SYNC: 11.1.4 160ced419
        tr.gen_max = 0
        tr.gen_base = GEN_INFINITE
        tr.gen_start = 0
        tr.flags = 0
        if mutex !== nothing
            put_mutex(ld, mutex)                            # SYNC: 10.1.21 c6b1ae7d6
        end
    end

    return rc
end

# ORIGINAL (S13HOLD5): `callProlog` of the outermost transaction. A Julia error leaves it, which the C has no exit for: the mutex goes back.
"Run `goal`; a Julia error unlocks `mutex` if it is `locked` and gives up the hold on it."
function _transaction_goal(
    gd::PL_global_data{T}, ld::PL_local_data{T}, goal::term_t,
    mutex::M, locked::Bool                                  # M: Nothing or pl_mutex{T}, a type of the later pl-mutex.jl
)::Bool where {T, M}
    try
        return callProlog(gd, ld, 0, goal, PL_Q_PASS_EXCEPTION)
    catch
        if mutex !== nothing
            locked && PL_mutex_unlock(ld, mutex)
            put_mutex(ld, mutex)
        end
        rethrow()
    end
end

# ORIGINAL (S13HOLD5): a Julia error of the goal or of a listener leaves `transaction`, which the C has no exit for. The engine goes on after
# it, so the transaction is rolled back as when its goal raises: else its clauses stay held and every later goal runs inside it.
"`transaction`, rolled back when a Julia error leaves it."
function _run_transaction(
    gd::PL_global_data{T}, ld::PL_local_data{T}, goal::term_t, constraint::term_t,
    lock::term_t, flags::UInt32
)::Bool where {T}
    tr = ld.transaction
    outer = tr.stack
    nested = tr.generation != 0
    try
        return transaction(gd, ld, goal, constraint, lock, flags)
    catch
        _transaction_unwind!(gd, ld, outer, nested)
        rethrow()
    end
end

# ORIGINAL (S13HOLD5): the ends of the two arms of `transaction` after a failed goal. No listener is told of the roll back: one may be what raised.
"Roll back the transaction a Julia error left; `outer` is the stack it was started on, `nested` whether inside another one."
function _transaction_unwind!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, outer::Union{Nothing, tr_stack{T}},
    nested::Bool
)::Nothing where {T}
    trans = ld.transaction
    parent = trans.stack
    if nested
        (parent === nothing || parent === outer) && return nothing  # not entered, or left
        trans.flags |= TR_BULK                                 # no events
        transaction_discard(gd, ld)
        transaction_rollback_tables(ld)
        trans.generation = parent.generation
        trans.gen_nest = parent.gen_nest
        trans.clauses = parent.clauses
        trans.predicates = parent.predicates
        trans.table_trail = parent.table_trail
        trans.sources = parent.sources
        trans.stack = parent.parent
        trans.id = parent.id
        trans.flags = parent.flags
    elseif trans.gen_base != GEN_INFINITE || trans.clauses !== nothing     # entered; a transaction of a listener may have reset gen_base
        trans.flags |= TR_BULK                                 # no events
        trans.generation = 0                                   # avoid recording the rollback
        transaction_discard(gd, ld)
        transaction_rollback_tables(ld)
        trans.id = 0
        trans.gen_max = 0
        trans.gen_base = GEN_INFINITE
        trans.gen_start = 0
        trans.flags = 0
    end
    return nothing
end

# PORT: pl-transaction.c transaction_options
"The options of `\$transaction/2`: `bulk(Bool)` (pl-transaction.c)."
const transaction_options = (PL_option_t(:bulk, OPT_BOOL),)

# PORT: pl-transaction.c $transaction as pl_transaction2_va
# (PRED_IMPL("$transaction", 2, transaction, PL_FA_TRANSPARENT), pl-transaction.c:677-691)
"`'\$transaction'(:Goal, +Options)`: run `Goal` in a transaction, `bulk(true)` raising the events at the commit (pl-transaction.c)."
function pl_transaction2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    flags = TR_TRANSACTION

    vals = PL_scan_options(ld, A2, 0, "transaction_option", transaction_options)
    vals === nothing && return FFALSE
    if vals[1] === true
        flags |= TR_BULK
    end

    return _run_transaction(_query_gd(ld), ld, A1, 0, 0, flags) ? FTRUE : FFALSE
end

# PORT: pl-transaction.c $transaction as pl_transaction3_va
# (PRED_IMPL("$transaction", 3, transaction, PL_FA_TRANSPARENT), pl-transaction.c:692-697)
"`'\$transaction'(:Goal, :Constraint, +Mutex)`: run `Goal` and then `Constraint` in a transaction (pl-transaction.c)."
function pl_transaction3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2

    return _run_transaction(_query_gd(ld), ld, A1, A2, A3, TR_TRANSACTION) ? FTRUE : FFALSE
end

# PORT: pl-transaction.c snapshot as pl_snapshot1_va
# (PRED_IMPL("$snapshot", 1, snapshot, PL_FA_TRANSPARENT), pl-transaction.c:699-704)
"`'\$snapshot'(:Goal)`: run `Goal` in a transaction that is always discarded (pl-transaction.c)."
function pl_snapshot1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0

    return _run_transaction(_query_gd(ld), ld, A1, 0, 0, TR_SNAPSHOT) ? FTRUE : FFALSE
end

# PORT: pl-transaction.c add_update
"Add `action(ClauseRef)` to the open list `tail` (pl-transaction.c)."
function add_update(
    gd::PL_global_data{T}, ld::PL_local_data{T}, cl::Clause{T}, action::Symbol,
    tail::term_t, head::term_t, tmp::term_t
)::Bool where {T}
    return PL_put_clref(gd, ld, tmp, cl) &&
           PL_cons_functor(ld, tmp, _err_functor(ld, action, 1), tmp) &&
           PL_unify_list(ld, tail, head, tail) &&
           PL_unify(ld, head, tmp)
end

# PORT: pl-transaction.c transaction_updates as pl_transaction_updates1_va
# (PRED_IMPL("transaction_updates", 1, transaction_updates, 0), pl-transaction.c:770-796)
"`transaction_updates(-Updates)`: the clause references the running transaction changed, as `asserta/1`, `assertz/1` and `erased/1` terms in order (pl-transaction.c)."
function pl_transaction_updates1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    gd = _query_gd(ld)

    if ld.transaction.generation == 0
        return FFALSE                                       # error?
    end

    if ld.transaction.clauses !== nothing
        tail = PL_copy_term_ref(ld, A1)
        head = PL_new_term_ref(ld)
        tmp = PL_new_term_ref(ld)
        rc = true

        for u in transaction_updates(gd, ld)
            if !add_update(gd, ld, u.clause, u.update, tail, head, tmp)
                rc = false
                break
            end
        end

        return rc && PL_unify_nil(ld, tail) ? FTRUE : FFALSE
    else
        return PL_unify_nil(ld, A1) ? FTRUE : FFALSE
    end
end

# PORT: pl-transaction.c current_transaction as pl_current_transaction1_va
# (PRED_IMPL("current_transaction", 1, current_transaction, PL_FA_NONDETERMINISTIC|PL_FA_TRANSPARENT), pl-transaction.c:707-768)
# DIVERGES: the redo context is the index of a record of `ld.transaction_enums` (`tr_enum`), freed at the last answer, at a failure and at
# `FRG_CUTTED` (upstream's `default: return true` frees nothing: its context is the stack pointer). `Mark(fli_context->mark)` is `Mark(ld)`
# taken before the loop, as no binding is made between that and the first unification.
"`current_transaction(-Goal)`: the goals of the running transactions, the innermost first (pl-transaction.c); a goal qualified with the context module is given unqualified."
function pl_current_transaction1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    gd = _query_gd(ld)
    pool = ld.transaction_enums
    ctl = PL_foreign_control(PL__ctx)
    m0 = if ld.environment_frame != 0                           # Module m0 = contextModule(environment_frame)
        contextModule(gd, ld, ld.environment_frame)
    else
        MODULE_user(gd).index
    end

    k = 0
    stack = nothing
    id0 = 0
    if ctl == FRG_FIRST_CALL
        ld.transaction.id == 0 && return FFALSE                 # if ( !LD->transaction.id ) return false
        id0 = ld.transaction.id
        stack = ld.transaction.stack
    elseif ctl == FRG_REDO
        k = PL_foreign_context_address(PL__ctx)                 # stack = CTX_PTR
        stack = pool.states[k].stack
        id0 = (stack::tr_stack{T}).id
    else
        free_foreign_state!(pool, PL_foreign_context_address(PL__ctx))
        return FTRUE                                            # default: return true
    end

    id = PL_new_term_ref(ld)
    m = Mark(ld)                                                # Mark(fli_context->mark)
    while true
        ok, mm = PL_strip_module(gd, ld, id0, 0, id)
        if !ok
            k != 0 && free_foreign_state!(pool, k)
            return FFALSE
        end
        rc = mm == m0 ? PL_unify(ld, A1, id) : PL_unify(ld, A1, id0)

        if rc
            if stack !== nothing
                if k == 0
                    k = alloc_foreign_state!(pool)
                end
                pool.states[k].stack = stack
                return PL_retry_address(k)                      # ForeignRedoPtr(stack)
            else
                k != 0 && free_foreign_state!(pool, k)
                return FTRUE
            end
        end
        Undo!(ld, m)                                            # Undo(fli_context->mark)

        if stack !== nothing
            id0 = stack.id
            stack = stack.parent
        else
            k != 0 && free_foreign_state!(pool, k)
            return FFALSE
        end
    end
end

# PORT: pl-transaction.c BeginPredDefs as PL_predicates_from_transaction
# DIVERGES: the `O_DEBUG` predicate `pred_generations/1` has no registration (`#ifdef O_DEBUG`, pl-transaction.c:805-837): swipl 10.1.20, the
# oracle, is a release build without it (`existence_error(procedure, pred_generations/1)`), and so is the kernel's registration table.
# `META` is `PL_FA_TRANSPARENT`.
"pl-transaction.c's registration table (`BeginPredDefs(transaction)`): `\$transaction/2,3`, `\$snapshot/1`, `current_transaction/1`, `transaction_updates/1`."
const PL_predicates_from_transaction = (
    PL_extension("\$transaction", 2, pl_transaction2_va, PL_FA_VARARGS | PL_FA_TRANSPARENT),
    PL_extension("\$transaction", 3, pl_transaction3_va, PL_FA_VARARGS | PL_FA_TRANSPARENT),
    PL_extension("\$snapshot", 1, pl_snapshot1_va, PL_FA_VARARGS | PL_FA_TRANSPARENT),
    PL_extension(
        "current_transaction", 1, pl_current_transaction1_va,
        PL_FA_VARARGS | PL_FA_NONDETERMINISTIC | PL_FA_TRANSPARENT
    ),
    PL_extension("transaction_updates", 1, pl_transaction_updates1_va, PL_FA_VARARGS)
)
