# ORIGINAL: the thread test of the IDG set stripe lock (TH1 wrote its concurrent part, IDG1 the lock and the rows below) — pl-idgset.c `lock_set`, `unlock_set`
# (pl-idgset.c:79-97 at swipl-devel 18168e629eab, the `#ifdef O_PLMT` branch); no swipl-devel test counterpart.
# test/core_lang/test_th1_idgset.jl — the write lock of an edge set.
#   * The C (O_PLMT, the build the pin has on Linux): `idg_set_add` (pl-idgset.c:270-326), `idg_set_delete` (:331-359) and `idg_set_clear` (:426-430, the
#     detach only) take `simpleMutex *m = lock_set(set, lingering)` and release it with `unlock_set(m)`; `lock_set` hashes the address of the set to one of the
#     256 stripe mutexes `GD->tries.stripes[h >> 56]` and locks it when `lingering` is not NULL, and returns NULL (no lock) when it is NULL (:80-91, :94-96).
#   * The Julia (IDG1): `lock_set(ld, set, lingering)` (src/pl-idgset.jl:42) locks `gd.tries_stripes.locks[...]`, the three functions call it and `unlock_set`.
#   * Rows that need no second thread of the process (a stripe held by the main task, a spawned task blocked on it): a task that calls `idg_set_add`,
#     `idg_set_delete` or `idg_set_clear` with a non-NULL `lingering` on a set whose stripe is held does NOT finish until the stripe is released; with `lingering`
#     NULL, or with a set of ANOTHER stripe, it finishes at once. A correct build never fails these rows; a build that drops the lock call completes the call within the 0.3 s
#     window (a kill that is certain unless that task is starved for 0.3 s: "likely"); the rows with a stripe that must NOT block are bounded by 30 s and
#     fail on a blocked task.
#   * Model of the race rows: Julia Threads. `Threads.@spawn` tasks, which the scheduler spreads over the daemon's threads (tools/warm.sh and tools/run_tests.sh
#     start Julia with `--threads=4`, `JULIA_TEST_THREADS`); a start barrier with a bounded spin makes the calls overlap. Skipped (`@info`, `@test_skip`) when
#     `Threads.nthreads() == 1`. The race rows only evidence the lock "likely" (a lost update may run clean by luck): the held-stripe rows are the kill rows.
#   * The expected values are hand-written from the C: the index formula of :82-83, 256 stripes (:85), the counts N*K and N*K/2.
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — the IDG nodes are built on the trie layer, which is built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TH = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _THN = LK.idg_node{_TH}

"A fresh complete answer trie with its IDG node (`idg_new`, as test_tabling_idg_swipl.jl's `_ti_node`)."
function _th_node(ld)
    tr = LK.trie_create(_TH)
    tr.flags |= LK.TRIE_COMPLETE
    n = LK.idg_new(ld, tr)::_THN
    tr.IDG = n
    return n
end

"The live entries of an edge set, in enumeration order (`idg_set_enum_init`, `idg_set_next`)."
function _th_live(set)::Vector{_THN}
    out = _THN[]
    e = LK.idg_set_enum_init(set)
    while (p = LK.idg_set_next(e)) !== nothing
        push!(out, p)
    end
    return out
end

"The index of the stripe of `set` (pl-idgset.c:82-83: `h = (uint64_t)set * 0x9e3779b97f4a7c15ULL; stripes[h >> (64-8)]`), 1-based."
_th_stripe_index(set) = Int(((objectid(set) % UInt64) * 0x9e3779b97f4a7c15) >> 56) + 1

"Run `f()` in a task while the main task holds `m`; (what `f` answered, whether the task was still unfinished after 0.3 s, what `during()` answered while it was held)."
function _th_hold(f, m, during=() -> nothing)
    lock(m)
    local t, blocked, seen
    try
        started = Threads.Atomic{Int}(0)
        t = Threads.@spawn begin
            started[] = 1
            f()
        end
        @test timedwait(() -> started[] == 1, 30.0; pollint=0.005) === :ok
        blocked = timedwait(() -> istaskdone(t), 0.3; pollint=0.005) === :timed_out
        seen = during()
    finally
        unlock(m)
    end
    @test timedwait(() -> istaskdone(t), 30.0; pollint=0.005) === :ok
    return (istaskdone(t) ? fetch(t) : nothing), blocked, seen
end

@testset "IDG1 lock_set: the stripe of the set, from TRIE_STRIPES == 256 locks of the database (pl-idgset.c:80-91)" begin
    gd = LK.PL_global_data{_TH}()
    ld = LK.PL_local_data{_TH}(gd)
    locks = gd.tries_stripes.locks
    @test length(locks) == 256                                   # :85 static_assertion(TRIE_STRIPES == 256)
    @test length(unique(objectid.(locks))) == 256                # 256 mutexes, not one shared
    @test !any(islocked, locks)                                  # initTries: simpleMutexInit
    owner = _th_node(ld)
    seen = Set{Int}()
    for _ in 1:48                                                # several sets: the index follows the address hash, not a constant
        set = LK.idg_set{_THN}()
        @test LK.lock_set(ld, set, nothing) === nothing          # :90 `return NULL` for a NULL lingering
        @test !any(islocked, locks)
        m = LK.lock_set(ld, set, owner)                          # :82-88
        @test m === locks[_th_stripe_index(set)]
        @test islocked(m) && count(islocked, locks) == 1         # one stripe, held
        @test LK.unlock_set(m) === nothing                       # :94-96
        @test !islocked(m)
        push!(seen, _th_stripe_index(set))
    end
    @test length(seen) > 1                                       # the sets did not all hash to one stripe
    gd2 = LK.PL_global_data{_TH}()
    @test !any(i -> gd2.tries_stripes.locks[i] === locks[i], 1:256)   # a second database has its own mutexes
    @test LK.unlock_set(nothing) === nothing                     # :94-96 `if ( m )`
end

@testset "IDG1: idg_set_add, idg_set_delete, idg_set_clear release the stripe on every path (pl-idgset.c:323, :356, :430)" begin
    gd = LK.PL_global_data{_TH}()
    ld = LK.PL_local_data{_TH}(gd)
    locks = gd.tries_stripes.locks
    owner = _th_node(ld)
    ns = [_th_node(ld) for _ in 1:6]
    set = LK.idg_set{_THN}()
    for i in 1:6                                                 # single, then a block of 4, then the grow to 8
        @test LK.idg_set_add(ld, set, ns[i], owner, nothing) == 1
        @test !any(islocked, locks)
    end
    @test LK.idg_set_add(ld, set, ns[3], owner, nothing) == 0   # :296-298 already in the set: still released
    @test !any(islocked, locks)
    @test LK.idg_set_delete(ld, set, ns[2], owner, nothing)
    @test !LK.idg_set_delete(ld, set, ns[2], owner, nothing)    # not a member any more: still released
    @test !any(islocked, locks)
    got = _THN[]
    LK.idg_set_clear(
        ld,
        set,
        (p, ctx) -> (push!(ctx, p); @test !any(islocked, locks)),
        got,
        owner,
        nothing
    )
    @test length(got) == 5 && !any(islocked, locks)             # :426-430: the stripe is free before func runs
    @test Set(objectid.(got)) == Set(objectid.(ns[[1, 3, 4, 5, 6]]))
    # a full pool: the second distinct add needs a block, answers -1 (:310-314) and releases the stripe
    small = LK.new_alloc_pool("table_space", 0)
    set2 = LK.idg_set{_THN}()
    @test LK.idg_set_add(ld, set2, ns[1], owner, small) == 1
    @test LK.idg_set_add(ld, set2, ns[2], owner, small) == -1
    @test !any(islocked, locks)
end

@testset "IDG1: a held stripe blocks the writers of its sets (pl-idgset.c:273 lock_set; :331-334; :426)" begin
    gd = LK.PL_global_data{_TH}()
    ld = LK.PL_local_data{_TH}(gd)
    locks = gd.tries_stripes.locks
    owner = _th_node(ld)
    a, b = _th_node(ld), _th_node(ld)

    # idg_set_add with a non-NULL lingering waits for the stripe
    set = LK.idg_set{_THN}()
    m = locks[_th_stripe_index(set)]
    r, blocked, size_during = _th_hold(
        () -> LK.idg_set_add(ld, set, a, owner, nothing), m, () -> LK.idg_set_size(set)
    )
    @test blocked                                                # the call cannot finish while the stripe is held
    @test size_during == 0                                       # and has not written
    @test r == 1 && LK.idg_set_size(set) == 1 && LK.idg_set_contains(set, a)

    # idg_set_delete waits for the stripe; the entry is still there while it waits
    LK.idg_set_add(ld, set, b, nothing, nothing)                 # NULL lingering: no lock, so this one does not wait
    @test LK.idg_set_size(set) == 2
    r, blocked, contained = _th_hold(
        () -> LK.idg_set_delete(ld, set, a, owner, nothing),
        m,
        () -> LK.idg_set_contains(set, a)
    )
    @test blocked
    @test contained == true
    @test r == true && !LK.idg_set_contains(set, a) && LK.idg_set_size(set) == 1

    # idg_set_clear detaches under the stripe: it waits, nothing is called, the set is not yet empty
    called = Int[]
    r, blocked, size_during = _th_hold(
        () -> LK.idg_set_clear(ld, set, (p, ctx) -> push!(ctx, 1), called, owner, nothing),
        m, () -> (LK.idg_set_size(set), length(called))
    )
    @test blocked
    @test size_during == (1, 0)
    @test called == [1] && LK.idg_set_size(set) == 0

    # lingering NULL: no stripe is taken, so a held stripe does not stop the call (:90)
    r, blocked, _ = _th_hold(() -> LK.idg_set_add(ld, set, a, nothing, nothing), m)
    @test !blocked && r == 1
    r, blocked, _ = _th_hold(() -> LK.idg_set_delete(ld, set, a, nothing, nothing), m)
    @test !blocked && r == true

    # a set of ANOTHER stripe is not stopped by the held one
    other = LK.idg_set{_THN}()
    for _ in 1:256
        _th_stripe_index(other) != _th_stripe_index(set) && break
        other = LK.idg_set{_THN}()
    end
    @test _th_stripe_index(other) != _th_stripe_index(set)
    r, blocked, _ = _th_hold(() -> LK.idg_set_add(ld, other, a, owner, nothing), m)
    @test !blocked && r == 1
    @test !any(islocked, locks)
end

@testset "TH1 idgset: concurrent idg_set_add / idg_set_delete on one set keep every update (pl-idgset.c:270-359 under lock_set :80-91)" begin
    if Threads.nthreads() == 1
        @info "TH1 test_th1_idgset.jl skipped: Threads.nthreads() == 1, the tasks would not run in parallel"
        @test_skip false
    else
        gd = LK.PL_global_data{_TH}()
        ld = LK.PL_local_data{_TH}(gd)
        ntask = max(4, Threads.nthreads())
        K = 64                                              # nodes per task: even, so half of each slice is odd-positioned
        nodes = [_th_node(ld) for _ in 1:(ntask * K)]
        owner = _th_node(ld)                                # the `lingering` argument: non-NULL, so the C takes the stripe mutex
        set = LK.idg_set{_THN}()
        @test LK.idg_set_size(set) == 0 && owner.lingering === nothing
        ready = Threads.Atomic{Int}(0)
        # a start barrier with a bounded spin: the tasks begin together, so their calls overlap
        function barrier()
            Threads.atomic_add!(ready, 1)
            spins = 0
            while ready[] < ntask && spins < 50_000_000
                spins += 1
            end
            return nothing
        end

        # row 1: N tasks add K distinct nodes each
        adds = fetch.(
            [
            Threads.@spawn begin
                barrier()
                c = 0
                for k in 1:K
                    r = LK.idg_set_add(ld, set, nodes[(i - 1) * K + k], owner, nothing)
                    r == 1 && (c += 1)
                end
                c
            end for i in 1:ntask
        ]
        )
        @test adds == fill(K, ntask)                        # every add of a node not yet in the set answers 1 (pl-idgset.c:325 `return added`)
        @test LK.idg_set_size(set) == ntask * K             # no lost insert
        @test all(n -> LK.idg_set_contains(set, n), nodes)
        live = _th_live(set)
        @test length(live) == ntask * K
        @test Set(objectid.(live)) == Set(objectid.(nodes)) # exactly the nodes added, each once
        # must-fail variant: the owner node was never added
        @test !LK.idg_set_contains(set, owner)

        # row 2: the same tasks delete the odd-positioned nodes of their own slice
        ready[] = 0
        dels = fetch.(
            [
            Threads.@spawn begin
                barrier()
                c = 0
                for k in 2:2:K
                    LK.idg_set_delete(ld, set, nodes[(i - 1) * K + k], owner, nothing) &&
                        (c += 1)
                end
                c
            end for i in 1:ntask
        ]
        )
        @test dels == fill(K ÷ 2, ntask)                    # pl-idgset.c:331 `deleted` is true for a member
        @test LK.idg_set_size(set) == ntask * K ÷ 2
        evens = [nodes[(i - 1) * K + k] for i in 1:ntask for k in 1:2:K]
        odds = [nodes[(i - 1) * K + k] for i in 1:ntask for k in 2:2:K]
        @test all(n -> LK.idg_set_contains(set, n), evens)
        @test !any(n -> LK.idg_set_contains(set, n), odds)
        live2 = _th_live(set)
        @test length(live2) == ntask * K ÷ 2
        @test Set(objectid.(live2)) == Set(objectid.(evens))
    end
end
