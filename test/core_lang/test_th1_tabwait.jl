# ORIGINAL: TH1's thread test of the tabling wait (audit D-1445 item 2) — pl-tabling.c `wait_for_table_to_complete` (:12205-12225 at swipl-devel 18168e629eab) and pl-thread.h `cv_wait` (:379), with the lock `GD->tabling.mutex` of the condition `GD->tabling.cvar`; no swipl-devel test counterpart.
# test/core_lang/test_th1_tabwait.jl — several waiters on ONE shared-table condition.
#   * The C: the caller holds `LOCK_SHARED_TABLE()` (`GD->tabling.mutex`); `wait_for_table_to_complete` loops `cv_wait(&GD->tabling.cvar,
#     &GD->tabling.mutex.mutex)` until `atrie->tid == 0`; the owner of the table clears `tid` and `cv_broadcast`s under the same mutex.
#   * The Julia (src/pl-tabling.jl `wait_for_table_to_complete`, src/pl-thread.jl `cv_wait` -> `cv_timedwait`): mutex and condition are ONE
#     `Threads.Condition`, `gd.tabling_cvar`; `lock(gd.tabling_cvar)` is `LOCK_SHARED_TABLE`; `cv_timedwait` waits on it with a `Timer` whose
#     callback takes the same lock (`lock(cond)`, src/pl-thread.jl:1142-1147 of this branch), sets `fired` and wakes every waiter: the 0.25 s slice
#     of the C's `pthread_cond_timedwait`. There is no `lock` call inside `wait_for_table_to_complete`: its caller holds the lock.
#   * Model: Julia Threads. Every waiter is a `Threads.@spawn` task with its own engine (`PL_local_data`) over ONE database, which the scheduler
#     spreads over the daemon's threads (tools/warm.sh and tools/run_tests.sh start Julia with `--threads=4`, `JULIA_TEST_THREADS`). Skipped with
#     a stated reason when `Threads.nthreads() == 1`.
#   * Rows (the numbers are hand-written: N waiters, N returns): th01 the owner clears `tid` and broadcasts under the lock: every one of the N
#     waiters returns true with `tid == 0` seen; th02 the owner clears `tid` under the lock and does NOT broadcast: every waiter still returns,
#     woken by the slice end of `cv_timedwait` (the Timer callback, which needs `lock(cond)`): the do-while of pl-tabling.c:12209-12222 re-reads
#     `tid` after each slice.
#   * Determinism: no timing assertion. A waiter enters the wait holding the lock, so the owner can take the lock only when every waiter that
#     has counted itself in is waiting; the owner's wait for the count is a bounded loop (at most 1000 iterations of `sleep(0.01)`); the verdict
#     is "all N waiters returned within the deadline" (`timedwait` of 30 s, a bound, never a sleep).
#   * WHAT KILLS A MUTANT. Only th02 depends on the lock call of the Timer callback: dropping it makes `notify` run without the lock (a
#     ConcurrencyViolationError in the Timer's task), so no slice wakes a waiter and no waiter returns: th02 fails on its deadline (mutant row
#     TABWAIT1-TH1a in tools/mutants/TABWAIT1.py). th01 does not depend on the slice, and a missed wake-up of one waiter is repaired by the next
#     slice in the C as well, so no mutant of `cv_broadcast`/`notify(...; all=true)` is claimed killable: those stay "no thread test".
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only, TH1); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — the wait reads the trie record and the global data only; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TH = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh database and one empty trie owned by thread 2 (as test_tabwait1.jl's `_tw_state`)."
function _th_state()
    gd = LK.PL_global_data{_TH}()
    a = LK.trie_create(_TH)
    a.tid = 2
    return gd, a
end

"""
Run `nwait` waiter tasks on `a` and one owner action; the number of waiters that returned `true` with the owner's flag seen, or -1 if the deadline
passed first (the tasks are left parked). `broadcast` says whether the owner wakes the waiters.
"""
function _th_run(nwait::Int, broadcast::Bool)::Int
    gd, a = _th_state()
    cv = gd.tabling_cvar
    entered = Threads.Atomic{Int}(0)
    released = Threads.Atomic{Bool}(false)
    lds = [LK.PL_local_data{_TH}(gd) for _ in 1:nwait]        # the engines are made here, one thread: only the waits run in tasks
    tasks = [
        Threads.@spawn begin
            ld = lds[i]
            lock(cv)                                         # LOCK_SHARED_TABLE()
            try
                Threads.atomic_add!(entered, 1)              # counted in while the lock is held: the owner gets the lock only once we wait
                ok = LK.wait_for_table_to_complete(ld, a)
                ok === true && a.tid == 0 && released[]
            finally
                unlock(cv)
            end
        end for i in 1:nwait
    ]
    # the owner: wait (bounded) until every waiter has counted itself in
    n = 0
    while entered[] < nwait && n < 1000
        sleep(0.01)
        n += 1
    end
    entered[] == nwait || return -1
    lock(cv)
    try
        a.tid = 0                                            # the owner of the table is done with it
        released[] = true
        broadcast && notify(cv; all=true)                  # cv_broadcast(&GD->tabling.cvar)
    finally
        unlock(cv)
    end
    timedwait(() -> all(istaskdone, tasks), 30.0) === :ok || return -1
    return count(fetch, tasks)
end

@testset "TH1 tabwait: N waiters on one shared-table condition all return when the owner is done (pl-tabling.c:12205-12225, pl-thread.h:379)" begin
    if Threads.nthreads() == 1
        @info "TH1 test_th1_tabwait.jl skipped: Threads.nthreads() == 1, the waiters would not run in parallel"
        @test_skip false
    else
        nwait = 3
        # th01: the owner clears tid and broadcasts: all N waiters return true
        @test _th_run(nwait, true) == nwait
        # th02: the owner clears tid and does not broadcast: the slice end of cv_timedwait (its Timer callback takes the lock) wakes every waiter
        @test _th_run(nwait, false) == nwait
        # must-fail variant: the count is the number of waiters, not a constant
        @test _th_run(1, true) != nwait
    end
end
