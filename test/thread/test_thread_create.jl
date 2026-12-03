# ORIGINAL: LK-ONLY — the rows of thread_create/3, thread_join/2, thread_detach/1 and is_thread/1 (THR-C1): the kernel functions are called directly from Julia (the Prolog flag `threads` stays false and the predicates are registered at THR-FLIP); the expected values come from swipl 10.1.20 (~/.local/bin/swipl), each row naming its probe.
# test/thread/test_thread_create.jl — step THR-C1 (design evidence/DISPATCH/threads_design.md §0 step 7; evidence/THR-C1/handoff.md).
# Each Prolog thread is a Julia Task (`Threads.@spawn start_thread`) with a local data of its own; the main side calls `pl_thread_create`,
# `pl_thread_join`, `pl_thread_detach` and `pl_is_thread` with term references of a booted kernel's main local data. The rows:
#   * tc01 N threads x K sends to one queue (the main thread's): every message arrives exactly once (swipl: 4 x 50 -> 200 messages, 200 distinct);
#   * tc02 the join statuses: true, false, exception(foo), exited(bar), exception(error(instantiation_error, _));
#   * tc03 an alias is unique: a second thread_create with the alias raises permission_error(create, thread, A), "Alias name already taken";
#   * tc04 thread_self/1 in the child answers the child's alias; tc05 joining a thread twice: existence_error(thread, Id), is_thread false;
#   * tc06 detach a finished thread, then join: permission_error(join, thread, Id), "Cannot join detached thread", is_thread stays true;
#   * tc07 a thread created detached(true), ended, then joined: existence_error(thread, Id); tc08 join self (main): "Cannot join self";
#   * tc09 is_thread(main) true, an unknown name false; tc10 a bound id that is not the alias: uninstantiation_error(Id); a goal 1:
#     type_error(callable, 1); tc11 thread_setconcurrency(Old, 0): Old = 0;
#   * tc12 (THC1 mutants, kernel-only, no swipl value) alloc_thread, set_thread_completion and free_thread_info wait for a held
#     L_THREAD (the pattern of test_lock_sites.jl ls12); tc02 also counts threads_created/threads_finished (+5 each) and tc03 takes the
#     alias again after the join (free_thread_info's unalias; swipl: the alias is free once the thread is joined);
#   * tc13 (THR-C2, swipl p6) the at_exit(Goal) option runs with the status already set: thread_property(Me, status(S)) in the hook is exited(foo);
#     tc14 (p2) the exit hooks run newest first (the option's hook, registered at the creation, last); tc15 (p3) SIG_PLHALT raised in a thread
#     blocked in thread_get_message/1 under catch/3: the recovery sees unwind(halt(3)), alertThread answers 1 (a queue wait) or -1 (tc17);
#     tc16 exitPrologThreads with one blocked thread (and an engine, left alone; a stale acknowledgement dropped; halt_grace_time): true, the
#     thread's record freed, exit_requested EXIT_REQ_PROCESS, the semaphore drained; tc17 (p5) a joiner of a blocked thread: both end, true;
#     tc18 (m1) a mutex locked by a thread that ended stays locked by it (10.1.20) and mutex_trylock fails; tc19 (p1, p7) the status of
#     thread_exit(foo), throw(bar), fail, true.
# The probes (swipl 10.1.20, 2026-12-02, `swipl probes.pl`): j1 true, j2 false, j3 exception(foo), j4 exited(bar),
# j5 exception(error(instantiation_error,context(system:atom_length/2,_))), a1 error(permission_error(create,thread,tc_a),
# context(system:thread_create/3,'Alias name already taken')), s1 true, d2 permission_error(join,thread,<thread>) context(thread_join/2,
# 'Cannot join detached thread') with is_thread true, d3 existence_error(thread,<thread>) with is_thread false, m1 permission_error(join,
# thread,main) context(thread_join/2,'Cannot join self'), i1 true, i2 false, i3 false, x1 existence_error(thread,<thread>),
# c1 uninstantiation_error(foo) context(thread_create/3,'2-nd argument'), c2 type_error(callable,1), z1 0, q1 200 200;
# THR-C2 (swipl 10.1.20, evidence/THR-C2/probes/c2c_probes.pl and c2c_halt.pl, 2026-12-03): p6 p6(exited(foo),exited(foo)), p2 the hooks c, b, a,
# p7 exited(foo), exception(bar), false, true, m1 m1(true,locked(1),false), p3 caught(unwind(halt(3))) and exit code 3, p5 no catch in the
# joiner (swipl: nothing printed; the rows pin only that both leave).
# tc01 runs on the queue's own lock (THR-C1 piece 3: `message_queue.mutex` of src/pl-incl.jl, taken by get_message_queue and held across queue_message!/
# get_message!): with 4 Julia threads it is a stress row of that lock; tc_get reads the 200 messages with timeout(0) (one scan, no wait).
# NOT RUN when written (edit-only, 2026-12-02): every row is "UNVERIFIED on the kernel: the gate decides".
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the rows build goals and read statuses through the FLI on the term layer: src/pl-thread.jl, src/pl-queue.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_s(x) = lk_sym(_P, Symbol(x))
_i(n::Int) = lk_gnd(_P, n)
_c(f, args...) = mk_expr(_P, _P[_s(f), args...])

const _TC_PRELUDE = """
tc_send(Q, T, K) :- forall(between(1, K, I), thread_send_message(Q, m(T, I))).
tc_get(Q, M) :- repeat, ( thread_get_message(Q, M0, [timeout(0)]) -> M = M0 ; !, fail ).
tc_count(Q, N, D) :- findall(M, tc_get(Q, M), L), length(L, N), sort(L, S), length(S, D).
tc_take(Q, M) :- thread_get_message(Q, M, [timeout(30)]).
tc_report(Q) :- thread_self(Me), thread_property(Me, status(S)), thread_send_message(Q, st(S)).
tc_wait_catch(Q) :- catch(thread_get_message(_), E, thread_send_message(Q, caught(E))).
tc_wait_quiet :- catch(thread_get_message(_), _, true).
tc_join_quiet(T) :- catch(thread_join(T, _), _, true).
tc_go(T) :- thread_send_message(T, go).
tc_lock :- mutex_lock(tc_m).
tc_mutex_count(N) :- mutex_property(tc_m, status(locked(_, N))).
tc_trylock :- mutex_trylock(tc_m).
tc_engine :- engine_create(X, member(X, [a, b]), E), assertz(tc_ev(E)).
tc_engine_done :- retract(tc_ev(E)), engine_destroy(E).
:- dynamic tc_ev/1.
"""

"A booted kernel with the prelude consulted: `(gd, ld)`, `ld.GD` set (the functions run outside a query)."
function _tc_kernel()
    f = joinpath(mktempdir(), "tc.pl")
    write(f, _TC_PRELUDE)
    gd = LK.PL_global_data{_P}()
    ld = LK.PL_local_data{_P}(gd)
    st, _ = LK.load_file!(gd, ld, f)
    @assert st === :ok
    ld.GD = gd
    return gd, ld
end

"A new term reference holding `t`."
function _ref(ld, t)
    r = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, r + 1, t, LK.PutVarMap())
    return r
end

"The option list of the terms `opts`."
function _opts(ld, opts...)
    l = LK.PL_new_term_ref(ld)
    LK.PL_put_nil(ld, l)
    for o in reverse(collect(opts))
        LK.PL_cons_list(ld, l, _ref(ld, o), l)
    end
    return l
end

"`thread_create(Goal, Id, Options)`: `(rc, id ref)`."
function _create(ld, goal, opts...; id=nothing)
    idr = id === nothing ? LK.PL_new_term_ref(ld) : _ref(ld, id)
    rc = LK.pl_thread_create(ld, _ref(ld, goal), idr, _opts(ld, opts...))
    return rc, idr
end

"`thread_join(Id, Status)`: `(rc, status term or nothing)`."
function _join(ld, idr)
    st = LK.PL_new_term_ref(ld)
    rc = LK.pl_thread_join(ld, idr, st)
    return rc, (rc == LK.FTRUE ? lk_answer(ld, st) : nothing)
end

"The pending exception's formal and its context message (`nothing` when none or not an atom); the exception is cleared."
function _formal(ld)
    ex = ld.exception_term
    ex == 0 && return (nothing, nothing)
    f = LK.PL_new_term_ref(ld)
    c = LK.PL_new_term_ref(ld)
    m = LK.PL_new_term_ref(ld)
    LK._PL_get_arg(ld, 1, ex, f)
    LK._PL_get_arg(ld, 2, ex, c)
    msg = LK._PL_get_arg(ld, 2, c, m) ? LK.PL_get_atom(ld, m) : nothing
    formal = lk_answer(ld, f)
    LK.PL_clear_exception(ld)
    return formal, (msg === nothing ? nothing : lk_atom_text(msg))
end

"The pending exception's formal is `want` (and its context message `msg`, unless `msg === nothing`)."
function _is_err(ld, want, msg=nothing)::Bool
    f, m = _formal(ld)
    return f !== nothing && lk_eq(f, want) && (msg === nothing || m == msg)
end

"Wait until the Task of the thread `idr` names has ended (the record is read before the join frees it)."
function _wait_done(gd, ld, idr)
    tid = LK.get_thread(gd, ld, idr, false)
    tid == 0 && return nothing
    info = gd.thread.infos[tid]
    info === nothing || wait(info.task::Task)
    return nothing
end

const (TCGD, TCLD) = _tc_kernel()

@testset "tc01 N threads x K sends to the main thread's queue: every message arrives once (swipl q1: 200 200)" begin
    g = TCGD
    ld = TCLD
    fid = LK.PL_open_foreign_frame(ld)
    n0 = _ref(ld, _c(:tc_count, _s(:main), mk_var(_P, LK.fresh_var_keys!(1)), mk_var(_P, LK.fresh_var_keys!(1))))
    @test LK.callProlog(g, ld, LK.MODULE_user(g).index, n0, LK.PL_Q_CATCH_EXCEPTION, nothing)   # the queue made before the threads
    ids = [_create(ld, _c(:tc_send, _s(:main), _i(t), _i(50)))[2] for t in 1:4]
    for idr in ids
        rc, st = _join(ld, idr)
        @test rc == LK.FTRUE && lk_eq(st, _s(true))
    end
    q = _ref(ld, _c(:tc_count, _s(:main), mk_var(_P, LK.fresh_var_keys!(1)), mk_var(_P, LK.fresh_var_keys!(1))))
    @test LK.callProlog(g, ld, LK.MODULE_user(g).index, q, LK.PL_Q_CATCH_EXCEPTION, nothing)
    @test lk_eq(lk_answer(ld, q), _c(:tc_count, _s(:main), _i(200), _i(200)))
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "tc02 the join statuses (swipl j1-j5)" begin
    gd = TCGD
    ld = TCLD
    fid = LK.PL_open_foreign_frame(ld)
    c0 = gd.statistics_threads_created
    f0 = gd.statistics_threads_finished
    v() = mk_var(_P, LK.fresh_var_keys!(1))
    for (goal, want) in (
        (_s(true), _s(true)),                                               # j1
        (_s(:fail), _s(false)),                                             # j2
        (_c(:throw, _s(:foo)), _c(:exception, _s(:foo))),                   # j3
        (_c(:thread_exit, _s(:bar)), _c(:exited, _s(:bar)))                 # j4
    )
        rc, idr = _create(ld, goal)
        @test rc == LK.FTRUE
        rc, st = _join(ld, idr)
        @test rc == LK.FTRUE && lk_eq(st, want)
    end
    rc, idr = _create(ld, _c(:atom_length, v(), v()))                       # j5: exception(error(instantiation_error, _))
    sr = LK.PL_new_term_ref(ld)
    @test LK.pl_thread_join(ld, idr, sr) == LK.FTRUE
    e = LK.PL_new_term_ref(ld)
    f = LK.PL_new_term_ref(ld)
    @test LK._PL_get_arg(ld, 1, sr, e) && LK._PL_get_arg(ld, 1, e, f)
    @test lk_eq(lk_answer(ld, f), _s(:instantiation_error))
    @test gd.statistics_threads_created - c0 == 5 && gd.statistics_threads_finished - f0 == 5   # (each joined thread has ended)
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "tc03 an alias is unique: permission_error(create, thread, tc_a), 'Alias name already taken' (swipl a1)" begin
    ld = TCLD
    fid = LK.PL_open_foreign_frame(ld)
    rc, ida = _create(ld, _c(:tc_send, _s(:tc_a_q_none), _i(1), _i(0)), _c(:alias, _s(:tc_a)))
    @test rc == LK.FTRUE && lk_eq(lk_answer(ld, ida), _s(:tc_a))           # a1 id: tc_a
    rc, _ = _create(ld, _s(true), _c(:alias, _s(:tc_a)))
    @test rc == LK.FFALSE
    @test _is_err(ld, _c(:permission_error, _s(:create), _s(:thread), _s(:tc_a)), "Alias name already taken")
    rc, st = _join(ld, ida)
    @test rc == LK.FTRUE && lk_eq(st, _s(true))
    rc, idb = _create(ld, _s(true), _c(:alias, _s(:tc_a)))                 # the join released the alias
    @test rc == LK.FTRUE && lk_eq(lk_answer(ld, idb), _s(:tc_a))
    rc, st = _join(ld, idb)
    @test rc == LK.FTRUE && lk_eq(st, _s(true))
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "tc04 thread_self/1 in the child is the child's alias; tc05 a second join: existence_error, is_thread false (swipl s1, x1, i3)" begin
    ld = TCLD
    fid = LK.PL_open_foreign_frame(ld)
    rc, idr = _create(ld, _c(:thread_self, _s(:tc_s)), _c(:alias, _s(:tc_s)))
    rc, st = _join(ld, idr)
    @test rc == LK.FTRUE && lk_eq(st, _s(true))                             # s1
    @test LK.pl_is_thread(ld, idr) == LK.FFALSE                             # i3 (and k_false: the alias is released)
    rc, _ = _join(ld, idr)
    @test rc == LK.FFALSE
    @test _is_err(ld, _c(:existence_error, _s(:thread), _s(:tc_s)))   # x1
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "tc06 detach a finished thread, then join: 'Cannot join detached thread' (swipl d2); tc07 detached(true): existence_error (d3)" begin
    gd = TCGD
    ld = TCLD
    fid = LK.PL_open_foreign_frame(ld)
    rc, idr = _create(ld, _s(true))
    _wait_done(gd, ld, idr)
    @test LK.pl_thread_detach(ld, idr) == LK.FTRUE
    id = lk_answer(ld, idr)
    rc, _ = _join(ld, idr)
    @test rc == LK.FFALSE
    @test _is_err(ld, _c(:permission_error, _s(:join), _s(:thread), id), "Cannot join detached thread")
    @test LK.pl_is_thread(ld, idr) == LK.FTRUE                              # d2_is_thread_true
    rc, jdr = _create(ld, _s(true), _c(:detached, _s(true)))
    @test rc == LK.FTRUE
    jd = lk_answer(ld, jdr)
    _wait_done(gd, ld, jdr)
    rc, _ = _join(ld, jdr)
    @test rc == LK.FFALSE
    @test _is_err(ld, _c(:existence_error, _s(:thread), jd))          # d3
    @test LK.pl_is_thread(ld, jdr) == LK.FFALSE                             # d3_false
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "tc08 join self: 'Cannot join self'; tc09 is_thread (swipl m1, i1, i2)" begin
    ld = TCLD
    fid = LK.PL_open_foreign_frame(ld)
    rc, _ = _join(ld, _ref(ld, _s(:main)))
    @test rc == LK.FFALSE
    @test _is_err(ld, _c(:permission_error, _s(:join), _s(:thread), _s(:main)), "Cannot join self")
    @test LK.pl_is_thread(ld, _ref(ld, _s(:main))) == LK.FTRUE              # i1
    @test LK.pl_is_thread(ld, _ref(ld, _s(:tc_nonesuch))) == LK.FFALSE      # i2
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "tc10 thread_create's argument errors (swipl c1, c2); tc11 thread_setconcurrency (z1)" begin
    ld = TCLD
    fid = LK.PL_open_foreign_frame(ld)
    rc, _ = _create(ld, _s(true); id=_s(:foo))
    @test rc == LK.FFALSE
    @test _is_err(ld, _c(:uninstantiation_error, _s(:foo)), "2-nd argument")   # c1
    rc, _ = _create(ld, _i(1))
    @test rc == LK.FFALSE
    @test _is_err(ld, _c(:type_error, _s(:callable), _i(1)))           # c2
    o = LK.PL_new_term_ref(ld)
    @test LK.pl_thread_setconcurrency(ld, o, _ref(ld, _i(0))) == LK.FTRUE
    @test lk_eq(lk_answer(ld, o), _i(0))                                    # z1
    LK.PL_close_foreign_frame(ld, fid)
end

"Hold `cm` in a task, run `f()` in another: `(waited, result)` (test_lock_sites.jl `_blocked_by`)."
function _tc_blocked_by(cm::LK.counting_mutex, f)
    held = Base.Event()
    release = Base.Event()
    t1 = Threads.@spawn begin
        LK.countingMutexLock(cm)
        notify(held)
        wait(release)
        LK.countingMutexUnlock(cm)
    end
    wait(held)
    k0 = cm.collisions
    t2 = Threads.@spawn f()
    timedwait(() -> istaskdone(t2) || cm.collisions == k0 + 1, 30.0)
    waited = !istaskdone(t2) && cm.collisions == k0 + 1
    notify(release)
    wait(t1)
    return waited, fetch(t2)
end

@testset "tc12 alloc_thread, set_thread_completion, free_thread_info wait for L_THREAD (THC1; pl-thread.c alloc_thread, set_thread_completion, free_thread_info)" begin
    gd = TCGD
    cm = gd.mutexes[LK.L_THREAD + 1]
    waited, info = _tc_blocked_by(cm, () -> LK.alloc_thread(gd))
    @test waited && info isa LK.PL_thread_info && info.status == LK.PL_THREAD_RESERVED
    ild = info.thread_data
    waited, _ = _tc_blocked_by(cm, () -> LK.set_thread_completion(gd, ild, info, true, 0))
    @test waited && info.status == LK.PL_THREAD_SUCCEEDED
    waited, _ = _tc_blocked_by(cm, () -> LK.free_thread_info(gd, info))
    @test waited && gd.thread.infos[info.pl_tid] === nothing
end

# ---- THR-C2 rows: exit hooks, halt and cancel (pl-thread.c freePrologThread, exitPrologThreads, PL_thread_raise, alertThread; pl-setup.c halt_handler) ----

"A fresh variable term."
_tcv() = mk_var(_P, LK.fresh_var_keys!(1))

"`goal` called once from the main thread: its answer term, or `nothing` when it fails or raises."
function _tc_ask(ld, goal)
    q = _ref(ld, goal)
    ok = LK.callProlog(TCGD, ld, LK.MODULE_user(TCGD).index, q, LK.PL_Q_CATCH_EXCEPTION, nothing)
    return ok ? lk_answer(ld, q) : nothing
end

"The first message matching `pat` on the main thread's queue, as `tc_take(main, pat)` answers it (`nothing` after 30 s)."
_tc_take(ld, pat) = _tc_ask(ld, _c(:tc_take, _s(:main), pat))

"Wait until the thread `idr` names is blocked in a queue wait (its alert type is set); `(tid, the thread's local data)`."
function _tc_wait_blocked(gd, ld, idr)
    tid = LK.get_thread(gd, ld, idr, false)
    cld = gd.thread.infos[tid].thread_data
    @assert timedwait(() -> cld.thread_alert_type != 0, 30.0) === :ok
    return tid, cld
end

@testset "tc13 the at_exit option sees the status already set: exited(foo) (swipl p6)" begin
    gd = TCGD
    ld = TCLD
    fid = LK.PL_open_foreign_frame(ld)
    rc, idr = _create(ld, _c(:thread_exit, _s(:foo)), _c(:at_exit, _c(:tc_report, _s(:main))))
    @test rc == LK.FTRUE
    rc, st = _join(ld, idr)
    @test rc == LK.FTRUE && lk_eq(st, _c(:exited, _s(:foo)))
    @test lk_eq(_tc_take(ld, _c(:st, _tcv())), _c(:tc_take, _s(:main), _c(:st, _c(:exited, _s(:foo)))))
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "tc14 the exit hooks run newest first (swipl p2: the output c, b, a)" begin
    # thread_at_exit/1 is no registered predicate until THR-FLIP: the two later hooks are made with PL_thread_at_exit on the blocked thread's
    # local data (a local one, the list `this_thread_exit`, at the head), the first with the at_exit(Goal) option at the creation.
    gd = TCGD
    ld = TCLD
    fid = LK.PL_open_foreign_frame(ld)
    rc, idr = _create(ld, _c(:thread_get_message, _s(:go)), _c(:at_exit, _c(:thread_send_message, _s(:main), _c(:h, _s(:a)))), _c(:alias, _s(:tc_h1)))
    @test rc == LK.FTRUE
    _, cld = _tc_wait_blocked(gd, ld, idr)
    order = Symbol[]
    hook = (g, l, c) -> (push!(order, c); nothing)                         # the closure names the hook
    @test LK.PL_thread_at_exit(gd, cld, hook, :b, false)
    @test LK.PL_thread_at_exit(gd, cld, hook, :c, false)
    @test _tc_ask(ld, _c(:tc_go, _s(:tc_h1))) !== nothing
    rc, st = _join(ld, idr)
    @test rc == LK.FTRUE && lk_eq(st, _s(true))
    @test order == [:c, :b]                                                 # swipl: c, b, then the option's hook (a)
    @test lk_eq(_tc_take(ld, _c(:h, _tcv())), _c(:tc_take, _s(:main), _c(:h, _s(:a))))
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "tc15 SIG_PLHALT in a thread blocked in thread_get_message: the recovery sees unwind(halt(3)) (swipl p3)" begin
    gd = TCGD
    ld = TCLD
    fid = LK.PL_open_foreign_frame(ld)
    rc, idr = _create(ld, _c(:tc_wait_catch, _s(:main)), _c(:alias, _s(:tc_h2)))
    @test rc == LK.FTRUE
    tid, _ = _tc_wait_blocked(gd, ld, idr)
    task = gd.thread.infos[tid].task::Task
    @test LK.alertThread(gd, gd.thread.infos[tid]) == 1                     # a reader of a queue is woken (it rescans and waits again)
    gd.halt_status = 3
    @test LK.PL_thread_raise(gd, tid, LK.SIG_PLHALT)
    @test lk_eq(
        _tc_take(ld, _c(:caught, _tcv())),
        _c(:tc_take, _s(:main), _c(:caught, _c(:unwind, _c(:halt, _i(3)))))
    )
    gd.halt_status = 0
    @test timedwait(() -> istaskdone(task), 10.0) === :ok
    if istaskdone(task)
        rc, _ = _join(ld, idr)
        @test rc == LK.FTRUE
    end
    resv = LK.alloc_thread(gd)                                              # a RESERVED record has a local data but no thread yet
    @test !LK.PL_thread_raise(gd, resv.pl_tid, LK.SIG_PLHALT)
    LK.free_thread_info(gd, resv)
    @test !LK.PL_thread_raise(gd, 0, LK.SIG_PLHALT)                         # no thread 0
    @test !LK.PL_thread_raise(gd, gd.thread.highest_id + 1, LK.SIG_PLHALT)  # no such thread
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "tc16 exitPrologThreads with one blocked thread: true, its record freed, the semaphore drained (swipl p3: exit code 3)" begin
    gd = TCGD
    ld = TCLD
    fid = LK.PL_open_foreign_frame(ld)
    rc, idr = _create(ld, _c(:tc_wait_catch, _s(:main)), _c(:alias, _s(:tc_h3)))
    @test rc == LK.FTRUE
    tid, cld = _tc_wait_blocked(gd, ld, idr)
    @test LK.halt_grace_time(gd, ld) == 1.0                                 # the flag halt_grace_time (swipl: 1.0)
    @test _tc_ask(ld, _c(:set_prolog_flag, _s(:halt_grace_time), lk_gnd(_P, 2.5))) !== nothing
    @test LK.halt_grace_time(gd, ld) == 2.5
    @test _tc_ask(ld, _c(:set_prolog_flag, _s(:halt_grace_time), lk_gnd(_P, 1.0))) !== nothing
    @test _tc_ask(ld, _s(:tc_engine)) !== nothing                           # an engine is no thread: exitPrologThreads leaves it alone
    put!(gd.thread.sem_canceled, 1)                                         # a stale acknowledgement: sem_init(0) drops it
    gd.halt_status = 3
    t = @elapsed ok = LK.exitPrologThreads(gd, ld)
    gd.halt_status = 0
    @test ok
    @test t < 0.9                                                           # the acknowledgement ends the wait, not the grace time
    @test gd.thread.infos[tid] === nothing                                  # acknowledged: the thread freed its own record
    @test cld.thread_exit_requested == LK.EXIT_REQ_PROCESS
    @test cld.thread_alert_type == 0                                        # dispatch_cond_wait cleared the alert fields
    @test !isready(gd.thread.sem_canceled)
    @test _tc_ask(ld, _s(:tc_engine_done)) !== nothing
    @test lk_eq(
        _tc_take(ld, _c(:caught, _tcv())),
        _c(:tc_take, _s(:main), _c(:caught, _c(:unwind, _c(:halt, _i(3)))))
    )
    @test LK.exitPrologThreads(gd, ld)                                      # no thread left: true at once
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "tc17 a joiner blocked on a blocked thread: exitPrologThreads ends both (swipl p5: exit 0, no message)" begin
    gd = TCGD
    ld = TCLD
    fid = LK.PL_open_foreign_frame(ld)
    rc, ida = _create(ld, _s(:tc_wait_quiet), _c(:alias, _s(:tc_h4)))
    @test rc == LK.FTRUE
    rc, idb = _create(ld, _c(:tc_join_quiet, _s(:tc_h4)), _c(:alias, _s(:tc_h5)))
    @test rc == LK.FTRUE
    ta, _ = _tc_wait_blocked(gd, ld, ida)
    tb = LK.get_thread(gd, ld, idb, false)
    @test timedwait(() -> gd.thread.infos[ta].joining_by != 0, 30.0) === :ok   # the joiner holds the join
    @test LK.alertThread(gd, gd.thread.infos[tb]) == -1                     # the joiner waits on no queue: nothing to alert
    gd.halt_status = 3
    @test LK.exitPrologThreads(gd, ld)
    gd.halt_status = 0
    @test gd.thread.infos[ta] === nothing && gd.thread.infos[tb] === nothing
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "tc18 a mutex locked by a thread that ended stays locked by it; mutex_trylock fails (swipl 10.1.20 m1)" begin
    # 11.1.0 (af9e2e7e pl-thread.c:782-786 calling unlock_mutexes_of_thread) answers `unlocked` and mutex_trylock succeeds: that is the
    # af9e2e7e sync's row, this one pins the pin's answer (oracle 10.1.20: m1(true,locked(1),false)).
    gd = TCGD
    ld = TCLD
    fid = LK.PL_open_foreign_frame(ld)
    rc, idr = _create(ld, _s(:tc_lock))
    @test rc == LK.FTRUE
    rc, st = _join(ld, idr)
    @test rc == LK.FTRUE && lk_eq(st, _s(true))
    @test lk_eq(_tc_ask(ld, _c(:tc_mutex_count, _tcv())), _c(:tc_mutex_count, _i(1)))
    @test _tc_ask(ld, _s(:tc_trylock)) === nothing
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "tc19 the statuses thread_exit(foo), throw(bar), fail, true (swipl p1, p7)" begin
    ld = TCLD
    fid = LK.PL_open_foreign_frame(ld)
    for (goal, want) in (
        (_c(:thread_exit, _s(:foo)), _c(:exited, _s(:foo))),
        (_c(:throw, _s(:bar)), _c(:exception, _s(:bar))),
        (_s(:fail), _s(false)),
        (_s(true), _s(true))
    )
        rc, idr = _create(ld, goal)
        @test rc == LK.FTRUE
        rc, st = _join(ld, idr)
        @test rc == LK.FTRUE && lk_eq(st, want)
    end
    LK.PL_close_foreign_frame(ld, fid)
end
