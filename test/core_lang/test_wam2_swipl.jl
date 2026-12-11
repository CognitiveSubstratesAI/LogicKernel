# ORIGINAL: WAM2's gate: pl-wam.c's user exception hook and the user data of a query (src/pl-wam.jl), swipl-devel 18168e629eab.
# test/core_lang/test_wam2_swipl.jl — exception_hook (pl-wam.c:2344), isCaughtInOuterQuery (:2180), PL_set_query_data (:3280),
# PL_query_data (:3291).
#   * EXPECTED VALUES from swipl 10.1.20 (the pin): evidence/WAM2/hook_probe.pl, run through `prolog:prolog_exception_hook/5` with
#     catch(throw(foo(x)), B, true) — rewrite -> rewritten(foo(x)); a failing hook, a hook leaving Ex unbound and a hook returning the
#     ball itself -> foo(x) unchanged; a hook that throws -> other; no clause at all -> foo(x); the arguments Frame and CatcherFrame
#     are integers and Debug is false. The kernel rows call `exception_hook` itself on a pending ball (b_throw's rewrite loop is NOT
#     wired, see src/pl-wam.jl), so the PENDING BALL after the call is what is compared with the probe's printed ball.
#   * HAND-WRITTEN (swipl cannot be asked): the `none` and `C` arguments of the CatcherFrame (pl-wam.c:2358-2377: `PL_put_atom_chars(av+3,
#     "C")` for a C caller, `PL_put_frame(av+3, NULL)` = `none`), the frame positions (a query's own frame and its top frame, read from the
#     query record), the refusal of a second rewrite of the same catch/3 frame (`fr_rewritten`), and PL_set_query_data/PL_query_data (not
#     reachable from Prolog: C API with two user-data slots, PL_MAX_QUERY_DATA = 2).
#   * resourceException (pl-wam.c:2271, WAM2C): the words hand-written from the C, the hook's view of the same balls from swipl in
#     evidence/WAM2/hook_probe_b_throw.out (the rows for the wired rewrite loop wait for it: see evidence/WAM2/handoff.md).
#   * NOT TESTED: the arm of isCaughtInOuterQuery that finds a running catch/3 frame (it needs the VM to call the hook from b_throw; wired
#     in a later piece), and the recursive-hook warning (print_message with a pending ball).
# UNVERIFIED on the kernel: gate decides (nothing was run when this file was written).
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

_w2_x() = _rf("foo", _rs("x"))
_w2_head(a::_R...) = _rf("prolog_exception_hook", a...)

"A database whose `prolog:prolog_exception_hook/5` holds the clauses `hooks` ((head, body) pairs)."
function _w2_db(hooks...)
    db = _RDB()
    pr = db.gd.procedures_exception_hook5
    m = LK.lookupModule(db.gd, _rs("prolog"))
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
    (_w2_head(_w2_x(), _rf("seen", _rv(1), _rv(2), _rv(3)), _rv(1), _rv(2), _rv(3)), nothing)
_w2_seen(a::_R, b::_R, c::_R) = _rcanonical(_rf("seen", a, b, c))

@testset "exception_hook: the pending ball after the hook is the probe's (swipl 10.1.20)" begin
    # rewrite: a hook that rewrites the ball — true, the new ball pending, the flag cleared
    db = _w2_db(_w2_rewrite())
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    _w2_raise!(ld, _w2_x())
    @test LK.exception_hook(db.gd, ld, 0, 0, 0) === true
    @test _w2_ball(ld) == _rcanonical(_rf("rewritten", _w2_x()))     # probe: rewrite: rewritten(foo(x))
    @test ld.exception_in_hook === false
    LK.PL_clear_exception(ld)

    # fail: no clause for foo(x) — false, the ball restored
    db = _w2_db((_w2_head(_rs("bar"), _rv(1), _rv(2), _rv(3), _rv(4)), nothing))
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    _w2_raise!(ld, _w2_x())
    @test LK.exception_hook(db.gd, ld, 0, 0, 0) === false
    @test _w2_ball(ld) == _rcanonical(_w2_x())                      # probe: fail: foo(x)
    @test ld.exception_in_hook === false
    LK.PL_clear_exception(ld)

    # unbound: the hook succeeds and leaves Ex unbound — false, ball unchanged
    db = _w2_db((_w2_head(_w2_x(), _rv(1), _rv(2), _rv(3), _rv(4)), nothing))
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    _w2_raise!(ld, _w2_x())
    @test LK.exception_hook(db.gd, ld, 0, 0, 0) === false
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
    @test LK.exception_hook(db.gd, ld, 0, 0, 0) === true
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
    @test LK.exception_hook(db.gd, ld, 0, 0, 0) === true
    @test _w2_ball(ld) == _rcanonical(_w2_x())                      # probe: same: foo(x)
    LK.PL_clear_exception(ld)

    # no clauses: the hook is not entered
    db = _w2_db()
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    _w2_raise!(ld, _w2_x())
    @test LK.exception_hook(db.gd, ld, 0, 0, 0) === false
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
    @test LK.exception_hook(db.gd, ld, 0, 0, 0) === true
    @test _w2_ball(ld) == _w2_seen(_rs("none"), _rs("none"), _rs("false"))
    LK.PL_clear_exception(ld)

    # the debugger on: Debug true
    ld.debugstatus_debugging = true
    _w2_raise!(ld, _w2_x())
    @test LK.exception_hook(db.gd, ld, 0, 0, 0) === true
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
    _w2_raise!(ld, _w2_x())
    @test LK.exception_hook(db.gd, ld, qid, 0, 0) === true
    @test _w2_ball(ld) == _w2_seen(_rs("none"), _rs("C"), _rs("false"))
    LK.PL_clear_exception(ld)
    LK.PL_close_query(ld, qid)

    # a catch/3 frame given: Frame and the parent of the catcher are integer positions, and the frame is remembered; a second call
    # for the same frame is refused (`fr_rewritten`), the ball is left as the first call made it
    db = _w2_db(_w2_args())
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    qid = _w2_open(db, LK.PL_Q_NORMAL)
    q = ld.queries[LK.QueryFromQid(ld, qid)]
    fr, top = q.frame, q.top_frame                                   # the query's frame; its parent is the top frame
    _w2_raise!(ld, _w2_x())
    @test LK.exception_hook(db.gd, ld, qid, fr, fr) === true
    @test _w2_ball(ld) ==
        _w2_seen(_rg(ld.frames[fr].base), _rg(ld.frames[top].base), _rs("false"))
    @test ld.exception_fr_rewritten == fr
    seen1 = _w2_ball(ld)
    @test LK.exception_hook(db.gd, ld, qid, fr, fr) === false
    @test _w2_ball(ld) == seen1
    @test ld.exception_in_hook === false
    LK.PL_clear_exception(ld)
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
    @test LK.isCaughtInOuterQuery(db.gd, ld, 0, ball) == 0           # no query at all
    q1 = _w2_open(db, LK.PL_Q_NORMAL)
    @test LK.isCaughtInOuterQuery(db.gd, ld, q1, ball) == 0          # neither CATCH nor PASS
    q2 = _w2_open(db, LK.PL_Q_CATCH_EXCEPTION)
    @test LK.isCaughtInOuterQuery(db.gd, ld, q2, ball) == -1         # a C caller catches
    LK.PL_close_query(ld, q2)
    q3 = _w2_open(db, LK.PL_Q_PASS_EXCEPTION)
    @test LK.isCaughtInOuterQuery(db.gd, ld, q3, ball) == -1         # passes on to a C caller (no saved environment)
    LK.PL_close_query(ld, q3)
    LK.PL_close_query(ld, q1)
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

@testset "PL_set_query_data / PL_query_data: two slots per query, zeroed when the query record is reused" begin
    db = _RDB()
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    q1 = _w2_open(db, LK.PL_Q_NORMAL)
    @test LK.PL_MAX_QUERY_DATA == 2
    @test LK.PL_query_data(ld, q1, 0) === nothing && LK.PL_query_data(ld, q1, 1) === nothing
    @test LK.PL_set_query_data(ld, q1, 0, "a") === nothing           # the old value of an empty slot
    @test LK.PL_set_query_data(ld, q1, 0, 7) == "a"                  # returns the value it replaces
    @test LK.PL_query_data(ld, q1, 0) == 7
    @test LK.PL_query_data(ld, q1, 1) === nothing                    # the slots are independent
    @test LK.PL_set_query_data(ld, q1, 1, :x) === nothing
    @test LK.PL_query_data(ld, q1, 0) == 7 && LK.PL_query_data(ld, q1, 1) === :x
    # a nested query has its own data; the outer one keeps its
    q2 = _w2_open(db, LK.PL_Q_NORMAL)
    @test q2 != q1
    @test LK.PL_query_data(ld, q2, 0) === nothing && LK.PL_query_data(ld, q2, 1) === nothing
    LK.PL_set_query_data(ld, q2, 0, 99)
    @test LK.PL_query_data(ld, q1, 0) == 7
    @test LK.PL_query_data(ld, q2, 0) == 99
    # an offset at or above PL_MAX_QUERY_DATA is refused
    @test_throws ErrorException LK.PL_set_query_data(ld, q1, 2, 1)
    @test_throws ErrorException LK.PL_query_data(ld, q1, 2)
    @test LK.PL_query_data(ld, q1, 0) == 7                           # nothing was stored
    # closing a query and opening another at its position: the data is empty again
    LK.PL_close_query(ld, q2)
    @test_throws ErrorException LK.PL_query_data(ld, q2, 0)          # a closed query names no data
    q3 = _w2_open(db, LK.PL_Q_NORMAL)
    @test q3 == q2                                                   # the same record (guard for the next row)
    @test LK.PL_query_data(ld, q3, 0) === nothing
    LK.PL_close_query(ld, q3)
    LK.PL_close_query(ld, q1)
end
