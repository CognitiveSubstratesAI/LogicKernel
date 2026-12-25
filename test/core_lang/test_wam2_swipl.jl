# ORIGINAL: WAM2's gate: pl-wam.c's user exception hook and the user data of a query (src/pl-wam.jl), swipl-devel 18168e629eab.
# test/core_lang/test_wam2_swipl.jl — exception_hook (pl-wam.c:2344), isCaughtInOuterQuery (:2180), PL_set_query_data (:3280),
# PL_query_data (:3291).
#   * EXPECTED VALUES from swipl 10.1.20 (the pin): evidence/WAM2/hook_probe.pl, run through `prolog:prolog_exception_hook/5` with
#     catch(throw(foo(x)), B, true) — rewrite -> rewritten(foo(x)); a failing hook, a hook leaving Ex unbound and a hook returning the
#     ball itself -> foo(x) unchanged; a hook that throws -> other; no clause at all -> foo(x); the arguments Frame and CatcherFrame
#     are integers and Debug is false. These kernel rows call `exception_hook` itself on a pending ball (the wired rewrite loop has
#     its own testsets below), so the PENDING BALL after the call is what is compared with the probe's printed ball.
#   * HAND-WRITTEN (swipl cannot be asked): the `none` and `C` arguments of the CatcherFrame (pl-wam.c:2358-2377: `PL_put_atom_chars(av+3,
#     "C")` for a C caller, `PL_put_frame(av+3, NULL)` = `none`), the frame positions (a query's own frame and its top frame, read from the
#     query record), the refusal of a second rewrite of the same catch/3 frame (`fr_rewritten`), and PL_set_query_data/PL_query_data (not
#     reachable from Prolog: C API with two user-data slots, PL_MAX_QUERY_DATA = 2).
#   * resourceException (pl-wam.c:2271, WAM2C): the words hand-written from the C, the hook's view of the same balls from swipl in
#     evidence/WAM2/hook_probe_b_throw.out.
#   * b_throw's rewrite loop (pl-vmi.c:4995-5043, WAM2D): Prolog rows against swipl 10.1.20 (evidence/WAM2/hook_probe_rows.pl/.out, pinned
#     here and compared live when swipl is on PATH); `debugstatus.suspendTrace` (pl-trace.c:2123, pl-wam.c:3074/3157) on the counter
#     itself, HAND-WRITTEN from the C (swipl shows it only as the absence of a hook call for a ball raised inside a PL_Q_NODEBUG query:
#     hook_probe_b_throw.out row `inner`); unwind(_) never offered (hook_probe_b_throw.out row `unwind`: seen []).
#   * NOT TESTED: the arm of isCaughtInOuterQuery that finds a catch/3 frame in an outer query (a PL_Q_PASS_EXCEPTION query run from
#     inside catch/3), the recursive-hook warning (print_message with a pending ball), suspendTrace in pl_break1 and getSingleChar.
# UNVERIFIED on the kernel: gate decides (nothing was run when this file was written).
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

_w2_x() = _rf("foo", _rs("x"))
_w2_head(a::_R...) = _rf("prolog_exception_hook", a...)

"A database whose `prolog:prolog_exception_hook/5` holds the clauses `hooks` ((head, body) pairs)."
function _w2_db(hooks...)
    db = _RDB()
    m = LK.lookupModule(db.gd, _rs("prolog"))
    pr = LK.lookupProcedure(_rs("prolog_exception_hook"), 5, m)       # exception_hook's own lookup (src/pl-wam.jl; pl-ext.c:383)
    for (h, b) in hooks
        cl = LK.compileClause(db.gd, db.ld, h, b, pr, m)
        LK.assertDefinition!(db.gd, pr.definition, cl, LK.CL_END)
    end
    return db
end

"Raise `ball` (it becomes the pending exception)."
function _w2_raise!(ld, ball::_R)
    t = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, t + 1, ball, LK.PutVarMap())
    LK.PL_raise_exception(ld, t)
    @assert ld.exception_term != 0
    return nothing
end

"The pending ball as `write_canonical` writes it."
_w2_ball(ld) = _rcanonical(lk_answer(ld, ld.exception_term))

"An open query on true/0 that is never run, opened with `flags`; its handle."
function _w2_open(db, flags::UInt32)
    args = LK.PL_new_term_refs(db.ld, 0)
    return LK.PL_open_query(db.gd, db.ld, nothing, flags, _rproc(db, _rs("true")), args)
end

# the hooks of evidence/WAM2/hook_probe.pl (E0, E, Frame, CatcherFrame, Debug)
_w2_rewrite() =
    (_w2_head(_w2_x(), _rf("rewritten", _w2_x()), _rv(1), _rv(2), _rv(3)), nothing)
_w2_args() =
    (
        _w2_head(_w2_x(), _rf("seen", _rv(1), _rv(2), _rv(3)), _rv(1), _rv(2), _rv(3)),
        nothing
    )
_w2_seen(a::_R, b::_R, c::_R) = _rcanonical(_rf("seen", a, b, c))

@testset "exception_hook: the pending ball after the hook is the probe's (swipl 10.1.20)" begin
    # rewrite: a hook that rewrites the ball — true, the new ball pending, the flag cleared
    db = _w2_db(_w2_rewrite())
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    _w2_raise!(ld, _w2_x())
    @test LK.exception_hook(ld, 0, 0, 0) === true
    @test _w2_ball(ld) == _rcanonical(_rf("rewritten", _w2_x()))     # probe: rewrite: rewritten(foo(x))
    @test ld.exception_in_hook === false
    LK.PL_clear_exception(ld)

    # fail: no clause for foo(x) — false, the ball restored
    db = _w2_db((_w2_head(_rs("bar"), _rv(1), _rv(2), _rv(3), _rv(4)), nothing))
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    _w2_raise!(ld, _w2_x())
    @test LK.exception_hook(ld, 0, 0, 0) === false
    @test _w2_ball(ld) == _rcanonical(_w2_x())                      # probe: fail: foo(x)
    @test ld.exception_in_hook === false
    LK.PL_clear_exception(ld)

    # unbound: the hook succeeds and leaves Ex unbound — false, ball unchanged
    db = _w2_db((_w2_head(_w2_x(), _rv(1), _rv(2), _rv(3), _rv(4)), nothing))
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    _w2_raise!(ld, _w2_x())
    @test LK.exception_hook(ld, 0, 0, 0) === false
    @test _w2_ball(ld) == _rcanonical(_w2_x())                      # probe: unbound: foo(x)
    @test ld.exception_in_hook === false
    LK.PL_clear_exception(ld)

    # throw: the hook raises another ball — true, that ball pending
    db = _w2_db((
        _w2_head(_w2_x(), _rv(1), _rv(2), _rv(3), _rv(4)), _rf("throw", _rs("other"))
    ))
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    _w2_raise!(ld, _w2_x())
    @test LK.exception_hook(ld, 0, 0, 0) === true
    @test _w2_ball(ld) == _rcanonical(_rs("other"))                 # probe: throw: other
    @test ld.exception_in_hook === false
    LK.PL_clear_exception(ld)

    # same: the hook returns the ball itself — the ball is unchanged (probe: same: foo(x)). The answer is TRUE: saveWakeup cleared
    # exception_term (pl-attvar.c:553), so `!exception_term` (pl-wam.c:2428) holds, `PL_same_term` is not reached and the ball is
    # raised again (copied), exactly as upstream does for any non-variable Ex; only the rewrite loop's fr_rewritten ends the cycle.
    db = _w2_db((_w2_head(_rv(1), _rv(1), _rv(2), _rv(3), _rv(4)), nothing))
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    _w2_raise!(ld, _w2_x())
    @test LK.exception_hook(ld, 0, 0, 0) === true
    @test _w2_ball(ld) == _rcanonical(_w2_x())                      # probe: same: foo(x)
    LK.PL_clear_exception(ld)

    # no clauses: the hook is not entered
    db = _w2_db()
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    _w2_raise!(ld, _w2_x())
    @test LK.exception_hook(ld, 0, 0, 0) === false
    @test _w2_ball(ld) == _rcanonical(_w2_x())                      # probe: noclauses: foo(x)
    @test ld.exception_in_hook === false
    LK.PL_clear_exception(ld)
end

@testset "exception_hook: the arguments Frame, CatcherFrame and Debug" begin
    # no query, no catcher: Frame none (fr = 0), CatcherFrame none, Debug false (probe: args: seen(int,int,false) for real frames)
    db = _w2_db(_w2_args())
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    _w2_raise!(ld, _w2_x())
    @test LK.exception_hook(ld, 0, 0, 0) === true
    @test _w2_ball(ld) == _w2_seen(_rs("none"), _rs("none"), _rs("false"))
    LK.PL_clear_exception(ld)

    # the debugger on: Debug true
    ld.debugstatus_debugging = true
    _w2_raise!(ld, _w2_x())
    @test LK.exception_hook(ld, 0, 0, 0) === true
    @test _w2_ball(ld) == _w2_seen(_rs("none"), _rs("none"), _rs("true"))
    @test ld.debugstatus_debugging === true
    ld.debugstatus_debugging = false
    LK.PL_clear_exception(ld)

    # a query opened PL_Q_CATCH_EXCEPTION handles the ball in C: CatcherFrame 'C'
    db = _w2_db(_w2_args())
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    qid = _w2_open(db, LK.PL_Q_CATCH_EXCEPTION)
    @test qid != 0
    f2 = LK.PL_open_foreign_frame(ld)                                # a term reference belongs to a frame newer than the query
    _w2_raise!(ld, _w2_x())
    @test LK.exception_hook(ld, qid, 0, 0) === true
    @test _w2_ball(ld) == _w2_seen(_rs("none"), _rs("C"), _rs("false"))
    LK.PL_clear_exception(ld)
    LK.PL_close_foreign_frame(ld, f2)
    LK.PL_close_query(ld, qid)

    # a catch/3 frame given: Frame and the parent of the catcher are integer positions, and the frame is remembered; a second call
    # for the same frame is refused (`fr_rewritten`), the ball is left as the first call made it
    db = _w2_db(_w2_args())
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    qid = _w2_open(db, LK.PL_Q_NORMAL)
    q = ld.queries[LK.QueryFromQid(ld, qid)]
    fr, top = q.frame, q.top_frame                                   # the query's frame; its parent is the top frame
    f2 = LK.PL_open_foreign_frame(ld)
    _w2_raise!(ld, _w2_x())
    @test LK.exception_hook(ld, qid, fr, fr) === true
    @test _w2_ball(ld) ==
        _w2_seen(_rg(ld.frames[fr].base), _rg(ld.frames[top].base), _rs("false"))
    @test ld.exception_fr_rewritten == fr
    seen1 = _w2_ball(ld)
    @test LK.exception_hook(ld, qid, fr, fr) === false
    @test _w2_ball(ld) == seen1
    @test ld.exception_in_hook === false
    LK.PL_clear_exception(ld)
    LK.PL_close_foreign_frame(ld, f2)
    LK.PL_close_query(ld, qid)
end

@testset "fr_rewritten: reset by resumeAfterException(clear), kept without it" begin
    db = _w2_db()
    ld = db.ld
    @test ld.exception_fr_rewritten == 0 && ld.exception_in_hook === false
    ld.exception_fr_rewritten = 7
    LK.resumeAfterException(ld, false, nothing)
    @test ld.exception_fr_rewritten == 7
    LK.resumeAfterException(ld, true, nothing)
    @test ld.exception_fr_rewritten == 0
end

@testset "isCaughtInOuterQuery: 0, or -1 when a C caller handles the ball" begin
    db = _w2_db()
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    ball = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, ball + 1, _w2_x(), LK.PutVarMap())
    @test LK.isCaughtInOuterQuery(ld, 0, ball) == 0           # no query at all
    q1 = _w2_open(db, LK.PL_Q_NORMAL)
    @test LK.isCaughtInOuterQuery(ld, q1, ball) == 0          # neither CATCH nor PASS
    # a nested query needs a foreign frame newer than the environment frame of the query below it
    # (pl-wam.c:3039 and :3103: assert(fli_context > environment_frame)), as every C caller opens one
    f2 = LK.PL_open_foreign_frame(ld)
    q2 = _w2_open(db, LK.PL_Q_CATCH_EXCEPTION)
    @test LK.isCaughtInOuterQuery(ld, q2, ball) == -1         # a C caller catches
    LK.PL_close_query(ld, q2)
    LK.PL_close_foreign_frame(ld, f2)
    f3 = LK.PL_open_foreign_frame(ld)
    q3 = _w2_open(db, LK.PL_Q_PASS_EXCEPTION)
    # q3 passes the ball on, but its saved environment is q1's frame: the walk (pl-wam.c:2218-2245 at af9e2e7e) finds no catch/3 up to q1's top frame,
    # `qf = queryOfFrame(fr)` is q1, which is neither CATCH nor PASS: returns 0 (hand-written from the C; swipl cannot be asked)
    @test LK.isCaughtInOuterQuery(ld, q3, ball) == 0
    LK.PL_close_query(ld, q3)
    LK.PL_close_foreign_frame(ld, f3)
    LK.PL_close_query(ld, q1)
    # no saved environment (the outermost query, pl-wam.c:2222 `if ( !fr ) break;`): a PASS query hands the ball to its C caller
    q4 = _w2_open(db, LK.PL_Q_PASS_EXCEPTION)
    @test LK.isCaughtInOuterQuery(ld, q4, ball) == -1
    LK.PL_close_query(ld, q4)
end

# WAM2C: resourceException (pl-wam.c:2271-2287), the third test of b_throw's rewrite condition (pl-vmi.c:5021-5023). Called on the
# words; swipl answers it through the hook only (evidence/WAM2/hook_probe_b_throw.out: error(resource_error(memory), c) is not offered
# to the hook, error(resource_error(_), c) is, error(type_error(a, b), c) is), so the words below are hand-written from the C: the
# resource's word for a bound resource, 0 (upstream's `setVar` cell) for an unbound one and for every other ball.
@testset "resourceException: the resource's word for error(resource_error(R), _), else 0" begin
    db = _RDB()
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    function rex(ball::_R)
        t = LK.PL_new_term_ref(ld)
        LK.putSlotValue!(ld, t + 1, ball, LK.PutVarMap())
        return LK.resourceException(ld, t)
    end
    mem = LK._atom_word!(ld, _rs("memory"))
    @test mem != 0
    @test rex(_rf("error", _rf("resource_error", _rs("memory")), _rs("c"))) == mem
    @test rex(_rf("error", _rf("resource_error", _rv(1)), _rs("c"))) == 0       # unbound R: offered to the hook (probe)
    @test rex(_rf("error", _rf("type_error", _rs("a"), _rs("b")), _rs("c"))) == 0
    @test rex(_rf("error", _rs("c"), _rf("resource_error", _rs("memory")))) == 0  # the resource_error in the context: not one
    @test rex(_rf("resource_error", _rs("memory"))) == 0                         # no error/2 around it
    @test rex(_w2_x()) == 0
    @test rex(_rs("memory")) == 0
    LK.PL_discard_foreign_frame(ld, fid)
end

# WAM2D: b_throw's rewrite loop (pl-vmi.c:4995-5043). The hook rewrites foo(X) to w(foo(X)), w(X) to w(w(X)) (reached only if the loop
# offered a ball twice) and error(F, _) to error(F, rewritten). EXPECTED: swipl 10.1.20, evidence/WAM2/hook_probe_rows.out.
const _W2_LOOP_HOOK_TEXT = """
:- multifile prolog:prolog_exception_hook/5.
:- dynamic prolog:prolog_exception_hook/5.
prolog:prolog_exception_hook(foo(X), w(foo(X)), _, _, _).
prolog:prolog_exception_hook(w(X), w(w(X)), _, _, _).
prolog:prolog_exception_hook(error(F, _), error(F, rewritten), _, _, _).
"""
_w2_loop_hooks() = (
    (
        _w2_head(_rf("foo", _rv(1)), _rf("w", _rf("foo", _rv(1))), _rv(2), _rv(3), _rv(4)),
        nothing
    ),
    (
        _w2_head(_rf("w", _rv(1)), _rf("w", _rf("w", _rv(1))), _rv(2), _rv(3), _rv(4)),
        nothing
    ),
    (
        _w2_head(
            _rf("error", _rv(1), _rv(2)), _rf("error", _rv(1), _rs("rewritten")),
            _rv(3), _rv(4),
            _rv(5)
        ),
        nothing
    )
)
_w2_catch(g::_R, c::_R, r::_R) = _rf("catch", g, c, r)
_w2_throw_caught(ball::_R) = _w2_catch(_rf("throw", ball), _rv(1), _rs("true"))
_w2_loop_clauses() = [
    (_rf("t1", _rv(1)), _w2_throw_caught(_w2_x())),
    (
        _rf("t2", _rv(1)),
        _w2_throw_caught(_rf("error", _rf("type_error", _rs("a"), _rs("b")), _rs("c")))
    ),
    (
        _rf("t3", _rv(1)),
        _w2_throw_caught(_rf("error", _rf("resource_error", _rs("memory")), _rs("c")))
    ),
    (
        _rf("t4", _rv(1)),
        _w2_throw_caught(_rf("error", _rf("resource_error", _rv(2)), _rs("c")))
    ),
    (_rs("t5"), _rf("throw", _w2_x())),
    (
        _rf("t6", _rv(1)),
        _w2_catch(
            _w2_catch(_rf("throw", _w2_x()), _rf("foo", _rv(2)), _rs("fail")),
            _rv(1),
            _rs("true")
        )
    )
]
_w2_loop_goals() = [
    _rf("t1", _rv(1)), _rf("t2", _rv(1)), _rf("t3", _rv(1)), _rf("t4", _rv(1)),
    _rs("t5"), _rf("t6", _rv(1))
]
"A database with the loop's hook clauses and the user clauses t1-t6."
function _w2_loop_db()
    db = _w2_db(_w2_loop_hooks()...)
    for (h, b) in _w2_loop_clauses()
        _radd!(db, h, b)
    end
    return db
end

@testset "b_throw's rewrite loop: the hook's ball reaches the catcher (swipl 10.1.20)" begin
    # t1: rewritten once (no w(w(..))); t2: an error ball to an error ball (PL_raise_exception keeps the class); t3: a bound resource
    # error is not offered (resourceException); t4: an unbound one is; t5: uncaught here (r/1 catches it in swipl), still rewritten
    # once (the `!rewritten` test: fr_rewritten does not stop a second call when no catch/3 frame was found); t6: the rewritten
    # ball no longer unifies with the inner catcher foo(_), so the second findCatcher finds the outer one (`continue`, FR_CAUGHT).
    probe = [
        "t1(w(foo(x))) det", "end",
        "t2(error(type_error(a,b),rewritten)) det", "end",
        "t3(error(resource_error(memory),c)) det", "end",
        "t4(error(resource_error(_),rewritten)) det", "end",
        "exception(w(foo(x))) det", "end",
        "t6(w(foo(x))) det", "end"
    ]
    db = _w2_loop_db()
    ours = _rlines(db, _w2_loop_goals())
    @test ours == probe
    @test db.ld.exception_in_hook === false
    @test db.ld.debugstatus_suspendTrace == 0
    if _R_SWIPL
        @test _rswipl(_w2_loop_clauses(), _w2_loop_goals(); extra=_W2_LOOP_HOOK_TEXT) ==
            probe
    elseif _R_SWIPL_REQUIRED
        @test false
    end
end

# unwind(_) is never offered (uncachableException, pl-vmi.c:5022; swipl: evidence/WAM2/hook_probe_b_throw.out row `unwind`, seen []).
# The hook counts its calls for unwind(_) in flag/3's w2_unwind and fails. t7's own end is not compared: swipl ends the program on
# an unknown unwind ball (hook_probe_b_throw.out), the row reads only the count.
@testset "b_throw's rewrite loop: unwind(_) is not offered to the hook" begin
    count = _rconj(
        _rf("flag", _rs("w2_unwind"), _rv(6), _rf("+", _rv(6), _rg(1))), _rs("fail")
    )
    db = _w2_db((_w2_head(_rf("unwind", _rv(1)), _rv(2), _rv(3), _rv(4), _rv(5)), count))
    _radd!(db, _rs("t7"), _w2_throw_caught(_rf("unwind", _rs("x"))))
    _radd!(db, _rf("t8", _rv(1)), _rf("flag", _rs("w2_unwind"), _rv(1), _rv(1)))
    _rcall(db, _rs("t7"))
    @test _rcall(db, _rf("t8", _rv(1))) == [("t8(0)", true)]
end

# debugstatus.suspendTrace (pl-trace.c:2123): HAND-WRITTEN from the C. PL_open_query raises it for PL_Q_NODEBUG (and for flags 0, which
# it reads as PL_Q_NODEBUG), restore_after_query lowers it (pl-wam.c:3074, :3157), resetTracer zeroes it (pl-trace.c:1887); b_throw
# offers a ball only while it is 0 (pl-vmi.c:5021). swipl's view: hook_probe_b_throw.out row `inner` (the hook's own NODEBUG query).
@testset "suspendTrace: counted per open PL_Q_NODEBUG query; the hook is not offered a ball while it is above 0" begin
    db = _w2_loop_db()
    ld = db.ld
    @test ld.debugstatus_suspendTrace == 0
    LK.suspendTrace(ld, true)
    LK.suspendTrace(ld, true)
    @test ld.debugstatus_suspendTrace == 2
    LK.suspendTrace(ld, false)
    @test ld.debugstatus_suspendTrace == 1
    LK.resetTracer(ld)
    @test ld.debugstatus_suspendTrace == 0

    fid = LK.PL_open_foreign_frame(ld)
    q1 = _w2_open(db, LK.PL_Q_NODEBUG)
    @test ld.debugstatus_suspendTrace == 1
    f2 = LK.PL_open_foreign_frame(ld)                               # a nested query needs a newer foreign frame (pl-wam.c:3039)
    q2 = _w2_open(db, LK.PL_Q_NORMAL)
    @test ld.debugstatus_suspendTrace == 1                          # a normal query leaves it
    LK.PL_close_query(ld, q2)
    LK.PL_close_foreign_frame(ld, f2)
    @test ld.debugstatus_suspendTrace == 1
    f3 = LK.PL_open_foreign_frame(ld)
    q3 = _w2_open(db, UInt32(0))                                     # `false`: PL_Q_NODEBUG
    @test ld.debugstatus_suspendTrace == 2
    LK.PL_cut_query(ld, q3)
    @test ld.debugstatus_suspendTrace == 1
    LK.PL_close_query(ld, q1)
    @test ld.debugstatus_suspendTrace == 0
    LK.PL_discard_foreign_frame(ld, fid)

    # t1 run in a PL_Q_NODEBUG query: its catcher sees foo(x), not offered; the count is back to 0 after the call, so a normal query
    # after it gets the rewrite again
    fid = LK.PL_open_foreign_frame(ld)
    av = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_call_predicate(
        db.gd, ld, nothing, LK.PL_Q_NODEBUG | LK.PL_Q_CATCH_EXCEPTION,
        _rproc(db, _rf("t1", _rv(1))), av
    )
    @test _rcanonical(lk_answer(ld, av)) == "foo(x)"
    @test ld.debugstatus_suspendTrace == 0
    LK.PL_discard_foreign_frame(ld, fid)
    @test _rcall(db, _rf("t1", _rv(1))) == [("t1(w(foo(x)))", true)]
end

# `void *` user data is a `Ptr{Cvoid}`; `_w2_qd(n)` is a distinct non-NULL pointer value, NULL is `C_NULL`.
_w2_qd(n) = Ptr{Cvoid}(UInt(n))
@testset "PL_set_query_data / PL_query_data: two slots per query, zeroed when the query record is reused" begin
    db = _RDB()
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    q1 = _w2_open(db, LK.PL_Q_NORMAL)
    @test LK.PL_MAX_QUERY_DATA == 2
    @test LK.PL_query_data(ld, q1, 0) == C_NULL && LK.PL_query_data(ld, q1, 1) == C_NULL
    @test LK.PL_set_query_data(ld, q1, 0, _w2_qd(5)) == C_NULL           # the old value of an empty slot
    @test LK.PL_set_query_data(ld, q1, 0, _w2_qd(7)) == _w2_qd(5)                  # returns the value it replaces
    @test LK.PL_query_data(ld, q1, 0) == _w2_qd(7)
    @test LK.PL_query_data(ld, q1, 1) == C_NULL                    # the slots are independent
    @test LK.PL_set_query_data(ld, q1, 1, _w2_qd(11)) == C_NULL
    @test LK.PL_query_data(ld, q1, 0) == _w2_qd(7) &&
        LK.PL_query_data(ld, q1, 1) == _w2_qd(11)
    # a nested query has its own data; the outer one keeps its (it needs a foreign frame newer than q1's, pl-wam.c:3039)
    f2 = LK.PL_open_foreign_frame(ld)
    q2 = _w2_open(db, LK.PL_Q_NORMAL)
    @test q2 != q1
    @test LK.PL_query_data(ld, q2, 0) == C_NULL && LK.PL_query_data(ld, q2, 1) == C_NULL
    LK.PL_set_query_data(ld, q2, 0, _w2_qd(99))
    @test LK.PL_query_data(ld, q1, 0) == _w2_qd(7)
    @test LK.PL_query_data(ld, q2, 0) == _w2_qd(99)
    # an offset at or above PL_MAX_QUERY_DATA is refused
    @test startswith(
        system_text(() -> LK.PL_set_query_data(ld, q1, 2, _w2_qd(1)), ld), "API error: "
    )
    @test startswith(system_text(() -> LK.PL_query_data(ld, q1, 2), ld), "API error: ")
    @test LK.PL_query_data(ld, q1, 0) == _w2_qd(7)                           # nothing was stored
    # closing a query and opening another at its position: the data is empty again
    LK.PL_close_query(ld, q2)
    LK.PL_close_foreign_frame(ld, f2)
    # (a closed query's handle: upstream frees the qid (`free(qid)`, pl-wam.c:3299), so PL_query_data on it is undefined: no row)
    f3 = LK.PL_open_foreign_frame(ld)
    q3 = _w2_open(db, LK.PL_Q_NORMAL)
    @test q3 == q2                                                   # the same record (guard for the next row)
    @test LK.PL_query_data(ld, q3, 0) == C_NULL
    LK.PL_close_query(ld, q3)
    LK.PL_close_query(ld, q1)
end
