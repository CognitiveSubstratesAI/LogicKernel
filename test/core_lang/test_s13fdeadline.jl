# ORIGINAL: the watchdog of a test file run by itself (test/file_deadline.jl), in child processes of plain Julia.
using Test
include(joinpath(@__DIR__, "..", "child_run.jl"))

"Run a file that is watched for `seconds` and then does `body`: the exit status, the output and the time it took."
function _deadline_child(
    seconds::Int, body::String, threads::String
)::Tuple{Int, String, Float64}
    return mktempdir() do dir
        file = joinpath(dir, "watched.jl")
        watch = joinpath(@__DIR__, "..", "file_deadline.jl")
        write(
            file,
            "include($(repr(watch)))\nlk_file_deadline(@__FILE__; seconds=$seconds)\n$body\n"
        )
        out = IOBuffer()
        t0 = time()
        p, _ = lk_run_child(
            "test_s13fdeadline.jl",
            `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --threads=$threads $file`;
            seconds=120.0,
            stdout=out
        )
        return p.exitcode, String(take!(out)), time() - t0
    end
end

# the main task waits for another task, and for the clock, while the watchdog sleeps
const _DEADLINE_WAITS = """
wait(Threads.@spawn :default 1 + 1)
sleep(0.2)
println("the main task went on")
"""

if !Sys.iswindows()
    @testset "a watched file whose main task waits goes on (threads $t)" for t in (
        "4,1", "2,0", "1,0"
    )
        status, out, secs = _deadline_child(60, _DEADLINE_WAITS, t)
        @test status == 0
        @test out == "the main task went on\n"
        @test secs < 50                                 # not the watchdog's 60 s
    end

    @testset "a watched file that waits for ever ends with a failed test" begin
        for body in ("wait(Condition())", "while true\nend")
            status, out, _ = _deadline_child(3, body, "4,1")
            @test status == 1
            @test startswith(out, "Error During Test at ")
            @test occursin(
                "watched.jl:1: the file had not ended after 3 s (a row waits for ever)", out
            )
        end
    end
end
