# ORIGINAL: LK-ONLY — the atom marking of the message queues, the counted-mutex chain and the recursive mutex of THR-A20 (pl-thread.c at swipl-devel 18168e62, pl-mutex.h). swipl cannot answer any of these rows: no Prolog goal reads the chain of the counted mutexes, the lock a callback runs under or the return code of a recursive-mutex call; every expected value is written by hand from the C code (each testset names its functions and lines, a C line stands in a comment at the value it gives). No row waits for a lock another task holds: a call that another task runs is `recursiveMutexTryLock`, `recursiveMutexUnlock` or a lock of a free mutex that the same task releases.
# allow-new-artifact: THR-A20, the test of markAtomsMessageQueue, markAtomsThreadMessageQueue, markAtomsMessageQueues, initSimpleMutex, allocSimpleMutex, deleteSimpleMutex, freeSimpleMutex, recursive_attr and recursiveMutexInit/Delete/Lock/TryLock/Unlock (pl-thread.c, pl-mutex.h)
# test/core_lang/test_thr_a20_swipl.jl — what THR-A20 added, checked on the code (pin 18168e62):
#   * `markAtomsMessageQueue` (pl-thread.c), `markAtomsThreadMessageQueue`, `markAtomsMessageQueues`;
#   * `initSimpleMutex`, `allocSimpleMutex`, `deleteSimpleMutex`, `freeSimpleMutex` and the chain `gd.thread.mutexes`;
#   * `recursive_attr`, `recursiveMutexInit` (pl-thread.c), `recursiveMutexDelete/Lock/TryLock/Unlock` (pl-mutex.h, the RECURSIVE_MUTEXES form).
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-thread.jl, src/pl-incl.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# a database with an engine whose `GD` is set (as test/core_lang/test_thr_a19_swipl.jl)
function _gd_ld()
    gd = LK.PL_global_data{_P}()
    ld = LK.PL_local_data{_P}(gd)
    ld.GD = gd
    return gd, ld
end

_sym(name::Symbol) = LK.mk_sym(_P, name)

function _ref_atom(ld, name::Symbol)::Int
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, _sym(name))
    return t
end
_ref_var(ld)::Int = LK.PL_new_term_ref(ld)

# put one message per atom of `atoms` on the queue `q`, in that order; the records of the messages (`msg.message`), head first.
# `queue_message!` with a queue of capacity 0 never waits.
function _fill!(ld, q, atoms::Symbol...)
    recs = Any[]
    for a in atoms
        m = LK.create_thread_message(ld, _ref_atom(ld, a))
        push!(recs, m.message)
        @test LK.queue_message!(ld, q, m, nothing, nothing) == 1
    end
    return recs
end

# a queue of the queue table, named `name` (`nothing`: anonymous, a blob), holding the messages of `atoms`
function _table_queue(ld, name::Union{Nothing, Symbol}, atoms::Symbol...)
    t = name === nothing ? _ref_var(ld) : _ref_atom(ld, name)
    q = LK.unlocked_message_queue_create(ld, t, 0)
    @test q isa LK.message_queue{_P}
    return q, _fill!(ld, q, atoms...)
end

# the queue of a thread: made apart from the table (`init_message_queue`)
function _thread_queue(ld, atoms::Symbol...)
    q = LK.message_queue{_P}()
    LK.init_message_queue!(q, 0)
    return q, _fill!(ld, q, atoms...)
end

# the position of the record `r` in `seen` (identity), `nothing` when it is not there
_pos(seen, r) = findfirst(x -> x === r, seen)
# every record of `recs` is in `seen`, once, in the order of `recs`
function _in_order(seen, recs)::Bool
    ps = [_pos(seen, r) for r in recs]
    return !isempty(recs) && all(p -> p !== nothing, ps) && issorted(ps) && allunique(ps)
end

@testset "THR-A20 r01: markAtomsMessageQueue (pl-thread.c markAtomsMessageQueue: every message of the queue, head first)" begin
    gd, ld = _gd_ld()
    # an empty queue: markAtomsRecord is not called
    q0 = LK.message_queue{_P}()
    LK.init_message_queue!(q0, 0)
    seen = Any[]
    @test LK.markAtomsMessageQueue(q0, r -> push!(seen, r)) === nothing
    @test isempty(seen)
    # one message: it is visited (the loop is `for (msg = queue->head; msg; msg = msg->next)`, the last message too)
    q1, recs1 = _thread_queue(ld, :one)
    seen = Any[]
    @test LK.markAtomsMessageQueue(q1, r -> push!(seen, r)) === nothing
    @test length(seen) == 1 && seen[1] === recs1[1]
    # three messages: head first, each once, the record `msg->message`
    q3, recs3 = _thread_queue(ld, :aa, :bb, :cc)
    @test length(recs3) == 3 && q3.size == 3
    seen = Any[]
    @test LK.markAtomsMessageQueue(q3, r -> push!(seen, r)) === nothing
    @test length(seen) == 3
    @test seen[1] === recs3[1] && seen[2] === recs3[2] && seen[3] === recs3[3]
    @test seen[1] !== seen[2] && seen[2] !== seen[3]
    # a second walk is the same walk: the queue is not changed
    seen2 = Any[]
    LK.markAtomsMessageQueue(q3, r -> push!(seen2, r))
    @test length(seen2) == 3 && all(i -> seen2[i] === seen[i], 1:3)
    @test q3.size == 3 && q3.head !== nothing && q3.head.message === recs3[1]
    # the walk of one queue does not take the queue's gc_mutex (markAtomsThreadMessageQueue and markAtomsMessageQueues do)
    held = Bool[]
    LK.markAtomsMessageQueue(
        q3, r -> push!(held, islocked(q3.gc_mutex) || islocked(q3.mutex))
    )
    @test length(held) == 3 && !any(held)
    # the default `mark` (no atom GC) visits nothing that anybody can see, and answers nothing
    @test LK.markAtomsMessageQueue(q3) === nothing
    @test LK._mark_record_nothing(recs3[1]) === nothing
    @test LK.markAtomsMessageQueue(q3, LK._mark_record_nothing) === nothing
    @test q3.size == 3 && !islocked(q3.gc_mutex)
    # `mark` is called with the record (a message whose record was freed is handed over as it is)
    q4, recs4 = _thread_queue(ld, :zz)
    LK.free_thread_message!(q4.head::LK.thread_message{_P})
    seen = Any[]
    LK.markAtomsMessageQueue(q4, r -> push!(seen, r))
    @test length(seen) == 1 && seen[1] === nothing
end

@testset "THR-A20 r02: markAtomsThreadMessageQueue (pl-thread.c: the thread's own queue, under its gc_mutex)" begin
    # the main thread: its queue is the database's (`gd.thread.main_messages`), empty here: no call
    gd, ld = _gd_ld()
    @test ld.thread_messages === nothing
    seen = Any[]
    @test LK.markAtomsThreadMessageQueue(ld, r -> push!(seen, r)) === nothing
    @test isempty(seen)
    @test LK.markAtomsThreadMessageQueue(ld) === nothing
    # an engine with no database and no queue of its own: nothing to mark
    ld.GD = nothing
    @test LK.markAtomsThreadMessageQueue(ld, r -> push!(seen, r)) === nothing
    @test isempty(seen)
    ld.GD = gd
    # a queue: every message once, head first; gc_mutex held in the callback (simpleMutexLock(&q->gc_mutex)), the queue's own mutex not
    q, recs = _thread_queue(ld, :ta, :tb)
    ld.thread_messages = q
    seen = Any[]
    gc_held = Bool[]
    mx_held = Bool[]
    @test LK.markAtomsThreadMessageQueue(
        ld,
        r -> (
            push!(seen, r);
            push!(gc_held, islocked(q.gc_mutex));
            push!(mx_held, islocked(q.mutex))
        )
    ) === nothing
    @test length(seen) == 2 && seen[1] === recs[1] && seen[2] === recs[2]
    @test gc_held == [true, true] && mx_held == [false, false]
    # after the walk the gc_mutex is released (simpleMutexUnlock(&q->gc_mutex))
    @test !islocked(q.gc_mutex) && !islocked(q.mutex)
    # the default mark
    @test LK.markAtomsThreadMessageQueue(ld) === nothing
    @test !islocked(q.gc_mutex)
    # a callback that raises: the gc_mutex is released all the same (the walk is a try/finally), the error reaches the caller
    @test_throws ErrorException LK.markAtomsThreadMessageQueue(
        ld, r -> error("THR-A20 callback")
    )
    @test !islocked(q.gc_mutex)
    # an empty own queue: gc_mutex taken and released, no call
    ld2 = LK.PL_local_data{_P}(gd)
    ld2.GD = gd
    qe = LK.message_queue{_P}()
    LK.init_message_queue!(qe, 0)
    ld2.thread_messages = qe
    seen = Any[]
    @test LK.markAtomsThreadMessageQueue(ld2, r -> push!(seen, r)) === nothing
    @test isempty(seen) && !islocked(qe.gc_mutex)
    # the walk is of the thread's own queue only: a queue of the table is not visited
    gd3, ld3 = _gd_ld()
    qt, rt = _table_queue(ld3, :other, :xx)
    q3, r3 = _thread_queue(ld3, :yy)
    ld3.thread_messages = q3
    seen = Any[]
    LK.markAtomsThreadMessageQueue(ld3, r -> push!(seen, r))
    @test length(seen) == 1 && seen[1] === r3[1] && _pos(seen, rt[1]) === nothing
end

@testset "THR-A20 r03: markAtomsMessageQueues (pl-thread.c: every queue of queueTable, under queueTable_mutex then gc_mutex)" begin
    # no queue table (if ( queueTable ) is false): nothing is called and no table is made
    gd, ld = _gd_ld()
    ts = gd.thread
    @test ts.queue_table === nothing
    seen = Any[]
    @test LK.markAtomsMessageQueues(gd, r -> push!(seen, r)) === nothing
    @test isempty(seen) && ts.queue_table === nothing && !islocked(ts.queueTable_mutex)
    @test LK.markAtomsMessageQueues(gd) === nothing
    # three queues: two named, one anonymous
    gd, ld = _gd_ld()
    ts = gd.thread
    qa, ra = _table_queue(ld, :qa, :a1, :a2)
    qb, rb = _table_queue(ld, :qb, :b1)
    qc, rc = _table_queue(ld, nothing, :c1, :c2, :c3)
    qs = (qa, qb, qc)
    @test length(ts.queue_refs) == 3 && ts.queue_table !== nothing
    qt = ts.queue_table
    acc0 = qt.kvs.accesses
    seen = Any[]
    gc_held = Int[]          # how many queues have a held gc_mutex when the callback runs: the one being walked
    tb_held = Bool[]         # queueTable_mutex is released before the walk (simpleMutexUnlock(&queueTable_mutex))
    @test LK.markAtomsMessageQueues(
        gd,
        r -> (
            push!(seen, r);
            push!(gc_held, count(q -> islocked(q.gc_mutex), qs));
            push!(tb_held, islocked(ts.queueTable_mutex))
        )
    ) === nothing
    @test length(seen) == 6                                   # 2 + 1 + 3 messages, each once
    @test _in_order(seen, ra) && _in_order(seen, rb) && _in_order(seen, rc)
    @test gc_held == fill(1, 6) && !any(tb_held)
    # every lock is released at the end, and the enumerator (newTableEnum) is freed (freeTableEnum)
    @test !islocked(ts.queueTable_mutex) && !any(q -> islocked(q.gc_mutex), qs)
    @test qt.kvs.accesses == acc0
    # the walk takes each queue's messages together: the records of one queue are not interleaved with another's
    pa = [_pos(seen, r) for r in ra]
    pb = [_pos(seen, r) for r in rb]
    pc = [_pos(seen, r) for r in rc]
    @test maximum(pa) - minimum(pa) == length(ra) - 1
    @test maximum(pc) - minimum(pc) == length(rc) - 1
    @test pb[1] < minimum(pa) || pb[1] > maximum(pa)
    # the default mark
    @test LK.markAtomsMessageQueues(gd) === nothing
    @test !islocked(ts.queueTable_mutex) && qt.kvs.accesses == acc0
    # a queue slot that is freed (`val2ptr` of a destroyed queue): its messages are not visited, the walk goes on, the mutex is released
    ts.queue_refs[2] = nothing
    seen = Any[]
    gc_held = Int[]
    LK.markAtomsMessageQueues(
        gd, r -> (push!(seen, r); push!(gc_held, count(q -> islocked(q.gc_mutex), qs)))
    )
    @test length(seen) == 5 && _pos(seen, rb[1]) === nothing
    @test _in_order(seen, ra) && _in_order(seen, rc)
    @test gc_held == fill(1, 5)
    @test !islocked(ts.queueTable_mutex) && !any(q -> islocked(q.gc_mutex), qs) &&
        qt.kvs.accesses == acc0
    # a callback that raises: the queue's gc_mutex and the enumerator are released all the same
    ts.queue_refs[2] = qb
    @test_throws ErrorException LK.markAtomsMessageQueues(
        gd, r -> error("THR-A20 callback")
    )
    @test !islocked(ts.queueTable_mutex) && !any(q -> islocked(q.gc_mutex), qs)
    @test qt.kvs.accesses == acc0
    # a queue that was emptied is visited (no call) and the others still are
    qe, _ = _table_queue(ld, :qe)
    @test qe.head === nothing
    seen = Any[]
    LK.markAtomsMessageQueues(gd, r -> push!(seen, r))
    @test length(seen) == 6 && !islocked(qe.gc_mutex) && !islocked(ts.queueTable_mutex)
    # two databases are two tables
    gd2, ld2 = _gd_ld()
    q2, r2 = _table_queue(ld2, :solo, :s1)
    seen = Any[]
    LK.markAtomsMessageQueues(gd2, r -> push!(seen, r))
    @test length(seen) == 1 && seen[1] === r2[1]
end

_lm(gd) = gd.mutexes[LK.L_MUTEX + 1]
_owner(m::LK.counting_mutex) = @atomic m.owner
# the chain is the L_* table alone, in its order
_only_table(gd) =
    length(gd.thread.mutexes) == length(gd.mutexes) == 30 &&
    all(i -> gd.thread.mutexes[i] === gd.mutexes[i], eachindex(gd.mutexes))

@testset "THR-A20 r04: allocSimpleMutex / initSimpleMutex / deleteSimpleMutex / freeSimpleMutex (pl-thread.c: GD->thread.mutexes, newest first, under L_MUTEX)" begin
    gd, ld = _gd_ld()
    gd.thread_enabled = true
    chain = gd.thread.mutexes
    # the chain of a new database is the L_* table (initPrologThreads -> link_mutexes, pl-thread.c:1051); `n` is its length
    n = length(gd.mutexes)
    @test chain isa Vector{LK.counting_mutex} && _only_table(gd)
    lm = _lm(gd)
    c0 = lm.count
    # allocSimpleMutex: a counted mutex with the name, zero counters, first on the chain (m->next = GD->thread.mutexes)
    m1 = LK.allocSimpleMutex(gd, "mutex-one")
    @test m1 isa LK.counting_mutex && m1.name == "mutex-one"
    @test m1.count == 0 && m1.lock_count == 0 && m1.collisions == 0 &&
        _owner(m1) === nothing
    @test length(chain) == n + 1 && chain[1] === m1 && chain[2] === gd.mutexes[1]
    # PL_LOCK(L_MUTEX) / PL_UNLOCK(L_MUTEX) once, and it is free again
    @test lm.count == c0 + 1 && lm.lock_count == 0 && !islocked(lm.mutex) &&
        !LK.holdsLock(gd, LK.L_MUTEX)
    m2 = LK.allocSimpleMutex(gd, "mutex-two")
    m3 = LK.allocSimpleMutex(gd, "mutex-three")
    @test lm.count == c0 + 3 && lm.lock_count == 0 && _owner(lm) === nothing
    @test length(chain) == n + 3 && chain[1] === m3 && chain[2] === m2 && chain[3] === m1     # newest first
    @test [m.name for m in chain[1:3]] == ["mutex-three", "mutex-two", "mutex-one"]
    @test m1 !== m2 && m2 !== m3 && m1.mutex !== m2.mutex
    # a second database has its own chain
    gd2, _ = _gd_ld()
    @test _only_table(gd2)
    # deleteSimpleMutex: the middle one
    c1 = lm.count
    @test LK.deleteSimpleMutex(gd, m2) === nothing
    @test length(chain) == n + 2 && chain[1] === m3 && chain[2] === m1
    @test lm.count == c1 + 1 && lm.lock_count == 0 && !islocked(lm.mutex)
    # a mutex that is not on the chain: the chain stays as it is (upstream's unlink would cut it; DIVERGES), L_MUTEX is taken and released
    stray = LK.counting_mutex("stray")
    c2 = lm.count
    @test LK.deleteSimpleMutex(gd, stray) === nothing
    @test length(chain) == n + 2 && chain[1] === m3 && chain[2] === m1
    @test lm.count == c2 + 1 && lm.lock_count == 0 && !islocked(lm.mutex)
    # the one that was deleted already: the same
    @test LK.deleteSimpleMutex(gd, m2) === nothing
    @test length(chain) == n + 2 && chain[1] === m3 && chain[2] === m1
    # freeSimpleMutex is deleteSimpleMutex: the head, then the tail, then the last one
    c3 = lm.count
    @test LK.freeSimpleMutex(gd, m3) === nothing
    @test length(chain) == n + 1 && chain[1] === m1
    @test lm.count == c3 + 1 && lm.lock_count == 0 && !islocked(lm.mutex)
    m4 = LK.allocSimpleMutex(gd, "mutex-four")
    @test length(chain) == n + 2 && chain[1] === m4 && chain[2] === m1
    @test LK.freeSimpleMutex(gd, m1) === nothing
    @test length(chain) == n + 1 && chain[1] === m4
    @test LK.freeSimpleMutex(gd, m4) === nothing
    @test _only_table(gd) && !islocked(lm.mutex) && lm.lock_count == 0
    # the other database's chain was not touched
    @test _only_table(gd2)
end

@testset "THR-A20 r05: initSimpleMutex resets the counters and the owner (pl-thread.c: m->count = 0 ...)" begin
    gd, ld = _gd_ld()
    gd.thread_enabled = true
    m = LK.counting_mutex("reused")
    m.count = UInt64(5)
    m.lock_count = UInt32(3)
    m.collisions = UInt32(2)
    @atomic m.owner = current_task()
    @test LK.initSimpleMutex(gd, m) === nothing
    @test m.count == 0 && m.lock_count == 0 && m.collisions == 0 && _owner(m) === nothing
    @test m.name == "reused"
    n = length(gd.mutexes)                          # the L_* table is on the chain from the start
    @test length(gd.thread.mutexes) == n + 1 && gd.thread.mutexes[1] === m
    # each counter is reset on its own: a mutex with only one of them set
    for fld in (:count, :lock_count, :collisions)
        x = LK.counting_mutex("x-" * String(fld))
        setfield!(x, fld, convert(fieldtype(typeof(x), fld), 7))
        LK.initSimpleMutex(gd, x)
        @test x.count == 0 && x.lock_count == 0 && x.collisions == 0
        @test gd.thread.mutexes[1] === x
    end
    @test length(gd.thread.mutexes) == n + 4
    @test _owner(m) === nothing
    # a mutex that is initialised twice is on the chain twice (upstream's chain would link the mutex to itself; the vector keeps both entries): one delete takes one
    LK.initSimpleMutex(gd, m)
    @test count(x -> x === m, gd.thread.mutexes) == 2
    LK.deleteSimpleMutex(gd, m)
    @test count(x -> x === m, gd.thread.mutexes) == 1 && length(gd.thread.mutexes) == n + 4
    LK.deleteSimpleMutex(gd, m)
    @test count(x -> x === m, gd.thread.mutexes) == 0 && length(gd.thread.mutexes) == n + 3
    # the L_MUTEX lock is released
    @test !LK.holdsLock(gd, LK.L_MUTEX) && !islocked(_lm(gd).mutex)
end

@testset "THR-A20 r06: PL_LOCK(L_MUTEX) is IF_MT: no lock while threads are disabled (pl-thread.h:286)" begin
    gd, ld = _gd_ld()
    gd.thread_enabled = false
    lm = _lm(gd)
    c0 = lm.count
    m1 = LK.allocSimpleMutex(gd, "no-mt-one")
    m2 = LK.allocSimpleMutex(gd, "no-mt-two")
    # the chain is kept, L_MUTEX is not counted
    @test length(gd.thread.mutexes) == length(gd.mutexes) + 2 &&
        gd.thread.mutexes[1] === m2 &&
        gd.thread.mutexes[2] === m1
    @test lm.count == c0 && lm.lock_count == 0 && !islocked(lm.mutex)
    LK.deleteSimpleMutex(gd, m2)
    LK.freeSimpleMutex(gd, m1)
    @test _only_table(gd) && lm.count == c0 && lm.lock_count == 0
    # the same sequence with threads enabled counts one lock per call
    gd.thread_enabled = true
    LK.freeSimpleMutex(gd, LK.allocSimpleMutex(gd, "mt"))
    @test lm.count == c0 + 2 && lm.lock_count == 0 && _only_table(gd)
end

# run `f` in a new task of this thread and wait for it: `f` must not wait for a lock the caller holds
_in_task(f) = fetch(@async f())

@testset "THR-A20 r07: recursive_attr, the errno values and recursiveMutexInit (pl-thread.c recursive_attr, recursiveMutexInit)" begin
    # pthread_mutexattr_settype(&attr, PTHREAD_MUTEX_RECURSIVE): the attribute and the return code 0 (glibc: PTHREAD_MUTEX_RECURSIVE_NP = 1)
    @test LK.recursive_attr() == (0, 1)
    @test LK.PTHREAD_MUTEX_RECURSIVE == 1
    @test LK.recursive_attr()[2] == LK.PTHREAD_MUTEX_RECURSIVE
    # errno.h on Linux: EPERM 1, EBUSY 16
    @test LK.EBUSY == 16 && LK.EPERM == 1 && LK.EBUSY != LK.EPERM
    # a recursive mutex is made with a lock (RECURSIVE_MUTEXES: the lock alone)
    m = LK.recursiveMutex()
    @test m.lock isa ReentrantLock && !islocked(m.lock)
    # recursiveMutexInit: pthread_mutex_init(&(m->lock), attr) = 0, a new lock
    old = m.lock
    @test LK.recursiveMutexInit(m) == 0
    @test m.lock isa ReentrantLock && m.lock !== old && !islocked(m.lock)
    # a held mutex that is initialised again is a free one (the old lock object keeps what it held)
    @test LK.recursiveMutexLock(m) == 0
    held = m.lock
    @test islocked(held)
    @test LK.recursiveMutexInit(m) == 0
    @test m.lock !== held && !islocked(m.lock) && islocked(held)
    unlock(held)
    @test !islocked(held)
    # two mutexes are two locks
    m2 = LK.recursiveMutex()
    @test m2.lock !== m.lock
    @test LK.recursiveMutexInit(m2) == 0 && m2.lock !== m.lock
end

@testset "THR-A20 r08: recursiveMutexLock / Unlock / Delete (pl-mutex.h, the RECURSIVE_MUTEXES forms)" begin
    m = LK.recursiveMutex()
    @test LK.recursiveMutexInit(m) == 0
    # Delete of a free mutex: pthread_mutex_destroy = 0; the mutex is still usable (nothing was destroyed that a lock needs)
    @test LK.recursiveMutexDelete(m) == 0
    # Lock: 0, held; the owner locks it again (recursive)
    @test LK.recursiveMutexLock(m) == 0
    @test islocked(m.lock)
    @test LK.recursiveMutexLock(m) == 0
    @test islocked(m.lock)
    # Delete of a locked mutex: pthread_mutex_destroy = EBUSY, and it does not unlock
    @test LK.recursiveMutexDelete(m) == 16
    @test islocked(m.lock)
    # Unlock: one level at a time (0, 0), then the mutex is free
    @test LK.recursiveMutexUnlock(m) == 0
    @test islocked(m.lock)
    @test LK.recursiveMutexDelete(m) == LK.EBUSY
    @test LK.recursiveMutexUnlock(m) == 0
    @test !islocked(m.lock)
    @test LK.recursiveMutexDelete(m) == 0
    # a third Unlock: pthread_mutex_unlock of a mutex that is not held = EPERM, nothing is raised
    @test LK.recursiveMutexUnlock(m) == 1
    @test LK.recursiveMutexUnlock(m) == LK.EPERM
    @test !islocked(m.lock)
    # a fresh mutex that was never locked: EPERM as well
    @test LK.recursiveMutexUnlock(LK.recursiveMutex()) == LK.EPERM
    # after the EPERM answers the mutex works as before
    @test LK.recursiveMutexLock(m) == 0 && islocked(m.lock)
    @test LK.recursiveMutexUnlock(m) == 0 && !islocked(m.lock)
    # Unlock from another task, which does not hold it: EPERM, and the caller still holds it
    @test LK.recursiveMutexLock(m) == 0
    @test _in_task(() -> LK.recursiveMutexUnlock(m)) == LK.EPERM
    @test islocked(m.lock)
    @test LK.recursiveMutexUnlock(m) == 0
    @test !islocked(m.lock)
    # another task locks a FREE mutex and releases it itself (no waiting; a mutex that is not free here is not handed to a task that would wait for it)
    if !islocked(m.lock)
        @test _in_task(
            () -> (
                rc=LK.recursiveMutexLock(m);
                (rc, islocked(m.lock), LK.recursiveMutexUnlock(m))
            )
        ) == (0, true, 0)
        @test !islocked(m.lock)
    else
        @test false
    end
end

@testset "THR-A20 r09: recursiveMutexTryLock (pl-mutex.h: pthread_mutex_trylock, 0 or EBUSY)" begin
    m = LK.recursiveMutex()
    @test LK.recursiveMutexInit(m) == 0
    # a free mutex: taken
    @test LK.recursiveMutexTryLock(m) == 0
    @test islocked(m.lock)
    # the owner again: 0 (recursive), two levels now
    @test LK.recursiveMutexTryLock(m) == 0
    # another task: EBUSY (16), it holds nothing, nothing changes for the owner
    @test _in_task(() -> LK.recursiveMutexTryLock(m)) == 16
    @test _in_task(() -> LK.recursiveMutexTryLock(m)) == LK.EBUSY
    @test islocked(m.lock)
    @test _in_task(() -> LK.recursiveMutexUnlock(m)) == LK.EPERM        # the failed TryLock took nothing that could be released
    # two Unlocks free it: no more, no less
    @test LK.recursiveMutexUnlock(m) == 0
    @test islocked(m.lock)
    @test _in_task(() -> LK.recursiveMutexTryLock(m)) == LK.EBUSY
    @test LK.recursiveMutexUnlock(m) == 0
    @test !islocked(m.lock)
    # free again: another task takes it (0) and gives it back (0)
    @test _in_task(
        () -> (rc=LK.recursiveMutexTryLock(m); (rc, LK.recursiveMutexUnlock(m)))
    ) == (0, 0)
    @test !islocked(m.lock)
    @test LK.recursiveMutexTryLock(m) == 0
    @test LK.recursiveMutexUnlock(m) == 0
    @test LK.recursiveMutexUnlock(m) == LK.EPERM
end

@testset "THR-A20 r10: the thread table's chain field (pl-global.h GD->thread.mutexes)" begin
    gd, ld = _gd_ld()
    @test gd.thread.mutexes isa Vector{LK.counting_mutex}
    @test _only_table(gd)
    # a database of its own has a chain of its own
    gd2, _ = _gd_ld()
    @test gd.thread.mutexes !== gd2.thread.mutexes
    LK.allocSimpleMutex(gd, "only-here")
    @test length(gd.thread.mutexes) == length(gd.mutexes) + 1 && _only_table(gd2)
end
