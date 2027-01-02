# ORIGINAL: S13OWED9 — the two testsets b16 of test_thr_b1_swipl.jl in a file of their own, for the planted fault T11-M2 (the call
# site never calls the safepoint): under it the earlier testsets of that file wait for ever, so the file gives no red test. Here no
# row starts or waits for a thread; test/file_deadline.jl still ends the file when run by itself.
# swipl 11.1.0 (af9e2e7e): `thread_signal(main, thread_send_message(main, ran))`, a loop of 30000 calls, `thread_peek_message(main,
# ran)` succeeds: the signal's goal has run inside the loop. The counters and `alerted` are read from the code (src/pl-wam.jl).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-thread.jl, src/pl-wam.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "file_deadline.jl"))
lk_file_deadline(@__FILE__; seconds=600)      # a fault that makes a loop never end gives a red test, not a cut job
include(joinpath(@__DIR__, "rules_common.jl"))

#   t16_count(0).  t16_count(N) :- N > 0, M is N-1, t16_count(M).
#   t16_nf :- fail.   t16_retry :- ( t16_nf ; t16_nf ; t16_nf ).
# a booted database with these clauses, its engine attached to the calling task as the main thread, with an open foreign frame
function _gd_ld_b16()
    db = _RDB()
    gd, ld = db.gd, db.ld
    # b16's loop
    _radd!(db, _rf("t16_count", _rg(0)))
    _radd!(
        db, _rf("t16_count", _rv(1)),
        _rconj(
            _rf(">", _rv(1), _rg(0)),
            _rf("is", _rv(2), _rf("-", _rv(1), _rg(1))),
            _rf("t16_count", _rv(2))
        )
    )
    _radd!(db, _rs("t16_nf"), _rs("fail"))
    _radd!(db, _rs("t16_retry"), _ror(_rs("t16_nf"), _ror(_rs("t16_nf"), _rs("t16_nf"))))
    ld.GD = gd
    LK.TLD_set_LD(ld)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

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

# the same, with `alerted` cleared AFTER the query is opened (PL_open_query ends in updateAlerted): the lost update of another thread's
# read-modify-write, inside the run; the goal is t16_count(n) (n >= 0) or t16_retry (n < 0)
function _run_lost(gd, ld, n::Int)::Bool
    name, arity = n >= 0 ? ("t16_count", 1) : ("t16_retry", 0)
    proc = LK.lookupProcedure(_rs(name), arity, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    args = LK.PL_new_term_refs(ld, max(arity, 1))
    arity == 1 && LK.putSlotValue!(ld, args + 1, _rg(n))
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, args
    )
    @atomic ld.alerted = Int32(0)
    rc = LK.PL_next_solution(gd, ld, qid)
    LK.PL_close_query(ld, qid)
    LK.PL_discard_foreign_frame(ld, fid)
    return rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
end

@testset "S13OWED9 b16: a loop of more than 2^14 inferences meets the safepoint and serves a requested collection (src/pl-wam.jl)" begin
    gd, ld = _gd_ld_b16()
    @test LK.INFERENCE_SAFEPOINT_MASK == 0x3fff
    # a collection is requested and the alert bit is lost (another thread's read-modify-write): the safepoint puts it back
    LK.raiseSignal(ld, LK.SIG_GC)
    @atomic ld.alerted = Int32(0)
    LK.inference_safepoint(ld)
    @test ((@atomic ld.alerted) & LK.ALERT_SIGNAL) != 0
    LK.clearGcSignal!(ld, LK.SIG_GC)
    @test !LK.is_signalled(ld)
    # a signal queued for main, its bit lost, a loop of 30000 calls from inference 0 crosses 2^14 once: the poll serves it
    ok, _ = _call(
        ld, LK.pl_thread_signal2_va, _rs("main"),
        _rf("thread_send_message", _rs("main"), _rs("b16_ran"))
    )
    @test ok && LK.is_signalled(ld)
    ld.statistics.inferences = 0
    @test _run_lost(gd, ld, 30000)
    @test ld.statistics.inferences >= 30000                # the counter counted every call of the loop
    @test !LK.is_signalled(ld) && ld.thread_sig_head === nothing
    ok, _ = _call(ld, LK.pl_thread_peek_message2_va, _rs("main"), _rs("b16_ran"))
    @test ok                                               # the signal's goal ran inside the loop
    # a loop below the first multiple does not serve a lost bit
    ok, _ = _call(
        ld, LK.pl_thread_signal2_va, _rs("main"),
        _rf("thread_send_message", _rs("main"), _rs("b16_late"))
    )
    @test ok
    ld.statistics.inferences = 0
    @test _run_lost(gd, ld, 20)
    @test ld.statistics.inferences < 16384 && LK.is_signalled(ld)
    @test LK.PL_handle_signals(ld) == 1 && !LK.is_signalled(ld)
end

@testset "S13OWED9 b16 (sweep): the crossing of 2^14 on a call or on a clause retry both serve a lost signal (src/pl-wam.jl)" begin
    gd, ld = _gd_ld_b16()
    # t16_retry is 1 call of itself, 3 calls of t16_nf and 2 retries of its disjunction (6 inferences), each retry followed by a call of
    # t16_nf (a poll): started k inferences below the multiple, the crossing falls on a call for k = 1, 2, 4, 6 and on a retry for
    # k = 3, 5, and the poll after it serves the signal either way
    for k in 1:6
        name = "b16_k$k"
        ok, _ = _call(
            ld, LK.pl_thread_signal2_va, _rs("main"),
            _rf("thread_send_message", _rs("main"), _rs(name))
        )
        @test ok
        ld.statistics.inferences = 16384 - k
        @test !_run_lost(gd, ld, -1)                        # t16_retry fails after its alternatives
        ok, _ = _call(ld, LK.pl_thread_peek_message2_va, _rs("main"), _rs(name))
        @test ok                                            # the goal ran: the safepoint put the lost bit back
        @test LK.PL_handle_signals(ld) == 0 && !LK.is_signalled(ld)     # served inside the loop: nothing is left
    end
end
