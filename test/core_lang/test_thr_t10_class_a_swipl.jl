# ORIGINAL: LK-ONLY — thread_signal/2, sig_pending/1, sig_remove/2, $sig_unblock/0, PL_thread_raise and executeThreadSignals of THR-T10 (design row R6 (b), first half). Expected values are written from swipl-devel 18168e62's pl-thread.c (each testset names its lines) and boot/syspred.pl (signal_is_blocked/1); swipl 10.1.20 was NOT asked (the step is edit-only), so every answer below is hand-written: a signal sent to the calling thread runs at the next signal check, in the order it was sent (swipl runs it when the call returns); `thread_signal(nosuch, true)` raises existence_error(thread, nosuch); an integer outside 1..31 raises domain_error(signal, N). The queue is observable here only because the poll is not wired yet (THR-T11): swipl runs a goal sent to itself at once, so `sig_pending/1` is empty there. The first run on a machine with swipl should compare r03. Nothing prints in a thread.
# allow-new-artifact: THR-T10, the test of thread_signal/2 and the thread-signal queue (design evidence/THREADS-SCOPE/core_design.md row R6 (b), first half)
# test/core_lang/test_thr_t10_class_a_swipl.jl — what THR-T10 added, checked on the code (pin 18168e62):
#   * `thread_signal/2` (pl-thread.c:3644-3731): the queue, the errors, the integer branch; `executeThreadSignals` (3944-4012) run by `PL_handle_signals`;
#   * `sig_pending/1` (3765), `sig_remove/2` (3791), `$sig_unblock/0` (3897), `signal_is_blocked` (3855), `updatePendingThreadSignals` (3708), `cleanThreadSignals` (3905);
#   * `PL_thread_raise` (1896), `freeThreadSignals` (4022), `is_signalled_unblocked` (pl-inline.h:625-634) as one definition.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-thread.jl, src/pl-setup.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "file_deadline.jl"))
lk_file_deadline(@__FILE__)          # a row that waits for another thread ends the file when run by itself
include(joinpath(@__DIR__, "rules_common.jl"))

# a booted database and its engine, attached to the calling task as the main thread, with an open foreign frame
function _gd_ld()
    db = _RDB()
    gd, ld = db.gd, db.ld
    ld.GD = gd
    LK.TLD_set_LD(ld)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

_ref_var(ld)::Int = LK.PL_new_term_ref(ld)

# the formal part of the pending exception as texts, the exception cleared (nothing: none pending)
function _formal(ld)::Union{Nothing, Vector{String}}
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    f = LK.child(lk_answer(ld, ex), 2)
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
_ans(ld, t::Int) = lk_answer(ld, t)

const _SIGNAL = LK.pl_thread_signal2_va
const _PENDING = LK.pl_sig_pending1_va
const _REMOVE = LK.pl_sig_remove2_va
const _CREATE3 = LK.pl_thread_create3_va
const _JOIN = LK.pl_thread_join2_va
const _SEND2 = LK.pl_thread_send_message2_va
const _GET3 = LK.pl_thread_get_message3_va
const _PEEK2 = LK.pl_thread_peek_message2_va

_opts(xs::_R...) = _rlist(xs...)
_sendgoal(name) = _rf("thread_send_message", _rs("main"), _rs(name))

# thread_get_message(main, Name, [timeout(5)])
_got(ld, name) =
    first(_call(ld, _GET3, _rs("main"), _rs(name), _opts(_rf("timeout", _rg(5.0)))))
# thread_peek_message(main, Name)
_peek(ld, name) = first(_call(ld, _PEEK2, _rs("main"), _rs(name)))

# sig_pending(L): the list
function _pending(ld)::_R
    ok, t0 = _call(ld, _PENDING, _ref_var(ld))
    @assert ok
    return _ans(ld, t0)
end

# the term `f(X)` with a fresh variable, and `m:f(X)`
function _pat(ld, f::String; m::Union{Nothing, String}=nothing)::Int
    pat = LK.PL_new_term_ref(ld)
    x = LK.PL_new_term_ref(ld)
    fd = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, LK.mk_sym(_R, Symbol(f))), 1)
    LK.PL_cons_functor(ld, pat, fd, x)
    if m !== nothing
        mr = LK.PL_new_term_ref(ld)
        LK.PL_put_atom(ld, mr, LK.mk_sym(_R, Symbol(m)))
        LK.PL_cons_functor(ld, pat, LK.FUNCTOR_colon2, mr, pat)
    end
    return pat
end

# run a goal in user through callProlog (the exception stays pending when it raises)
function _run(gd, ld, goal::_R)::Bool
    g = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, g + 1, goal)
    return LK.callProlog(gd, ld, LK.MODULE_user(gd).index, g, LK.PL_Q_PASS_EXCEPTION)
end

_ended(info)::Bool =
    timedwait(() -> istaskdone(info.task::Task), 120.0) === :ok &&
    !istaskfailed(info.task::Task)

@testset "THR-T10 r01: thread_signal/2 to the calling thread queues the goal, the handler runs it in order (pl-thread.c:3644-3731, 3944-4012)" begin
    gd, ld = _gd_ld()
    @test ld.thread_sig_head === nothing && !LK.is_signalled(ld)
    ok, _ = _call(ld, _SIGNAL, _rs("main"), _sendgoal("r1"))
    @test ok
    ok, _ = _call(ld, _SIGNAL, _rg(1), _rf(":", _rs("user"), _sendgoal("r2")))   # by id, module-qualified
    @test ok
    @test LK.is_signalled(ld) && LK.pendingGcSignal(ld, LK.SIG_THREAD_SIGNAL)
    @test ld.thread_sig_head !== nothing && ld.thread_sig_tail !== ld.thread_sig_head &&
        ld.thread_sig_head.next === ld.thread_sig_tail
    @test ld.thread_sig_head.module_ == LK.MODULE_user(gd).index &&
        !ld.thread_sig_head.blocked
    @test !_peek(ld, "r1") && !_peek(ld, "r2")                  # queued, not run
    @test lk_lock_free(gd, LK.L_THREAD)
    @test LK.PL_handle_signals(ld) == 1
    ok, t0 = _call(ld, _GET3, _rs("main"), _ref_var(ld), _opts(_rf("timeout", _rg(5.0))))
    @test ok && lk_eq(_ans(ld, t0 + 1), _rs("r1"))               # in the order sent
    ok, t0 = _call(ld, _GET3, _rs("main"), _ref_var(ld), _opts(_rf("timeout", _rg(5.0))))
    @test ok && lk_eq(_ans(ld, t0 + 1), _rs("r2"))
    @test ld.thread_sig_head === nothing && ld.thread_sig_tail === nothing    # cleanThreadSignals
    @test !LK.is_signalled(ld) && ld.critical == 0 && lk_lock_free(gd, LK.L_THREAD)
    # nothing queued: the handler does nothing
    LK.raiseSignal(ld, LK.SIG_THREAD_SIGNAL)
    @test LK.PL_handle_signals(ld) == 1 && ld.exception_term == 0
    # a goal that fails is dropped without an error
    ok, _ = _call(ld, _SIGNAL, _rs("main"), _rs("fail"))
    @test ok && LK.PL_handle_signals(ld) == 1 && ld.exception_term == 0 &&
        ld.thread_sig_head === nothing
end

@testset "THR-T10 r02: sig_pending/1 and sig_remove/2 (pl-thread.c:3765-3832, 3905-3925)" begin
    gd, ld = _gd_ld()
    @test lk_eq(_pending(ld), _rnil())
    ok, _ = _call(ld, _SIGNAL, _rs("main"), _rf("foo", _rg(1)))
    ok &= first(_call(ld, _SIGNAL, _rs("main"), _rf(":", _rs("bar"), _rf("foo", _rg(5)))))
    ok &= first(_call(ld, _SIGNAL, _rs("main"), _rf("foo", _rg(3))))
    @test ok
    # the goals of the list's module are bare, the others are qualified
    @test lk_eq(
        _pending(ld),
        _rlist(
            _rf("foo", _rg(1)), _rf(":", _rs("bar"), _rf("foo", _rg(5))), _rf("foo", _rg(3))
        )
    )
    # sig_remove(foo(_), L): the goals of the module of the pattern that unify; the others stay
    ok, t0 = _call(ld, _REMOVE, _pat(ld, "foo"), _ref_var(ld))
    @test ok && lk_eq(_ans(ld, t0 + 1), _rlist(_rf("foo", _rg(1)), _rf("foo", _rg(3))))
    @test lk_eq(_pending(ld), _rlist(_rf(":", _rs("bar"), _rf("foo", _rg(5)))))
    # the removed entries stay in the queue until a signal ran (cleanThreadSignals)
    @test ld.thread_sig_head !== nothing && ld.thread_sig_head.goal === nothing
    # a pattern that matches nothing: the empty list
    ok, t0 = _call(ld, _REMOVE, _pat(ld, "baz"), _ref_var(ld))
    @test ok && lk_eq(_ans(ld, t0 + 1), _rnil())
    ok, t0 = _call(ld, _REMOVE, _pat(ld, "foo", m="bar"), _ref_var(ld))
    @test ok && lk_eq(_ans(ld, t0 + 1), _rlist(_rf(":", _rs("bar"), _rf("foo", _rg(5)))))
    @test lk_eq(_pending(ld), _rnil())
    # the handler skips the erased entries; no goal ran, so no cleanup yet
    @test LK.PL_handle_signals(ld) == 1 && ld.thread_sig_head !== nothing
    # one more signal runs and the cleanup drops every erased entry
    ok, _ = _call(ld, _SIGNAL, _rs("main"), _sendgoal("r_clean"))
    @test ok && LK.PL_handle_signals(ld) == 1 && _got(ld, "r_clean")
    @test ld.thread_sig_head === nothing && ld.thread_sig_tail === nothing
    @test lk_lock_free(gd, LK.L_THREAD)
end

@testset "THR-T10 r03: thread_signal/2 refuses what upstream refuses (pl-thread.c:3644-3731)" begin
    gd, ld = _gd_ld()
    rows = (
        (_rs("nosuch"), _rs("true"), ["existence_error", "thread", "nosuch"]),
        (_rg(99), _rs("true"), ["existence_error", "thread", "<other>"]),
        (_rf("foo", _rg(1)), _rs("true"), ["type_error", "thread", "<other>"]),
        (_rnil(), _rs("true"), ["type_error", "thread", "[]"]),      # `[]` is no text atom, so no alias (swipl 10.1.20)
        (_rs("main"), _rg(40), ["domain_error", "signal", "<other>"]),
        (_rs("main"), _rg(0), ["domain_error", "signal", "<other>"]),
        (_rs("main"), _rg(-3), ["domain_error", "signal", "<other>"])
    )
    for (t, g, formal) in rows
        ok, _ = _call(ld, _SIGNAL, t, g)
        @test !ok && _formal(ld) == formal
        @test ld.thread_sig_head === nothing && !LK.is_signalled(ld)
    end
    # a signal number is raised in the thread, nothing is queued
    ok, _ = _call(ld, _SIGNAL, _rs("main"), _rg(10))
    @test ok && ld.thread_sig_head === nothing && LK.pendingSignal(ld, 10) == 1
    LK.resetSignals!(ld)
    LK.updateAlerted(ld)
    # a signal number for a name that is no thread: false with the error raised (the C of 10.1.21)
    ok, _ = _call(ld, _SIGNAL, _rs("nosuch"), _rg(10))
    @test !ok && _formal(ld) == ["existence_error", "thread", "nosuch"] &&
        !LK.is_signalled(ld)
    # a thread that has ended is not alive: existence_error, nothing queued
    ok, _ = _call(ld, _CREATE3, _rs("true"), _ref_var(ld), _opts(_rf("alias", _rs("e1"))))
    @test ok
    info = LK.symbol_thread_handle(gd, gd.thread.thread_table[LK.sym_key(_rs("e1"))]).info
    @test _ended(info) && !LK.is_alive(info.status)
    ok, _ = _call(ld, _SIGNAL, _rs("e1"), _rs("true"))
    @test !ok && _formal(ld) == ["existence_error", "thread", "e1"]
    ok, _ = _call(ld, _SIGNAL, _rs("e1"), _rg(10))               # a signal number: false (the C of 10.1.21)
    @test !ok && _formal(ld) == ["existence_error", "thread", "e1"] &&
        lk_lock_free(gd, LK.L_THREAD)
    @test info.thread_data === nothing                           # free_prolog_thread: an ended thread has no local data, so nothing is queued
    # a record that is not alive and still holds an engine: the status alone refuses it (pl-thread.c:3897 `is_alive`), nothing is queued
    info.thread_data = ld
    head = ld.thread_sig_head
    ok, _ = _call(ld, _SIGNAL, _rs("e1"), _rs("true"))
    @test !ok && _formal(ld) == ["existence_error", "thread", "e1"] &&
        ld.thread_sig_head === head
    info.thread_data = nothing
    ok, _ = _call(ld, _JOIN, _rs("e1"), _ref_var(ld))
    @test ok && lk_lock_free(gd, LK.L_THREAD)
end

@testset "THR-T10 r04: blocked signals, `\$sig_unblock` and updatePendingThreadSignals (pl-thread.c:3708, 3855-3903; boot/syspred.pl:1604)" begin
    gd, ld = _gd_ld()
    blocked = _rlist(_rf(":", _rs("user"), _sendgoal("b1")))
    @test _run(gd, ld, _rf("nb_setval", _rs("\$sig_blocked"), blocked))
    ok, _ = _call(ld, _SIGNAL, _rs("main"), _sendgoal("b1"))
    ok &= first(_call(ld, _SIGNAL, _rs("main"), _sendgoal("r_ok")))
    @test ok
    @test LK.PL_handle_signals(ld) == 1 && ld.exception_term == 0
    @test _got(ld, "r_ok") && !_peek(ld, "b1")                   # the blocked one did not run
    @test ld.thread_sig_head === nothing || ld.thread_sig_head.blocked
    @test lk_eq(_pending(ld), _rlist(_sendgoal("b1")))
    @test ld.critical == 0
    # all that is left is blocked: nothing is raised again
    @test !LK.is_signalled(ld)
    LK.updatePendingThreadSignals(ld)
    @test !LK.is_signalled(ld)
    # $sig_unblock unblocks and raises; the list still names the goal, so it is blocked again
    @test LK.pl_sig_unblock0_va(ld, _ref_var(ld), 0, _CTX) == LK.FTRUE
    @test LK.is_signalled(ld) && !ld.thread_sig_head.blocked
    @test LK.PL_handle_signals(ld) == 1 && ld.thread_sig_head.blocked && !_peek(ld, "b1")
    # with an empty list it runs
    @test _run(gd, ld, _rf("nb_setval", _rs("\$sig_blocked"), _rnil()))
    @test LK.pl_sig_unblock0_va(ld, _ref_var(ld), 0, _CTX) == LK.FTRUE
    @test LK.PL_handle_signals(ld) == 1 && _got(ld, "b1")
    @test ld.thread_sig_head === nothing
    # unblocking nothing raises nothing
    @test LK.pl_sig_unblock0_va(ld, _ref_var(ld), 0, _CTX) == LK.FTRUE &&
        !LK.is_signalled(ld)
    # updatePendingThreadSignals raises when an unblocked signal is queued but its bit is gone
    ok, _ = _call(ld, _SIGNAL, _rs("main"), _sendgoal("u1"))
    LK.clearGcSignal!(ld, LK.SIG_THREAD_SIGNAL)
    @test ok && !LK.is_signalled(ld)
    LK.updatePendingThreadSignals(ld)
    @test LK.is_signalled(ld) && LK.PL_handle_signals(ld) == 1 && _got(ld, "u1")
    # a blocked entry is skipped by executeThreadSignals
    ok, _ = _call(ld, _SIGNAL, _rs("main"), _sendgoal("u2"))
    ld.thread_sig_head.blocked = true
    @test LK.PL_handle_signals(ld) == 1 && !_peek(ld, "u2") &&
        ld.thread_sig_head !== nothing
    ld.thread_sig_head.blocked = false
    LK.updatePendingThreadSignals(ld)
    @test LK.PL_handle_signals(ld) == 1 && _got(ld, "u2")
end

@testset "THR-T10 r05: an exception of a signal goal stops the handler; the rest stays queued (pl-thread.c:3944-4012)" begin
    gd, ld = _gd_ld()
    ld.depth_info_limit = 77
    ok, _ = _call(ld, _SIGNAL, _rs("main"), _rf("throw", _rs("oops")))
    ok &= first(_call(ld, _SIGNAL, _rs("main"), _sendgoal("r_after")))
    @test ok
    @test LK.PL_handle_signals(ld) == -1
    ex = LK.PL_exception(ld, 0)
    @test ex != 0 && lk_eq(_ans(ld, ex), _rs("oops"))
    LK.PL_clear_exception(ld)
    @test ld.critical == 0 && ld.depth_info_limit == 77
    @test !_peek(ld, "r_after")
    @test lk_eq(_pending(ld), _rlist(_sendgoal("r_after")))     # the first was erased before it ran
    @test LK.is_signalled(ld)                                   # resumeAfterException: updatePendingThreadSignals (pl-wam.c:1984)
    @test LK.PL_handle_signals(ld) == 1 && _got(ld, "r_after")
    @test ld.thread_sig_head === nothing && ld.depth_info_limit == 77
    # a signal queued by a signal goal is not run by the pass that queued it (the tail at its start); the loop of handleSignals
    # sees the bit it raised and runs the handler once more, as upstream's does
    ok, _ = _call(
        ld, _SIGNAL, _rs("main"), _rf("thread_signal", _rs("main"), _sendgoal("late"))
    )
    @test ok && LK.PL_handle_signals(ld) == 2 && _got(ld, "late")
    @test ld.thread_sig_head === nothing && ld.critical == 0
end

@testset "THR-T10 r06: a thread waiting on a message runs a signal sent to it (pl-thread.c:3644-3731, 1831-1893)" begin
    gd, ld = _gd_ld()
    ok, t0 = _call(
        ld,
        _CREATE3,
        _rf("thread_get_message", _rs("go")),
        _ref_var(ld),
        _opts(_rf("alias", _rs("s1")))
    )
    @test ok
    info = LK.symbol_thread_handle(gd, gd.thread.thread_table[LK.sym_key(_rs("s1"))]).info
    ok, _ = _call(ld, _SIGNAL, _rs("s1"), _sendgoal("from_s1"))
    @test ok && lk_lock_free(gd, LK.L_THREAD)
    @test _got(ld, "from_s1")                                   # the waiter woke, ran the goal in its own engine
    @test info.status == LK.PL_THREAD_RUNNING || info.status == LK.PL_THREAD_CREATED
    ok, _ = _call(ld, _SEND2, _rs("s1"), _rs("go"))
    @test ok && _ended(info)
    ok, t1 = _call(ld, _JOIN, _rs("s1"), _ref_var(ld))
    @test ok && lk_eq(_ans(ld, t1 + 1), _rs("true"))
end

@testset "THR-T10 r07: PL_thread_raise, freeThreadSignals, is_signalled_unblocked, the registration (pl-thread.c:1896, 4022; pl-inline.h:625-634)" begin
    gd, ld = _gd_ld()
    # PL_thread_raise: the calling thread by its id; an OS signal has its pending bit too; out-of-range ids and numbers above MAXSIGNAL answer false
    @test LK.PL_thread_raise(ld, 1, LK.SIG_THREAD_SIGNAL) &&
        LK.pendingGcSignal(ld, LK.SIG_THREAD_SIGNAL)
    LK.clearGcSignal!(ld, LK.SIG_THREAD_SIGNAL)
    @test !LK.PL_thread_raise(ld, 0, LK.SIG_THREAD_SIGNAL) &&
        !LK.PL_thread_raise(ld, 99, LK.SIG_THREAD_SIGNAL)
    @test LK.PL_thread_raise(ld, 1, 10) && LK.pendingSignal(ld, 10) == 1
    @test LK.clearGcSignal!(ld, 10)
    @test !LK.PL_thread_raise(ld, 1, 0) && !LK.PL_thread_raise(ld, 1, LK.MAXSIGNAL + 1) &&
        !LK.is_signalled(ld)
    # another thread's record: its own local data gets the bit; a record without a local data answers false
    info = LK.alloc_thread(gd)
    tld = info.thread_data
    @test !LK.PL_thread_raise(ld, info.pl_tid, LK.SIG_THREAD_SIGNAL)   # PL_THREAD_RESERVED is refused as upstream's
    info.status = LK.PL_THREAD_RUNNING
    @atomic tld.magic = LK.LD_MAGIC                         # started: `initialise_thread`
    @test LK.PL_thread_raise(ld, info.pl_tid, LK.SIG_THREAD_SIGNAL) &&
        LK.pendingGcSignal(tld, LK.SIG_THREAD_SIGNAL) && !LK.is_signalled(ld)
    info.thread_data = nothing
    @test !LK.PL_thread_raise(ld, info.pl_tid, LK.SIG_THREAD_SIGNAL)
    info.thread_data = tld
    info.status = LK.PL_THREAD_UNUSED
    @test !LK.PL_thread_raise(ld, info.pl_tid, LK.SIG_THREAD_SIGNAL)
    # freeThreadSignals drops the queue
    ok, _ = _call(ld, _SIGNAL, _rs("main"), _rf("foo", _rg(1)))
    ok &= first(_call(ld, _SIGNAL, _rs("main"), _rf("foo", _rg(2))))
    @test ok && ld.thread_sig_head !== nothing
    LK.freeThreadSignals(ld)
    @test ld.thread_sig_head === nothing && ld.thread_sig_tail === nothing
    LK.clearGcSignal!(ld, LK.SIG_THREAD_SIGNAL)
    # is_alive
    @test LK.is_alive(LK.PL_THREAD_CREATED) && LK.is_alive(LK.PL_THREAD_RUNNING)
    @test !LK.is_alive(LK.PL_THREAD_SUCCEEDED) && !LK.is_alive(LK.PL_THREAD_EXITED) &&
        !LK.is_alive(LK.PL_THREAD_FAILED) && !LK.is_alive(LK.PL_THREAD_UNUSED)
    # one definition of is_signalled_unblocked: `is_signalled() && !LD->critical`
    @test length(methods(LK.is_signalled_unblocked)) == 1
    LK.raiseSignal(ld, LK.SIG_THREAD_SIGNAL)
    @test LK.is_signalled_unblocked(ld)
    ld.critical = 1
    @test LK.is_signalled(ld) && !LK.is_signalled_unblocked(ld)
    @test LK.PL_handle_signals(ld) == 0                         # a critical region: nothing is handled
    ld.critical = 0
    @test LK.PL_handle_signals(ld) == 1
    # the registration
    @test length(LK.PL_predicates_from_thread) >= 21
    ext(n, k) = only(
        filter(
            x -> x.predicate_name == n && x.arity == k,
            collect(LK.PL_predicates_from_thread)
        )
    )
    @test (
        ext("thread_signal", 2).flags &
        (LK.PL_FA_VARARGS | LK.PL_FA_TRANSPARENT | LK.PL_FA_ISO)
    ) == (LK.PL_FA_VARARGS | LK.PL_FA_TRANSPARENT | LK.PL_FA_ISO)
    @test (ext("sig_pending", 1).flags & LK.PL_FA_TRANSPARENT) != 0 &&
        (ext("sig_pending", 1).flags & LK.PL_FA_ISO) == 0
    @test (ext("sig_remove", 2).flags & LK.PL_FA_TRANSPARENT) != 0
    @test (ext("\$sig_unblock", 0).flags & LK.PL_FA_VARARGS) != 0 &&
        (ext("\$sig_unblock", 0).flags & LK.PL_FA_TRANSPARENT) == 0
end

# pl-thread.c thread_signal: `sg->goal = PL_record(goal)` stays with the queued signal (`sg = NULL` after queuing keeps it
# from `PL_erase`); executeThreadSignals erases it after the run (kills T10-M2). Written from the C.
function _sigrefs(ld, s::Symbol)
    w = LK._atom_word!(ld, LK.mk_sym(_R, s))
    rec = LK.fetchAtomArray(ld.atoms, LK.indexAtom(w))
    return LK.ATOM_REF_COUNT(@atomic rec.references)
end

@testset "THR-T10 r08: a queued goal holds its atoms until it ran (pl-thread.c:3644-3731, 3944-4012)" begin
    gd, ld = _gd_ld()
    goal = _rf("atom", _rs("sig_held"))
    n = _sigrefs(ld, :sig_held)
    ok, _ = _call(ld, _SIGNAL, _rs("main"), goal)
    @test ok
    @test _sigrefs(ld, :sig_held) == n + 1                   # queued: the record holds the atom
    @test LK.PL_handle_signals(ld) == 1 && ld.thread_sig_head === nothing
    @test _sigrefs(ld, :sig_held) == n
end
