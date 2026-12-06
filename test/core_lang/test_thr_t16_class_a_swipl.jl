# ORIGINAL: LK-ONLY — the wait area, thread_wait/2 and thread_update/2 of THR-T16 (pl-thread.c new_wait_area .. thread_update, thread_wait_preds, unify_modified, signal_waiting_thread(s), wakeupThreads, wakeupThreadsModule). Expected values: swipl 10.1.20 (pin build) answers the goals, the option errors and the wakeups below (run twice, identical; scripts and answers in evidence/THR-T16/swipl_errors.pl, swipl_wakeups.pl, swipl_answers.txt); hand-written (swipl cannot answer): the state of the wait area, of `ld.waiting_for` and of the channels (Julia structures), the unit rows of signal_waiting_thread, which cases of retry timing are covered (a spawned thread has no standard output). Nothing prints in a thread.
# allow-new-artifact: THR-T16, the test of thread_wait/2 (wait area, wait_preds, modified, retry_every, option errors)
using Test, LogicKernel
const LK = LogicKernel

# test/core_lang/test_thr_t16_class_a_swipl.jl — what THR-T16 checks on the code (pin 18168e62):
#   * `thread_wait/2` and `thread_update/2` are in `PL_predicates_from_thread` (the latter TRANSPARENT);
#   * `new_wait_area`, `ensure_wait_area_module` (set once), `ensure_waiting_for`, `register_waiting` / `unregister_waiting` (the list of waiting threads);
#   * `thread_wait/2` on a goal that is true at once, a goal that stays false until the timeout, `modified(L)` and `wait_preds(L)`, a goal made true by an
#     assert in the main thread while another thread waits (the retry interval re-tests it: the wakeup on assert is row 4);
#   * the errors: `modified(Bound)`, a bad `db` option, `-`/`+` prefixes of `wait_preds`, a predicate of another module;
#   * rows 3-4: `signal_waiting_thread`, `updating`, `signal_waiting_threads`, `wakeupThreads`, `wakeupThreadsModule` as units (r06, r07), the notify of
#     assert and retract in `setLastModifiedPredicate!` with its flags (r08), `thread_update/2` (r09), a waiter woken by an assert from the main thread and
#     by `thread_update/2` (r10, r11), `modified(L)` (r12).
#   * THR-T17 r13: the reload of a file (`endReconsult`, `reconsultFinalizePredicate`, PORT-D1) wakes a waiter on the predicate it changes.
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
_ended(info)::Bool =
    timedwait(() -> istaskdone(info.tid::Task), 120.0) === :ok &&
    !istaskfailed(info.tid::Task)

function _spawn(gd, ld, goal::_R, alias::String)
    ok, _ = _call(ld, _CREATE3, goal, _ref_var(ld), _rlist(_rf("alias", _rs(alias))))
    @assert ok
    return gd.thread.infos[gd.thread.highest_allocated]
end
_pi(name::String, n::Int) = _rf("/", _rs(name), _rg(n))

@testset "THR-T16 r01: registration (pl-thread.c PRED_IMPL thread_wait, pl-ext.c meta spec)" begin
    names = [(e.predicate_name, e.arity) for e in LK.PL_predicates_from_thread]
    @test count(==(("thread_wait", 2)), names) == 1
    @test count(==(("thread_update", 2)), names) == 1
    e = first(e for e in LK.PL_predicates_from_thread if e.predicate_name == "thread_wait")
    @test (e.flags & LK.PL_FA_VARARGS) != 0 && (e.flags & LK.PL_FA_TRANSPARENT) == 0
    e = first(
        e for e in LK.PL_predicates_from_thread if e.predicate_name == "thread_update"
    )
    @test (e.flags & LK.PL_FA_VARARGS) != 0 && (e.flags & LK.PL_FA_TRANSPARENT) != 0      # PRED_IMPL("thread_update", 2, thread_update, PL_FA_TRANSPARENT)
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
    @test length(twf.channels) == 1 && twf.channels[1].type == LK.TWF_MODULE &&
        twf.channels[1].module_ === m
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
    @test !_run(
        gd,
        ld,
        _rf(
            "thread_wait",
            _rs("fail"),
            _rlist(_rf("retry_every", _rg(0.05)), _rf("timeout", _rg(0)))
        )
    )
    # the record and the registration are cleaned up after a call
    @test ld.waiting_for !== nothing && isempty(ld.waiting_for.channels) &&
        ld.waiting_for.registered === nothing
    # a negative timeout fails, as for thread_get_message/3
    @test !_run(gd, ld, _rf("thread_wait", _rs("true"), _rlist(_rf("timeout", _rg(-1)))))
    # modified(L) on a predicate nobody changed
    @test _run(gd, ld, _rf("assertz", _rf("t16_p", _rg(0))))
    @test _run(gd, ld, _rf("retract", _rf("t16_p", _rg(0))))
    L = _vv()
    @test _run(
        gd,
        ld,
        _rconj(
            _rf(
                "thread_wait",
                _rs("true"),
                _rlist(_rf("wait_preds", _rlist(_pi("t16_p", 1))), _rf("modified", L))
            ),
            _rf("=", L, _rnil())
        )
    )
end

@testset "THR-T16 r04: the option errors (swipl 10.1.20)" begin
    gd, ld = _gd_ld()
    @test !_run(gd, ld, _rf("thread_wait", _rs("true"), _rlist(_rf("db", _rs("x")))))
    @test _exc(ld) == ["type_error", "bool", "x"]
    @test !_run(
        gd, ld, _rf("thread_wait", _rs("true"), _rlist(_rf("modified", _rlist(_rs("a")))))
    )
    @test _exc(ld) == ["uninstantiation_error", "<other>"]
    @test !_run(
        gd, ld, _rf("thread_wait", _rs("true"), _rlist(_rf("retry_every", _rs("x"))))
    )
    @test _exc(ld) == ["type_error", "float", "x"]
    # swipl 10.1.20: `wait_preds(foo)` is NOT pinned: swipl answers true after "foreign predicate thread_wait/2 did not clear exception"
    # (thread_wait_preds returns true when PL_get_list_ex raised); `wait_preds([q/x])` and `wait_preds([foo(a)])` raise
    @test !_run(
        gd,
        ld,
        _rf(
            "thread_wait",
            _rs("true"),
            _rlist(_rf("wait_preds", _rlist(_rf("/", _rs("t16_q"), _rs("x")))))
        )
    )
    @test _exc(ld) == ["type_error", "integer", "x"]
    @test !_run(
        gd,
        ld,
        _rf(
            "thread_wait",
            _rs("true"),
            _rlist(_rf("wait_preds", _rlist(_rf("foo", _rs("a")))))
        )
    )
    @test _exc(ld) == ["type_error", "predicate_indicator", "<other>"]
    # swipl 10.1.20 answers true (no error) for `wait_preds([p/1])` on a thread_local p/1: not pinned here (see the handoff)
    # a predicate of another module than the wait module
    @test !_run(
        gd,
        ld,
        _rf(
            "thread_wait",
            _rs("true"),
            _rlist(_rf("wait_preds", _rlist(_rf(":", _rs("lists"), _pi("t16_q", 1)))))
        )
    )
    @test _exc(ld) == ["permission_error", "thread_wait", "external_procedure", "<other>"]
    # the failed call leaves nothing registered
    @test ld.waiting_for === nothing ||
        (isempty(ld.waiting_for.channels) && ld.waiting_for.registered === nothing)
end

@testset "THR-T16 r05: another thread waits on t16_p/1 and the main thread makes the goal true (retry_every re-tests it)" begin
    gd, ld = _gd_ld()
    @test _run(gd, ld, _rf("assertz", _rf("t16_p", _rg(0))))
    @test _run(gd, ld, _rf("retract", _rf("t16_p", _rg(0))))
    waiter = _rconj(
        _rf(
            "thread_wait",
            _rf("t16_p", _vv()),
            _rlist(
                _rf("wait_preds", _rlist(_pi("t16_p", 1))),
                _rf("retry_every", _rg(0.05)),
                _rf("timeout", _rg(60))
            )
        ),
        _rf("thread_send_message", _rs("main"), _rs("t16_done"))
    )
    info = _spawn(gd, ld, waiter, "t16w1")
    @test _run(gd, ld, _rf("assertz", _rf("t16_p", _rg(1))))
    @test _run(
        gd,
        ld,
        _rf(
            "thread_get_message",
            _rs("main"),
            _rs("t16_done"),
            _rlist(_rf("timeout", _rg(60)))
        )
    )
    @test _ended(info)
end

# ── rows 3-4: signalling the waiting threads, thread_update/2, the notify of assert and retract ───────────────────────────────────────────────

# A new TWF_PREDICATE channel the way `thread_wait_preds` makes it: the predicates `pis` of the module `m` go through `thread_wait_preds`.
function _pred_channels(gd, ld, m, pis::_R...)
    LK.ensure_waiting_for(ld)
    t = LK.PL_new_term_ref(ld)
    _put!(ld, t, _rlist(pis...))
    @assert LK.thread_wait_preds(gd, ld, m, t)
    return ld.waiting_for.channels
end
function _wch_pred(def, flags)
    w = LK.thread_wait_channel{_R}(LK.TWF_PREDICATE, flags)
    w.predicate = def
    return w
end
function _wch_module(m, flags)
    w = LK.thread_wait_channel{_R}(LK.TWF_MODULE, flags)
    w.module_ = m
    return w
end
_dynamic!(gd, ld, name::String) = (
    _run(gd, ld, _rf("assertz", _rf(name, _rg(0)))) &&
    _run(gd, ld, _rf("retract", _rf(name, _rg(0))))
)
_reset_waiting!(ld) = (LK.free_thread_wait(ld); LK.ensure_waiting_for(ld); ld.waiting_for)

@testset "THR-T16 r06: signal_waiting_thread and updating (hand-written: Julia structures; swipl cannot be asked for the channel records)" begin
    gd, ld = _gd_ld()
    m = LK.MODULE_user(gd)
    other = LK.lookupModule(gd, _rs("t16_other"))
    @test _dynamic!(gd, ld, "t16_s")
    # a thread that waits for nothing
    LK.free_thread_wait(ld)
    chs = _pred_channels(gd, ld, m, _pi("t16_s", 1))
    def = chs[1].predicate
    @test chs[1].type == LK.TWF_PREDICATE &&
        chs[1].flags == (LK.TWF_ASSERT | LK.TWF_RETRACT) && !chs[1].signalled
    LK.free_thread_wait(ld)
    @test LK.signal_waiting_thread(ld, _wch_pred(def, LK.TWF_ASSERT)) == 0
    # a predicate channel: the flags must meet
    chs = _pred_channels(gd, ld, m, _pi("t16_s", 1))
    twf = ld.waiting_for
    @test LK.signal_waiting_thread(ld, _wch_pred(def, UInt32(0))) == 0 && !twf.signalled &&
        !chs[1].signalled
    @test LK.signal_waiting_thread(ld, _wch_pred(def, LK.TWF_RETRACT)) == 1 &&
        twf.signalled && chs[1].signalled
    @test LK.signal_waiting_thread(ld, _wch_pred(def, LK.TWF_ASSERT)) == 0          # the thread is signalled already
    # `+Pred` waits for an assert only, `-Pred` for a retract only
    twf = _reset_waiting!(ld)
    chs = _pred_channels(gd, ld, m, _rf("+", _pi("t16_s", 1)))
    @test chs[1].flags == LK.TWF_ASSERT
    @test LK.signal_waiting_thread(ld, _wch_pred(def, LK.TWF_RETRACT)) == 0
    @test LK.signal_waiting_thread(ld, _wch_pred(def, LK.TWF_ASSERT)) == 1
    twf = _reset_waiting!(ld)
    chs = _pred_channels(gd, ld, m, _rf("-", _pi("t16_s", 1)))
    @test chs[1].flags == LK.TWF_RETRACT
    @test LK.signal_waiting_thread(ld, _wch_pred(def, LK.TWF_ASSERT)) == 0
    @test LK.signal_waiting_thread(ld, _wch_pred(def, LK.TWF_RETRACT)) == 1
    # another predicate of the same module: no
    @test _dynamic!(gd, ld, "t16_s2")
    twf = _reset_waiting!(ld)
    chs = _pred_channels(gd, ld, m, _pi("t16_s2", 1))
    @test LK.signal_waiting_thread(ld, _wch_pred(def, LK.TWF_ASSERT)) == 0
    # a module channel: any predicate of the module, or the module itself
    twf = _reset_waiting!(ld)
    LK.add_wait_for_module(ld, m)
    @test LK.signal_waiting_thread(ld, _wch_module(other, UInt32(0))) == 0
    @test LK.signal_waiting_thread(ld, _wch_module(m, UInt32(0))) == 1 && twf.signalled
    twf = _reset_waiting!(ld)
    LK.add_wait_for_module(ld, m)
    @test LK.signal_waiting_thread(ld, _wch_pred(def, LK.TWF_ASSERT)) == 1
    # a TWF_DB channel: any change; a count per channel
    twf = _reset_waiting!(ld)
    LK.add_wch(ld, LK.thread_wait_channel{_R}(LK.TWF_DB, UInt32(0)))
    LK.add_wait_for_module(ld, m)
    @test LK.signal_waiting_thread(ld, _wch_module(other, UInt32(0))) == 1
    @test twf.channels[1].signalled && !twf.channels[2].signalled
    # a thread in a transaction is not signalled
    twf = _reset_waiting!(ld)
    LK.add_wait_for_module(ld, m)
    ld.transaction.generation = LK.gen_t(1)
    @test LK.signal_waiting_thread(ld, _wch_module(m, UInt32(0))) == 0 && !twf.signalled
    ld.transaction.generation = LK.gen_t(0)
    # updating: the chain of the modules being updated
    twf = _reset_waiting!(ld)
    @test !LK.updating(ld, m)
    twf.updating = LK.module_cell{_R}(m, nothing)
    @test LK.updating(ld, m) && !LK.updating(ld, other)
    twf.updating = LK.module_cell{_R}(other, LK.module_cell{_R}(m, nothing))
    @test LK.updating(ld, m) && LK.updating(ld, other)
    LK.free_thread_wait(ld)
    @test !LK.updating(ld, m)
end

@testset "THR-T16 r07: signal_waiting_threads, wakeupThreads, wakeupThreadsModule (hand-written: Julia structures)" begin
    gd, ld = _gd_ld()
    m = LK.MODULE_user(gd)
    @test _dynamic!(gd, ld, "t16_u")
    twf = _reset_waiting!(ld)
    chs = _pred_channels(gd, ld, m, _pi("t16_u", 1))
    def = chs[1].predicate
    # nobody registered: the macros do nothing (and an area is made on demand)
    wa = @atomic m.wait
    wa === nothing || @test wa.w_head === nothing
    LK.wakeupThreads(gd, ld, def, LK.TWF_ASSERT)
    LK.wakeupThreadsModule(gd, ld, m, UInt32(0))
    @test !twf.signalled && !chs[1].signalled
    @test LK.ensure_wait_area_module(m)
    wa = @atomic m.wait
    @test LK.signal_waiting_threads(gd, ld, m, _wch_pred(def, LK.TWF_ASSERT)) == 0
    # registered: signalled, with and without the local data of the caller
    LK.register_waiting(gd, m, ld)
    @test LK.signal_waiting_threads(gd, nothing, m, _wch_pred(def, LK.TWF_ASSERT)) == 1 &&
        twf.signalled && chs[1].signalled
    twf.signalled = false
    chs[1].signalled = false
    @test LK.signal_waiting_threads(gd, ld, m, _wch_pred(def, LK.TWF_ASSERT)) == 1
    # inside a thread_update of the module: not at all
    twf.signalled = false
    chs[1].signalled = false
    twf.updating = LK.module_cell{_R}(m, nothing)
    @test LK.signal_waiting_threads(gd, ld, m, _wch_pred(def, LK.TWF_ASSERT)) == 0 &&
        !twf.signalled
    LK.wakeupThreads(gd, ld, def, LK.TWF_ASSERT)
    @test !twf.signalled
    # ... but the form without local data does not know it: the caller is another thread
    LK.wakeupThreads(gd, nothing, def, LK.TWF_ASSERT)
    @test twf.signalled && chs[1].signalled
    twf.updating = nothing
    # the macros
    twf.signalled = false
    chs[1].signalled = false
    LK.wakeupThreads(gd, ld, def, LK.TWF_RETRACT)
    @test twf.signalled && chs[1].signalled
    twf.signalled = false
    chs[1].signalled = false
    LK.wakeupThreads(gd, ld, def, UInt32(0))
    @test !twf.signalled
    LK.wakeupThreadsModule(gd, ld, m, UInt32(0))
    @test !twf.signalled                                      # a TWF_MODULE signal reaches TWF_MODULE and TWF_DB channels only
    LK.add_wait_for_module(ld, m)
    LK.wakeupThreadsModule(gd, ld, m, UInt32(0))
    @test twf.signalled && twf.channels[2].signalled && !chs[1].signalled
    # unregistered again: the list is empty and nothing is signalled
    LK.unregister_waiting(gd, m, ld)
    @test wa.w_head === nothing
    twf.signalled = false
    LK.wakeupThreadsModule(gd, ld, m, UInt32(0))
    @test !twf.signalled
    LK.free_thread_wait(ld)
end

@testset "THR-T16 r08: setLastModifiedPredicate! sets def.last_modified and wakes the waiters of a dynamic predicate; assert and retract pass TWF_ASSERT / TWF_RETRACT (swipl 10.1.20: retract wakes w/1 and -(w/1), not +(w/1))" begin
    gd, ld = _gd_ld()
    m = LK.MODULE_user(gd)
    @test _dynamic!(gd, ld, "t16_a")
    @test LK.ensure_wait_area_module(m)
    # w/1: both
    twf = _reset_waiting!(ld)
    chs = _pred_channels(gd, ld, m, _pi("t16_a", 1))
    def = chs[1].predicate
    LK.register_waiting(gd, m, ld)
    g0 = chs[1].generation
    @test g0 == def.last_modified
    @test _run(gd, ld, _rf("assertz", _rf("t16_a", _rg(1))))
    @test twf.signalled && chs[1].signalled
    @test def.last_modified > g0 && m.last_modified >= def.last_modified
    g1 = def.last_modified
    twf.signalled = false
    chs[1].signalled = false
    @test _run(gd, ld, _rf("retract", _rf("t16_a", _rg(1))))
    @test twf.signalled && chs[1].signalled && def.last_modified > g1
    LK.unregister_waiting(gd, m, ld)
    # +(w/1): an assert wakes, a retract does not; -(w/1): the other way round
    for (prefix, assert_wakes) in (("+", true), ("-", false))
        twf = _reset_waiting!(ld)
        chs = _pred_channels(gd, ld, m, _rf(prefix, _pi("t16_a", 1)))
        LK.register_waiting(gd, m, ld)
        @test _run(gd, ld, _rf("assertz", _rf("t16_a", _rg(2))))
        @test twf.signalled == assert_wakes && chs[1].signalled == assert_wakes
        twf.signalled = false
        chs[1].signalled = false
        @test _run(gd, ld, _rf("retract", _rf("t16_a", _rg(2))))
        @test twf.signalled == !assert_wakes && chs[1].signalled == !assert_wakes
        LK.unregister_waiting(gd, m, ld)
    end
    # the generation of another predicate is not touched, and the other predicate does not wake this waiter
    @test _dynamic!(gd, ld, "t16_b")
    twf = _reset_waiting!(ld)
    chs = _pred_channels(gd, ld, m, _pi("t16_a", 1))
    LK.register_waiting(gd, m, ld)
    ga = def.last_modified
    @test _run(gd, ld, _rf("assertz", _rf("t16_b", _rg(1))))
    @test !twf.signalled && def.last_modified == ga
    # a predicate that is not dynamic records its generation and wakes nobody (static clauses are added at load time)
    def.flags &= ~LK.P_DYNAMIC
    gen = gd._generation + LK.gen_t(1000)
    LK.setLastModifiedPredicate!(gd, ld, def, gen, LK.TWF_ASSERT)
    @test def.last_modified == gen && m.last_modified >= gen && !twf.signalled
    def.flags |= LK.P_DYNAMIC
    LK.setLastModifiedPredicate!(gd, ld, def, gen + LK.gen_t(1), LK.TWF_ASSERT)
    @test def.last_modified == gen + LK.gen_t(1) && twf.signalled
    # the form without local data: the same, for a caller that has none
    twf.signalled = false
    chs[1].signalled = false
    LK.setLastModifiedPredicate!(gd, def, gen + LK.gen_t(2), LK.TWF_RETRACT)
    @test def.last_modified == gen + LK.gen_t(2) && twf.signalled
    # a generation of the transaction's space is recorded in the transaction, not in the definition, and wakes nobody
    twf.signalled = false
    chs[1].signalled = false
    gl = def.last_modified
    LK.setLastModifiedPredicate!(gd, ld, def, LK.GEN_TRANSACTION_BASE, LK.TWF_ASSERT)
    @test def.last_modified == gl && !twf.signalled
    @test ld.transaction.predicates !== nothing && haskey(ld.transaction.predicates, def)
    ld.transaction.predicates = nothing
    LK.unregister_waiting(gd, m, ld)
    LK.free_thread_wait(ld)
end

@testset "THR-T16 r09: thread_update/2 (swipl 10.1.20 answers)" begin
    gd, ld = _gd_ld()
    m = LK.MODULE_user(gd)
    ud(goal, opts) = _run(gd, ld, _rf("thread_update", goal, opts))
    @test ud(_rs("true"), _rnil())
    @test ud(_rs("true"), _rlist(_rf("notify", _rs("signal"))))
    @test ud(_rs("true"), _rlist(_rf("notify", _rs("broadcast"))))
    @test !ud(_rs("fail"), _rlist(_rf("notify", _rs("signal"))))
    @test LK.PL_exception(ld, 0) == 0
    # the goal runs once: a side effect
    @test _dynamic!(gd, ld, "t16_c")
    @test ud(_rf("assertz", _rf("t16_c", _rg(7))), _rnil())
    @test _run(gd, ld, _rf("retract", _rf("t16_c", _rg(7))))
    # the module option makes the wait area of that module
    foo = LK.lookupModule(gd, _rs("t16_foo"))
    @test (@atomic foo.wait) === nothing
    @test ud(
        _rs("true"), _rlist(_rf("notify", _rs("broadcast")), _rf("module", _rs("t16_foo")))
    )
    @test (@atomic foo.wait) isa LK.thread_wait_area
    # the errors
    @test !ud(_rs("true"), _rlist(_rf("notify", _rs("bad"))))
    @test _exc(ld) == ["domain_error", "notify_option", "bad"]
    @test !ud(_rs("true"), _rlist(_rf("notify", _rg(1))))
    @test _exc(ld) == ["type_error", "atom", "<other>"]
    @test !ud(_rs("true"), _rlist(_rf("notify", _vv())))
    @test _exc(ld) == ["instantiation_error"]
    @test !ud(_rs("true"), _rs("foo"))
    @test _exc(ld) == ["type_error", "list", "foo"]
    # an exception of the goal passes (swipl: the ball x); the chain of the modules being updated is restored
    @test !ud(_rf("throw", _rs("x")), _rnil())
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
    @test ld.waiting_for !== nothing && ld.waiting_for.updating === nothing
    # after a call: the wait area's lock is free
    wa = @atomic m.wait
    @test wa isa LK.thread_wait_area && !islocked(wa.mutex)
end

@testset "THR-T16 r10: a waiter on wait_preds([p/1]) is woken by an assert of the main thread (swipl 10.1.20: ok, within 5 s of a 30 s retry)" begin
    gd, ld = _gd_ld()
    m = LK.MODULE_user(gd)
    @test _dynamic!(gd, ld, "t16_w")
    waiter = _rconj(
        _rf(
            "thread_wait",
            _rf("t16_w", _vv()),
            _rlist(
                _rf("wait_preds", _rlist(_pi("t16_w", 1))),
                _rf("retry_every", _rg(60.0)),
                _rf("timeout", _rg(120))
            )
        ),
        _rf("thread_send_message", _rs("main"), _rs("t16_done"))
    )
    info = _spawn(gd, ld, waiter, "t16w2")
    registered() = (wa=@atomic m.wait; wa !== nothing && wa.w_head !== nothing)
    @test timedwait(registered, 60.0) === :ok
    t0 = time()
    @test _run(gd, ld, _rf("assertz", _rf("t16_w", _rg(1))))
    @test _run(
        gd,
        ld,
        _rf(
            "thread_get_message",
            _rs("main"),
            _rs("t16_done"),
            _rlist(_rf("timeout", _rg(40)))
        )
    )
    @test time() - t0 < 30                                    # the retry slice is 60 s: only the signal of the assert can have woken it
    @test _ended(info)
    wa = @atomic m.wait
    @test wa.w_head === nothing && wa.w_tail === nothing      # the waiter unregistered
end

@testset "THR-T16 r11: thread_update(Goal, [notify(broadcast)]) wakes both waiters, notify(signal) at least one (swipl 10.1.20: broadcast 2; signal 2 too, not pinned)" begin
    for mode in ("broadcast", "signal")
        gd, ld = _gd_ld()
        m = LK.MODULE_user(gd)
        @test _dynamic!(gd, ld, "t16_go")
        mk(alias) = _spawn(gd, ld,
            _rf(";",
                _rf(
                    "->",
                    _rf(
                        "thread_wait",
                        _rf("t16_go", _vv()),
                        _rlist(_rf("retry_every", _rg(60.0)), _rf("timeout", _rg(20)))
                    ),
                    _rf("thread_send_message", _rs("main"), _rf("ok", _rs(alias)))
                ),
                _rf("thread_send_message", _rs("main"), _rf("to", _rs(alias)))), alias)
        i1 = mk("t16wa" * mode)
        i2 = mk("t16wb" * mode)
        two() = (
            wa=@atomic m.wait;
            wa !== nothing && wa.w_head !== nothing && wa.w_head.next !== nothing
        )
        @test timedwait(two, 60.0) === :ok
        @test _run(
            gd,
            ld,
            _rf(
                "thread_update",
                _rf("assertz", _rf("t16_go", _rg(1))),
                _rlist(_rf("notify", _rs(mode)))
            )
        )
        # a message ok(_) within 15 s
        @test _run(
            gd,
            ld,
            _rf(
                "thread_get_message",
                _rs("main"),
                _rf("ok", _vv()),
                _rlist(_rf("timeout", _rg(15)))
            )
        )
        if mode == "broadcast"
            @test _run(
                gd,
                ld,
                _rf(
                    "thread_get_message",
                    _rs("main"),
                    _rf("ok", _vv()),
                    _rlist(_rf("timeout", _rg(15)))
                )
            )
        end
        @test _ended(i1) && _ended(i2)
    end
end

@testset "THR-T16 r12: modified(L) after a change during the wait (swipl 10.1.20: L = [t16_m/1])" begin
    gd, ld = _gd_ld()
    @test _dynamic!(gd, ld, "t16_m")
    L = _vv()
    goal = _rf(
        ";",
        _rf("->", _rf("t16_m", _vv()), _rs("true")),
        _rconj(_rf("assertz", _rf("t16_m", _rg(1))), _rs("fail"))
    )
    @test _run(
        gd,
        ld,
        _rconj(
            _rf(
                "thread_wait",
                goal,
                _rlist(
                    _rf("wait_preds", _rlist(_pi("t16_m", 1))),
                    _rf("modified", L),
                    _rf("retry_every", _rg(0.05)),
                    _rf("timeout", _rg(60))
                )
            ),
            _rf("=", L, _rlist(_pi("t16_m", 1)))
        )
    )
    @test ld.waiting_for.registered === nothing && isempty(ld.waiting_for.channels)
end

@testset "THR-T17 r13: a waiter on wait_preds([t17_r/1]) is woken by the reload of a file that adds a clause (reconsultFinalizePredicate; swipl 10.1.20: woken, fast; evidence/THR-T17/swipl_reload_wakeup.pl)" begin
    gd, ld = _gd_ld()
    m = LK.MODULE_user(gd)
    mktempdir() do d
        path = joinpath(d, "t17_reload.pl")
        write(path, ":- dynamic t17_r/1.\nt17_r(1).\n")
        @test LK.load_file!(gd, ld, path) === (:ok, nothing)
        waiter = _rconj(
            _rf(
                "thread_wait",
                _rf("t17_r", _rg(2)),
                _rlist(
                    _rf("wait_preds", _rlist(_pi("t17_r", 1))),
                    _rf("retry_every", _rg(60.0)),
                    _rf("timeout", _rg(120))
                )
            ),
            _rf("thread_send_message", _rs("main"), _rs("t17_done"))
        )
        info = _spawn(gd, ld, waiter, "t17w")
        registered() = (wa=@atomic m.wait; wa !== nothing && wa.w_head !== nothing)
        @test timedwait(registered, 60.0) === :ok
        write(path, ":- dynamic t17_r/1.\nt17_r(1).\nt17_r(2).\n")
        t0 = time()
        # the reload: `endConsult` runs `endReconsult`, whose `reconsultFinalizePredicate` makes the new clause visible and notifies (TWF_ASSERT)
        @test LK.load_file!(gd, ld, path) === (:ok, nothing)
        @test _run(
            gd,
            ld,
            _rf(
                "thread_get_message",
                _rs("main"),
                _rs("t17_done"),
                _rlist(_rf("timeout", _rg(40)))
            )
        )
        @test time() - t0 < 30                                # the retry slice is 60 s: only the notify of the reload can have woken it
        @test _ended(info)
        wa = @atomic m.wait
        @test wa.w_head === nothing && wa.w_tail === nothing  # the waiter unregistered
        # the reload left the predicate with both clauses
        @test _run(gd, ld, _rf("t17_r", _rg(1))) && _run(gd, ld, _rf("t17_r", _rg(2)))
    end
end
