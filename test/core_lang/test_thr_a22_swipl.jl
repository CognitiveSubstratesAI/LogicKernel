# ORIGINAL: LK-ONLY — the owner/count recursive mutex, link_mutexes and msg_statistics of THR-A22 (pl-thread.c at swipl-devel 18168e62). swipl cannot answer any of these rows: no Prolog goal reads the chain of the counted mutexes, the return code of a recursive-mutex call or the O_QUEUE_STATS counters; every expected value is written by hand from the C code (each testset names its functions, a C line stands in a comment at the value it gives). No row waits for a lock another task holds: another task only locks a free mutex and ends (leaving it owned by a task that is gone), and the main task then calls `recursiveMutexTryLock`, `recursiveMutexUnlock` or `recursiveMutexDelete`, which never wait.
# allow-new-artifact: THR-A22, the test of recursiveMutexDelete/Lock/TryLock/Unlock over the owner/count struct, link_mutexes and msg_statistics (pl-thread.c)
# test/core_lang/test_thr_a22_swipl.jl — what THR-A22 added, checked on the code (pin 18168e62):
#   * `recursiveMutexInit`, `recursiveMutexDelete`, `recursiveMutexLock`, `recursiveMutexTryLock`, `recursiveMutexUnlock` on `recursiveMutexOwned`
#     (the `#ifndef RECURSIVE_MUTEXES` bodies of pl-thread.c);
#   * `link_mutexes` and the chain `gd.thread.mutexes`;  * `msg_statistics` (`O_QUEUE_STATS`).
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _gd_ld()
    gd = LK.PL_global_data{_P}()
    ld = LK.PL_local_data{_P}(gd)
    ld.GD = gd
    return gd, ld
end

_sym(name::Symbol) = LK.mk_sym(_P, name)

# a mutex that a task that is gone owns: the task locked it (count 1) and ended; the lock stays held by it
function _owned_by_gone_task()
    m = LK.recursiveMutexOwned()
    t = @async LK.recursiveMutexLock(m)
    @test fetch(t) == 0
    @test m.owner === t
    return m, t
end

@testset "THR-A22 r01 recursiveMutexOwned, recursiveMutexInit, recursiveMutexDelete (pl-thread.c)" begin
    m = LK.recursiveMutexOwned()
    @test m.owner === nothing
    @test m.count == 0
    @test !islocked(m.lock)
    # Delete of a free mutex: the owner is 0, pthread_mutex_destroy answers 0
    @test LK.recursiveMutexDelete(m) == 0
    # an owner: `if ( m->owner != 0 ) return EBUSY`
    m.owner = current_task()
    @test LK.recursiveMutexDelete(m) == LK.EBUSY
    @test LK.EBUSY == 16
    m.owner = nothing
    # no owner, but the lock held: pthread_mutex_destroy answers EBUSY
    lock(m.lock)
    @test LK.recursiveMutexDelete(m) == LK.EBUSY
    unlock(m.lock)
    @test LK.recursiveMutexDelete(m) == 0
    # Init: `m->owner = 0; m->count = 0;` and a new lock
    m.owner = current_task()
    m.count = UInt32(5)
    old = m.lock
    lock(old)
    @test LK.recursiveMutexInit(m) == 0
    @test m.owner === nothing
    @test m.count == 0
    @test m.lock !== old
    @test !islocked(m.lock)
    unlock(old)
    @test m.count isa UInt32
end

@testset "THR-A22 r02 recursiveMutexLock, recursiveMutexUnlock of the owner (pl-thread.c)" begin
    m = LK.recursiveMutexOwned()
    @test LK.recursiveMutexLock(m) == 0                  # result = pthread_mutex_lock(...) = 0
    @test m.owner === current_task()
    @test m.count == 1                                   # m->count = 1
    @test islocked(m.lock)
    @test LK.recursiveMutexLock(m) == 0                  # pthread_equal(self, m->owner): m->count++
    @test m.count == 2
    @test LK.recursiveMutexLock(m) == 0
    @test m.count == 3
    # the lock was taken once: it is free after the owner's count is back at 0
    @test LK.recursiveMutexUnlock(m) == 0                # --m->count = 2: still locked
    @test m.count == 2
    @test m.owner === current_task()
    @test islocked(m.lock)
    @test LK.recursiveMutexUnlock(m) == 0
    @test m.count == 1
    @test islocked(m.lock)
    @test LK.recursiveMutexUnlock(m) == 0                # --m->count < 1: m->owner = 0, the lock goes
    @test m.count == 0
    @test m.owner === nothing
    @test !islocked(m.lock)
    # locked again after the release: a new owner entry, count 1
    @test LK.recursiveMutexLock(m) == 0
    @test m.count == 1
    @test m.owner === current_task()
    @test LK.recursiveMutexUnlock(m) == 0
    @test !islocked(m.lock)
    # Unlock of a free mutex: the owner is 0, neither branch is taken, the answer is 0 and nothing changes
    seen = String[]
    @test LK.recursiveMutexUnlock(m, s -> push!(seen, s)) == 0
    @test isempty(seen)
    @test m.owner === nothing
    @test m.count == 0
    @test !islocked(m.lock)
    # a count that is 0 for the owner wraps as an unsigned int (--m->count is 4294967295, not below 1)
    lock(m.lock)
    m.owner = current_task()
    m.count = UInt32(0)
    @test LK.recursiveMutexUnlock(m) == 0
    @test m.count == typemax(UInt32)
    @test m.owner === current_task()
    @test islocked(m.lock)
    m.count = UInt32(1)
    @test LK.recursiveMutexUnlock(m) == 0
    @test !islocked(m.lock)
end

@testset "THR-A22 r03 recursiveMutexTryLock (pl-thread.c)" begin
    m = LK.recursiveMutexOwned()
    @test LK.recursiveMutexTryLock(m) == 0               # a free lock: pthread_mutex_trylock answers 0
    @test m.owner === current_task()
    @test m.count == 1
    @test islocked(m.lock)
    @test LK.recursiveMutexTryLock(m) == 0               # the owner: m->count++
    @test m.count == 2
    @test LK.recursiveMutexUnlock(m) == 0
    @test LK.recursiveMutexUnlock(m) == 0
    @test m.owner === nothing
    @test !islocked(m.lock)
    # another task owns it: EBUSY, owner and count untouched
    g, t = _owned_by_gone_task()
    @test m !== g
    @test g.count == 1
    @test LK.recursiveMutexTryLock(g) == LK.EBUSY
    @test g.owner === t
    @test g.count == 1
    @test islocked(g.lock)
    # a free mutex taken by another task is EBUSY for us afterwards; the task's own TryLock gave 0 and made it the owner
    h = LK.recursiveMutexOwned()
    t2 = @async LK.recursiveMutexTryLock(h)
    @test fetch(t2) == 0
    @test h.owner === t2
    @test h.count == 1
    @test LK.recursiveMutexTryLock(h) == LK.EBUSY
    @test h.owner === t2
    # the failed TryLock did not claim the mutex: it is still not ours
    @test h.owner !== current_task()
end

@testset "THR-A22 r04 recursiveMutexUnlock of another task's mutex, the report texts, Delete (pl-thread.c)" begin
    g, t = _owned_by_gone_task()
    seen = String[]
    @test LK.recursiveMutexUnlock(g, s -> push!(seen, s)) == -1   # result = -1
    @test length(seen) == 2
    # Sdprintf("unlocking unowned mutex %p,not done!!\n", m) -- the pointer is the mutex's objectid in hex
    @test seen[1] ==
        "unlocking unowned mutex $(string(objectid(g), base = 16)),not done!!\n"
    # Sdprintf("\tlocking thread was %u , unlocking is %u\n", m->owner, self)
    @test seen[2] ==
        "\tlocking thread was $(objectid(t)) , unlocking is $(objectid(current_task()))\n"
    # nothing changed
    @test g.owner === t
    @test g.count == 1
    @test islocked(g.lock)
    # the default `report` tells nobody and the answer is the same
    @test LK.recursiveMutexUnlock(g) == -1
    @test g.owner === t
    @test g.count == 1
    # Delete: it has an owner
    @test LK.recursiveMutexDelete(g) == LK.EBUSY
    # after Init the mutex is free and ours to lock
    @test LK.recursiveMutexInit(g) == 0
    @test g.owner === nothing
    @test LK.recursiveMutexLock(g) == 0
    @test g.owner === current_task()
    @test LK.recursiveMutexUnlock(g) == 0
    @test LK.recursiveMutexDelete(g) == 0
end

@testset "THR-A22 r05 link_mutexes (pl-thread.c)" begin
    gd, _ = _gd_ld()
    n = length(gd.mutexes)
    @test n > LK.L_GENERATION
    @test length(gd.thread.mutexes) == n                 # initPrologThreads linked it (pl-thread.c:1051)
    empty!(gd.thread.mutexes)
    @test LK.link_mutexes(gd) === nothing
    chain = gd.thread.mutexes
    @test length(chain) == n                             # n = sizeof(_PL_mutexes)/sizeof(*m)
    @test all(i -> chain[i] === gd.mutexes[i], 1:n)      # GD->thread.mutexes = _PL_mutexes; m->next = m+1
    @test chain[1] === gd.mutexes[LK.L_MISC + 1]         # the head is _PL_mutexes[0]
    @test chain[n] === gd.mutexes[LK.L_GENERATION + 1]   # the last
    @test length(gd.mutexes) == n                        # the table itself is not changed
    # a chain that was there is dropped (the head pointer is overwritten)
    x = LK.allocSimpleMutex(gd, "thra22-x")
    @test length(gd.thread.mutexes) == n + 1
    @test gd.thread.mutexes[1] === x
    @test LK.link_mutexes(gd) === nothing
    @test length(gd.thread.mutexes) == n
    @test !any(m -> m === x, gd.thread.mutexes)
    @test gd.thread.mutexes[1] === gd.mutexes[1]
    # a mutex allocated after it goes before the L_* table (initSimpleMutex: m->next = GD->thread.mutexes)
    y = LK.allocSimpleMutex(gd, "thra22-y")
    @test gd.thread.mutexes[1] === y
    @test gd.thread.mutexes[2] === gd.mutexes[1]
    @test length(gd.thread.mutexes) == n + 1
    # linking twice gives the same chain
    LK.link_mutexes(gd)
    LK.link_mutexes(gd)
    @test length(gd.thread.mutexes) == n
    @test all(i -> gd.thread.mutexes[i] === gd.mutexes[i], 1:n)
    # no lock was taken or released: the table's mutexes are free
    @test all(m -> !islocked(m.mutex), gd.mutexes)
    # a second database has its own chain and table
    gd2, _ = _gd_ld()
    empty!(gd2.thread.mutexes)
    LK.link_mutexes(gd2)
    @test length(gd2.thread.mutexes) == length(gd2.mutexes)
    @test gd2.thread.mutexes[1] === gd2.mutexes[1]
    @test gd2.thread.mutexes[1] !== gd.mutexes[1]
    @test length(gd.thread.mutexes) == n
end

@testset "THR-A22 r06 msg_statistics (pl-thread.c, O_QUEUE_STATS)" begin
    gd, ld = _gd_ld()
    before = length(ld.messages)
    # Sdprintf("get_message: %lld, unified: %lld, skipped: %lld\n", getmsg, unified, skipped)
    @test LK.msg_statistics(ld, 3, 2, 1) === nothing
    @test length(ld.messages) == before + 1
    sev, a = ld.messages[end]
    @test sev === :error
    @test lk_eq(a, _sym(Symbol("get_message: 3, unified: 2, skipped: 1\n")))
    LK.msg_statistics(ld, 0, 0, 0)
    @test length(ld.messages) == before + 2
    @test lk_eq(
        ld.messages[end][2], _sym(Symbol("get_message: 0, unified: 0, skipped: 0\n"))
    )
    LK.msg_statistics(ld, 9223372036854775807, 10, 456)
    @test length(ld.messages) == before + 3
    @test lk_eq(
        ld.messages[end][2],
        _sym(Symbol("get_message: 9223372036854775807, unified: 10, skipped: 456\n"))
    )
    # an unsigned counter is printed in decimal
    LK.msg_statistics(ld, UInt64(7), UInt64(8), UInt64(9))
    @test lk_eq(
        ld.messages[end][2], _sym(Symbol("get_message: 7, unified: 8, skipped: 9\n"))
    )
    # the earlier messages stay
    @test lk_eq(
        ld.messages[before + 1][2], _sym(Symbol("get_message: 3, unified: 2, skipped: 1\n"))
    )
end
