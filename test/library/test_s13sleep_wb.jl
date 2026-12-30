# ORIGINAL: S13SLEEP - sleep/1 ends at its time while the first thread stands in a C call. Julia 1.13.5 runs its event loop, and with
# it every `Timer`, on the first thread only (src/scheduler.c, `io_loop_tid`; src/jl_uv.c `jl_process_events`); upstream's `Pause` is
# `nanosleep`, which needs no other thread. The rows run in a Julia of their own that is ended after a time limit.
#   task     `Pause` on a task of the default pool (a thread made by thread_create is one)
#   adopted  `Pause` on a thread made outside Julia (a thread of Python or of a C library)
#   engine   the same as `adopted`, without an engine (`ld` is `nothing`)
# Unrepaired, each row ends only when the first thread is out of C (8 s).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SLEEP = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"Whether this file ends well in a Julia of its own that runs the rows only; it is ended after `seconds`."
function _sleep_child(; seconds::Float64=900.0)::Bool
    cmd = addenv(
        `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --threads=4 --project=$(Base.active_project()) $(@__FILE__)`,
        "LK_SLEEP_CHILD" => "1",
        "LOGICKERNEL_TERM" => get(ENV, "LOGICKERNEL_TERM", "reference"),
        "JULIA_LOAD_PATH" => join(LOAD_PATH, Sys.iswindows() ? ';' : ':')
    )
    p = run(ignorestatus(cmd), devnull, RawFD(1), RawFD(2); wait=false)
    timedwait(() -> process_exited(p), seconds) === :ok && return success(p)
    println("test_s13sleep_wb: the rows did not end in $seconds s")
    kill(p, Base.SIGTERM)                   # Julia prints where its threads stand
    timedwait(() -> process_exited(p), 30.0) === :ok || kill(p, Base.SIGKILL)
    return false
end

const _SLEEP_LD = Ref{Any}(nothing)
const _SLEEP_ROW = Ref{Symbol}(:task)
const _SLEEP_DONE = Threads.Atomic{UInt64}(0)          # when the wait of the row ended
const _SLEEP_TRUE = Threads.Atomic{Bool}(false)        # what `Pause` answered

function _sleep_body(seconds::Float64)::Nothing
    ld = _SLEEP_ROW[] === :engine ? nothing : _SLEEP_LD[]::LK.PL_local_data{_SLEEP}
    _SLEEP_TRUE[] = LK.Pause(ld, seconds)
    _SLEEP_DONE[] = time_ns()
    return nothing
end

_sleep_entry(::Ptr{Cvoid})::Cvoid = (_sleep_body(0.5); nothing)

"The first thread stands in C for `seconds`; the collector may run (gc_safe), so only the event loop is away."
_sleep_block(seconds::Int)::Nothing =
    (@ccall gc_safe = true sleep(seconds::Cuint)::Cuint; nothing)

"Run one row: the seconds its 0.5 s wait took while the first thread stood in C for 8 s."
function _sleep_row(row::Symbol)::Float64
    _SLEEP_ROW[] = row
    _SLEEP_DONE[] = 0
    _SLEEP_TRUE[] = false
    start = time_ns()
    if row === :task
        task = Threads.@spawn _sleep_body(0.5)
        _sleep_block(8)
        wait(task)
    else
        entry = @cfunction(_sleep_entry, Cvoid, (Ptr{Cvoid},))
        tid = Ref{UInt}(0)
        @test 0 == @ccall uv_thread_create(
            tid::Ptr{UInt}, entry::Ptr{Cvoid}, C_NULL::Ptr{Cvoid}
        )::Cint
        _sleep_block(8)
        # the event loop runs again here: without it an unrepaired wait would leave the join standing for good
        timedwait(() -> _SLEEP_DONE[] != 0, 60.0)
        @ccall gc_safe = true uv_thread_join(tid::Ptr{UInt})::Cint
    end
    return (_SLEEP_DONE[] - start) / 1.0e9
end

if get(ENV, "LK_SLEEP_CHILD", "") == "1"
    @testset "S13SLEEP: Pause ends while the first thread is in C" begin
        @test Threads.threadid() == 1                   # the thread of the event loop
        gd = LK.PL_global_data{_SLEEP}()
        gd.halt_exit = false
        _SLEEP_LD[] = LK.PL_local_data{_SLEEP}(gd)
        for row in (:task, :adopted, :engine)           # compiled before the first thread goes away
            _SLEEP_ROW[] = row
            fetch(Threads.@spawn _sleep_body(0.01))
        end
        for row in (:task, :adopted, :engine)
            took = _sleep_row(row)
            println("test_s13sleep_wb: row $row ended after $(round(took; digits=2)) s")
            flush(stdout)
            @test _SLEEP_TRUE[]
            @test 0.45 <= took < 6.0
        end
    end
    exit(0)
end

@testset "S13SLEEP: the rows end in a Julia of their own [$(nameof(_SLEEP))]" begin
    @test _sleep_child()
end
