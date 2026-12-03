# ORIGINAL: LK-ONLY — the rows of thread_signal/2, sig_pending/1, sig_remove/2 and `$sig_unblock` (THR-SIG1): the kernel functions are called directly from Julia (the Prolog flag `threads` stays false and the predicates are registered at THR-FLIP); the expected values come from swipl 10.1.20 (~/.local/bin/swipl, evidence/THR-SIG1/probes/sig1_probes.out), each row naming its probe.
# test/thread/test_thread_signal.jl — step THR-SIG1 (design evidence/DISPATCH/threads_design.md; evidence/THR-SIG1/handoff.md).
# The threads are Julia Tasks made by `pl_thread_create` (as test/thread/test_thread_create.jl); the main side signals them with
# `pl_thread_signal` and reads what they send to the `main` queue. A child sends `ready(R)` to main before it blocks, so the main side does not
# sleep (swipl's probes sleep 0.2 s). The rows:
#   * sg01 (s1) a signal to a thread blocked in thread_get_message runs its goal, then the wait resumes: sig_ran, got(hello), true;
#   * sg02 (s2) a signal to a thread that runs `loop :- loop.` (the VM poll): throw(stop) ends it: exception(stop);
#   * sg03 (s3) the signals queued on a blocked thread run in order: a, b, c; sg04 (s4) a goal that throws reaches the thread's catch: caught(boom);
#   * sg05 (s8) a goal that fails lets the wait resume: got(x), true;
#   * sg06 (s5, s6) a finished, an unknown (alias, number) and a joined thread: existence_error(thread, X), the call fails;
#   * sg07 (s7) a variable thread: instantiation_error; f(x): type_error(thread, f(x)); the integers 0, 42 and 99: domain_error(signal, N);
#   * sg08 (s10, THE MAIN THREAD) `sig_block/1`, `sig_pending/1`, `sig_remove/2` and the module qualification of the signal queue, on the main
#     thread signalling itself (the probe uses a child thread: the main thread is the only one whose `sig_block` list this file can fill without
#     the registered predicates, `sig_block/1` being a booted Prolog predicate; a signal to the main thread from another thread is refused by name,
#     DIVERGES in src/pl-thread.jl, path THR-FLIP): the blocked goal stays queued across a poll, the unblocked one (`bar:sg_ran(2)`) runs;
#     sig_pending/1 answers [sg_ran(1)], sig_remove(sg_ran(_), R) answers [sg_ran(1)], sig_pending/1 then []; sg09 (kernel-only, no swipl value:
#     `unblock_signals`, `updatePendingThreadSignals`) once the block list is emptied `$sig_unblock` makes the blocked goal run at the next poll;
#     sg10 (kernel-only; the lists are read from `append_signal`, pl-thread.c:3730-3755: a goal of another module than the list's is qualified).
# The probes (swipl 10.1.20, 2026-12-03, `swipl -q sig1_probes.pl`): s1 sig_ran got(hello) true, s2 exception(stop), s3 a b c true, s4 caught(boom) true,
# s5 and s6 error(existence_error(thread, X), context(system:thread_signal/2, _)), s7 instantiation_error, type_error(thread,f(x)),
# domain_error(signal,0), (99, 42), s8 got(x) true, s10 pending([foo(1)]) removed([foo(1)]) pending2([]) true (foo(2) ran).
# NOT RUN when written (edit-only, 2026-12-03): every row is "UNVERIFIED on the kernel: the gate decides". The rows need a booted database
# (`$syspreds:signal_is_blocked/1` is called by `signal_is_blocked`).
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the rows build goals and read statuses through the FLI on the term layer: src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const _SG = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_sgs(x) = lk_sym(_SG, Symbol(x))
_sgi(n::Int) = lk_gnd(_SG, n)
_sgc(f, args...) = mk_expr(_SG, _SG[_sgs(f), args...])
_sgv() = mk_var(_SG, LK.fresh_var_keys!(1))

const _SG_PRELUDE = """
sg_take(M) :- thread_get_message(main, M, [timeout(30)]).
sg_mkq(A) :- message_queue_create(_, [alias(A)]).
sg_w(Q, R) :- thread_send_message(main, ready(R)), thread_get_message(Q, M), thread_send_message(main, got(M)).
sg_w0(Q, R) :- thread_send_message(main, ready(R)), thread_get_message(Q, _).
sg_c(Q, R) :- thread_send_message(main, ready(R)), catch(thread_get_message(Q, _), E, thread_send_message(main, caught(E))).
sg_busy(R) :- thread_send_message(main, ready(R)), sg_loop.
sg_loop :- sg_loop.
sg_ran(X) :- thread_send_message(main, ran(X)).
sg_send(Q, M) :- thread_send_message(Q, M).
sg_block :- sig_block(user:sg_ran(_)).
sg_unblock_all :- nb_setval('\$sig_blocked', []).
sg_poll :- sg_poll2, true.
sg_poll2.
sg_pend1(L) :- L == [sg_ran(1)].
sg_nil(L) :- L == [].
sg_pend89(L) :- L == [sg_ran(8), bar:sg_ran(9)].
sg_pendbar(L) :- L == [bar:sg_ran(9)].
sg_pend8(L) :- L == [sg_ran(8)].
sg_block2 :- sig_block(user:sg_ran(_)), sig_block(bar:sg_ran(_)).
"""

"A booted kernel with the prelude consulted: `(gd, ld)`, `ld.GD` set (the functions run outside a query)."
function _sg_kernel()
    f = joinpath(mktempdir(), "sg.pl")
    write(f, _SG_PRELUDE)
    gd = LK.PL_global_data{_SG}()
    ld = LK.PL_local_data{_SG}(gd)
    st, _ = LK.load_file!(gd, ld, f)
    @assert st === :ok
    ld.GD = gd
    return gd, ld
end

"A new term reference holding `t`."
function _sgref(ld, t)
    r = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, r + 1, t, LK.PutVarMap())
    return r
end

"Call the goal `t` once in `user`: `(succeeded, the goal's answer)`."
function _sgcall(gd, ld, t)
    r = _sgref(ld, t)
    ok = LK.callProlog(gd, ld, LK.MODULE_user(gd).index, r, LK.PL_Q_CATCH_EXCEPTION, nothing)
    return ok, (ok ? lk_answer(ld, r) : nothing)
end

"`sg_take(M)` on the main thread: the next message of the `main` queue (a timeout of 30 s: `nothing`)."
function _sgtake(gd, ld)
    r = _sgref(ld, _sgc(:sg_take, _sgv()))
    ok = LK.callProlog(gd, ld, LK.MODULE_user(gd).index, r, LK.PL_Q_CATCH_EXCEPTION, nothing)
    ok || return nothing
    a = LK.PL_new_term_ref(ld)
    LK._PL_get_arg(ld, 1, r, a)
    return lk_answer(ld, a)
end

"`thread_create(Goal, Id, [])`: the id reference."
function _sgcreate(ld, goal)
    idr = LK.PL_new_term_ref(ld)
    l = LK.PL_new_term_ref(ld)
    LK.PL_put_nil(ld, l)
    rc = LK.pl_thread_create(ld, _sgref(ld, goal), idr, l)
    @assert rc == LK.FTRUE
    return idr
end

"`thread_join(Id, Status)`: `(rc, status term or nothing)`."
function _sgjoin(ld, idr)
    st = LK.PL_new_term_ref(ld)
    rc = LK.pl_thread_join(ld, idr, st)
    return rc, (rc == LK.FTRUE ? lk_answer(ld, st) : nothing)
end

"The pending exception's formal; the exception is cleared (`nothing` when none)."
function _sgformal(ld)
    ex = ld.exception_term
    ex == 0 && return nothing
    f = LK.PL_new_term_ref(ld)
    LK._PL_get_arg(ld, 1, ex, f)
    formal = lk_answer(ld, f)
    LK.PL_clear_exception(ld)
    return formal
end

"Wait until the Task of the thread `idr` names has ended (the record is read before the join frees it)."
function _sgwait_done(gd, ld, idr)
    tid = LK.get_thread(gd, ld, idr, false)
    tid == 0 && return nothing
    info = gd.thread.infos[tid]
    info === nothing || wait(info.task::Task)
    return nothing
end

const (SGGD, SGLD) = _sg_kernel()

"`thread_signal(Thread, Goal)` with `Thread` a term reference."
_sgsignal(ld, thr::Int, goal) = LK.pl_thread_signal(ld, thr, _sgref(ld, goal))

@testset "sg01 a signal to a thread blocked in thread_get_message runs its goal, then the wait resumes (swipl s1: sig_ran got(hello) true)" begin
    gd = SGGD
    ld = SGLD
    fid = LK.PL_open_foreign_frame(ld)
    @test _sgcall(gd, ld, _sgc(:sg_mkq, _sgs(:sg_q1)))[1]
    idr = _sgcreate(ld, _sgc(:sg_w, _sgs(:sg_q1), _sgs(:r1)))
    @test lk_eq(_sgtake(gd, ld), _sgc(:ready, _sgs(:r1)))
    @test _sgsignal(ld, idr, _sgc(:sg_ran, _sgs(:sig_ran))) == LK.FTRUE
    @test lk_eq(_sgtake(gd, ld), _sgc(:ran, _sgs(:sig_ran)))
    @test _sgcall(gd, ld, _sgc(:sg_send, _sgs(:sg_q1), _sgs(:hello)))[1]
    @test lk_eq(_sgtake(gd, ld), _sgc(:got, _sgs(:hello)))
    rc, st = _sgjoin(ld, idr)
    @test rc == LK.FTRUE && lk_eq(st, _sgs(true))
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "sg02 a signal to a busy thread reaches the VM poll: throw(stop) ends it (swipl s2: exception(stop))" begin
    gd = SGGD
    ld = SGLD
    fid = LK.PL_open_foreign_frame(ld)
    idr = _sgcreate(ld, _sgc(:sg_busy, _sgs(:r2)))
    @test lk_eq(_sgtake(gd, ld), _sgc(:ready, _sgs(:r2)))
    @test _sgsignal(ld, idr, _sgc(:throw, _sgs(:stop))) == LK.FTRUE
    rc, st = _sgjoin(ld, idr)
    @test rc == LK.FTRUE && lk_eq(st, _sgc(:exception, _sgs(:stop)))
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "sg03 queued signals run in order (swipl s3: a b c true); sg04 a throwing goal reaches the catch (s4: caught(boom) true)" begin
    gd = SGGD
    ld = SGLD
    fid = LK.PL_open_foreign_frame(ld)
    @test _sgcall(gd, ld, _sgc(:sg_mkq, _sgs(:sg_q3)))[1]
    idr = _sgcreate(ld, _sgc(:sg_w0, _sgs(:sg_q3), _sgs(:r3)))
    @test lk_eq(_sgtake(gd, ld), _sgc(:ready, _sgs(:r3)))
    for x in (:a, :b, :c)
        @test _sgsignal(ld, idr, _sgc(:sg_ran, _sgs(x))) == LK.FTRUE
    end
    for x in (:a, :b, :c)
        @test lk_eq(_sgtake(gd, ld), _sgc(:ran, _sgs(x)))
    end
    @test _sgcall(gd, ld, _sgc(:sg_send, _sgs(:sg_q3), _sgs(:done)))[1]
    rc, st = _sgjoin(ld, idr)
    @test rc == LK.FTRUE && lk_eq(st, _sgs(true))

    @test _sgcall(gd, ld, _sgc(:sg_mkq, _sgs(:sg_q4)))[1]
    jdr = _sgcreate(ld, _sgc(:sg_c, _sgs(:sg_q4), _sgs(:r4)))
    @test lk_eq(_sgtake(gd, ld), _sgc(:ready, _sgs(:r4)))
    @test _sgsignal(ld, jdr, _sgc(:throw, _sgs(:boom))) == LK.FTRUE
    @test lk_eq(_sgtake(gd, ld), _sgc(:caught, _sgs(:boom)))
    @test _sgcall(gd, ld, _sgc(:sg_send, _sgs(:sg_q4), _sgs(:done)))[1]             # (a mutant that loses the exception: the wait ends, the join returns)
    rc, st = _sgjoin(ld, jdr)
    @test rc == LK.FTRUE && lk_eq(st, _sgs(true))
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "sg05 a goal that fails lets the wait resume (swipl s8: got(x) true)" begin
    gd = SGGD
    ld = SGLD
    fid = LK.PL_open_foreign_frame(ld)
    @test _sgcall(gd, ld, _sgc(:sg_mkq, _sgs(:sg_q5)))[1]
    idr = _sgcreate(ld, _sgc(:sg_w, _sgs(:sg_q5), _sgs(:r5)))
    @test lk_eq(_sgtake(gd, ld), _sgc(:ready, _sgs(:r5)))
    @test _sgsignal(ld, idr, _sgs(:fail)) == LK.FTRUE
    @test _sgcall(gd, ld, _sgc(:sg_send, _sgs(:sg_q5), _sgs(:x)))[1]
    @test lk_eq(_sgtake(gd, ld), _sgc(:got, _sgs(:x)))
    rc, st = _sgjoin(ld, idr)
    @test rc == LK.FTRUE && lk_eq(st, _sgs(true))
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "sg06 a finished, an unknown and a joined thread: existence_error(thread, X) (swipl s5, s6)" begin
    gd = SGGD
    ld = SGLD
    fid = LK.PL_open_foreign_frame(ld)
    idr = _sgcreate(ld, _sgs(true))                                       # s5: finished, not joined
    id = lk_answer(ld, idr)
    _sgwait_done(gd, ld, idr)
    @test _sgsignal(ld, idr, _sgs(true)) == LK.FFALSE
    @test lk_eq(_sgformal(ld), _sgc(:existence_error, _sgs(:thread), id))
    rc, st = _sgjoin(ld, idr)                                             # s5 status: true
    @test rc == LK.FTRUE && lk_eq(st, _sgs(true))
    @test _sgsignal(ld, idr, _sgs(true)) == LK.FFALSE                     # s6c: joined
    @test lk_eq(_sgformal(ld), _sgc(:existence_error, _sgs(:thread), id))
    for unknown in (_sgs(:nosuchthread), _sgi(99999))                     # s6a, s6b
        @test _sgsignal(ld, _sgref(ld, unknown), _sgs(true)) == LK.FFALSE
        @test lk_eq(_sgformal(ld), _sgc(:existence_error, _sgs(:thread), unknown))
    end
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "sg07 the argument errors (swipl s7): instantiation_error, type_error(thread, f(x)), domain_error(signal, N)" begin
    ld = SGLD
    fid = LK.PL_open_foreign_frame(ld)
    @test _sgsignal(ld, _sgref(ld, _sgv()), _sgs(true)) == LK.FFALSE                   # s7a
    @test lk_eq(_sgformal(ld), _sgs(:instantiation_error))
    fx = _sgc(:f, _sgs(:x))
    @test _sgsignal(ld, _sgref(ld, fx), _sgs(true)) == LK.FFALSE                        # s7b
    @test lk_eq(_sgformal(ld), _sgc(:type_error, _sgs(:thread), fx))
    main = _sgref(ld, _sgs(:main))
    for n in (0, 99, 42)                                                                # s7c, s7d, s7f: only 1..31 are signals
        @test _sgsignal(ld, main, _sgi(n)) == LK.FFALSE
        @test lk_eq(_sgformal(ld), _sgc(:domain_error, _sgs(:signal), _sgi(n)))
    end
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "sg08 sig_block, sig_pending, sig_remove and the module of a queued goal (swipl s10), the main thread signalling itself" begin
    gd = SGGD
    ld = SGLD
    fid = LK.PL_open_foreign_frame(ld)
    main = _sgref(ld, _sgs(:main))
    l0 = _sgref(ld, _sgv())
    @test LK.pl_sig_pending(ld, l0) == LK.FTRUE                                           # nothing queued: []
    @test _sgcall(gd, ld, _sgc(:sg_nil, lk_answer(ld, l0)))[1]
    @test _sgcall(gd, ld, _sgs(:sg_block))[1]
    @test _sgsignal(ld, main, _sgc(:sg_ran, _sgi(1))) == LK.FTRUE
    @test _sgsignal(ld, main, _sgc(Symbol(":"), _sgs(:bar), _sgc(:sg_ran, _sgi(2)))) == LK.FTRUE
    @test _sgcall(gd, ld, _sgs(:sg_poll))[1]                                              # the poll: sg_ran(1) stays queued, bar:sg_ran(2) runs
    @test lk_eq(_sgtake(gd, ld), _sgc(:ran, _sgi(2)))
    l = _sgref(ld, _sgv())
    @test LK.pl_sig_pending(ld, l) == LK.FTRUE
    @test _sgcall(gd, ld, _sgc(:sg_pend1, lk_answer(ld, l)))[1]                          # pending([foo(1)])
    r = _sgref(ld, _sgv())
    @test LK.pl_sig_remove(ld, _sgref(ld, _sgc(:sg_ran, _sgv())), r) == LK.FTRUE
    @test _sgcall(gd, ld, _sgc(:sg_pend1, lk_answer(ld, r)))[1]                          # removed([foo(1)])
    l2 = _sgref(ld, _sgv())
    @test LK.pl_sig_pending(ld, l2) == LK.FTRUE
    @test _sgcall(gd, ld, _sgc(:sg_nil, lk_answer(ld, l2)))[1]                           # pending2([])
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "sg09 (kernel-only) `\$sig_unblock` makes a blocked goal run once the block list is empty" begin
    gd = SGGD
    ld = SGLD
    fid = LK.PL_open_foreign_frame(ld)
    main = _sgref(ld, _sgs(:main))
    @test _sgsignal(ld, main, _sgc(:sg_ran, _sgi(7))) == LK.FTRUE
    @test _sgcall(gd, ld, _sgs(:sg_poll))[1]                                              # blocked by sg08's sig_block: stays queued
    @test _sgcall(gd, ld, _sgs(:sg_unblock_all))[1]
    @test LK.pl_sig_unblock(ld) == LK.FTRUE
    @test _sgcall(gd, ld, _sgs(:sg_poll))[1]                                              # unblocked: runs
    @test lk_eq(_sgtake(gd, ld), _sgc(:ran, _sgi(7)))
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "sg10 (kernel-only, source-derived) a blocked goal of another module is listed qualified; sig_remove takes the pattern's module only" begin
    gd = SGGD
    ld = SGLD
    fid = LK.PL_open_foreign_frame(ld)
    main = _sgref(ld, _sgs(:main))
    @test _sgcall(gd, ld, _sgs(:sg_block2))[1]
    @test _sgsignal(ld, main, _sgc(:sg_ran, _sgi(8))) == LK.FTRUE
    @test _sgsignal(ld, main, _sgc(Symbol(":"), _sgs(:bar), _sgc(:sg_ran, _sgi(9)))) == LK.FTRUE
    @test _sgcall(gd, ld, _sgs(:sg_poll))[1]                                              # both blocked: both stay queued
    l = _sgref(ld, _sgv())
    @test LK.pl_sig_pending(ld, l) == LK.FTRUE
    @test _sgcall(gd, ld, _sgc(:sg_pend89, lk_answer(ld, l)))[1]                          # [sg_ran(8), bar:sg_ran(9)]
    r = _sgref(ld, _sgv())
    @test LK.pl_sig_remove(ld, _sgref(ld, _sgc(Symbol(":"), _sgs(:bar), _sgc(:sg_ran, _sgv()))), r) == LK.FTRUE
    @test _sgcall(gd, ld, _sgc(:sg_pendbar, lk_answer(ld, r)))[1]                         # removed: [bar:sg_ran(9)]
    l2 = _sgref(ld, _sgv())
    @test LK.pl_sig_pending(ld, l2) == LK.FTRUE
    @test _sgcall(gd, ld, _sgc(:sg_pend8, lk_answer(ld, l2)))[1]                          # left: [sg_ran(8)]
    LK.PL_close_foreign_frame(ld, fid)
end
