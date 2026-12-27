# ORIGINAL: S13TRIECAS — white-box rows for what several threads do to one trie (pl-trie.c at the pin 18168e629eab): the swap that
# publishes and withdraws the compiled clause (:273-291, :5104-5151), the arenas and the interned indirects that hold what upstream
# allocates on the heap, and the counters of a TRIE_CONCURRENT trie (pl-trie.h:222-229). A program cannot show which thread won, so
# the expected values are read from the C text. The race rows need Threads.nthreads() > 1 and are skipped with a message else.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the clause, the arenas and the indirects of a trie: src/pl-trie.jl, src/pl-incl.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TC = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A database and `n` engines on it."
function _tc_world(n::Int=1)
    gd = LK.PL_global_data{_TC}()
    lds = [LK.PL_local_data{_TC}(gd) for _ in 1:n]
    foreach(ld -> ld.GD = gd, lds)
    return gd, lds
end

"The trie key of the integer `k`: no atom, so no reference is counted."
_tc_key(k::Integer)::UInt64 = LK.consInt(Int64(k))

"A trie with one path (the key `k`) and one value, not compiled."
function _tc_one(k::Int; flags::UInt32=UInt32(0))
    tr = LK.trie_create(_TC)
    tr.flags |= flags
    n = LK.insert_child(tr, 1, _tc_key(k))
    tr.nodes[n].value = LK.ATOM_trienode
    tr.nodes[n].flags |= LK.TN_PRIMARY
    tr.value_count = 1
    return tr
end

"The references of the atom of the word `w`, without the mark."
_tc_refs(gd, w) =
    (@atomic LK.fetchAtomArray(gd.atoms, LK.indexAtom(w)).references) &
    ~LK.ATOM_MARKED_REFERENCE

_tc_def(gd) = gd.procedures_trie_gen_compiled2.definition
_tc_nclauses(gd) = Int(_tc_def(gd).impl_clauses.number_of_clauses)

"Run `f(i)` in `ntask` tasks that begin together; their results."
function _tc_race(f::Function, ntask::Int)
    ready = Threads.Atomic{Int}(0)
    tasks = [
        Threads.@spawn begin
            Threads.atomic_add!(ready, 1)
            spins = 0
            while ready[] < ntask && spins < 50_000_000
                spins += 1
            end
            f(i)
        end for i in 1:ntask
    ]
    return fetch.(tasks)
end

"Start `f` in a task while this task holds `lk`; return once the task is done or waits for `lk`."
function _tc_blocked(f::Function, lk::ReentrantLock)
    t = Threads.@spawn f()
    while !istaskdone(t) && isempty(lk.cond_wait)
        yield()
    end
    return t
end

# ---- the compiled clause ------------------------------------------------------------------------------------------------------

@testset "_trie_clause_cref: the kept reference only when it is of the clause the word names" begin
    gd, (ld,) = _tc_world()
    a = _tc_one(1)
    b = _tc_one(2)
    wa = LK.compile_trie(gd, ld, _tc_def(gd), a)
    wb = LK.compile_trie(gd, ld, _tc_def(gd), b)
    @test wa != wb && a.clause == wa && b.clause == wb
    @test LK._trie_clause_cref(gd, a, wa) === a.clause_cref
    kept = a.clause_cref
    a.clause_cref = b.clause_cref                                # another thread's reference: not of the clause of `wa`
    r = LK._trie_clause_cref(gd, a, wa)
    @test r !== nothing && r.clause === LK.clause_of_word(gd, wa) &&
        r.clause === kept.clause
    a.clause_cref = nothing                                      # the winner has not stored it yet
    r = LK._trie_clause_cref(gd, a, wa)
    @test r !== nothing && r.clause === kept.clause
    @test LK._trie_clause_cref(gd, a, LK.word(0)) === nothing
    @test LK._trie_clause_cref(gd, a, LK._atom_word!(ld, lk_sym(_TC, :fail))) === nothing
end

@testset "trie_discard_clause: the clause and one reference go, a second call finds nothing" begin
    gd, (ld,) = _tc_world()
    n0 = _tc_nclauses(gd)
    tr = _tc_one(1)
    w = LK.compile_trie(gd, ld, _tc_def(gd), tr)
    @test _tc_nclauses(gd) == n0 + 1
    LK.PL_register_atom(gd.atoms, w)                             # the test's own: the word stays valid
    refs = _tc_refs(gd, w)
    LK.trie_discard_clause(gd, tr, ld)
    @test tr.clause == 0 && tr.clause_cref === nothing
    @test _tc_nclauses(gd) == n0 && _tc_refs(gd, w) == refs - 1
    LK.trie_discard_clause(gd, tr, ld)
    @test _tc_nclauses(gd) == n0 && _tc_refs(gd, w) == refs - 1
end

# ---- the arena ----------------------------------------------------------------------------------------------------------------

@testset "trie_arena: push!, setindex!, resize! and empty!" begin
    a = LK.trie_arena{Vector{Int}}()
    @test isempty(a) && isempty(@atomic a.storage)
    @test_throws BoundsError a[1]
    xs = [[i] for i in 1:9]
    for (i, x) in enumerate(xs)
        @test push!(a, x) === a
        @test length(a) == i && a[i] === x
    end
    @test all(i -> a[i] === xs[i], 1:9)                          # growing kept every entry
    @test length(@atomic a.storage) == 16                        # 4, 8, 16
    @test_throws BoundsError a[10]                               # a place of the storage above the count
    @test_throws BoundsError (a[10] = [0])
    @test_throws BoundsError a[0]
    held = @atomic a.storage
    y = [77]
    a[3] = y
    @test a[3] === y && held[3] === y                            # no new storage for a store
    @test resize!(a, 2) === a && length(a) == 2 && a[2] === xs[2]
    @test length(@atomic a.storage) == 2 && held[9] === xs[9]    # a reader's storage is not cut under it
    @test_throws ArgumentError resize!(a, 3)
    push!(a, y)
    @test length(a) == 3 && a[3] === y && a[1] === xs[1]
    @test isempty(empty!(a))
end

@testset "a copy of a trie: arenas, indirects and the mutex are its own" begin
    a = LK.trie_arena{Vector{Int}}()
    foreach(i -> push!(a, [i]), 1:5)                             # places 6 to 8 of the storage are not assigned
    c = deepcopy(a)
    @test length(c) == 5 && c == a && c[1] !== a[1]
    push!(c, [6])
    @test length(a) == 5 && length(c) == 6 && c[6] == [6]
    tr = LK.trie_create(_TC)
    ids = [LK.insert_child(tr, 1, _tc_key(k)) for k in 1:5]
    h = LK.trie_intern_indirect(tr, lk_gnd(_TC, 3.5), true)
    t2 = deepcopy(tr)
    @test length(t2.nodes) == 6 && [LK.get_child(t2, 1, _tc_key(k)) for k in 1:5] == ids
    @test t2.nodes[ids[1]] !== tr.nodes[ids[1]]
    @test t2.indirects.mutex !== tr.indirects.mutex
    @test LK.trie_intern_indirect(t2, lk_gnd(_TC, 3.5), false) == h
    LK.trie_intern_indirect(t2, lk_gnd(_TC, 4.5), true)
    @test length(t2.indirects.values) == 2 && length(tr.indirects.values) == 1
end

@testset "lock_arena: only a TRIE_CONCURRENT trie, the lock of its table, free after every use" begin
    gd, (ld,) = _tc_world()
    @test LK.lock_arena(LK.trie_create(_TC)) === nothing
    tr = LK.trie_create(_TC)
    tr.flags |= LK.TRIE_CONCURRENT
    m = LK.lock_arena(tr)
    @test m === tr.registry.lock && islocked(m)
    LK.unlock_children(m)
    @test !islocked(m)
    ids = [LK.insert_child(tr, 1, _tc_key(k), ld) for k in 1:20]
    @test !islocked(m) && length(tr.lingering) == 4              # the blocks of 2, 4, 8 and 16 entries were replaced
    LK.free_lingering_blocks(tr)
    @test !islocked(m) && isempty(tr.lingering) && length(tr.free_blocks) == 4
    @test [LK.get_child(tr, 1, _tc_key(k)) for k in 1:20] == ids
    LK.trie_intern_indirect(tr, lk_gnd(_TC, 3.5), true)
    @test !islocked(m) && !islocked(tr.indirects.mutex)
    LK.trie_empty(gd, tr, ld)
    @test !islocked(m) && length(tr.nodes) == 1 && isempty(tr.blocks) &&
        isempty(tr.free_blocks)
end

@testset "erase_value!: the slot of a record is emptied once and used again" begin
    gd, (ld,) = _tc_world()
    LK.PL_open_foreign_frame(ld)
    tr = LK.trie_create(_TC)
    t = LK.PL_new_term_ref(ld)
    w1 = LK.new_record_value!(tr, LK.PL_record(ld, t))
    w2 = LK.new_record_value!(tr, LK.PL_record(ld, t))
    @test (w1, w2) == (LK.word(1) << 2, LK.word(2) << 2)
    LK.erase_value!(gd, tr, w1)
    @test tr.records[1] === nothing && tr.free_records == [1]
    LK.erase_value!(gd, tr, w1)                                  # an empty slot: nothing to erase
    @test tr.free_records == [1]
    @test LK.new_record_value!(tr, LK.PL_record(ld, t)) == w1 && isempty(tr.free_records)
end

# ---- the counters -------------------------------------------------------------------------------------------------------------

@testset "TRIE_COUNT_INC, TRIE_COUNT_DEC: each counter alone, with and without TRIE_CONCURRENT" begin
    for flags in (UInt32(0), LK.TRIE_CONCURRENT)
        tr = LK.trie_create(_TC)
        tr.flags |= flags
        LK.TRIE_COUNT_INC(tr, Val(:node_count))
        LK.TRIE_COUNT_INC(tr, Val(:node_count))
        @test (tr.node_count, tr.value_count) == (3, 0)
        LK.TRIE_COUNT_INC(tr, Val(:value_count))
        @test (tr.node_count, tr.value_count) == (3, 1)
        LK.TRIE_COUNT_DEC(tr, Val(:node_count))
        @test (tr.node_count, tr.value_count) == (2, 1)
        LK.TRIE_COUNT_DEC(tr, Val(:value_count))
        @test (tr.node_count, tr.value_count) == (2, 0)
    end
end

# ---- another thread comes first -------------------------------------------------------------------------------------------------
# The lock a writer needs is held here, so its task stops between its first read and its write, every time.

@testset "compile_trie: a clause published meanwhile wins, the own clause is retracted" begin
    gd, lds = _tc_world(2)
    gd.thread_enabled = true                                     # PL_LOCK is a no-op otherwise
    n0 = _tc_nclauses(gd)
    tr = _tc_one(1)
    winner = LK._atom_word!(lds[1], lk_sym(_TC, :fail))
    LK.PL_LOCK(gd, LK.L_PREDICATE)                               # `assertDefinition!` takes it
    t = _tc_blocked(
        () -> LK.compile_trie(gd, lds[2], _tc_def(gd), tr),
        gd.mutexes[LK.L_PREDICATE + 1].mutex
    )
    waited = !istaskdone(t)
    tr.clause = winner
    LK.PL_UNLOCK(gd, LK.L_PREDICATE)
    @test waited
    @test fetch(t) == winner && tr.clause == winner && tr.clause_cref === nothing
    @test _tc_nclauses(gd) == n0
end

@testset "trie_intern_indirect: a table made meanwhile is the one used" begin
    tr = LK.trie_create(_TC)
    tr.flags |= LK.TRIE_CONCURRENT
    m = tr.registry.lock
    lock(m)
    t = _tc_blocked(() -> LK.trie_intern_indirect(tr, lk_gnd(_TC, 3.5), true), m)
    waited = !istaskdone(t)
    tab = LK.new_indirect_table(_TC)
    h = LK.intern_indirect(tab, lk_gnd(_TC, 4.5), true)
    tr.indirects = tab
    unlock(m)
    @test waited
    @test fetch(t) != h && tr.indirects === tab && length(tab.values) == 2
end

@testset "new_node_slot!: waits for the lock of the arenas of a TRIE_CONCURRENT trie" begin
    tr = LK.trie_create(_TC)
    tr.flags |= LK.TRIE_CONCURRENT
    m = tr.registry.lock
    lock(m)
    t = _tc_blocked(() -> LK.new_node_slot!(tr, tr.nodes[1]), m)
    waited = !istaskdone(t)
    len = length(tr.nodes)
    unlock(m)
    @test waited && len == 1
    @test fetch(t) == 2 && length(tr.nodes) == 2 && !islocked(m)
end

# ---- races --------------------------------------------------------------------------------------------------------------------

@testset "races on one TRIE_CONCURRENT trie" begin
    if Threads.nthreads() == 1
        @info "S13TRIECAS race rows skipped: Threads.nthreads() == 1, the tasks would not run in parallel"
        @test_skip false
    else
        ntask = max(4, Threads.nthreads())

        # the counters: no addition is lost
        tr = LK.trie_create(_TC)
        tr.flags |= LK.TRIE_CONCURRENT
        _tc_race(ntask) do _
            for _ in 1:20_000
                LK.TRIE_COUNT_INC(tr, Val(:value_count))
            end
        end
        @test tr.value_count == ntask * 20_000

        # inserts under different nodes, so under different stripes: they meet in the arenas only
        gd, lds = _tc_world(ntask)
        tr = LK.trie_create(_TC)
        tr.flags |= LK.TRIE_CONCURRENT
        tops = [LK.insert_child(tr, 1, _tc_key(i), lds[1]) for i in 1:ntask]
        K = 1000
        ids = _tc_race(ntask) do i
            [LK.insert_child(tr, tops[i], _tc_key(10_000 * i + k), lds[i]) for k in 1:K]
        end
        all_ids = reduce(vcat, ids)
        @test length(unique(all_ids)) == ntask * K               # no slot was given twice
        @test tr.node_count == length(tr.nodes) == 1 + ntask + ntask * K
        @test all(1:ntask) do i
            all(1:K) do k
                key = _tc_key(10_000 * i + k)
                n = LK.get_child(tr, tops[i], key)
                n == ids[i][k] && tr.nodes[n].key == key && tr.nodes[n].parent == tops[i]
            end
        end
        @test !islocked(tr.registry.lock) && !any(islocked, gd.tries_stripes.locks)

        # a reader without a lock while the same node gets children: a child it finds has its key
        top = LK.insert_child(tr, 1, _tc_key(99), lds[1])
        good = _tc_race(ntask) do i
            if i == 1
                foreach(k -> LK.insert_child(tr, top, _tc_key(k), lds[1]), 1:K)
                return true
            end
            ok = true
            for _ in 1:20, k in 1:K
                n = LK.get_child(tr, top, _tc_key(k))
                ok &= n == 0 || (tr.nodes[n].key == _tc_key(k) && tr.nodes[n].parent == top)
            end
            return ok
        end
        @test all(good)

        # interning: one table, one handle for equal values
        for _ in 1:20
            tr = LK.trie_create(_TC)
            tr.flags |= LK.TRIE_CONCURRENT
            hs = _tc_race(ntask) do _
                [LK.trie_intern_indirect(tr, lk_gnd(_TC, k + 0.5), true) for k in 1:50]
            end
            @test all(==(hs[1]), hs) && length(tr.indirects.values) == 50
        end

        # compile_trie: every thread gets the word of the one clause that is published
        n0 = _tc_nclauses(gd)
        for r in 1:20
            tr = _tc_one(r; flags=LK.TRIE_CONCURRENT)
            ws = _tc_race(i -> LK.compile_trie(gd, lds[i], _tc_def(gd), tr), ntask)
            @test all(==(tr.clause), ws) && tr.clause != 0
            @test _tc_nclauses(gd) == n0 + 1                     # the clauses of the others were retracted
            cref = LK._trie_clause_cref(gd, tr, tr.clause)
            @test cref !== nothing && cref.clause === LK.clause_of_word(gd, tr.clause)
            # trie_discard_clause: one thread retracts it, one reference goes
            w = tr.clause
            LK.PL_register_atom(gd.atoms, w)
            refs = _tc_refs(gd, w)
            _tc_race(i -> LK.trie_discard_clause(gd, tr, lds[i]), ntask)
            @test tr.clause == 0 && _tc_nclauses(gd) == n0 && _tc_refs(gd, w) == refs - 1
            LK.PL_unregister_atom(gd.atoms, w)
        end
    end
end
