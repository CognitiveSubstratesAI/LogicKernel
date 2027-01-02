# ORIGINAL: LK-ONLY — the signal poll and the safepoint cadence of THR-T11 (design row R6 (b), second half). Expected values are hand-written (swipl 10.1.20 was NOT asked: the step is edit-only), and each is what swipl answers by its documented behaviour: a goal sent with thread_signal/2 runs in the target thread at its next signal check, in the target's own engine; a thread blocked in thread_get_message/1 is woken by it; a signal goal that throws unwinds the target's goal to its catch/3. The first run on a machine with swipl should compare r01 and r02. Nothing prints in a thread.
# allow-new-artifact: THR-T11, the test of the alerted poll sites and the inference counter's safepoint (design evidence/THREADS-SCOPE/core_design.md row R6 (b), second half)
# test/core_lang/test_thr_t11_class_a_swipl.jl — what THR-T11 checks on the code (pin 18168e62):
#   * the polls of `LD->alerted` that call `handleSignals` (pl-vmi.c:1959 depart_alerted, 4765 I_FREDO, 6932 clause retry, 5559 CHECK_INTERRUPT) are the ones src/pl-wam.jl has;
#   * `inference_safepoint` (src/pl-wam.jl): the counter test every 2^14 inferences (Julia-only: no upstream line) and its re-arm of ALERT_SIGNAL;
#   * `is_signalled_unblocked` is read by cv_timedwait, queue_message and get_message as upstream's (pl-thread.c:4614, 4876, 4883, 5081).
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-wam.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "file_deadline.jl"))
lk_file_deadline(@__FILE__)          # a row that waits for another thread ends the file when run by itself
include(joinpath(@__DIR__, "rules_common.jl"))

# a booted database with the test's predicates, its engine attached to the calling task as the main thread, with an open foreign frame
#   t11_loop(N)  :- N1 is N+1, t11_loop(N1).          % an endless loop that allocates nothing that lasts
#   t11_run      :- catch((thread_send_message(main, t11_started), t11_loop(0)), t11_stop, true).
#                   (the started message, as t11_ready below: a signal that arrives before catch/3 is entered is served at its call,
#                    outside the catch, and the thread ends with the exception instead of `true`; CI Julia min failed on it twice)
#   t11_wait     :- catch((thread_send_message(main, t11_ready), thread_get_message(t11_go)), t11_stop, true).
#                   (the ready message: a signal that arrives before catch/3 is entered is served at its call, outside the catch)
#   t11_count(0).  t11_count(N) :- N > 0, M is N-1, t11_count(M).
function _gd_ld()
    db = _RDB()
    gd, ld = db.gd, db.ld
    _radd!(
        db,
        _rf("t11_loop", _rv(1)),
        _rconj(_rf("is", _rv(2), _rf("+", _rv(1), _rg(1))), _rf("t11_loop", _rv(2)))
    )
    _radd!(
        db,
        _rs("t11_run"),
        _rf(
            "catch",
            _rconj(
                _rf("thread_send_message", _rs("main"), _rs("t11_started")),
                _rf("t11_loop", _rg(0))
            ),
            _rs("t11_stop"),
            _rs("true")
        )
    )
    _radd!(
        db,
        _rs("t11_wait"),
        _rf(
            "catch",
            _rconj(
                _rf("thread_send_message", _rs("main"), _rs("t11_ready")),
                _rf("thread_get_message", _rs("t11_go"))
            ),
            _rs("t11_stop"),
            _rs("true")
        )
    )
    _radd!(db, _rf("t11_count", _rg(0)))
    _radd!(db, _rf("t11_count", _rv(1)),
        _rconj(
            _rf(">", _rv(1), _rg(0)),
            _rf("is", _rv(2), _rf("-", _rv(1), _rg(1))),
            _rf("t11_count", _rv(2))
        ))
    ld.GD = gd
    LK.TLD_set_LD(ld)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

_ref_var(ld)::Int = LK.PL_new_term_ref(ld)

const _CTX = LK.foreign_context{_R}(LK.FRG_FIRST_CALL, UInt(0), nothing)
_put!(ld, dst::Int, x::Int) = LK.PL_put_term(ld, dst, x)
_put!(ld, dst::Int, x::_R) = LK.putSlotValue!(ld, dst + 1, x)
function _call(ld, f, args...)
    n = length(args)
    t0 = LK.PL_new_term_refs(ld, n)
    for (i, a) in enumerate(args)
        _put!(ld, t0 + i - 1, a)
    end
    rc = f(ld, t0, n, _CTX)
    @assert rc == LK.FTRUE || rc == LK.FFALSE
    return rc == LK.FTRUE, t0
end
_ans(ld, t::Int) = lk_answer(ld, t)

const _SIGNAL = LK.pl_thread_signal2_va
const _CREATE3 = LK.pl_thread_create3_va
const _JOIN = LK.pl_thread_join2_va
const _SEND2 = LK.pl_thread_send_message2_va
const _GET3 = LK.pl_thread_get_message3_va
const _PEEK2 = LK.pl_thread_peek_message2_va

_opts(xs::_R...) = _rlist(xs...)
# the signal goal: send `name` to main, then throw t11_stop (unwinds the target's catch/3)
_stopgoal(name) = _rconj(
    _rf("thread_send_message", _rs("main"), _rs(name)), _rf("throw", _rs("t11_stop"))
)
_sendgoal(name) = _rf("thread_send_message", _rs("main"), _rs(name))

# thread_get_message(main, Name, [timeout(5)])
_got(ld, name) =
    first(_call(ld, _GET3, _rs("main"), _rs(name), _opts(_rf("timeout", _rg(5.0)))))
# thread_peek_message(main, Name)
_peek(ld, name) = first(_call(ld, _PEEK2, _rs("main"), _rs(name)))

# run a goal in user through callProlog (the exception stays pending when it raises)
function _run(gd, ld, goal::_R)::Bool
    g = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, g + 1, goal)
    return LK.callProlog(gd, ld, LK.MODULE_user(gd).index, g, LK.PL_Q_PASS_EXCEPTION)
end

# the same, with `alerted` cleared AFTER the query is opened: PL_open_query ends in updateAlerted (pl-wam.c:3115), which would give a bit lost
# before the call back; this is the lost update of another thread's read-modify-write, inside the run
function _run_lost(gd, ld, goal::_R)::Bool
    name, n = _rfunctor(goal)
    proc = LK.lookupProcedure(name, n, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    args = LK.PL_new_term_refs(ld, n)
    pvm = LK.PutVarMap()
    for i in 1:n
        LK.putSlotValue!(ld, args + i, child(goal, i + 1), pvm)
    end
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, args
    )
    @atomic ld.alerted = Int32(0)
    rc = LK.PL_next_solution(gd, ld, qid)
    LK.PL_close_query(ld, qid)
    LK.PL_discard_foreign_frame(ld, fid)
    return rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
end

_ended(info)::Bool =
    timedwait(() -> istaskdone(info.task::Task), 120.0) === :ok &&
    !istaskfailed(info.task::Task)

# the id `alloc_thread` hands out next: the slot freed last, else the next one never used
_next_tid(gd)::Int =
    isempty(gd.thread.free) ? gd.thread.highest_allocated + 1 : last(gd.thread.free)

# create a thread running `goal` with `alias`; its record
function _spawn(gd, ld, goal::_R, alias::String)
    tid = _next_tid(gd)
    ok, _ = _call(ld, _CREATE3, goal, _ref_var(ld), _opts(_rf("alias", _rs(alias))))
    @assert ok
    return gd.thread.infos[tid]
end

@testset "THR-T11 r01: a signal sent to a thread running a loop of calls reaches it at depart_alerted (pl-vmi.c:1959; pl-thread.c:3644-3731)" begin
    gd, ld = _gd_ld()
    info = _spawn(gd, ld, _rs("t11_run"), "t11a")
    @test _got(ld, "t11_started")                               # the catch/3 is installed and the thread is in its loop
    ok, _ = _call(ld, _SIGNAL, _rs("t11a"), _stopgoal("t11_ran"))
    @test ok && lk_lock_free(gd, LK.L_THREAD)
    @test _got(ld, "t11_ran")                                   # the goal ran in the thread's engine, between two calls of the loop
    @test _ended(info)                                          # its throw unwound t11_loop to the catch/3 of t11_run
    ok, t1 = _call(ld, _JOIN, _rs("t11a"), _ref_var(ld))
    @test ok && lk_eq(_ans(ld, t1 + 1), _rs("true"))
end

@testset "THR-T11 r02: a signal wakes a thread blocked in thread_get_message and the goal runs before the wait returns (pl-thread.c:1831-1893, 5081)" begin
    gd, ld = _gd_ld()
    info = _spawn(gd, ld, _rs("t11_wait"), "t11b")
    @test _got(ld, "t11_ready")                                 # the catch/3 is installed and the thread is on its way to the wait
    ok, _ = _call(ld, _SIGNAL, _rs("t11b"), _stopgoal("t11_woke"))
    @test ok
    @test _got(ld, "t11_woke")
    @test _ended(info)                                          # it ended without the `t11_go` message ever being sent
    @test !_peek(ld, "t11_go")
    ok, t1 = _call(ld, _JOIN, _rs("t11b"), _ref_var(ld))
    @test ok && lk_eq(_ans(ld, t1 + 1), _rs("true"))
end

@testset "THR-T11 r03: the counter's safepoint arm re-arms ALERT_SIGNAL every 2^14 inferences and does nothing between (src/pl-wam.jl inference_safepoint)" begin
    gd, ld = _gd_ld()
    @test LK.INFERENCE_SAFEPOINT_MASK == 0x3fff
    # the arm itself: a pending signal whose ALERT_SIGNAL bit was lost gets it back; nothing pending changes nothing
    LK.raiseSignal(ld, LK.SIG_THREAD_SIGNAL)
    @atomic ld.alerted = Int32(0)
    LK.inference_safepoint(ld)
    @test ((@atomic ld.alerted) & LK.ALERT_SIGNAL) != 0
    LK.clearGcSignal!(ld, LK.SIG_THREAD_SIGNAL)
    @atomic ld.alerted = Int32(0)
    LK.inference_safepoint(ld)
    @test (@atomic ld.alerted) == 0
    # between the multiples: the bit is lost, a run of 10 calls from inference 0 never reaches 2^14, the signal stays queued
    ok, _ = _call(ld, _SIGNAL, _rs("main"), _sendgoal("t11_heal"))
    @test ok && LK.is_signalled(ld)
    ld.statistics.inferences = 0                                # the bit is lost inside the run (`_run_lost`: another thread's read-modify-write)
    @test _run_lost(gd, ld, _rf("t11_count", _rg(10)))
    @test ld.statistics.inferences >= 10 && ld.statistics.inferences < 16384
    @test LK.is_signalled(ld) && !_peek(ld, "t11_heal")
    # across a multiple: the same run starts 3 inferences below 2^14, the counter test fires, the poll serves the signal
    ld.statistics.inferences = 16384 - 3
    @test _run_lost(gd, ld, _rf("t11_count", _rg(10)))
    @test ld.statistics.inferences >= 16384
    @test _peek(ld, "t11_heal")                  # served inside the loop: thread_get_message would serve a queued signal itself
    @test _got(ld, "t11_heal")
    @test ld.thread_sig_head === nothing && !LK.is_signalled(ld) && ld.critical == 0
end

@testset "THR-T11 r04: the pending bits stay while a critical region holds the poll (handleSignals, pl-setup.c:1239)" begin
    gd, ld = _gd_ld()
    ok, _ = _call(ld, _SIGNAL, _rs("main"), _sendgoal("t11_crit"))
    @test ok
    ld.critical = 1
    ld.statistics.inferences = 16384 - 3
    @test _run_lost(gd, ld, _rf("t11_count", _rg(10)))
    @test !_peek(ld, "t11_crit") && ld.thread_sig_head !== nothing    # handleSignals returned 0 and left the signal queued
    @test ((@atomic ld.alerted) & LK.ALERT_SIGNAL) != 0                   # the safepoint re-armed the bit
    ld.critical = 0
    @test LK.PL_handle_signals(ld) == 1 && _got(ld, "t11_crit")
end
