# ORIGINAL: LK-ONLY — the exit of the process after halt/1 waits, with a limit, for the thread tasks at work (S13HALTW): `_task_at_work`,
# `_await_thread_tasks` (src/pl-thread.jl), `_halt_exit!` (src/pl-global.jl); the clean-up before it is pl-init.c `PL_cleanup`,
# pl-thread.c `exitPrologThreads`:1161 (swipl-devel 18168e629eab).
# test/core_lang/test_s13haltw_wb.jl
# Upstream has no such wait (a C thread compiles nothing), so no value here is swipl's but the exit status of the halts (3).
# The fault itself, a process that faults while it ends because a thread still compiles, comes in a part of the runs only and cannot be made
# on demand. The child process below tests what the wait promises instead: when the process ends, the thread has compiled all it had to.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-thread.jl, src/pl-global.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "child_run.jl"))
const _HW = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"An unbooted database whose halts are recorded, and its main engine."
function _hw_db()
    gd = LK.setupProlog(_HW)
    gd.halt_exit = false
    ld = LK.PL_local_data{_HW}(gd)
    ld.GD = gd
    LK.TLD_set_LD(ld)
    return gd, ld
end

"Give `gd` a thread record as `thread_create/3` leaves it, with `task` as its task."
function _hw_record!(gd, task::Task)
    info = LK.alloc_thread(gd)
    info.thread_data.GD = gd
    info.status = LK.PL_THREAD_CREATED
    info.task = task
    return info
end

"A task that is at work, never parked, until `stop` is set (or a minute has passed)."
function _hw_busy(stop::Threads.Atomic{Bool})::Task
    t0 = time()
    t = Threads.@spawn while !stop[] && time() - t0 < 60
        GC.safepoint()
    end
    while !istaskstarted(t)
        yield()
    end
    return t
end

"A task that waits for `c`, once it does."
function _hw_parked(c::Channel{Int})::Task
    t = Threads.@spawn take!(c)
    while t.queue === nothing || !istaskstarted(t)
        yield()
    end
    return t
end

_hw_seconds(f) = (t0=time_ns(); r=f(); (r, (time_ns() - t0) / 1.0e9))

# With one Julia thread nothing runs while the process ends, and a task at work would keep this file's own task from running.
if Threads.maxthreadid() > 1
    @testset "S13HALTW: which task the exit waits for" begin
        stop = Threads.Atomic{Bool}(false)
        c = Channel{Int}(0)
        busy, parked = _hw_busy(stop), _hw_parked(c)
        @test LK._task_at_work(busy)
        @test !LK._task_at_work(parked)
        @test LK._task_at_work(Task(() -> nothing))         # not started: it may start any moment
        @test !LK._task_at_work(current_task())
        stop[] = true
        wait(busy)
        put!(c, 1)
        wait(parked)
        @test !LK._task_at_work(busy)
        @test !LK._task_at_work(parked)
    end

    @testset "S13HALTW: the wait and its limit" begin
        gd, ld = _hw_db()
        @test LK._await_thread_tasks(gd, 0.0)               # no thread

        c = Channel{Int}(0)
        parked = _hw_parked(c)
        _hw_record!(gd, parked)
        @test LK._await_thread_tasks(gd, 0.0)               # every thread is parked
        put!(c, 1)
        wait(parked)
        @test LK._await_thread_tasks(gd, 0.0)               # or done

        stop = Threads.Atomic{Bool}(false)
        busy = _hw_busy(stop)
        _hw_record!(gd, busy)
        Timer(_ -> (stop[] = true), 2.0)
        r, s = _hw_seconds(() -> LK._await_thread_tasks(gd, 0.2))
        @test !r && 0.2 <= s < 2.0                          # the limit
        @test LK._await_thread_tasks(gd, 60.0)              # the task ends first
        @test istaskdone(busy)

        gd.thread.gc_starting = true                        # a collector's thread that is not attached yet has no record
        Timer(_ -> (gd.thread.gc_starting = false), 2.0)    # (without a limit the wait would not end)
        @test !LK._await_thread_tasks(gd, 0.05)
        gd.thread.gc_id = 2                                 # attached: its record speaks for it
        @test LK._await_thread_tasks(gd, 0.05)
        gd.thread.gc_id = 0
        gd.thread.gc_starting = false
    end

    @testset "S13HALTW: no wait where the halt is recorded" begin
        gd, ld = _hw_db()
        stop = Threads.Atomic{Bool}(false)
        busy = _hw_busy(stop)
        _hw_record!(gd, busy)
        gd.halt_cleaning = LK.CLN_ATEXIT
        LK._halt_exit!(gd, 3)
        @test !istaskdone(busy)
        @test gd.halt_exited == [3]
        stop[] = true
        wait(busy)
    end

    @testset "S13HALTW: a thread that starts its goal during the wait is asked to end" begin
        gd = LK.PL_global_data{_HW}()
        gd.halt_exit = false
        ld = LK.PL_local_data{_HW}(gd)
        ld.GD = gd
        LK.TLD_set_LD(ld)
        f = joinpath(mktempdir(), "s13haltw.pl")
        write(f, "hw_loop :- repeat, fail.\nhw_mk :- thread_create(hw_loop, _, []).\n")
        st, _ = LK.load_file!(gd, ld, f)
        @test st === :ok
        proc = LK.isCurrentProcedure(
            sym_key(lk_sym(_HW, :hw_mk)), 0, LK.MODULE_user(gd)
        )
        fid = LK.PL_open_foreign_frame(ld)
        qid = LK.PL_open_query(
            gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, LK.PL_new_term_refs(ld, 0)
        )
        @test LK.PL_next_solution(gd, ld, qid) != 0
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
        info = gd.thread.infos[gd.thread.highest_id]
        task = info.task
        @test task isa Task && !istaskdone(task)
        gd.halt_status = 3                                  # as `PL_halt` leaves it for the exit
        gd.halt_thread = 1
        gd.halt_cleaning = LK.CLN_ATEXIT
        @test LK._await_thread_tasks(gd, 120.0)
        @test istaskdone(task)
        gd.halt_cleaning = LK.CLN_NORMAL
    end
end

# A process of its own that halts while its thread compiles. The thread starts to compile when the clean-up is over (`CLN_ATEXIT`), so that it is
# at work at the exit in every run; the line is printed by a hook Julia runs at the exit, before it stops the other threads.
# ONCE, with the reference term type: the child's text is the same on every type (DefaultTerm). The child counts no coverage: its answer is read.
if LK_TERM_IMPL == "reference"
    @testset "S13HALTW: halt/1 while a thread compiles" begin
        code = raw"""
        using LogicKernel
        const LK = LogicKernel
        const T = LK.DefaultTerm
        const N = Threads.Atomic{Int}(0)
        const FS = map(1:60) do k
            @eval function $(Symbol(:hw_, k))(x::Int, y::Float64)
                v = Float64[]
                s = 0
                if x % $(k + 1) == 0
                    push!(v, y * $k); s += length(string(x, $k))
                else
                    s += x ⊻ $k; y += sin(y)
                end
                return s + length(v)
            end
        end
        function work(gd)
            while gd.halt_cleaning != LK.CLN_ATEXIT
                GC.safepoint()
            end
            for f in FS
                precompile(f, (Int, Float64)); Threads.atomic_add!(N, 1)
            end
        end
        report() = ccall(:printf, Cint, (Cstring, Cint...), "compiled %d\n", N[])
        gd = LK.setupProlog(T); ld = LK.PL_local_data{T}(gd); ld.GD = gd; LK.TLD_set_LD(ld)
        precompile(work, (typeof(gd),)); precompile(report, ()); atexit(report)
        info = LK.alloc_thread(gd); info.thread_data.GD = gd
        info.status = LK.PL_THREAD_CREATED
        info.task = Threads.@spawn work(gd)
        LK.PL_halt(gd, ld, 3)
        """
        cmd = `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --threads=2 --project=$(pkgdir(LogicKernel)) -e $code`
        out = IOBuffer()
        p, _ = lk_run_child("S13HALTW halt/1 while a thread compiles", cmd; stdout=out)
        text = String(take!(out))
        @test text == "compiled 60\n"
        @test p.exitcode == 3
    end

    # A thread held in a C call for a minute: the process ends at `EXIT_TASK_WAIT`, with its status, and does not wait for the call. The call is
    # made as the kernel makes its own calls that can block (`gc_safe`). swipl passes over a thread that has not reported in
    # `halt_grace_time` (1 second; pl-thread.c `exitPrologThreads`) and calls `exit`, whatever the thread does.
    @testset "S13HALTW: halt/1 while a thread is held in a C call" begin
        code = raw"""
        using LogicKernel
        const LK = LogicKernel
        const T = LK.DefaultTerm
        const IN = Threads.Atomic{Bool}(false)
        held() = (IN[] = true; @ccall gc_safe = true sleep(60::Cuint)::Cuint)
        gd = LK.setupProlog(T); ld = LK.PL_local_data{T}(gd); ld.GD = gd; LK.TLD_set_LD(ld)
        info = LK.alloc_thread(gd); info.thread_data.GD = gd
        info.status = LK.PL_THREAD_CREATED
        info.task = Threads.@spawn held()
        while !IN[]
            yield()
        end
        println("halt"); flush(stdout)
        LK.PL_halt(gd, ld, 3)
        """
        cmd = `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --threads=2 --project=$(pkgdir(LogicKernel)) -e $code`
        out = Pipe()
        p = run(pipeline(ignorestatus(cmd); stdout=out); wait=false)
        close(out.in)
        # the time limit of the child (test/child_run.jl): its line is read while it runs, so a timer ends it
        limit = Timer(600.0) do _
            println(
                stderr,
                "S13HALTW halt/1 while a thread is held: the child did not end in 600 s and was killed"
            )
            kill(p, Base.SIGKILL)
        end
        @test readline(out) == "halt"
        _, s = _hw_seconds(() -> wait(p))
        close(limit)
        @test LK.EXIT_TASK_WAIT == 10.0
        @test LK.EXIT_TASK_WAIT - 1 <= s < 3 * LK.EXIT_TASK_WAIT    # the end of the process itself takes a few seconds
        @test p.exitcode == 3
    end

    if Sys.which("swipl") !== nothing
        @testset "S13HALTW: swipl's exit status for a thread and a halt at once" begin
            for _ in 1:3
                p = run(
                    ignorestatus(
                        pipeline(
                            `swipl -q -f none -F none -g "thread_create(true,_),halt(3)"`;
                            stdin=devnull, stderr=devnull
                        )
                    )
                )
                @test p.exitcode == 3
            end
        end
    end
end
