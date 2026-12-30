# ORIGINAL: LK-ONLY — the critical count and the thread alert of THR-T1; the expected values are written by hand from swipl-devel 18168e62's pl-setup.c, pl-inline.h, pl-thread.c and pl-thread.h (each testset names its lines): `LD->critical` and `LD->thread.alert` are fields of the local data that no Prolog goal reads, so swipl cannot be queried for them.
# allow-new-artifact: THR-T1, the test of the critical count and alertThread (design evidence/THREADS-SCOPE/core_design.md rows R7, R8)
# test/core_lang/test_thr_t1_class_a_swipl.jl — what THR-T1 added, checked on the code (pin 18168e62):
#   * THE FIELDS: a new local data has `critical` 0, `thread_alert_type` 0, no alert condition, no queued thread signal (pl-setup.c:109);
#   * `is_signalled_unblocked` (pl-inline.h:625-634): a pending signal and a zero critical count, the four combinations;
#   * `startCritical` / `endCritical` (pl-setup.c:1313-1325): the count nests; endCritical gives false only when the count reaches 0 with
#     `alerted` set and an exception pending, and true on every other combination;
#   * `handleSignals` (pl-setup.c:1239-1246): while `critical` is non-zero it returns 0 and leaves the pending bit; at 0 it serves the signal;
#   * `alertThread` (pl-thread.c:1831-1893): -1 when the thread waits on nothing; 1 and the waiter wakes for ALERT_QUEUE_RD, ALERT_QUEUE_WR and ALERT_LOCK_CV;
#     L_ALERT is free afterwards and is free while the broadcast waits for the condition's lock (the broadcast follows the unlock).
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-setup.jl, src/pl-thread.jl, src/pl-inline.jl, src/pl-global.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# a database with an engine whose `GD` is set, threads enabled (as test/thread/test_th1b_locks.jl)
function _gd_ld()
    gd = LK.PL_global_data{_P}()
    ld = LK.PL_local_data{_P}(gd)
    ld.GD = gd
    gd.thread_enabled = true
    return gd, ld
end

# wait for `t` at most 10 s; true when it finished
_done_in_time(t::Task) = timedwait(() -> istaskdone(t), 10.0) === :ok

@testset "THR-T1 r01: the new fields of a fresh local data (pl-setup.c:109, pl-thread.c:3624-3630)" begin
    _, ld = _gd_ld()
    @test ld.critical == 0
    @test ld.thread_alert_type == 0
    @test ld.thread_alert_cond === nothing
    @test ld.thread_sig_head === nothing
    @test ld.thread_sig_tail === nothing
    @test LK.ALERT_QUEUE_RD == 1 && LK.ALERT_QUEUE_WR == 2          # pl-thread.h:212-213
    @test LK.ALERT_LOCK_CV == 3                                     # pl-thread.h:215 (STDC_CV_ALERT)
end

@testset "THR-T1 r02: is_signalled_unblocked (pl-inline.h:625-634)" begin
    _, ld = _gd_ld()
    # nothing pending: false at any critical count
    @test !LK.is_signalled_unblocked(ld)
    ld.critical = 1
    @test !LK.is_signalled_unblocked(ld)
    ld.critical = 0
    # pending, not critical: true
    @test LK.raiseSignal(ld, LK.SIG_GC)
    @test LK.is_signalled(ld) && LK.is_signalled_unblocked(ld)
    # pending, critical: false
    ld.critical = 1
    @test LK.is_signalled(ld) && !LK.is_signalled_unblocked(ld)
    ld.critical = 2
    @test !LK.is_signalled_unblocked(ld)
    ld.critical = 0
    @test LK.is_signalled_unblocked(ld)
    @test LK.clearGcSignal!(ld, LK.SIG_GC)
    @test !LK.is_signalled_unblocked(ld)
end

@testset "THR-T1 r03: startCritical and endCritical (pl-setup.c:1313-1325)" begin
    _, ld = _gd_ld()
    LK.startCritical(ld)
    @test ld.critical == 1
    LK.startCritical(ld)
    @test ld.critical == 2
    @test LK.endCritical(ld)                                        # 2 -> 1: still critical, true
    @test ld.critical == 1
    @test LK.endCritical(ld)                                        # 1 -> 0, nothing alerted: true
    @test ld.critical == 0
    # the truth table at the transition to 0: false only with `alerted` and an exception_term
    for (alerted, exc, want) in (
        (Int32(0), 0, true), (Int32(0), 7, true), (LK.ALERT_SIGNAL, 0, true),
        (LK.ALERT_SIGNAL, 7, false)
    )
        @atomic ld.alerted = alerted
        ld.exception_term = exc
        LK.startCritical(ld)
        @test LK.endCritical(ld) == want
        @test ld.critical == 0
    end
    # not at the transition: an alerted thread with an exception still gets true while an outer region is open
    @atomic ld.alerted = LK.ALERT_SIGNAL
    ld.exception_term = 7
    LK.startCritical(ld)
    LK.startCritical(ld)
    @test LK.endCritical(ld)                                        # 2 -> 1
    @test !LK.endCritical(ld)                                       # 1 -> 0
    @atomic ld.alerted = Int32(0)
    ld.exception_term = 0
    @test ld.critical == 0
end

# SYNC 11.0.4: 208da714f
@testset "THR-T1 r04: handleSignals in a critical region (pl-setup.c)" begin
    _, ld = _gd_ld()
    @test LK.raiseSignal(ld, LK.SIG_TUNE_GC)                     # its handler runs nothing: the row sees only the dispatch
    @test LK.raiseSignal(ld, LK.SIG_THREAD_SIGNAL)               # none is queued: the handler finds nothing
    LK.startCritical(ld)
    @test LK.handleSignals(ld) == 1                                 # critical: the GC signal only
    @test !LK.pendingGcSignal(ld, LK.SIG_TUNE_GC)
    @test LK.pendingSignal(ld, LK.SIG_THREAD_SIGNAL) == 1           # the bit is kept,
    @test ((@atomic ld.alerted) & LK.ALERT_SIGNAL) == 0             # but calls do not look at it
    LK.startCritical(ld)
    @test LK.endCritical(ld)
    @test ((@atomic ld.alerted) & LK.ALERT_SIGNAL) == 0             # still in the outer region
    @test LK.endCritical(ld)
    @test ((@atomic ld.alerted) & LK.ALERT_SIGNAL) != 0             # the end of the region sets it again
    @test LK.handleSignals(ld) == 1                                 # not critical: served
    @test (@atomic ld.gc.sig_pending) == 0 && !LK.is_signalled(ld)
    @test ((@atomic ld.alerted) & LK.ALERT_SIGNAL) == 0
end

# a task that waits on `cond` as a message-queue reader or writer would: it holds the condition's lock while it publishes the alert fields
function _waiter(gd, ld, cond, type, ready::Channel{Bool})
    return @async begin
        lock(cond)
        try
            LK.PL_LOCK(gd, LK.L_ALERT)
            ld.thread_alert_type = type
            ld.thread_alert_cond = cond
            LK.PL_UNLOCK(gd, LK.L_ALERT)
            put!(ready, true)
            wait(cond)                                              # releases the condition's lock until notified
        finally
            unlock(cond)
        end
        true
    end
end

@testset "THR-T1 r05: alertThread with nothing to alert (pl-thread.c:1831-1893)" begin
    gd, ld = _gd_ld()
    @test LK.alertThread(gd, ld) == -1                              # alert.type 0: falls to the end, not alerted
    @test lk_lock_free(gd, LK.L_ALERT)
    # a type with no condition behind it: nothing to wake
    ld.thread_alert_type = LK.ALERT_QUEUE_RD
    @test LK.alertThread(gd, ld) == -1
    @test lk_lock_free(gd, LK.L_ALERT)
    ld.thread_alert_type = 0
end

for (name, type) in (
    ("ALERT_QUEUE_RD", LK.ALERT_QUEUE_RD), ("ALERT_QUEUE_WR", LK.ALERT_QUEUE_WR),
    ("ALERT_LOCK_CV", LK.ALERT_LOCK_CV)
)
    @testset "THR-T1 r06: alertThread wakes a waiter, $name (pl-thread.c:1840-1848)" begin
        gd, ld = _gd_ld()
        cond = Threads.Condition()
        ready = Channel{Bool}(1)
        t = _waiter(gd, ld, cond, type, ready)
        @test timedwait(() -> isready(ready), 10.0) === :ok
        lock(cond)                                                  # held only once the waiter is in wait(cond)
        unlock(cond)
        @test LK.alertThread(gd, ld) == 1
        @test lk_lock_free(gd, LK.L_ALERT)                         # PL_UNLOCK(L_ALERT) ran
        @test _done_in_time(t)                                      # the broadcast woke the waiter
        @test istaskdone(t) && !istaskfailed(t)
    end
end

@testset "THR-T1 r07: L_ALERT is released before the broadcast waits for the condition's lock (pl-thread.c:1861-1864)" begin
    gd, ld = _gd_ld()
    cond = Threads.Condition()
    ld.thread_alert_type = LK.ALERT_LOCK_CV
    ld.thread_alert_cond = cond
    lock(cond)                                                      # this task owns the condition's lock: the broadcast must wait for it
    t = @async LK.alertThread(gd, ld)
    for _ in 1:50
        yield()
    end
    @test !istaskdone(t)                                            # blocked on the condition's lock
    @test lk_lock_free(gd, LK.L_ALERT)                             # while L_ALERT is already free
    unlock(cond)
    @test _done_in_time(t)
    @test fetch(t) == 1
    @test lk_lock_free(gd, LK.L_ALERT)
end

# C broadcasts on a queue's condition without the queue's mutex: the caller holds L_THREAD, the mutex's owner may be waiting for it
@testset "THR-T1 r08: the alert of a queue wait does not wait for the queue's lock (pl-thread.c:1841-1848)" begin
    gd, ld = _gd_ld()
    cond = Threads.Condition()
    ready = Channel{Bool}(1)
    t = _waiter(gd, ld, cond, LK.ALERT_QUEUE_WR, ready)
    @test timedwait(() -> isready(ready), 10.0) === :ok
    lock(cond)
    try
        a = Threads.@spawn LK.alertThread(gd, ld)
        @test _done_in_time(a) && fetch(a) == 1                     # answered while this task holds the lock
        @test !istaskdone(t)
    finally
        unlock(cond)
    end
    @test _done_in_time(t) && !istaskfailed(t)                      # woken once the lock was free
end

# dispatch_cond_wait publishes what the thread waits on: a signal ends the wait at once, not at the end of the retry slice (60 s here)
@testset "THR-T1 r09: a signal wakes a thread that waits on a message queue, $name (pl-thread.c:4895-4916)" for (
    name, wait, type
) in (
    ("read", LK.QUEUE_WAIT_READ, LK.ALERT_QUEUE_RD),
    ("drain", LK.QUEUE_WAIT_DRAIN, LK.ALERT_QUEUE_WR)
)
    gd, ld = _gd_ld()
    q = LK.message_queue{_P}()
    LK.init_message_queue!(q, 1)
    t = Threads.@spawn begin
        lock(q.mutex)
        try
            LK.dispatch_cond_wait(ld, q, wait, nothing, LK.RETRY_BLOCK)
        finally
            unlock(q.mutex)
        end
    end
    @test timedwait(() -> ld.thread_alert_type == type, 10.0) === :ok
    @test ld.thread_alert_cond === (wait == LK.QUEUE_WAIT_READ ? q.cond_var : q.drain_var)
    lock(q.mutex)                                                   # held only once the waiter is in its wait
    unlock(q.mutex)
    LK.raiseSignal(ld, LK.SIG_THREAD_SIGNAL)
    @test LK.alertThread(gd, ld) == 1
    @test _done_in_time(t) && fetch(t) == LK.CV_INTR
    @test ld.thread_alert_type == 0 && ld.thread_alert_cond === nothing
    @test LK.alertThread(gd, ld) == -1 && lk_lock_free(gd, LK.L_ALERT)
end
