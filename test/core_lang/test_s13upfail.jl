# ORIGINAL: upstream's own tests/core_text/test_answer.pl, tests/signals/test_bomb.pl and tests/core_lang/test_signals.pl (af9e2e7e),
# byte for byte (vendor/swipl-devel/tests), each run as `swipl -f none -g Goal -t halt` runs it: by the kernel's command line in a
# child (`pk_prolog_executable`). The measure's first worker ran them without PL_initialise and its signal handlers. The last row is
# what tests/thread/test_thread_exit.pl asks (that file is not vendored): a child started by `process_create(prolog(swipl), ..)`
# that starts and stops an HTTP server ends with exit(0).
# The expected counts are swipl 11.1.0's.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — a child process runs on the reference type whatever type this file runs on
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("up_tests_runner.jl")
include(joinpath(@__DIR__, "..", "child_run.jl"))

# All children together: after one that waited for ever the others get what is left, a minute at least (a planted fault that makes every
# child wait was cut at the target's 1500 s and had no verdict: S13UPFAIL-3, 1 January 2027; a healthy file takes 15 s).
const _UPF_END = time() + 900

"Run `goal` over the file `path` in a child of the kernel's command line; its exit status and all it wrote."
function _upf_run(tmp::String, path::String, goal::String)::Tuple{Int, String}
    exe = pk_prolog_executable(tmp)
    out = joinpath(tmp, "out.txt")
    cmd = `$exe -f none --no-packs -g "consult('$path')" -g $goal -t halt`
    # an end of its own: a child that waits for ever (a sleep of the alarm's scheduler that does not end) fails here in minutes,
    # not at the target's limit. With the precompile workload off a child compiles what it runs first, several minutes of it.
    p, _ = lk_run_child(
        "test_s13upfail: $goal", cmd; seconds=clamp(_UPF_END - time(), 60.0, 480.0),
        stdin=devnull, stdout=out, stderr=out
    )
    return (p.exitcode, read(out, String))
end

@testset "upstream files run by the command line" begin
    if Sys.iswindows()
        @test_skip "the child is a shell script"
    else
        for (dir, file, goal, summary) in (
            ("core_text", "test_answer.pl", "test_answer", "All 14 tests passed"),
            ("signals", "test_bomb.pl", "test_bomb", "All 6 tests passed"),
            ("core_lang", "test_signals.pl", "test_signals", "test passed")
        )
            @testset "tests/$dir/$file" begin
                path = joinpath(_UP_TESTS, dir, file)
                @test isfile(path)
                mktempdir() do tmp
                    status, text = _upf_run(tmp, path, "($goal->true;halt(2))")
                    status == 0 && occursin(summary, text) || println(text)
                    @test status == 0
                    @test occursin(summary, text)
                    @test !isempty(pk_child_types(tmp))
                end
            end
        end
        @testset "a child that used threads ends cleanly" begin
            mktempdir() do tmp
                path = joinpath(tmp, "upf_exit.pl")
                write(
                    path,
                    """
                    upf_exit :-
                        Goal = 'use_module(library(http/thread_httpd)),\\
                                use_module(library(http/http_dispatch)),\\
                                http_server(http_dispatch,[port(Port)]),\\
                                http_stop_server(Port,[]),\\
                                halt(0)',
                        process_create(prolog(swipl),
                                       ['-f', 'none', '--no-packs', '-g', Goal, '-t', 'halt(1)'],
                                       [process(Pid)]),
                        process_wait(Pid, Status),
                        writeln(upf_status(Status)).
                    """
                )
                status, text = _upf_run(tmp, path, "upf_exit")
                occursin("upf_status(exit(0))", text) || println(text)
                @test status == 0
                @test occursin("upf_status(exit(0))", text)
                @test length(pk_child_types(tmp)) == 2
            end
        end
    end
end
