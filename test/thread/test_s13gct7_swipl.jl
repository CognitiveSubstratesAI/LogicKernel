# ORIGINAL: LK-ONLY — the collector thread (S13GCT7): GCmain, GCthread's start, `info.cancel` in exitPrologThreads, set_prolog_gc_thread/1 and
# the clean-up with a live collector (pl-thread.c:7187-7255, 1190-1215; boot/syspred.pl set_prolog_gc_thread/1; swipl-devel 18168e629eab).
# test/thread/test_s13gct7_swipl.jl. The answers of the program's rows are swipl 10.1.20's (the same goals in `swipl -g`, the collector started
# by an atom collection): `p(system,false,false)`, `existence_error(thread, gc)` after a stop, `not_running`, the flag's `false` and `true`,
# `domain_error(gc_thread, nosuch)`, an instantiation error. The rest is read off the C: no Prolog text reaches the request word or `cancel`.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-incl.jl, src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "child_run.jl"))
const _GT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _GT_PROGRAM = raw"""
yes(G, R) :- ( call(G) -> R = ok ; R = no ).
props(R) :- thread_property(gc, class(C)), thread_property(gc, detached(D)), thread_property(gc, debug(B)),
    yes(p(C,D,B) == p(system,false,false), R).
gone(R) :- catch((thread_property(gc, status(_)), E = found), error(E, _), true), yes(E == existence_error(thread, gc), R).
stop(R) :- yes(set_prolog_gc_thread(stop), R).
gcstop(R) :- ( '$gc_stop' -> R = stopped ; R = not_running ).
join(R) :- thread_join(gc, S), yes(S == true, R).
off(R) :- set_prolog_gc_thread(false), current_prolog_flag(gc_thread, F), yes(F == false, R).
on(R) :- set_prolog_gc_thread(true), current_prolog_flag(gc_thread, F), yes(F == true, R).
dom(R) :- catch(set_prolog_gc_thread(nosuch), error(E, _), true), yes(E == domain_error(gc_thread, nosuch), R).
inst(R) :- catch(set_prolog_gc_thread(_), error(E, _), true), yes(E == instantiation_error, R).
"""

# a booted database with the program and the flag `gc_thread` on
function _gt_env(d::String)
    f = joinpath(d, "s13gct7.pl")
    write(f, _GT_PROGRAM)
    gd = LK.PL_global_data{_GT}()
    ld = LK.PL_local_data{_GT}(gd)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    LK.setPrologFlagMask!(ld, LK.PLFLAG_GCTHREAD)
    return gd, ld
end

# the first answer of `name(R)`, an atom's text
function _gt_ask(gd, ld, name::String)::String
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_GT, Symbol(name))), 1, LK.MODULE_user(gd))
    proc === nothing && return "undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_GT, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    out = if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        LK.sym_text(lk_answer(ld, a))
    elseif rc == LK.PL_S_EXCEPTION
        "exception"
    else
        "false"
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return out
end

_gt_until(f) = timedwait(f, 60.0) === :ok

# signal a clause collection and wait until the collector runs; its thread id
function _gt_start(gd, ld)::Int
    @test LK.signalGCThread(ld, LK.SIG_CLAUSE_GC)
    @test _gt_until(() -> LK.gc_running(gd) != 0)
    return LK.gc_running(gd)
end

if Threads.nthreads() > 1
    @testset "S13GCT7 r01: one collector thread, its properties, the requests, stop and a fresh start" begin
        mktempdir() do d
            gd, ld = _gt_env(d)
            ts = gd.thread
            tid = _gt_start(gd, ld)
            @test tid > 1 && ts.gc_id == tid && ts.gc_starting && ts.gc_initialized
            info = ts.infos[tid]
            @test info.cancel === LK.cancelGCThread
            @test info.task isa Task && info.task !== current_task()
            @test _gt_ask(gd, ld, "props") == "ok"
            # a second signal goes to the same thread, which processes it and clears its request
            made = gd.statistics_threads_created
            @test LK.signalGCThread(ld, LK.SIG_CLAUSE_GC)
            @test _gt_until(() -> ts.gc_requests == 0)
            @test LK.gc_running(gd) == tid && gd.statistics_threads_created == made
            # stop joins it: the alias is free, the start is no longer under way
            @test _gt_ask(gd, ld, "stop") == "ok"
            @test _gt_ask(gd, ld, "gone") == "ok"
            @test ts.gc_id == 0 && !ts.gc_starting && ts.infos[tid] === nothing
            @test ts.gc_requests == LK.GCREQUEST_ABORT      # nobody clears the stop request but the next start
            @test _gt_ask(gd, ld, "gcstop") == "not_running"
            @test _gt_ask(gd, ld, "stop") == "ok"           # none runs: true
            # the next signal starts a new one, which does not see the old stop request
            t2 = _gt_start(gd, ld)
            # (its id may be the old one: free_thread_info puts the record on the free list alloc_thread takes from, pl-thread.c)
            @test gd.statistics_threads_created == made + 1 && LK.gc_running(gd) == t2
            @test (ts.gc_requests & LK.GCREQUEST_ABORT) == 0
            @test _gt_ask(gd, ld, "props") == "ok"
            @test _gt_ask(gd, ld, "gcstop") == "stopped"
            @test _gt_ask(gd, ld, "join") == "ok"           # `$gc` succeeded
        end
    end

    @testset "S13GCT7 r02: set_prolog_gc_thread(false | true) and its errors" begin
        mktempdir() do d
            gd, ld = _gt_env(d)
            _gt_start(gd, ld)
            @test _gt_ask(gd, ld, "off") == "ok"
            @test _gt_ask(gd, ld, "gone") == "ok"
            @test _gt_ask(gd, ld, "dom") == "ok"
            @test _gt_ask(gd, ld, "inst") == "ok"
            # the flag off: the signal is raised in this engine, no thread starts
            made = gd.statistics_threads_created
            @test LK.signalGCThread(ld, LK.SIG_CLAUSE_GC)
            @test LK.pendingGcSignal(ld, LK.SIG_CLAUSE_GC)
            @test !gd.thread.gc_starting && gd.statistics_threads_created == made
            @test _gt_ask(gd, ld, "on") == "ok"
            _gt_start(gd, ld)
            @test _gt_ask(gd, ld, "stop") == "ok"
        end
    end

    @testset "S13GCT7 r03: a halt cancels the collector that waits in \$gc_wait" begin
        mktempdir() do d
            gd, ld = _gt_env(d)
            ts = gd.thread
            tid = _gt_start(gd, ld)
            @test _gt_until(() -> ts.gc_requests == 0)
            # without the cancel function it stays RUNNING for the whole grace time and the answer is false
            @test LK.exitPrologThreads!(gd, ld)
            @test _gt_until(() -> !ts.gc_starting)
            @test ts.gc_id == 0 && ts.infos[tid] === nothing    # EXIT_REQ_PROCESS: the thread freed its own record
        end
        mktempdir() do d
            gd, ld = _gt_env(d)
            gd.halt_exit = false
            _gt_start(gd, ld)
            @test LK.PL_cleanup(gd, ld, 0 | LK.PL_CLEANUP_NO_CANCEL) ==
                LK.PL_CLEANUP_SUCCESS
            @test _gt_until(() -> !gd.thread.gc_starting)
            @test gd.thread.gc_id == 0
        end
    end
end

# an engine without the boot text
function _gt_bare()
    gd = LK.PL_global_data{_GT}()
    ld = LK.PL_local_data{_GT}(gd)
    ld.GD = gd
    LK.setPrologFlagMask!(ld, LK.PLFLAG_GCTHREAD)
    return gd, ld
end

@testset "S13GCT7 r04: a failed attach leaves no start under way (GC_starting = false after the `if`)" begin
    gd, ld = _gt_bare()
    gd.thread_enabled = false                               # PL_thread_attach_engine answers -1
    @test LK.signalGCThread(ld, LK.SIG_CLAUSE_GC)
    @test LK.pendingGcSignal(ld, LK.SIG_CLAUSE_GC)          # GC_id is 0: raised in this engine
    @test _gt_until(() -> !gd.thread.gc_starting)
    @test gd.thread.gc_id == 0 && gd.statistics_threads_created == 1
    @test gd.thread.infos[1].thread_data === ld             # the signal entered the main engine
end

@testset "S13GCT7 r05: exitPrologThreads and the answers of info->cancel (pl-thread.c:1194-1208)" begin
    for (answer, raised) in (
        (LK.PL_THREAD_CANCEL_JOINED, false), (LK.PL_THREAD_CANCEL_MUST_JOIN, false),
        (LK.PL_THREAD_CANCEL_FAILED, true)
    )
        gd, ld = _gt_bare()
        info = LK.alloc_thread(gd)
        info.status = LK.PL_THREAD_RUNNING
        other = info.thread_data
        other.GD = gd
        @atomic other.magic = LK.LD_MAGIC               # as initialise_thread: PL_thread_raise reaches a valid engine only
        told = Int[]
        info.cancel = function (_, id)
            push!(told, id)
            # MUST_JOIN is awaited: the thread ends by itself
            answer == LK.PL_THREAD_CANCEL_MUST_JOIN &&
                (info.status = LK.PL_THREAD_SUCCEEDED)
            return answer
        end
        LK.exitPrologThreads!(gd, ld)
        @test told == [info.pl_tid]
        @test LK.pendingGcSignal(other, LK.SIG_PLHALT) == raised
        @test other.thread_exit_requested == LK.EXIT_REQ_PROCESS
    end
end

# DIVERGES (GCthread, src/pl-thread.jl): with one Julia thread no collector is started and the signal is raised in the engine. swipl starts one.
# ONCE, with the reference term type (S13G1C): the child's text is the same on every type (DefaultTerm), and the child compiled the start-up of
# the engine each time, 150 s of the unit's 157 s a type (CI run 51743475805). The child counts no coverage: its answer is read, not its lines.
if LK_TERM_IMPL == "reference"
    @testset "S13GCT7 r06: one Julia thread takes the failed pthread_create branch" begin
        code = """
        using LogicKernel
        const LK = LogicKernel
        T = LK.DefaultTerm
        gd = LK.PL_global_data{T}(); ld = LK.PL_local_data{T}(gd); ld.GD = gd
        LK.setPrologFlagMask!(ld, LK.PLFLAG_GCTHREAD)
        ok = LK.signalGCThread(ld, LK.SIG_CLAUSE_GC)
        ts = gd.thread
        print((Threads.nthreads(), ok, LK.pendingGcSignal(ld, LK.SIG_CLAUSE_GC), ts.gc_id, ts.gc_starting, ts.gc_initialized))
        """
        cmd = `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --threads=1 --project=$(pkgdir(LogicKernel)) -e $code`
        @test lk_read_child("S13GCT7 r06", cmd) == "(1, true, true, 0, false, true)"
    end
end
