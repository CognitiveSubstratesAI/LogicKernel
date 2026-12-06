# ORIGINAL: LK-ONLY — the wait area and thread_wait/2 of THR-T16 rows 1-2 (pl-thread.c new_wait_area .. thread_wait, thread_wait_preds, unify_modified, thread_wait_options). Expected values: swipl 10.1.20 (pin build) answers the goals and the option errors below (recorded in evidence/THR-T16/handoff.md when run); hand-written (swipl cannot answer): the state of the wait area and of `ld.waiting_for` after a call (Julia structures), which cases of retry timing are covered (a spawned thread has no standard output). Nothing prints in a thread.
# allow-new-artifact: THR-T16, the test of thread_wait/2 (wait area, wait_preds, modified, retry_every, option errors)
using Test, LogicKernel
const LK = LogicKernel

# test/core_lang/test_thr_t16_class_a_swipl.jl — what THR-T16 (rows 1-2) checks on the code (pin 18168e62):
#   * `thread_wait/2` is in `PL_predicates_from_thread` and has the "0:" meta spec; `thread_update/2` is not registered yet (rows 3-4);
#   * `new_wait_area`, `ensure_wait_area_module` (set once), `ensure_waiting_for`, `register_waiting` / `unregister_waiting` (the list of waiting threads);
#   * `thread_wait/2` on a goal that is true at once, a goal that stays false until the timeout, `modified(L)` and `wait_preds(L)`, a goal made true by an
#     assert in the main thread while another thread waits (the retry interval re-tests it: the wakeup on assert is row 4);
#   * the errors: `modified(Bound)`, a bad `db` option, `-`/`+` prefixes of `wait_preds`, a predicate of another module.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).

# TERM TYPES PER CHUNK: ALL — src/pl-thread.jl, src/pl-incl.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

function _gd_ld()
    db = _RDB()
    gd, ld = db.gd, db.ld
    ld.GD = gd
    LK.TLD_set_LD(ld)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end
_ref_var(ld)::Int = LK.PL_new_term_ref(ld)
_vv() = LK.mk_var(_R, LK.fresh_var_keys!(1))

function _exc(ld)::Union{Nothing, Vector{String}}
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    e = lk_answer(ld, ex)
    f = LK.child(e, 2)
    out = String[]
    if LK.kind(f) === LK.SYM
        push!(out, LK.sym_text(f))
    else
        for i in 1:LK.nchildren(f)
            c = LK.child(f, i)
            push!(out, LK.kind(c) === LK.SYM ? LK.sym_text(c) : "<other>")
        end
    end
    LK.PL_clear_exception(ld)
    return out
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

const _CREATE3 = LK.pl_thread_create3_va

function _run(gd, ld, goal::_R)::Bool
    g = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, g + 1, goal)
    return LK.callProlog(gd, ld, LK.MODULE_user(gd).index, g, LK.PL_Q_PASS_EXCEPTION)
end
_ended(info)::Bool = timedwait(() -> istaskdone(info.tid::Task), 120.0) === :ok && !istaskfailed(info.tid::Task)

function _spawn(gd, ld, goal::_R, alias::String)
    ok, _ = _call(ld, _CREATE3, goal, _ref_var(ld), _rlist(_rf("alias", _rs(alias))))
    @assert ok
    return gd.thread.infos[gd.thread.highest_allocated]
end
_pi(name::String, n::Int) = _rf("/", _rs(name), _rg(n))

@testset "THR-T16 r01: registration (pl-thread.c PRED_IMPL thread_wait, pl-ext.c meta spec)" begin
    names = [(e.predicate_name, e.arity) for e in LK.PL_predicates_from_thread]
    @test count(==(("thread_wait", 2)), names) == 1
    @test count(==(("thread_update", 2)), names) == 0     # rows 3-4
    e = first(e for e in LK.PL_predicates_from_thread if e.predicate_name == "thread_wait")
    @test (e.flags & LK.PL_FA_VARARGS) != 0 && (e.flags & LK.PL_FA_TRANSPARENT) == 0
    @test LK.TWF_DB == 0 && LK.TWF_MODULE == 1 && LK.TWF_PREDICATE == 2
    @test LK.TWF_ASSERT == 0x0001 && LK.TWF_RETRACT == 0x0002
end

@testset "THR-T16 r02: the wait area and the registration list (hand-written: Julia structures)" begin
    gd, ld = _gd_ld()
    m = LK.MODULE_user(gd)
    @test (@atomic m.wait) === nothing
    @test LK.ensure_wait_area_module(m)
    wa = @atomic m.wait
    @test wa isa LK.thread_wait_area && wa.w_head === nothing && wa.w_tail === nothing
    @test LK.ensure_wait_area_module(m) && (@atomic m.wait) === wa   # set once
    @test ld.waiting_for === nothing
    @test LK.ensure_waiting_for(ld) && ld.waiting_for isa LK.thread_wait_for
    twf = ld.waiting_for
    @test LK.ensure_waiting_for(ld) && ld.waiting_for === twf
    c = LK.register_waiting(gd, m, ld)
    @test wa.w_head === c && wa.w_tail === c && c.ld === ld && twf.registered === c
    @test LK.register_waiting(gd, m, ld) === c               # once
    LK.unregister_waiting(gd, m, ld)
    @test wa.w_head === nothing && wa.w_tail === nothing && twf.registered === nothing
    LK.add_wait_for_module(ld, m)
    @test length(twf.channels) == 1 && twf.channels[1].type == LK.TWF_MODULE && twf.channels[1].module_ === m
    @test (m.flags & LK.M_WAITED_FOR) != 0
    LK.free_thread_wait(ld)
    @test ld.waiting_for === nothing
end

@testset "THR-T16 r03: thread_wait/2 answers (swipl 10.1.20)" begin
    gd, ld = _gd_ld()
    @test _run(gd, ld, _rf("thread_wait", _rs("true"), _rnil()))
    @test _run(gd, ld, _rf("thread_wait", _rs("true"), _rlist(_rf("db", _rs("true")))))
    @test !_run(gd, ld, _rf("thread_wait", _rs("fail"), _rlist(_rf("timeout", _rg(0)))))
    @test LK.PL_exception(ld, 0) == 0
    @test !_run(gd, ld, _rf("thread_wait", _rs("fail"), _rlist(_rf("retry_every", _rg(0.05)), _rf("timeout", _rg(0)))))
    # the record and the registration are cleaned up after a call
    @test ld.waiting_for !== nothing && isempty(ld.waiting_for.channels) && ld.waiting_for.registered === nothing
    # a negative timeout fails, as for thread_get_message/3
    @test !_run(gd, ld, _rf("thread_wait", _rs("true"), _rlist(_rf("timeout", _rg(-1)))))
    # modified(L) on a predicate nobody changed
    @test _run(gd, ld, _rf("assertz", _rf("t16_p", _rg(0))))
    @test _run(gd, ld, _rf("retract", _rf("t16_p", _rg(0))))
    L = _vv()
    @test _run(gd, ld, _rconj(
        _rf("thread_wait", _rs("true"), _rlist(_rf("wait_preds", _rlist(_pi("t16_p", 1))), _rf("modified", L))),
        _rf("=", L, _rnil()),
    ))
end

@testset "THR-T16 r04: the option errors (swipl 10.1.20)" begin
    gd, ld = _gd_ld()
    @test !_run(gd, ld, _rf("thread_wait", _rs("true"), _rlist(_rf("db", _rs("x")))))
    @test _exc(ld) == ["type_error", "bool", "x"]
    @test !_run(gd, ld, _rf("thread_wait", _rs("true"), _rlist(_rf("modified", _rlist(_rs("a"))))))
    @test _exc(ld) == ["uninstantiation_error", "<other>"]
    @test !_run(gd, ld, _rf("thread_wait", _rs("true"), _rlist(_rf("retry_every", _rs("x")))))
    @test _exc(ld) !== nothing
    @test !_run(gd, ld, _rf("thread_wait", _rs("true"), _rlist(_rf("wait_preds", _rs("foo")))))
    @test _exc(ld) !== nothing
    # a predicate of another module than the wait module
    @test !_run(gd, ld, _rf("thread_wait", _rs("true"), _rlist(_rf("wait_preds", _rlist(_rf(":", _rs("lists"), _pi("t16_q", 1)))))))
    @test _exc(ld) == ["permission_error", "thread_wait", "external_procedure", "<other>"]
    # the failed call leaves nothing registered
    @test ld.waiting_for === nothing || (isempty(ld.waiting_for.channels) && ld.waiting_for.registered === nothing)
end

@testset "THR-T16 r05: another thread waits on t16_p/1 and the main thread makes the goal true (retry_every re-tests it)" begin
    gd, ld = _gd_ld()
    @test _run(gd, ld, _rf("assertz", _rf("t16_p", _rg(0))))
    @test _run(gd, ld, _rf("retract", _rf("t16_p", _rg(0))))
    waiter = _rconj(
        _rf("thread_wait", _rf("t16_p", _vv()), _rlist(_rf("wait_preds", _rlist(_pi("t16_p", 1))), _rf("retry_every", _rg(0.05)), _rf("timeout", _rg(60)))),
        _rf("thread_send_message", _rs("main"), _rs("t16_done")),
    )
    info = _spawn(gd, ld, waiter, "t16w1")
    @test _run(gd, ld, _rf("assertz", _rf("t16_p", _rg(1))))
    @test _run(gd, ld, _rf("thread_get_message", _rs("main"), _rs("t16_done"), _rlist(_rf("timeout", _rg(60)))))
    @test _ended(info)
end
