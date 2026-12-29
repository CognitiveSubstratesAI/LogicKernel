# ORIGINAL: THR-QTS's gate — the message queue of pl-thread.c (src/pl-thread.jl): the linked list of `thread_message`s, `queue_message!`,
# `wait_queue_message`, `get_message!`, `destroy_message_queue!`, `free_queue_symbol` and the condition helpers; upstream has no such test.
# test/thread/test_message_queue_class_a_swipl.jl — the C code behind swipl-devel's src/Tests/thread/queue_timeout.pl and queue_select.pl
# (thread_send_message/2,3, thread_get_message/1,2,3, message_queue_destroy/1). The queue struct, its list and its counts are internal to
# pl-thread.c: no Prolog goal reaches them, so swipl 10.1.20 cannot be asked for them. The expected values are written from pl-thread.c at
# the pin 18168e62 (queue_message 4600-4688: `sequence_id = ++queue->sequence_next`, append at `tail`, `size++`; get_message 4980-5113: scan
# from `head`, unify each node whose key does not mismatch, unlink the first that unifies, `size--`; destroy_message_queue 5148-5171) and
# from pl-thread.h (struct message_queue, CV_* codes). Single-threaded cases only: every wait is on a deadline already past, a few
# milliseconds ahead, or a notification from a task of this thread; a deadline in the future long enough to need a second thread is a test
# of the thread core, not of this port.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-thread.jl, src/pl-index.jl, src/pl-rec.jl, src/pl-fli.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

"An engine (and its `ld`) to build messages and patterns in."
function _mq_engine()
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    LK.PL_open_foreign_frame(db.ld)
    return db.ld
end

"A new initialised queue of capacity `max_size` (0: unbounded)."
function _mq_new(max_size::Int=0)
    q = LK.message_queue{_R}()
    LK.init_message_queue!(q, max_size)
    return q
end

"A new term reference holding a copy of `v` (its variables fresh)."
function _mq_ref(ld, v::_R)
    r = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, r + 1, v, LK.PutVarMap())
    return r
end

"Queue the term `v` on `q` under its lock; `(message, result)`."
function _mq_send(ld, q, v::_R; deadline=nothing, retry=nothing)
    m = LK.create_thread_message(ld, _mq_ref(ld, v))
    rc = lock(q.mutex) do
        LK.queue_message!(ld, q, m, deadline, retry)
    end
    return m, rc
end

"Get the first message of `q` that unifies with `pat` under the queue's lock; `(pattern reference, result)`."
function _mq_get(ld, q, pat::_R; deadline=nothing, retry=nothing)
    r = _mq_ref(ld, pat)
    rc = lock(q.mutex) do
        LK.get_message!(ld, q, r, deadline, retry)
    end
    return r, rc
end

"Is the first argument of the compound in term reference `r` the atom `a`?"
function _mq_arg1_is(ld, r::Int, a::_R)
    x = LK.PL_new_term_ref(ld)
    LK._PL_get_arg(ld, 1, r, x)
    return LK.PL_compare(ld, x, _mq_ref(ld, a)) == 0
end

"The messages of `q` from `head` to `tail`, following `next`."
function _mq_list(q)
    out = LK.thread_message{_R}[]
    m = q.head
    while m !== nothing
        push!(out, m)
        m = m.next
    end
    return out
end

@testset "THR-QTS message queue constants (pl-thread.h, pl-thread.c)" begin
    @test (LK.CV_READY, LK.CV_MAYBE, LK.CV_TIMEDOUT, LK.CV_INTR) == (0, 1, 2, 3)
    @test (LK.MSG_WAIT_INTR, LK.MSG_WAIT_TIMEOUT, LK.MSG_WAIT_DESTROYED) == (-1, -2, -3)
    @test (LK.QUEUE_WAIT_READ, LK.QUEUE_WAIT_DRAIN) == (0, 1)
    @test (LK.QTYPE_THREAD, LK.QTYPE_QUEUE) == (UInt8(0), UInt8(1))
end

@testset "THR-QTS init_message_queue!: an empty queue, the drain condition only for a bounded one" begin
    q = _mq_new()
    @test q.head === nothing && q.tail === nothing
    @test q.size == 0 && q.max_size == 0 && q.sequence_next == UInt64(0)
    @test q.waiting == 0 && q.waiting_var == 0 && q.wait_for_drain == 0
    @test q.initialized && !q.destroyed && !q.anonymous
    @test q.type == LK.QTYPE_THREAD
    @test q.drain_var isa Threads.Condition && q.pins == 0        # always made since 10.1.21
    b = _mq_new(3)
    @test b.max_size == 3
    @test b.drain_var isa Threads.Condition
end

@testset "THR-QTS queue_message!: FIFO list, sequence numbers, size" begin
    ld = _mq_engine()
    q = _mq_new()
    m1, r1 = _mq_send(ld, q, _rf("f", _rs("x")))
    m2, r2 = _mq_send(ld, q, _rf("g", _rs("y")))
    m3, r3 = _mq_send(ld, q, _rf("h", _rs("z")))
    @test (r1, r2, r3) == (1, 1, 1)
    @test (m1.sequence_id, m2.sequence_id, m3.sequence_id) ==
        (UInt64(1), UInt64(2), UInt64(3))
    @test q.sequence_next == UInt64(3)
    @test q.size == 3
    @test q.head === m1 && q.tail === m3
    @test _mq_list(q) == [m1, m2, m3]                   # head to tail, in the order sent
    @test m3.next === nothing
end

@testset "THR-QTS get_message!: a variable pattern takes the head, in order" begin
    ld = _mq_engine()
    q = _mq_new()
    m1, _ = _mq_send(ld, q, _rf("f", _rs("x")))
    m2, _ = _mq_send(ld, q, _rf("g", _rs("y")))
    m3, _ = _mq_send(ld, q, _rf("h", _rs("z")))

    r, rc = _mq_get(ld, q, _rv(1))
    @test rc == 1
    @test LK.PL_compare(ld, r, _mq_ref(ld, _rf("f", _rs("x")))) == 0
    @test q.size == 2 && q.head === m2 && q.tail === m3
    @test m1.message === nothing                        # the node was freed

    r, rc = _mq_get(ld, q, _rv(1))
    @test rc == 1 && LK.PL_compare(ld, r, _mq_ref(ld, _rf("g", _rs("y")))) == 0
    @test q.size == 1 && q.head === m3 && q.tail === m3

    r, rc = _mq_get(ld, q, _rv(1))
    @test rc == 1 && LK.PL_compare(ld, r, _mq_ref(ld, _rf("h", _rs("z")))) == 0
    @test q.size == 0 && q.head === nothing && q.tail === nothing   # an empty queue has neither end

    @test q.sequence_next == UInt64(3)                  # taking a message does not renumber
    m4, _ = _mq_send(ld, q, _rs("a"))
    @test m4.sequence_id == UInt64(4)
    @test q.head === m4 && q.tail === m4
end

@testset "THR-QTS get_message!: the matching node is unlinked wherever it is" begin
    ld = _mq_engine()
    q = _mq_new()
    m1, _ = _mq_send(ld, q, _rf("f", _rs("x")))
    m2, _ = _mq_send(ld, q, _rf("g", _rs("y")))
    m3, _ = _mq_send(ld, q, _rf("h", _rs("z")))
    m4, _ = _mq_send(ld, q, _rf("k", _rs("w")))

    # the middle: g(_) skips f(x) (other functor, other key), takes g(y); the list closes over it
    r, rc = _mq_get(ld, q, _rf("g", _rv(1)))
    @test rc == 1 && _mq_arg1_is(ld, r, _rs("y"))
    @test _mq_list(q) == [m1, m3, m4]
    @test q.size == 3 && q.head === m1 && q.tail === m4
    @test m1.next === m3                                # prev->next = msgp->next
    @test m2.message === nothing

    # the tail: k(_) takes the last node; the tail moves back to its predecessor
    r, rc = _mq_get(ld, q, _rf("k", _rv(1)))
    @test rc == 1 && _mq_arg1_is(ld, r, _rs("w"))
    @test _mq_list(q) == [m1, m3]
    @test q.tail === m3 && q.head === m1
    @test m3.next === nothing

    # the head, with the list unchanged behind it
    r, rc = _mq_get(ld, q, _rf("f", _rv(1)))
    @test rc == 1 && _mq_arg1_is(ld, r, _rs("x"))
    @test _mq_list(q) == [m3]
    @test q.head === m3 && q.tail === m3 && q.size == 1
end

@testset "THR-QTS get_message!: a node whose key matches but does not unify is kept in place" begin
    ld = _mq_engine()
    q = _mq_new()
    m1, _ = _mq_send(ld, q, _rf("f", _rs("x")))
    m2, _ = _mq_send(ld, q, _rf("f", _rs("y")))
    m3, _ = _mq_send(ld, q, _rf("f", _rs("z")))

    r, rc = _mq_get(ld, q, _rf("f", _rs("y")))          # same functor: key equal, f(x) fails to unify and is rewound
    @test rc == 1
    @test _mq_list(q) == [m1, m3]
    @test m1.next === m3 && q.tail === m3
    @test q.size == 2

    r, rc = _mq_get(ld, q, _rf("f", _rv(1)))            # f(V) takes the oldest of those left
    @test rc == 1 && _mq_arg1_is(ld, r, _rs("x"))
    @test _mq_list(q) == [m3]
end

@testset "THR-QTS get_message!: no message unifies, the deadline is past" begin
    ld = _mq_engine()
    q = _mq_new()
    m1, _ = _mq_send(ld, q, _rf("f", _rs("x")))
    past = LK.get_current_timespec() - 1.0
    r, rc = _mq_get(ld, q, _rf("g", _rv(1)); deadline=past)
    @test rc == LK.MSG_WAIT_TIMEOUT
    @test q.waiting == 0 && q.waiting_var == 0          # the counts of the wait are undone
    @test _mq_list(q) == [m1] && q.size == 1            # nothing was taken
    r, rc = _mq_get(ld, q, _rv(1); deadline=past)     # a variable pattern finds f(x): no wait at all
    @test rc == 1
    r, rc = _mq_get(ld, q, _rv(1); deadline=past)     # now the queue is empty: a waiting variable
    @test rc == LK.MSG_WAIT_TIMEOUT
    @test q.waiting == 0 && q.waiting_var == 0
end

@testset "THR-QTS get_message!: a destroyed queue" begin
    ld = _mq_engine()
    q = _mq_new()
    _mq_send(ld, q, _rs("a"))
    q.destroyed = true
    r, rc = _mq_get(ld, q, _rv(1))
    @test rc == LK.MSG_WAIT_DESTROYED
    @test q.size == 1                                   # nothing taken
end

@testset "THR-QTS queue_message!: max_size, a full queue" begin
    ld = _mq_engine()
    q = _mq_new(2)
    _, r1 = _mq_send(ld, q, _rs("a"))
    _, r2 = _mq_send(ld, q, _rs("b"))
    @test (r1, r2) == (1, 1)
    @test q.size == 2 && q.max_size == 2

    past = LK.get_current_timespec() - 1.0
    m3, r3 = _mq_send(ld, q, _rs("c"); deadline=past)
    @test r3 == LK.MSG_WAIT_TIMEOUT
    @test q.size == 2 && q.wait_for_drain == 0          # undone
    @test q.sequence_next == UInt64(2)                  # the refused message took no number
    @test m3.sequence_id == UInt64(0)

    t0 = time()
    m3, r3 = _mq_send(ld, q, _rs("c"); deadline=LK.get_current_timespec() + 0.05)
    @test r3 == LK.MSG_WAIT_TIMEOUT                     # a real timed wait (a Timer), then the deadline
    @test time() - t0 >= 0.04
    @test q.wait_for_drain == 0 && q.size == 2

    r, rc = _mq_get(ld, q, _rv(1))                      # room again
    @test rc == 1 && q.size == 1
    m3, r3 = _mq_send(ld, q, _rs("c"))
    @test r3 == 1 && m3.sequence_id == UInt64(3)
    @test q.size == 2
end

@testset "THR-QTS queue_message!: a destroyed queue found after a retry slice" begin
    ld = _mq_engine()
    q = _mq_new(1)
    _mq_send(ld, q, _rs("a"))
    q.destroyed = true
    # no deadline, a retry slice of 10 ms: cv_timedwait returns CV_MAYBE, the loop sees `destroyed`
    m, rc = _mq_send(ld, q, _rs("b"); retry=0.01)
    @test rc == LK.MSG_WAIT_DESTROYED
    @test q.wait_for_drain == 0 && q.size == 1
end

@testset "THR-QTS wait_queue_message: queued, timed out, destroyed" begin
    ld = _mq_engine()
    q = _mq_new(1)
    m1 = LK.create_thread_message(ld, _mq_ref(ld, _rs("a")))
    ok = lock(q.mutex) do
        LK.wait_queue_message(ld, 0, q, m1, nothing, nothing)
    end
    @test ok === true
    @test q.size == 1 && q.head === m1

    m2 = LK.create_thread_message(ld, _mq_ref(ld, _rs("b")))
    past = LK.get_current_timespec() - 1.0
    ok = lock(q.mutex) do
        LK.wait_queue_message(ld, 0, q, m2, past, nothing)
    end
    @test ok === false                                  # MSG_WAIT_TIMEOUT: false, no exception
    @test q.size == 1 && ld.exception_term == 0

    q.destroyed = true
    ok = lock(q.mutex) do
        LK.wait_queue_message(ld, 0, q, m2, nothing, 0.01)
    end
    @test ok === false                                  # MSG_WAIT_DESTROYED with no queue term: false, no exception
    @test ld.exception_term == 0

    ld2 = _mq_engine()                                  # with a queue term: existence_error(message_queue, Q)
    q2 = _mq_new(1)
    _mq_send(ld2, q2, _rs("a"))
    q2.destroyed = true
    m3 = LK.create_thread_message(ld2, _mq_ref(ld2, _rs("b")))
    qt = _mq_ref(ld2, _rs("q"))
    ok = lock(q2.mutex) do
        LK.wait_queue_message(ld2, qt, q2, m3, nothing, 0.01)
    end
    @test ok === false
    @test ld2.exception_term != 0
end

@testset "THR-QTS cv_timedwait and the condition helpers" begin
    ld = _mq_engine()
    q = _mq_new()
    c = q.cond_var
    past = LK.get_current_timespec() - 1.0
    lock(q.mutex) do
        # a deadline already past: no wait, the final slice: CV_TIMEDOUT
        @test LK.cv_timedwait(ld, q, c, past, nothing) == LK.CV_TIMEDOUT
        @test LK.cv_timedwait(ld, q, c, past, LK.RETRY_BLOCK) == LK.CV_TIMEDOUT
        # no deadline, a 10 ms slice: the slice ends first, CV_MAYBE
        @test LK.cv_timedwait(ld, q, c, nothing, 0.01) == LK.CV_MAYBE
        # a deadline before the end of the slice: the deadline is the end, CV_TIMEDOUT
        @test LK.cv_timedwait(ld, q, c, LK.get_current_timespec() + 0.02, 5.0) ==
            LK.CV_TIMEDOUT
        # no waiter: signal and broadcast do nothing
        @test LK.cv_signal(c) === nothing
        @test LK.cv_broadcast(c) === nothing
    end
    @test LK.cv_destroy(c) === nothing

    # notified by a task of this thread while it waits: CV_READY
    notifier = @async begin
        sleep(0.05)
        lock(q.mutex) do
            LK.cv_signal(c)
        end
    end
    rc = lock(q.mutex) do
        LK.cv_timedwait(ld, q, c, LK.get_current_timespec() + 10.0, nothing)
    end
    wait(notifier)
    @test rc == LK.CV_READY
end

@testset "THR-QTS destroy_message_queue!, free_queue_symbol" begin
    ld = _mq_engine()
    q = _mq_new(4)
    m1, _ = _mq_send(ld, q, _rs("a"))
    m2, _ = _mq_send(ld, q, _rf("f", _rs("b")))
    @test m1.message !== nothing && m2.message !== nothing
    @test LK.destroy_message_queue!(q) === nothing
    @test !q.initialized
    @test m1.message === nothing && m2.message === nothing  # every message freed
    @test LK.destroy_message_queue!(q) === nothing          # a second call: nothing (deallocation is centralised)
    @test !q.initialized

    q2 = _mq_new()
    m3, _ = _mq_send(ld, q2, _rs("c"))
    @test LK.free_queue_symbol(:name, q2) === nothing       # the hook of the queue table: destroys the queue
    @test !q2.initialized && m3.message === nothing

    q3 = _mq_new()                                          # an empty queue
    @test LK.destroy_message_queue!(q3) === nothing
    @test !q3.initialized
end
