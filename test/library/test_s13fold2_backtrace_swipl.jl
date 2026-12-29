# ORIGINAL: the signal that prints the Prolog stacks of a running process (`OS_SIGNAL_STACK`) and scripts/swipl-bt (S13FOLD2, audit D-1757).
# test/library/test_s13fold2_backtrace_swipl.jl — swipl-devel's scripts/swipl-bt attaches gdb instead, so what is asked of the process has no swipl
# run to compare with; hand-written: which predicate is looping, in which thread. The table of `on_signal/3` is swipl 11.1.0's: the signal
# takes nothing from a program. One child process, on the reference term type, as test_s13sigos_swipl.jl starts it.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _BS = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _BS_SCRIPT = joinpath(pkgdir(LogicKernel), "scripts", "swipl-bt")

const _BS_CHILD = raw"""
using Test, LogicKernel
const LK = LogicKernel
include(ARGS[1])
const T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
gd = LK.PL_global_data{T}()
ld = LK.PL_local_data{T}(gd)
exit(LK.main(gd, ld, vcat(["swipl", "-q", "-f", "none", "-F", "none"], ARGS[2:end])))
"""

# `spin_here` ends when the file Stop is there; `wait_here` waits for a message. "ready" is printed only when both goals are
# running: the worker reports from inside `wait_here`, and the main thread from inside `spin_here`
const _BS_PL = raw"""
go :-
    current_prolog_flag(argv, [Stop|_]),
    sigs,
    thread_create(wait_here(quit), Id, [alias(worker)]),
    thread_get_message(up),
    spin_here(Stop, 0),
    thread_send_message(Id, quit),
    thread_join(Id),
    sigs,
    halt(7).

spin_here(Stop, _) :- exists_file(Stop), !.
spin_here(Stop, N) :-
    ( N == 0 -> format(user_error, "ready~n", []) ; true ),
    N1 is N+1,
    spin_here(Stop, N1).

wait_here(X) :- thread_send_message(main, up), thread_get_message(X), true.

sigs :-
    forall(between(1, 64, S),
           ( catch(( on_signal(S, H, H), ( H = '$foreign_function'(_) -> R = foreign ; R = H ) ), error(E, _), R = E),
             print(S-R), write(' ') )),
    nl.
"""

# swipl -q -f none -F none -g sigs -t halt, Linux x86_64
const _BS_SIGS =
    "1-foreign 2-default 3-foreign 4-foreign 5-default 6-foreign 7-foreign 8-throw 9-default 10-default 11-default 12-foreign " *
    "13-ignore 14-throw 15-foreign 16-default 17-default 18-default 19-default 20-default 21-default 22-default 23-default 24-throw " *
    "25-throw 26-throw 27-default 28-default 29-default 30-default 31-foreign 32-foreign 33-foreign 34-foreign 35-foreign 36-foreign " *
    "37-foreign 38-foreign 39-foreign " * join(("$n-default " for n in 40:64))

"The lines of `io` up to the first one for which `last` holds; an empty list when `seconds` pass before it."
function _bs_until(last::Function, io::IO, seconds::Int)::Vector{String}
    lines = String[]
    done = Channel{Bool}(1)
    @async begin
        ok = false
        while !eof(io)
            push!(lines, readline(io))
            (ok = last(lines[end])) && break
        end
        put!(done, ok)
    end
    timer = Timer(_ -> (isopen(done) && put!(done, false)), seconds)
    ok = take!(done)
    close(timer)
    ok || println(stderr, "  read until the time was over: ", lines)
    return ok ? copy(lines) : String[]
end

"The lines a mismatch was read from, byte for byte."
_bs_raw(lines) = foreach(l -> println(stderr, "  raw ", repr(l)), lines)

@testset "S13FOLD2 the options file of scripts/swipl-bt" begin
    mktempdir() do dir
        file = joinpath(dir, "request")
        none = LK.backtrace_request(10, 0, "")
        @test LK._read_backtrace_request(file) == (0, false, none)             # the plain signal
        write(file, "depth 3\nflags 3\nthread 2\nout /a b/c\n")
        @test LK._read_backtrace_request(file) ==
            (2, false, LK.backtrace_request(3, 3, "/a b/c"))
        @test !ispath(file)                                                     # read once
        write(file, "depth x\nflags 255\ninfo\n")                               # no number: the default; only the two flags
        @test LK._read_backtrace_request(file) == (0, true, LK.backtrace_request(10, 3, ""))
        symlink(joinpath(dir, "elsewhere"), file)                               # a link is not read
        write(joinpath(dir, "elsewhere"), "depth 4\n")
        @test LK._read_backtrace_request(file) == (0, false, none)
    end
end

@testset "S13FOLD2 a thread prints its own stack once, when asked" begin
    gd = LK.PL_global_data{_BS}()
    ld = LK.PL_local_data{_BS}(gd)
    err = IOBuffer()
    ue = LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, err)
    text() = (LK.Sflush(ue); String(take!(err)))
    LK.print_requested_backtrace(gd, ld, false)
    @test text() == ""                                                          # not asked
    mktempdir() do dir
        out = joinpath(dir, "out")
        @atomic ld.thread_info.backtrace_wanted = LK.backtrace_request(5, 0, out)
        LK.print_requested_backtrace(gd, ld, true)
        got = text()
        @test startswith(got, "Thread: 1 (main)\n")
        @test read(out, String) == got
        LK.print_requested_backtrace(gd, ld, true)
        @test text() == ""                                                      # served
    end
    @test ld.exception_term == 0
end

if Sys.islinux()
    @testset "S13FOLD2 a looping process prints its stacks at every signal and ends with its own status ($(LK_TERM_IMPL))" begin
        mktempdir() do dir
            pl, stop, copy = joinpath(dir, "bt.pl"),
            joinpath(dir, "stop"),
            joinpath(dir, "copy")
            write(pl, _BS_PL)
            term = joinpath(@__DIR__, "..", "term_under_test.jl")
            project = dirname(Base.active_project())
            args = ["-g", "go", "-t", "halt", pl, "--", stop]
            cmd = addenv(
                `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --project=$project --threads=4,1 -e $_BS_CHILD $term $args`,
                "LOGICKERNEL_TERM" => "reference"       # the signal is the same for each term type (test/child_run.jl)
            )
            out, err = IOBuffer(), Pipe()
            p = run(
                pipeline(ignorestatus(cmd); stdin=devnull, stdout=out, stderr=err);
                wait=false
            )
            close(err.in)
            pid = getpid(p)
            try
                # a limit against a hang, not a speed: without the precompile workload the child compiles all it runs
                @test !isempty(_bs_until(==("ready"), err, 1800))

                # the plain signal: every thread, the goals with their arguments
                kill(p, LK.OS_SIGNAL_STACK)
                seen = Set{String}()
                main_line, wait_line = "", ""
                got = _bs_until(err, 300) do l
                    contains(l, "spin_here(") && (main_line=l; push!(seen, "spin"))
                    contains(l, "wait_here(") && (wait_line=l; push!(seen, "wait"))
                    length(seen) == 2
                end
                threads = [
                    count(==("Thread: 1 (main)"), got), count(==("Thread: 2 (worker)"), got)
                ]
                threads == [1, 1] || _bs_raw(got)
                @test threads == [1, 1]
                @test contains(main_line, stop)
                @test contains(wait_line, "wait_here(quit)")
                @test process_running(p)

                # the script: one thread, no arguments, also into a file
                @test success(
                    pipeline(
                        `$_BS_SCRIPT --safe --thread=1 --depth=3 --out=$copy $pid`;
                        stderr=stderr
                    )
                )
                got = _bs_until(l -> contains(l, "spin_here/2"), err, 300)
                "Thread: 1 (main)" in got || _bs_raw(got)
                @test count(startswith("Thread: "), got) == 1 && "Thread: 1 (main)" in got
                @test !any(contains("spin_here("), got)
                @test process_running(p)

                @test success(`$_BS_SCRIPT --info $pid`)
                got = _bs_until(==("Thread: 2 (worker)"), err, 300)
                @test "Thread: 1 (main)" in got && !any(contains("_here"), got)
            finally
                touch(stop)
            end
            rest = Threads.@spawn read(err, String)
            wait(p)
            fetch(rest)
            @test p.exitcode == 7 && p.termsignal == 0
            @test split(String(take!(out)), '\n'; keepempty=false) == [_BS_SIGS, _BS_SIGS]
            lines = readlines(copy)
            @test first(lines) == "Thread: 1 (main)" && any(contains("spin_here/2"), lines)
            @test !ispath("/tmp/swipl-bt.$pid")
        end
    end

    @testset "S13FOLD2 swipl-bt sends nothing to a process that would end by it" begin
        p = run(`sleep 100`; wait=false)
        err = IOBuffer()
        q = run(pipeline(ignorestatus(`$_BS_SCRIPT $(getpid(p))`); stderr=err))
        @test q.exitcode == 1 && contains(String(take!(err)), "does not print its stacks")
        @test process_running(p)
        kill(p)
        for args in (["-C", "1"], ["--what", "1"], ["pid"])
            @test !success(
                pipeline(ignorestatus(`$_BS_SCRIPT $args`); stdout=devnull, stderr=devnull)
            )
        end
    end
end
