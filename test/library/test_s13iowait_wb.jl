# ORIGINAL: S13IOWAIT - the timed waits of the kernel end at their time while the first thread stands in a C call. Julia 1.13.5 runs its
# event loop, and with it every `Timer`, on the first thread only (src/scheduler.c, `io_loop_tid`; src/jl_uv.c `jl_process_events`);
# upstream's `pthread_cond_timedwait` needs no other thread. The rows run in a Julia of their own that is ended after a time limit:
#   message  `cv_timedwait` to its deadline (the timeout of thread_get_message/3)
#   mutex    `sys_mutex_timedlock` of a held lock
#   join     `_task_timedjoin` of a task that does not end
# Unrepaired, each row ends only when the first thread is out of C (8 s). The rest is the clock itself (src/os/pl-os.jl).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _IOW = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"Whether this file ends well in a Julia of its own that runs the rows only; it is ended after `seconds`."
function _iow_child(; seconds::Float64=900.0)::Bool
    cmd = addenv(
        `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --threads=4 --project=$(Base.active_project()) $(@__FILE__)`,
        "LK_IOWAIT_CHILD" => "1",
        "LOGICKERNEL_TERM" => get(ENV, "LOGICKERNEL_TERM", "reference"),
        "JULIA_LOAD_PATH" => join(LOAD_PATH, Sys.iswindows() ? ';' : ':')
    )
    p = run(ignorestatus(cmd), devnull, RawFD(1), RawFD(2); wait=false)
    timedwait(() -> process_exited(p), seconds) === :ok && return success(p)
    println("test_s13iowait_wb: the rows did not end in $seconds s")
    kill(p, Base.SIGTERM)                   # Julia prints where its threads stand
    timedwait(() -> process_exited(p), 30.0) === :ok || kill(p, Base.SIGKILL)
    return false
end

const _IOW_LD = Ref{Any}(nothing)

"One wait of `seconds` of the kind `row`; whether it ended as a timeout."
function _iow_wait(row::Symbol, seconds::Float64)::Bool
    if row === :message
        ld = _IOW_LD[]::LK.PL_local_data{_IOW}
        cond = Threads.Condition()
        deadline = LK.get_current_timespec() + seconds
        lock(cond)
        try
            rc = LK.CV_MAYBE
            while rc == LK.CV_MAYBE || rc == LK.CV_READY
                rc = LK.cv_timedwait(ld, nothing, cond, deadline, nothing)
            end
            return rc == LK.CV_TIMEDOUT
        finally
            unlock(cond)
        end
    elseif row === :mutex
        sm = LK.sys_mutex()
        sm.locked = true
        return !LK.sys_mutex_timedlock(sm, LK.get_current_timespec() + seconds)
    else
        never = Base.Event()
        task = Threads.@spawn wait(never)
        ended = LK._task_timedjoin(task, seconds)
        notify(never)
        return !ended
    end
end

"Run one row: whether it timed out, and the seconds its 0.5 s wait took while the first thread stood in C for 8 s."
function _iow_row(row::Symbol)::Tuple{Bool, Float64}
    start = time_ns()
    task = Threads.@spawn (_iow_wait(row, 0.5), time_ns())
    @ccall gc_safe = true sleep(8::Cuint)::Cuint        # the first thread is away, the collector may run
    timedout, done = fetch(task)::Tuple{Bool, UInt64}
    return timedout, (done - start) / 1.0e9
end

if get(ENV, "LK_IOWAIT_CHILD", "") == "1"
    @testset "S13IOWAIT: the timed waits end while the first thread is in C" begin
        @test Threads.threadid() == 1                   # the thread of the event loop
        gd = LK.PL_global_data{_IOW}()
        gd.halt_exit = false
        _IOW_LD[] = LK.PL_local_data{_IOW}(gd)
        rows = (:message, :mutex, :join)
        for row in rows                                 # compiled before the first thread goes away
            fetch(Threads.@spawn _iow_wait(row, 0.01))
        end
        for row in rows
            timedout, took = _iow_row(row)
            println("test_s13iowait_wb: row $row ended after $(round(took; digits=2)) s")
            flush(stdout)
            @test timedout
            @test 0.45 <= took < 6.0
        end
    end
    exit(0)
end

@testset "S13IOWAIT: the rows end in a Julia of their own [$(nameof(_IOW))]" begin
    @test _iow_child()
end

@testset "S13IOWAIT: the clock keeps a wait whose lock is held, and drops a due one" begin
    clock = LK.pause_clock(
        LK.alarm_wake(), ReentrantLock(), Tuple{UInt64, UInt64, LK.clock_cond}[],
        UInt64(0), typemax(UInt64), getpid()
    )
    cond = Threads.Condition()
    push!(clock.waits, (UInt64(10), UInt64(1), cond))
    push!(clock.waits, (UInt64(5_000_000_000), UInt64(2), cond))
    lock(cond)                                          # held by this task: the clock's round runs on another
    next = try
        fetch(Threads.@spawn LK._clock_expire!(clock, UInt64(100)))
    finally
        unlock(cond)
    end
    @test next == 100 + 1_000_000                       # asked again 1 ms later
    @test length(clock.waits) == 2
    @test LK._clock_expire!(clock, UInt64(100)) == 5_000_000_000
    @test [w[2] for w in clock.waits] == [UInt64(2)]
    @test clock.next == 5_000_000_000
end

@testset "S13IOWAIT: one wait is armed, pending and dropped once" begin
    cond = Threads.Condition()
    id = LK._clock_arm(cond, 100.0)
    @test LK._clock_pending(id)
    @test LK._clock_disarm(id)
    @test !LK._clock_pending(id)
    @test !LK._clock_disarm(id)
end
