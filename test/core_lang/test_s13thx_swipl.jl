# ORIGINAL: LK-ONLY — what happens when a thread ends (S13THX; pl-thread.c:723-868, :2206-2225, :2497, :2970-2976 and pl-event.c:90-93,
# 682-691 at swipl-devel 18168e62): the events thread_start, thread_exit and this_thread_exit, thread_create/3's at_exit, PL_thread_at_exit,
# joined_by_creator and the joined child's inferences. The expected answers `want/2` of the program were taken from swipl 10.1.20 (the live
# check below runs the same file with swipl when it is on PATH). The hooks' warning on stderr is not compared.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — the thread built-ins ride the term layer through the FLI
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TX = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_txs(x) = lk_sym(_TX, Symbol(x))

const _TX_PROGRAM = raw"""
:- dynamic ev/1.
log(E) :- assertz(ev(E)).
who(Id, R) :- thread_self(Me), ( Me == Id -> R = self ; R = other ).
started(Id) :- who(Id, R), log(start(R)).
exited(Id) :- who(Id, R), log(exit(R)).
sf(_) :- fail.
st(_) :- throw(oops).
loop(N) :- N > 0 -> M is N - 1, loop(M) ; true.
evs(L) :- findall(E, retract(ev(E)), L).
run(G, Opts, r(S, L)) :- thread_create(G, Id, Opts), thread_join(Id, S), evs(L).
halt_w(ok) :- thread_self(Me), thread_create((thread_send_message(Me, up), thread_get_message(never)), _,
    [alias(w1), at_exit((thread_self(S), thread_property(S, status(St)), log(St)))]), thread_get_message(up).
halt_seen(ok) :- evs(L), L == [exception(unwind(halt(0)))].
c(1, R) :- run(log(goal), [at_exit(log(at_exit))], R).
c(2, R) :- prolog_listen(thread_start, started), prolog_listen(thread_exit, exited),
    run(log(goal), [at_exit(log(at_exit))], R),
    prolog_unlisten(thread_start, started), prolog_unlisten(thread_exit, exited).
c(3, R) :- run((prolog_listen(this_thread_exit, log(this)), log(goal)), [at_exit(log(at_exit))], R).
c(4, R) :- thread_create(true, _, [at_exit(1)]), R = created.
c(5, R) :- run(thread_exit(x), [at_exit(log(at_exit))], R).
c(6, R) :- run(fail, [at_exit(log(at_exit))], R).
c(7, R) :- run(log(goal), [at_exit(fail)], R).
c(8, R) :- run(log(goal), [at_exit(user:log(q))], R).
c(9, R0-R1) :- prolog_listen(thread_exit, exited), run(log(goal), [], R0),
    prolog_unlisten(thread_exit, exited), run(log(goal), [], R1).
c(10, R) :- thread_create(loop(2000), Id), thread_join(Id),
    statistics(inferences, I), statistics(self_inferences, S),
    ( I - S >= 1000 -> R = added ; R = no(I, S) ).
c(11, R) :- run(log(goal), [at_exit((log(a), log(b)))], R).
c(12, R) :- run(log(goal), [at_exit(throw(oops))], R).
c(13, R) :- prolog_listen(thread_start, sf), run(log(goal), [], R), prolog_unlisten(thread_start, sf).
c(14, R) :- prolog_listen(thread_start, st), run(log(goal), [], R), prolog_unlisten(thread_start, st).
% the standard streams of a new thread and a new engine (pl-file.c copyStandardStreams)
user_std(A, S) :- stream_property(S, alias(A)), !.
same(A, B, R) :- ( A == B -> R = same ; R = other ).
c(15, R) :- with_output_to(atom(R), (thread_create(write(x), Id), thread_join(Id))).
c(16, R) :- user_std(user_error, U), engine_create(S, user_std(user_error, S), E), engine_next(E, S),
    engine_destroy(E), same(S, U, R).
c(17, R1-R2) :- user_std(user_output, U), with_output_to(atom(_), (current_output(M),
    engine_create(O, current_output(O), E), engine_next(E, O), engine_destroy(E))), same(O, U, R1), same(O, M, R2).
c(18, R) :- user_std(user_error, U), thread_self(Me),
    thread_create((user_std(user_error, S), thread_send_message(Me, s(S))), Id), thread_join(Id),
    thread_get_message(s(S1)), same(S1, U, R).
want(1, r(true, [goal, at_exit])).
want(2, r(true, [start(self), goal, at_exit, exit(self)])).
want(3, r(true, [goal, this, at_exit])).
want(4, raised(type_error(callable, 1))).
want(5, r(exited(x), [at_exit])).
want(6, r(false, [at_exit])).
want(7, r(true, [goal])).
want(8, r(true, [goal, q])).
want(9, r(true, [goal, exit(self)]) - r(true, [goal])).
want(10, added).
want(11, r(true, [goal, a, b])).
want(12, r(true, [goal])).
want(13, r(true, [goal])).
want(14, r(false, [])).
want(15, x).
want(16, same).
want(17, same-other).
want(18, same).
chk(N, Out) :- ( catch(c(N, R), error(E, _), R = raised(E)) -> true ; R = false ),
    want(N, W), ( R == W -> Out = ok ; Out = got(R) ).
"""

const _TX_N = 18

function _tx_file(extra::String)::String
    f = joinpath(mktempdir(), "s13thx.pl")
    write(f, _TX_PROGRAM * join(("t$n(R) :- chk($n, R).\n" for n in 1:_TX_N)) * extra)
    return f
end

function _tx_load()
    gd = LK.PL_global_data{_TX}()
    ld = LK.PL_local_data{_TX}(gd)
    ld.GD = gd
    LK.TLD_set_LD(ld)
    st, _ = LK.load_file!(gd, ld, _tx_file(""))
    @test st === :ok
    return gd, ld
end

# the first answer of `name/1`: (true, the answer is the atom `ok`)
function _tx_ok(gd, ld, name::String)::Bool
    proc = LK.isCurrentProcedure(sym_key(_txs(name)), 1, LK.MODULE_user(gd))
    proc === nothing && return false
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_TX, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    ok = false
    if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        ans = lk_answers(ld, (a:a)...)[1]
        ok = kind(ans) === SYM && sym_text(ans) == "ok"
        ok || println(stderr, "  ", name, " answered ", ans)
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return ok
end

@testset "S13THX how a thread ends, as swipl" begin
    gd, ld = _tx_load()
    for n in 1:_TX_N
        @testset "case $n" begin
            @test _tx_ok(gd, ld, "t$n")
        end
    end
    @test ld.child_inferences >= 1000                   # thread_join, joined_by_creator
    @test gd.event_hook.onthreadstart !== nothing       # the thread_start list, not another one
end

@testset "S13THX PL_thread_at_exit, the exit hooks and joined_by_creator" begin
    gd, ld = _tx_load()
    seen = Any[]
    fn = (g, l, c) -> (push!(seen, (c, l === ld, l.thread_info.in_exit_hooks)); nothing)
    @test LK.PL_thread_at_exit(gd, ld, fn, :global, true)
    @test _tx_ok(gd, ld, "t1")
    @test seen == [(:global, false, true)]               # once, in the ending thread, in_exit_hooks

    info = LK.alloc_thread(gd)
    info.thread_data.GD = gd
    @atomic info.thread_data.magic = LK.LD_MAGIC        # started: `initialise_thread`
    info.status = LK.PL_THREAD_RUNNING
    info.thread_data.thread_creator = ld.thread_info
    info.thread_data.statistics.inferences = 7
    empty!(seen)
    LK.freePrologThread!(gd, info.thread_data)
    @test seen == [(:global, false, true)]
    @test !info.in_exit_hooks
    @test info.joined_by_creator
    @test info.statistics.inferences == 7
    @test LK.GET_LD(gd) === ld

    orphan = LK.alloc_thread(gd)                        # no creator: not joined_by_creator
    orphan.thread_data.GD = gd
    LK.freePrologThread!(gd, orphan.thread_data)
    @test !orphan.joined_by_creator

    forked = LK.alloc_thread(gd)                        # after a fork: no hooks
    forked.thread_data.GD = gd
    empty!(seen)
    LK.freePrologThread!(gd, forked.thread_data, true)
    @test isempty(seen)

    late = LK.alloc_thread(gd)                          # threads_ready false: nothing happens
    late.thread_data.GD = gd
    late.status = LK.PL_THREAD_RUNNING
    main = gd.thread.infos[1]
    gd.thread.infos[1] = nothing
    LK.freePrologThread!(gd, late.thread_data)
    gd.thread.infos[1] = main
    @test late.status == LK.PL_THREAD_RUNNING && late.thread_data !== nothing
end

# pl-thread.c PL_thread_destroy_engine -> free_prolog_thread -> freePrologThread: a C interface, swipl cannot be asked
@testset "S13THX2 PL_thread_destroy_engine runs the exit hooks at the last close" begin
    gd, ld = _tx_load()
    seen = Symbol[]
    fn = (g, l, c) -> (push!(seen, c); nothing)
    @test LK.PL_thread_at_exit(gd, ld, fn, :global, true)
    LK.TLD_set_LD(nothing)
    @test LK.PL_thread_attach_engine(ld) >= 0
    e = LK.GLOBAL_LD()
    info = e.thread_info
    @test LK.PL_thread_at_exit(gd, e, fn, :local, false)
    finished = gd.statistics_threads_finished
    @test LK.PL_thread_attach_engine(ld) == info.pl_tid     # opened twice
    @test LK.PL_thread_destroy_engine()
    @test isempty(seen) && LK.GLOBAL_LD() === e             # not the last close: no hook
    @test LK.PL_thread_destroy_engine()
    @test seen == [:local, :global]
    @test LK.GLOBAL_LD() === nothing
    @test gd.statistics_threads_finished == finished + 1
    @test gd.thread.infos[info.pl_tid] === nothing          # detached: the record is freed
    @test !LK.PL_thread_destroy_engine()                    # we had no thread
    LK.TLD_set_LD(ld)
end

# swipl 10.1.20: `halt` with a thread waiting raises unwind(halt(0)) in it, its at_exit sees status(exception(unwind(halt(0))))
@testset "S13THX2 exitPrologThreads asks a waiting thread to end, as swipl" begin
    gd, ld = _tx_load()
    @test LK.exitPrologThreads!(gd, ld)                      # no other thread
    @test _tx_ok(gd, ld, "halt_w")
    tid = gd.thread.highest_id
    info = gd.thread.infos[tid]
    @test info !== nothing && info.status == LK.PL_THREAD_RUNNING
    task = info.task::Task
    @test LK.exitPrologThreads!(gd, ld)
    @test timedwait(() -> istaskdone(task), 30.0) === :ok    # not `wait`: a thread never signalled waits for ever
    @test gd.thread.infos[tid] === nothing                   # acknowledged: freed, though not detached
    @test _tx_ok(gd, ld, "halt_seen")
end

# the same through `halt/0`'s road: PL_halt on thread 1, PL_cleanup, exitPrologThreads
@testset "S13THX3 PL_cleanup ends a waiting thread" begin
    gd, ld = _tx_load()
    gd.halt_exit = false                                     # the seam records the status
    @test _tx_ok(gd, ld, "halt_w")
    tid = gd.thread.highest_id
    info = gd.thread.infos[tid]
    @test info !== nothing && info.status == LK.PL_THREAD_RUNNING
    task = info.task::Task
    @test !LK.PL_halt(gd, ld, 0)                             # not cancelled
    @test gd.halt_exited == [0]
    @test timedwait(() -> istaskdone(task), 30.0) === :ok
    @test gd.thread.infos[tid] === nothing
end

# pl-fli.c PL_halt, `GD->halt.thread != 1`: thread 1 is signalled and the caller waits `halt_grace_time`
@testset "S13THX3 PL_halt from another thread that is signalled back returns false" begin
    gd, ld = _tx_load()
    gd.halt_exit = false
    LK.TLD_set_LD(nothing)
    @test LK.PL_thread_attach_engine(ld) >= 0
    e = LK.GLOBAL_LD()
    @test e.thread_info.pl_tid != 1
    @test !LK.is_signalled(ld)
    @test LK.raiseSignal(e, LK.SIG_PLHALT)                   # as exitPrologThreads on thread 1 would
    @test !LK.PL_halt(gd, e, 7)
    @test LK.is_signalled(ld)                                # PL_thread_raise(1, SIG_PLHALT)
    @test LK.PL_exception(e, 0) != 0                         # unwind(halt(7)), by halt_handler
    @test isempty(gd.halt_exited)                            # this thread did not end the process
    @test gd.halt_status == 7 && gd.halt_thread == e.thread_info.pl_tid
    LK.PL_clear_exception(e)
    @test LK.PL_thread_destroy_engine()
    LK.TLD_set_LD(ld)
end

@testset "S13THX3 PL_halt from another thread ends the process when thread 1 does not answer" begin
    gd, ld = _tx_load()
    gd.halt_exit = false
    LK.TLD_set_LD(nothing)
    @test LK.PL_thread_attach_engine(ld) >= 0
    e = LK.GLOBAL_LD()
    @test !LK.PL_halt(gd, e, 7)                              # the seam returns where exit() does not
    @test gd.halt_exited == [7]
    @test gd.halt_status == 0 && gd.halt_thread == 0
    LK.TLD_set_LD(ld)
end

@testset "S13THX the program's answers are swipl's (live, when swipl is on PATH)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "S13THX LIVE CHECK NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
        # without swipl the pins are all there is: the program holds the cases 1 to N, one clause `c(N, _)` or more each
        @test unique(parse(Int, m[1]) for m in eachmatch(r"^c\((\d+),"m, _TX_PROGRAM)) ==
            1:_TX_N
    else
        driver = ":- initialization((forall(between(1, $_TX_N, N), (chk(N, O), write(N-O), nl)), halt)).\n"
        out = read(
            pipeline(`$swipl -q -f none -F none $(_tx_file(driver))`; stderr=devnull),
            String
        )
        @test split(strip(out), '\n') == ["$n-ok" for n in 1:_TX_N]
    end
end

# the LINUX_PROCFS form of ThreadCPUTime: fields 14 (utime) and 15 (stime) of /proc/self/task/<tid>/stat, in ticks of 1/100 s
function _tx_ticks(tid::Int, field::Int)::Float64
    text = read("/proc/self/task/$tid/stat", String)
    rest = split(text[(findlast(')', text) + 2):end])
    return parse(Int, rest[field - 2]) / 100.0
end

@testset "S13THX2 ThreadCPUTime of a thread's record reads /proc" begin
    gd, ld = _tx_load()
    info = gd.thread.infos[1]
    LK.set_system_thread_id(info)
    if Sys.islinux()
        # user time well above system time, so that the two fields cannot be taken for each other
        stop = time() + 20.0
        x = 0.0
        while _tx_ticks(info.tid, 14) < _tx_ticks(info.tid, 15) + 0.1 && time() < stop
            x += sum(sin, 1:10_000)
        end
        @test isfinite(x)
        @test _tx_ticks(info.tid, 14) > _tx_ticks(info.tid, 15)
        for (which, field) in ((LK.CPU_USER, 14), (LK.CPU_SYSTEM, 15)), _ in 1:2   # twice: the cached entry
            before = _tx_ticks(info.tid, field)
            t = LK.ThreadCPUTime(gd, info, which)
            @test before <= t <= _tx_ticks(info.tid, field)
        end
        @test LK.ThreadCPUTime(gd, info, LK.CPU_USER) > 0.0
    end
    tid = info.tid
    info.tid = 0
    @test LK.ThreadCPUTime(gd, info, LK.CPU_USER) == 0.0
    @test all(e -> e.tid != 0 || e.usecoount == 0, gd.procps_entries)   # no free cache slot was taken for id 0
    info.tid = tid
end
