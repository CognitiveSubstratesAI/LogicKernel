# ORIGINAL: THREAD-EXIT's gate (pl-thread.c thread_exit/1 and unify_thread_id, SWI-Prolog.h PL_Q_EXCEPT_THREAD_EXIT, pl-wam.c handles_unwind)
# against swipl 10.1.20.
# test/core_lang/test_thread_exit_swipl.jl — thread_exit/1: in a query that does not handle the unwind, `permission_error(exit,thread,main)`; in a
# query the host opens with `PL_Q_EXCEPT_THREAD_EXIT` (or below one), the ball `unwind(thread_exit(Term))`.
#   * The kernel runs one thread, and no query of its own opens with `PL_Q_EXCEPT_THREAD_EXIT` (`start_thread` is not ported). So the kernel's
#     unflagged query is compared with swipl's MAIN thread, and its flagged query with a CREATED thread of swipl: the join status `exited(Term)`
#     is the kernel's ball `unwind(thread_exit(Term))`.
#   * Every expected text is swipl's, PINNED (swipl 10.1.20, LC_ALL=C); with `swipl` on PATH the live answers are compared with the pins too.
#   * The rows that go through `catch/3`, `setup_call_cleanup/3` and `sig_atomic/1` run on the booted database: `catch/3` re-raises an
#     `unwind(_)` ball through `'$recover_and_rethrow'/2` (boot/init.pl).
# UNVERIFIED on the kernel: gate decides (every pin is swipl's; no row has run on the kernel).
# OUTSIDE THE NO-THREADS KERNEL'S UPSTREAM SURFACE, NOT PARITY EVIDENCE FOR D-0716 (named exception, audit D-1167 (2)): the kernel is built
# without threads (D-0716), and upstream defines thread_exit/1 only under `O_PLMT` (swipl-devel af9e2e7e pl-thread.c:9345, in the
# `#ifdef O_PLMT` of :9341). The rows below compare with a THREADED swipl. Ledger: docs/architecture.md, the D-0716 build rule's exception.
using Test, LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — the ball is built from term references on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "file_deadline.jl"))
lk_file_deadline(@__FILE__)          # a row that waits for another thread ends the file when run by itself
const LK = LogicKernel
include(joinpath(@__DIR__, "rules_common.jl"))

# a host's query flags that handle thread_exit/1's unwind
const _TE_HANDLES =
    LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS | LK.PL_Q_EXCEPT_THREAD_EXIT
# query flags that do not: the toplevel's PL_Q_EXCEPT_HALT among them (an uncaught error under PL_Q_NORMAL starts the tracer:
# test_s13trc2_swipl.jl)
const _TE_REFUSING = (
    LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS,
    LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS | LK.PL_Q_EXCEPT_HALT
)

# `tw(X) :- thread_exit(X).` and `w2 :- tw(deep).`
const _TE_CLAUSES = (
    (_rf("tw", _rv(1)), _rf("thread_exit", _rv(1))),
    (_rs("w2"), _rf("tw", _rs("deep")))
)

_te_db()::_RDB = _rdb(_TE_CLAUSES)

"""
`goal` run once through the query API opened with `flags`: `(status, ball)`; `ball` is the exception as `write_canonical/1` writes it, or ""
where there is none.
"""
function _te_run(db::_RDB, goal::_R, flags::UInt32)::Tuple{Int, String}
    gd, ld = db.gd, db.ld
    _, n = _rfunctor(goal)
    fid = LK.PL_open_foreign_frame(ld)
    args = LK.PL_new_term_refs(ld, n)
    pvm = LK.PutVarMap()
    for i in 1:n
        LK.putSlotValue!(ld, args + i, child(goal, i + 1), pvm)
    end
    qid = LK.PL_open_query(gd, ld, nothing, flags, _rproc(db, goal), args)
    rc = Int(LK.PL_next_solution(gd, ld, qid))
    ball = if rc == Int(LK.PL_S_EXCEPTION)
        _rcanonical(lk_answer(ld, LK.PL_exception(ld, qid)))
    else
        ""
    end
    LK.PL_close_query(ld, qid)
    LK.PL_discard_foreign_frame(ld, fid)
    return (rc, ball)
end

_te_exit(t::_R) = _rf("thread_exit", t)
_te_ball(term::String)::String = "unwind(thread_exit($term))"
_te_log(t::_R) = _rf("assertz", _rf(":", _rs("user"), _rf("hl", t)))    # the log: one fact user:hl/1 per entry

function _te_logged(db::_RDB)::Vector{String}
    ans = _rcall(db, _rf("hl", _rv(1)))
    length(ans) == 1 && startswith(ans[1][1], "exception") && return String[]    # hl/1 unknown: nothing logged
    return [a for (a, _) in ans]
end

# swipl's MAIN thread: the ball `goal` raises
_te_live_main(goal::_R)::Vector{String} = _rswipl(
    _TE_CLAUSES, ();
    main_text="main :- catch(" * _rsrc(goal) * ", B, true), write_canonical(B), nl."
)

# swipl's CREATED thread running `body`: the join status, then the log
_te_live_thread(body::_R)::Vector{String} = _rswipl(
    _TE_CLAUSES, ();
    extra=":- dynamic hl/1.\n",
    main_text="main :- thread_create(" * _rsrc(body) *
              ", T, []), thread_join(T, S), write_canonical(S), nl, " *
              "forall(hl(X), (write_canonical(hl(X)), nl))."
)

const _TE_PERMISSION = "error(permission_error(exit,thread,main),context(:(system,/(thread_exit,1)),_))"

@testset "thread_exit/1 where no query handles the unwind: the permission error names the calling thread, as swipl's main thread [outside the no-threads surface: not D-0716 parity evidence]" begin
    X, Y = _rv(1), _rv(2)
    goals = (
        _te_exit(_rs("foo")),
        _te_exit(X),                                       # an unbound argument is not examined
        _te_exit(_rf("f", X, _rs("a"))),
        _te_exit(_rnil()),
        _te_exit(_rf("g", X, Y, Y)),
        _te_exit(_rf("done", _rg(1))),
        _rf("sig_atomic", _rf("tw", _rs("nested")))        # below a query of its own, no parent handles it
    )
    for goal in goals
        for flags in _TE_REFUSING
            rc, ball = _te_run(_te_db(), goal, flags)
            @test rc == Int(LK.PL_S_EXCEPTION)
            @test ball == _TE_PERMISSION
        end
        _R_SWIPL && @test _te_live_main(goal) == [_TE_PERMISSION]
    end
end

@testset "PL_Q_EXCEPT_THREAD_EXIT: the host's query gets unwind(thread_exit(Term)), Term's sharing kept [outside the no-threads surface: not D-0716 parity evidence]" begin
    @test LK.PL_Q_EXCEPT_THREAD_EXIT == UInt32(0x2000)     # SWI-Prolog.h
    A, B, C = _rv(1), _rv(2), _rv(3)
    for (term, text) in (
        (_rf("done", _rg(1)), "done(1)"),
        (_rs("foo"), "foo"),
        (_rnil(), "[]"),
        (A, "_"),                                          # no instantiation error: the ball holds the variable
        (_rf("g", A, B, B, C, A), "g(A,B,B,_,A)")
    )
        rc, ball = _te_run(_te_db(), _te_exit(term), _TE_HANDLES)
        @test rc == Int(LK.PL_S_EXCEPTION)
        @test ball == _te_ball(text)
        _R_SWIPL && @test _te_live_thread(_te_exit(term)) == ["exited($text)"]
    end
end

@testset "handles_unwind walks the parents; the flag belongs to its query alone [outside the no-threads surface: not D-0716 parity evidence]" begin
    db = _te_db()
    @test !LK.handles_unwind(db.ld, 0, LK.PL_Q_EXCEPT_THREAD_EXIT)    # no query running: none handles it
    # sig_atomic/1 opens a query of its own (PL_Q_PASS_EXCEPTION) for tw/1: only its PARENT has the flag
    goal = _rf("sig_atomic", _rf("tw", _rs("nested")))
    rc, ball = _te_run(db, goal, _TE_HANDLES)
    @test rc == Int(LK.PL_S_EXCEPTION)
    @test ball == _te_ball("nested")
    _R_SWIPL && @test _te_live_thread(goal) == ["exited(nested)"]
    # the next query on the same database does not have the flag
    rc, ball = _te_run(db, goal, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS)
    @test rc == Int(LK.PL_S_EXCEPTION)
    @test ball == _TE_PERMISSION
    @test !LK.handles_unwind(db.ld, 0, LK.PL_Q_EXCEPT_THREAD_EXIT)
end

@testset "the unwind under catch/3 and cleanup: recovery runs, the ball is raised again, as in a created thread of swipl [outside the no-threads surface: not D-0716 parity evidence]" begin
    E, X, Y, U, V, W = _rv(1), _rv(2), _rv(3), _rv(4), _rv(5), _rv(6)
    ex(t) = _te_exit(t)
    exa(a) = _te_exit(_rs(a))
    later = _te_log(_rs("later"))
    rows = (
        # name, body, Term of the ball (swipl: the join status exited(Term)), the log
        (
            "te01",
            _rf("catch", ex(_rf("done", _rg(1))), E, _te_log(E)),
            "done(1)",
            ["hl(unwind(thread_exit(done(1))))"]
        ),
        (
            "te02",                                        # the goal after catch/3 never runs
            _rconj(_rf("catch", ex(_rf("done", _rg(1))), E, _te_log(E)), later),
            "done(1)",
            ["hl(unwind(thread_exit(done(1))))"]
        ),
        (
            "te03",
            _rconj(_rf("=", X, _rs("x")), ex(_rf("g", X, Y, Y))),
            "g(x,A,A)",
            String[]
        ),
        (
            "te04",
            _rf("setup_call_cleanup", _rs("true"), exa("sc"), _te_log(_rs("cleaned"))),
            "sc",
            ["hl(cleaned)"]
        ),
        (
            "te05",                                        # unwind(U) catches it, from two clauses down
            _rf("catch", _rs("w2"), _rf("unwind", U), _te_log(_rf("got", U))),
            "deep",
            ["hl(got(thread_exit(deep)))"]
        ),
        (
            "te06",                                        # error(_,_) does not catch it
            _rf("catch", exa("q"), _rf("error", V, W), _te_log(_rf("wrong", V))),
            "q",
            String[]
        ),
        (
            "te07",                                        # a recovery that succeeds
            _rconj(_rf("catch", exa("s"), E, _rs("true")), later),
            "s",
            String[]
        ),
        (
            "te08",                                        # a recovery that fails: no other branch runs
            _ror(
                _rf("catch", exa("f"), E, _rs("fail")),
                _te_log(_rs("other_branch"))
            ),
            "f",
            String[]
        ),
        ("te09", _rnot(_rnot(exa("neg"))), "neg", String[]),
        (
            "te10",                                        # the handler sees a copy of Term
            _rf(
                "catch",
                ex(_rf("h", V)),
                _rf("unwind", _rf("thread_exit", _rf("h", W))),
                _rite(_rf("==", V, W), _te_log(_rs("same")), _te_log(_rs("copy")))
            ),
            "h(_)",
            ["hl(copy)"]
        ),
        (
            "te11",                                        # a recovery that calls thread_exit/1 itself: its ball goes on
            _rf(
                "catch",
                exa("first"),
                _rf("unwind", _rf("thread_exit", _rs("first"))),
                exa("second")
            ),
            "second",
            String[]
        )
    )
    for (name, body, term, log) in rows
        @testset "$name" begin
            db = _te_db()
            _radd!(db, _rs(name), body)
            rc, ball = _te_run(db, _rs(name), _TE_HANDLES)
            @test rc == Int(LK.PL_S_EXCEPTION)
            @test ball == _te_ball(term)
            @test _te_logged(db) == log
            _R_SWIPL && @test _te_live_thread(body) == ["exited($term)"; log]
        end
    end
end
