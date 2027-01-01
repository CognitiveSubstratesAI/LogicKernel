# ORIGINAL: LK-ONLY — the oracle rows b1-b17 of THR-B1 (thread_create/3, thread_join/2, thread_detach/1, thread_signal/2 and the end of the threads of pl-thread.c at the pin, and the inference counter's safepoint of src/pl-wam.jl). Rows b1-b15 are goals as swipl 10.1.20 answered them in one run on 2026-12-12 (`swipl -q -g halt q.pl`; a thread id prints as `<thread>(N,0x..)` and is pinned by shape: the kernel's id is the alias, else an integer, and each row compares ids with `==` only); b16 and b17 are white-box rows written from the C and the Julia code. Where a row differs from the oracle's goal it says so in a comment.
# allow-new-artifact: THR-B1, the oracle rows b1-b17 of the replay of THR-T8..T11 (design evidence/PLAN_E/opus_steps.md section E2)
# test/core_lang/test_thr_b1_swipl.jl — what THR-B1 checks on the code (pin 18168e62):
#   * b1-b4: the four statuses of a joined thread (`set_thread_completion` pl-thread.c:2147-2174, `unify_thread_status` 2698-2765);
#   * b5, b6, b9, b11, b12: the error terms WITH their context (`PL_error` of thread_join 2913-2988, thread_create 2396-2570, thread_signal 3644-3731);
#   * b7, b13, b15: `thread_signal/2` to another thread and to the caller itself; b8: an alias is free again after the join (free_thread_info);
#   * b10, b14: `thread_detach/1` (2989-3025) and an option thread_create/3 does not know (ignored);
#   * b16: the counter's safepoint on a loop of more than 2^14 inferences; b17: `exitPrologThreads!` (pl-thread.c:1161-).
# Every goal is a clause of the test database run through the machine (`callProlog`), so the context of an error is the one the
# running predicate gives. A row that catches an error checks `nonvar(E)` first: an unbound E would unify with any pattern.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-thread.jl, src/pl-wam.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "file_deadline.jl"))
lk_file_deadline(@__FILE__)          # a row that waits for another thread ends the file when run by itself
include(joinpath(@__DIR__, "rules_common.jl"))

_eq(a, b) = _rf("==", a, b)
_unify(a, b) = _rf("=", a, b)
_pi(name::String, n::Int) = _rf("/", _rs(name), _rg(n))
_ctxm(name::String, n::Int) = _rf(":", _rs("system"), _pi(name, n))
_create(goal, id, opts...) = _rf("thread_create", goal, id, _rlist(opts...))
_joinst(id, st) = _rf("thread_join", id, st)
# `catch(Goal, E, true)`, E bound, and E unified with `pattern` (an unbound E would pass the unification alone)
_caught(goal, e, pattern) = _rconj(
    _rf("catch", goal, e, _rs("true")), _rf("nonvar", e), _unify(e, pattern)
)
# `error(Formal, context(Where, Msg))`
_err(formal, where, msg) = _rf("error", formal, _rf("context", where, msg))

# a booted database with the rows' clauses, its engine attached to the calling task as the main thread, with an open foreign frame
#   t16_count(0).  t16_count(N) :- N > 0, M is N-1, t16_count(M).
#   t16_nf :- fail.   t16_retry :- ( t16_nf ; t16_nf ; t16_nf ).
#   (t16_retry's inferences: the call of t16_retry, three calls of t16_nf and two retries of the disjunction. Only a retry from a DEEPER
#   frame counts an inference (pl-vmi.c:6871, deep backtrack to a CHP_JUMP): the callee's `fail` leaves t16_nf's frame, so each of the
#   two retries counts; a shallow retry (the failure in the choice point's own frame) and a CHP_CLAUSE retry count none. The call of
#   t16_nf after a retry is the poll)
function _gd_ld()
    db = _RDB()
    gd, ld = db.gd, db.ld
    I, S, E, M, J = _rv(1), _rv(2), _rv(3), _rv(4), _rv(5)
    row!(name, body...) = _radd!(db, _rs(name), _rconj(body...))
    # b1-b4: create, join, the status
    for (n, goal, st) in (
        ("b1", _rs("true"), _rs("true")),
        ("b2", _rs("fail"), _rs("false")),
        ("b3", _rf("throw", _rs("x")), _rf("exception", _rs("x"))),
        ("b4", _rf("thread_exit", _rs("foo")), _rf("exited", _rs("foo")))
    )
        row!(n, _create(goal, I), _rf("nonvar", I), _joinst(I, S), _eq(S, st))
    end
    # b5: the main thread joins itself
    row!(
        "b5",
        _rf("thread_self", M),
        _caught(
            _joinst(M, S), E,
            _err(
                _rf("permission_error", _rs("join"), _rs("thread"), _rs("main")),
                _pi("thread_join", 2), _rs("Cannot join self")
            )
        )
    )
    # b6: a detached thread; the oracle's goal is `true`, which may be gone (record freed) before the join: the thread waits for `go`
    row!(
        "b6",
        _create(_rf("thread_get_message", _rs("go")), I, _rf("detached", _rs("true"))),
        _caught(
            _joinst(I, S), E,
            _err(
                _rf("permission_error", _rs("join"), _rs("thread"), J),
                _pi("thread_join", 2), _rs("Cannot join detached thread")
            )
        ),
        _eq(J, I),
        _rf("thread_send_message", I, _rs("go"))
    )
    # b7: a signal throws in a thread that waits for a message
    row!(
        "b7",
        _create(_rf("thread_get_message", _rs("go")), I),
        _rf("thread_signal", I, _rf("throw", _rs("stop"))),
        _joinst(I, S),
        _eq(S, _rf("exception", _rs("stop")))
    )
    # b8: an alias is reusable after the join
    row!(
        "b8",
        _create(_rs("true"), _rv(6), _rf("alias", _rs("w1"))),
        _joinst(_rs("w1"), S),
        _create(_rs("true"), _rv(7), _rf("alias", _rs("w1"))),
        _joinst(_rs("w1"), E),
        _eq(S, _rs("true")),
        _eq(E, _rs("true"))
    )
    # b9: a second join of a joined thread: the thread is gone (the error comes from get_thread)
    row!(
        "b9",
        _create(_rs("true"), I),
        _joinst(I, S),
        _caught(
            _joinst(I, _rv(6)), E,
            _err(_rf("existence_error", _rs("thread"), J), _ctxm("thread_join", 2), _rv(7))
        ),
        _eq(J, I)
    )
    # b10: thread_detach/1
    row!("b10", _create(_rs("true"), I), _rf("thread_detach", I))
    # b11: an alias that is taken
    row!(
        "b11",
        _caught(
            _create(_rs("true"), _rv(6), _rf("alias", _rs("main"))), E,
            _err(
                _rf("permission_error", _rs("create"), _rs("thread"), _rs("main")),
                _ctxm("thread_create", 3), _rs("Alias name already taken")
            )
        )
    )
    # b12: signalling and joining a thread that does not exist
    row!(
        "b12",
        _caught(
            _rf("thread_signal", _rs("nosuch"), _rs("true")), E,
            _err(
                _rf("existence_error", _rs("thread"), _rs("nosuch")),
                _ctxm("thread_signal", 2), _rv(6)
            )
        ),
        _caught(
            _joinst(_rs("nosuch"), _rv(7)), J,
            _err(
                _rf("existence_error", _rs("thread"), _rs("nosuch")),
                _ctxm("thread_join", 2), _rv(8)
            )
        )
    )
    # b13: a signal to the main thread from the main thread
    row!("b13", _rf("thread_signal", _rs("main"), _rs("true")))
    # b14: an option thread_create/3 does not know is ignored
    row!(
        "b14",
        _create(_rs("true"), I, _rf("bad", _rg(1))),
        _joinst(I, S),
        _eq(S, _rs("true"))
    )
    # b15: a signal to oneself is delivered at the next call: swipl 10.1.20 serves it before the `nb_getval` that follows (the catch/3
    # call between them is the poll), so the value is already there (probed: `thread_self(M), thread_signal(M, nb_setval(k,1)),
    # catch(nb_getval(k,_), E, true)` leaves E unbound)
    row!(
        "b15",
        _rf("thread_self", M),
        _rf("thread_signal", M, _rf("nb_setval", _rs("k"), _rg(1))),
        _rf("catch", _rf("nb_getval", _rs("k"), S), E, _rs("true")),
        _rf("var", E),
        _eq(S, _rg(1))
    )
    # the value the signal of b15 stored stays
    row!("b15_later", _rf("nb_getval", _rs("k"), S), _eq(S, _rg(1)))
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

const _CREATE3 = LK.pl_thread_create3_va
const _JOIN = LK.pl_thread_join2_va
const _SEND2 = LK.pl_thread_send_message2_va

# run a goal in user through callProlog (an exception stays pending when it raises)
function _run(gd, ld, goal::_R)::Bool
    g = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, g + 1, goal)
    return LK.callProlog(gd, ld, LK.MODULE_user(gd).index, g, LK.PL_Q_PASS_EXCEPTION)
end

# a row of the database holds: no exception is left pending (a failed row's exception is cleared)
function _holds(gd, ld, name::String)::Bool
    ok = _run(gd, ld, _rs(name))
    LK.PL_exception(ld, 0) != 0 && LK.PL_clear_exception(ld)
    return ok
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

_ended(info)::Bool =
    timedwait(() -> istaskdone(info.task::Task), 120.0) === :ok &&
    !istaskfailed(info.task::Task)

"""
Wait until every thread but the main one is gone (a detached thread is still ending when the row that created it answers, and takes
L_THREAD on its way out: freePrologThread, free_thread_info). A record still in the table: wait for its task. A record already taken
out: `free_thread_info` did that under L_THREAD and takes the lock no more afterwards, so wait for the release. Both waits are bounded:
a lock left held answers false.
"""
function _all_ended(gd)::Bool
    left = [i for i in copy(gd.thread.infos) if i !== nothing && i.task !== nothing]
    return all(_ended, left) &&
           timedwait(() -> lk_lock_free(gd, LK.L_THREAD), 60.0) === :ok
end

@testset "THR-B1 b1-b4: a joined thread answers true, false, exception(x), exited(foo) (pl-thread.c:2147-2174, 2698-2765)" begin
    gd, ld = _gd_ld()
    for n in ("b1", "b2", "b3", "b4")
        @test _holds(gd, ld, n)
        @test lk_lock_free(gd, LK.L_THREAD)
    end
    # every thread is gone: only the main thread's record is left
    @test count(!isnothing, gd.thread.infos) == 1
    @test gd.statistics_threads_finished == 4
end

@testset "THR-B1 b5, b6: the join refusals carry thread_join/2 and the upstream message (pl-thread.c:2913-2945)" begin
    gd, ld = _gd_ld()
    @test _holds(gd, ld, "b5")
    @test _holds(gd, ld, "b6")
    @test _all_ended(gd)                                   # b6's detached thread got its `go` and is ending
    @test lk_lock_free(gd, LK.L_THREAD)
    # the same two refusals called straight: the message is the C string, the context names thread_join/2
    ok, t0 = _call(ld, _JOIN, _rs("main"), _ref_var(ld))
    @test !ok
    ex = LK.PL_exception(ld, 0)
    @test ex != 0
    ctx = LK.child(lk_answer(ld, ex), 3)
    @test lk_eq(LK.child(ctx, 1), _rs("context"))
    @test lk_eq(LK.child(ctx, 2), _pi("thread_join", 2))
    @test lk_eq(LK.child(ctx, 3), _rs("Cannot join self"))
    LK.PL_clear_exception(ld)
    ok, _ = _call(
        ld, _CREATE3, _rf("thread_get_message", _rs("go")), _ref_var(ld),
        _rlist(_rf("alias", _rs("b6w")), _rf("detached", _rs("true")))
    )
    @test ok
    ok, _ = _call(ld, _JOIN, _rs("b6w"), _ref_var(ld))
    @test !ok
    ex = LK.PL_exception(ld, 0)
    ctx = LK.child(lk_answer(ld, ex), 3)
    @test lk_eq(LK.child(ctx, 2), _pi("thread_join", 2))
    @test lk_eq(LK.child(ctx, 3), _rs("Cannot join detached thread"))
    LK.PL_clear_exception(ld)
    ok, _ = _call(ld, _SEND2, _rs("b6w"), _rs("go"))
    @test ok
end

@testset "THR-B1 b7, b8: a signal throws in a waiting thread; an alias is free again after the join" begin
    gd, ld = _gd_ld()
    @test _holds(gd, ld, "b7")
    @test _holds(gd, ld, "b8")
    @test !haskey(gd.thread.thread_table, LK.sym_key(_rs("w1")))
    @test lk_lock_free(gd, LK.L_THREAD)
end

@testset "THR-B1 b9, b11, b12: the existence and permission errors with their context (pl-thread.c:2581, 2396, 3644)" begin
    gd, ld = _gd_ld()
    @test _holds(gd, ld, "b9")
    @test _holds(gd, ld, "b11")
    @test _holds(gd, ld, "b12")
    # b9's thread is freed by its join and b11's reserved record by the refused create: only main's record is left
    @test count(!isnothing, gd.thread.infos) == 1
end

@testset "THR-B1 b10, b13, b14, b15: detach, a signal to the main thread, an unknown option, a delayed self-signal" begin
    gd, ld = _gd_ld()
    @test _holds(gd, ld, "b10")
    @test _holds(gd, ld, "b13")
    @test LK.PL_handle_signals(ld) == 1                    # the queued `true` is served
    @test ld.thread_sig_head === nothing
    @test _holds(gd, ld, "b14")
    @test _holds(gd, ld, "b15")
    # the signal of b15 was served at the poll inside the row: nothing is pending afterwards, its effect is there
    @test LK.PL_handle_signals(ld) == 0
    @test _holds(gd, ld, "b15_later")
    @test _all_ended(gd)                                   # b10's detached thread may still be ending
    @test lk_lock_free(gd, LK.L_THREAD)
end

@testset "THR-B1 b16: a loop of more than 2^14 inferences meets the safepoint and serves a requested collection (src/pl-wam.jl)" begin
    gd, ld = _gd_ld()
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

@testset "THR-B1 b16 (sweep): the crossing of 2^14 on a call or on a clause retry both serve a lost signal (src/pl-wam.jl)" begin
    gd, ld = _gd_ld()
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

@testset "THR-B1 b17: exitPrologThreads! marks the finished threads and ends the running one (pl-thread.c:1161-)" begin
    gd, ld = _gd_ld()
    # a thread that waits: its status is RUNNING
    ok, t0 = _call(
        ld, _CREATE3, _rf("thread_get_message", _rs("go")), _ref_var(ld),
        _rlist(_rf("alias", _rs("b17w")))
    )
    @test ok
    info = LK.symbol_thread_handle(gd, gd.thread.thread_table[LK.sym_key(_rs("b17w"))]).info
    @test timedwait(() -> info.status == LK.PL_THREAD_RUNNING, 60.0) === :ok
    # the thread's goal ended abnormally (the status set by hand, its local data still there): a detached thread
    # is not joined (the C of 10.1.21; the joined one: test_sync10121_queue.jl qu08)
    info.status = LK.PL_THREAD_EXCEPTION
    info.detached = true
    @test LK.exitPrologThreads!(gd, ld)
    @test info.joining_by == 0 && lk_lock_free(gd, LK.L_THREAD)
    info.detached = false
    info.status = LK.PL_THREAD_RUNNING
    # RUNNING: exit_requested is set, SIG_PLHALT ends the wait, and the thread is gone within the grace time (:1190-1222)
    @test LK.exitPrologThreads!(gd, ld)
    @test info.status != LK.PL_THREAD_RUNNING
    @test LK.exitPrologThreads!(gd, ld)                  # nothing is left to end
end
