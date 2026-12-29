# ORIGINAL: (S13R1110T) the collector's own checks end the process: a fault they meet in test_gc_sweep.jl leaves no testset to fail, and a
# mutation run of it has no verdict. This file runs that one in a child process, so the fault is a failing test here. It is the first
# target of the row whose fault ends the process (G1GC5-E2).
using Test, LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — the child runs on the reference term type; test_gc_sweep.jl itself runs on every type.
const _GCS_CHILD = """
    using LogicKernel, Test
    include($(repr(joinpath(@__DIR__, "test_gc_sweep.jl"))))
    println("swept")
    """

@testset "test_gc_sweep.jl runs to its end (in a child process)" begin
    cmd = `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --project=$(dirname(Base.active_project())) -e $_GCS_CHILD`
    out, err = IOBuffer(), IOBuffer()
    p = run(
        pipeline(ignorestatus(addenv(cmd, "LOGICKERNEL_TERM" => "reference")); stdout=out,
            stderr=err);
        wait=false
    )
    ended = timedwait(() -> process_exited(p), 900.0; pollint=0.5)
    ended === :ok || kill(p, Base.SIGKILL)
    wait(p)
    text = String(take!(out))
    p.exitcode == 0 || println(last(text, 3000), last(String(take!(err)), 3000))     # the child's report of what ended it
    @test ended === :ok && p.exitcode == 0
    @test endswith(text, "swept\n")
end
