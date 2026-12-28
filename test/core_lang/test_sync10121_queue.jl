# ORIGINAL: the unit test of the message queues and the thread predicates of swipl-devel V10.1.21 (pl-thread.c get_message, pin_message_queue,
# next_enum_queue, release_message_queue_ref, message_queue_set/2, set_thread/2, exitPrologThreads). The expected values are read from the C of
# 10.1.21: the swipl on PATH is 10.1.20.
# test/core_lang/test_sync10121_queue.jl: NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — queue ids and messages ride the term layer: src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _QU = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _qu_new()
    gd = LK.PL_global_data{_QU}()
    ld = LK.PL_local_data{_QU}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end
_qu_a(name::Symbol) = LK.mk_sym(_QU, name)
_qu_c(name::Symbol, arg::_QU) = LK.mk_expr(_QU, _QU[_qu_a(name), arg])
_qu_i(n::Int) = lk_gnd(_QU, n)
function _qu_t(ld, x::_QU)::Int
    t = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, t + 1, x)
    return t
end
function _qu_call(ld, f, args::_QU...)
    t0 = LK.PL_new_term_refs(ld, length(args))
    for (i, a) in enumerate(args)
        LK.putSlotValue!(ld, t0 + i, a)
    end
    return f(
        ld, t0, length(args), LK.foreign_context{_QU}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    )
end
# a queue: named, or anonymous for `nothing`
_qu_q(ld, name::Union{Nothing, Symbol}, max::Int=0) = LK.unlocked_message_queue_create(
    ld, name === nothing ? LK.PL_new_term_ref(ld) : _qu_t(ld, _qu_a(name)), max
)
function _qu_send(ld, q, x::_QU, retry=nothing)
    lock(q.mutex)
    rc = LK.queue_message!(
        ld, q, LK.create_thread_message(ld, _qu_t(ld, x)), nothing, retry
    )
    unlock(q.mutex)
    return rc
end
function _qu_get(ld, q, t::Int, deadline)
    lock(q.mutex)
    rc = LK.get_message!(ld, q, t, deadline, nothing)
    unlock(q.mutex)
    return rc
end

@testset "qu01: a claimed message is passed over (get_message, peek_message)" begin
    gd, ld = _qu_new()
    # every get has a deadline: a take of the claimed message empties the queue early, and the last get must then end
    q = _qu_q(ld, nothing)
    @test _qu_send(ld, q, _qu_a(:a)) == 1 && _qu_send(ld, q, _qu_a(:b)) == 1
    first = q.head
    @test !first.claimed
    first.claimed = true
    t = LK.PL_new_term_ref(ld)
    @test LK.peek_message(ld, q, t) && lk_eq(lk_answer(ld, t), _qu_a(:b))
    t = LK.PL_new_term_ref(ld)
    @test _qu_get(ld, q, t, time() + 30.0) == 1 && lk_eq(lk_answer(ld, t), _qu_a(:b))
    @test q.size == 1 && q.head === first && q.tail === first
    t = LK.PL_new_term_ref(ld)
    @test !LK.peek_message(ld, q, t)
    @test _qu_get(ld, q, t, time() - 1.0) == LK.MSG_WAIT_TIMEOUT
    first.claimed = false                                   # the claim failed: it is there again
    @test _qu_get(ld, q, t, time() + 30.0) == 1 && lk_eq(lk_answer(ld, t), _qu_a(:a))
    @test q.size == 0 && q.head === nothing && q.pins == 0
end

@testset "qu02: a pinned queue is not freed (release_message_queue, unpin_message_queue)" begin
    gd, ld = _qu_new()
    q = _qu_q(ld, :qu02)
    lock(q.mutex)
    LK.pin_message_queue(q)
    unlock(q.mutex)
    @test q.pins == 1
    @test _qu_call(ld, LK.pl_message_queue_destroy1_va, _qu_a(:qu02)) == LK.FTRUE
    @test lk_lock_free(gd, LK.L_THREAD) && !islocked(q.mutex)
    @test q.destroyed && q.initialized
    LK.unpin_message_queue(q)
    @test q.pins == 0 && !q.initialized && !islocked(q.mutex)
end

@testset "qu03: the atom collector keeps a pinned queue (release_message_queue_ref)" begin
    gd, ld = _qu_new()
    q = _qu_q(ld, nothing)
    q.pins = 1
    @test !LK.release_message_queue_ref!(ld, q.id::_QU)
    @test q.initialized && gd.thread.queue_refs[1] === q
    @test LK.lookupHTable(gd.thread.queue_table, LK.sym_key(q.id)) == 1
    q.pins = 0
    @test LK.release_message_queue_ref!(ld, q.id::_QU)
    @test !q.initialized && gd.thread.queue_refs[1] === nothing
end

@testset "qu04: message_queue_set/2 wakes every writer; 0 takes the bound away" begin
    gd, ld = _qu_new()
    q = _qu_q(ld, :qu04, 1)
    @test q.drain_var isa Threads.Condition && _qu_send(ld, q, _qu_a(:a)) == 1
    writer() = (ld2=LK.PL_local_data{_QU}(gd);
        ld2.GD=gd;
        LK.PL_open_foreign_frame(ld2);
        @async _qu_send(ld2, q, _qu_a(:w), LK.RETRY_BLOCK))
    tasks = [writer(), writer()]
    # both writers parked in the condition's wait queue. Their slice is 60 s (RETRY_BLOCK), not 0.25 s: within the 30 s below only
    # the notification of message_queue_set/2 can wake them
    parked() = lock(() -> length(q.drain_var.waitq), q.mutex)
    @test timedwait(() -> parked() == 2, 30.0) === :ok
    @test q.wait_for_drain == 2 && !any(istaskdone, tasks)
    @test _qu_call(
        ld, LK.pl_message_queue_set2_va, _qu_a(:qu04), _qu_c(:max_size, _qu_i(0))
    ) ==
        LK.FTRUE
    @test timedwait(() -> all(istaskdone, tasks), 30.0) === :ok
    @test q.max_size == 0 && q.size == 3 && q.wait_for_drain == 0
end

@testset "qu05: the enumeration pins its queue and holds its handle (next_enum_queue)" begin
    gd, ld = _qu_new()
    a, b, c = _qu_q(ld, :qu05a), _qu_q(ld, nothing), _qu_q(ld, :qu05c)
    st = LK.qprop_enum(true, 0, nothing, UInt64(0), 1, false)
    @test LK.next_enum_queue(ld, st) && st.q === a && a.pins == 1 && st.id != 0
    @test LK.next_enum_queue(ld, st) && st.q === b && a.pins == 0 && b.pins == 1
    @test st.id == LK.blob_handle(b.id::_QU)
    c.destroyed = true                                      # still in the table
    @test !LK.next_enum_queue(ld, st) && st.q === nothing && st.id == 0
    @test b.pins == 0 && c.pins == 0 && lk_lock_free(gd, LK.L_THREAD)
end

@testset "qu06: a queue destroyed between two answers of message_queue_property/2" begin
    gd, ld = _qu_new()
    q = _qu_q(ld, :qu06)
    t0 = LK.PL_new_term_refs(ld, 2)
    LK.putSlotValue!(ld, t0 + 1, _qu_a(:qu06))
    ctx(op, k) = LK.foreign_context{_QU}(op, UInt(k), nothing)
    rc = LK.pl_message_queue_property2_va(ld, t0, 2, ctx(LK.FRG_FIRST_CALL, 0))
    @test (rc & LK.FRG_REDO_MASK) == LK.REDO_PTR && q.pins == 1 && LK.live_states(ld) == 1
    @test _qu_call(ld, LK.pl_message_queue_destroy1_va, _qu_a(:qu06)) == LK.FTRUE
    @test q.destroyed && q.initialized
    # a REDO_PTR context is handed over as the word itself (pl-wam.c: `context.context = (word)wcl & ~FRG_REDO_MASK`)
    @test LK.pl_message_queue_property2_va(ld, t0, 2, ctx(LK.FRG_CUTTED, rc)) == LK.FTRUE
    @test !q.initialized && LK.live_states(ld) == 0
end

@testset "qu07: set_thread/2 on another thread" begin
    gd, ld = _qu_new()
    info = LK.alloc_thread(gd)
    info.status = LK.PL_THREAD_RUNNING
    id = _qu_i(info.pl_tid)
    # its local data is not valid: existence_error(thread, Id)
    @test _qu_call(ld, LK.pl_set_thread2_va, id, _qu_c(:class, _qu_a(:zz))) == LK.FFALSE
    @test LK.PL_exception(ld, 0) != 0 && info.class === nothing
    LK.PL_clear_exception(ld)
    # the alias is entered for that thread
    @test _qu_call(ld, LK.pl_set_thread2_va, id, _qu_c(:alias, _qu_a(:qu07))) == LK.FTRUE
    @test LK.sym_key(LK.info_alias(LK._query_gd(ld), info)) == LK.sym_key(_qu_a(:qu07))
    info.status = LK.PL_THREAD_RESERVED
end

@testset "qu08: exitPrologThreads joins the threads that can be joined" begin
    gd, ld = _qu_new()
    me = LK.PL_thread_self(ld)
    info = LK.alloc_thread(gd)                              # no task: nothing to wait for
    info.has_tid = true
    for (status, detached, engine, by) in (
        (LK.PL_THREAD_SUCCEEDED, false, false, me),
        (LK.PL_THREAD_EXCEPTION, false, false, me),
        (LK.PL_THREAD_SUCCEEDED, true, false, 0),
        (LK.PL_THREAD_SUCCEEDED, false, true, 0)
    )
        info.joining_by = 0
        info.status, info.detached, info.is_engine = status, detached, engine
        @test LK.exitPrologThreads!(gd, ld)
        @test info.joining_by == by && lk_lock_free(gd, LK.L_THREAD)
    end
end
