# ORIGINAL: what files:tmp_directory_halt#5 (tests/files/test_files.pl) and thread_exit:clean_exit (tests/thread/
# test_thread_exit.pl) ask of a child process, by the kernel's command line (`pk_prolog_executable`): a child started by the
# flag `executable` removes its temporary files before their directories at halt, and a child started by
# `process_create(prolog(swipl), ..)` that starts and stops an HTTP server ends with exit(0). The expected lines are
# swipl 11.1.0's.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — a child process runs on the reference type whatever type this file runs on
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("up_tests_runner.jl")

const _UP5_PROGRAM = """
up5_halt(Parent) :-
    format(string(Goal),
           "set_prolog_flag(tmp_dir, ~q),\\
            forall(between(1, 10, _),\\
                   ( tmp_directory(nested, D),\\
                     set_prolog_flag(tmp_dir, D),\\
                     tmp_file_stream(text, _, S), close(S)\\
                   ))", [Parent]),
    current_prolog_flag(executable, Exe),
    process_create(Exe, ['-f', none, '-g', Goal, '-t', halt], [process(PID)]),
    process_wait(PID, Status),
    directory_files(Parent, Entries),
    subtract(Entries, ['.', '..'], Left),
    writeln(up5_halt(Status, Left)).

up5_exit :-
    Goal = 'use_module(library(http/thread_httpd)),\\
            use_module(library(http/http_dispatch)),\\
            http_server(http_dispatch,[port(Port)]),\\
            http_stop_server(Port,[]),\\
            halt(0)',
    process_create(prolog(swipl),
                   ['-f', 'none', '--no-packs', '-g', Goal, '-t', 'halt(1)'],
                   [process(Pid)]),
    process_wait(Pid, Status),
    writeln(up5_exit(Status)).
"""

"Run `goal` over the program in a child of the kernel's command line; its exit status, all it wrote, and the children's types."
function _up5_run(goal::String)::Tuple{Int, String, Int}
    mktempdir() do tmp
        program = joinpath(tmp, "up5.pl")
        write(program, _UP5_PROGRAM)
        parent = mkdir(joinpath(tmp, "parent"))
        exe = pk_prolog_executable(tmp)
        out = joinpath(tmp, "out.txt")
        g = replace(goal, "PARENT" => "'$parent'")
        cmd = `$exe -f none --no-packs -g "consult('$program')" -g $g -t halt`
        p = run(pipeline(ignorestatus(cmd); stdin=devnull, stdout=out, stderr=out))
        return (p.exitcode, read(out, String), length(pk_child_types(tmp)))
    end
end

@testset "children of the kernel's command line" begin
    if Sys.iswindows()
        @test_skip "the child is a shell script"
    else
        for (goal, line) in (
            ("up5_halt(PARENT)", "up5_halt(exit(0),[])"),
            ("up5_exit", "up5_exit(exit(0))")
        )
            @testset "$goal" begin
                status, text, children = _up5_run(goal)
                occursin(line, text) || println(text)
                @test status == 0
                @test occursin(line, text)
                @test children == 2
            end
        end
    end
end
