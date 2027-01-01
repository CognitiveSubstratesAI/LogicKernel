# ORIGINAL: (S13SHELL) no swipl-devel test of its own; shell/1,2 and pipe streams on posix_spawn and waitpid (src/os/pl-spawn.jl). The rows are
# test_s13shell_swipl.pl's and test_s13shell_swipl.out is swipl 11.1.0's output of them (asked twice, the same; the command is
# in the head of the .pl). The kernel runs in a child process: its descriptors 0, 1 and 2 are the rows' own.
using Test, LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const _SH_MAIN = raw"""
using LogicKernel
const LK = LogicKernel
include(ARGS[1])
const T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
gd = LK.PL_global_data{T}()
ld = LK.PL_local_data{T}(gd)
# a signal blocked on this thread: the rows `signals` and `psignals` ask that the program started has none blocked (SIGWINCH,
# which Julia does not use; SIG_BLOCK is 0)
blocked = zeros(UInt64, 16)
ccall(:sigemptyset, Cint, (Ptr{UInt64},), blocked)
ccall(:sigaddset, Cint, (Ptr{UInt64}, Cint), blocked, 28)
ccall(:pthread_sigmask, Cint, (Cint, Ptr{UInt64}, Ptr{Cvoid}), 0, blocked, C_NULL) == 0 || exit(2)
exit(LK.main(gd, ld, ["swipl", "-q", "-f", "none", "-F", "none", "-g", "t", "-t", "halt", ARGS[2]]))
"""

"The lines of `text`, the address of a stream taken out."
_sh_lines(text::String) =
    split(replace(text, r"<stream>\(0x[0-9a-f]+\)" => "<stream>"), '\n')

@testset "S13SHELL: shell and pipes as swipl" begin
    if Sys.islinux()
        term = joinpath(@__DIR__, "..", "term_under_test.jl")
        pl = joinpath(@__DIR__, "test_s13shell_swipl.pl")
        cmd = `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --threads=4 --project=$(dirname(Base.active_project())) -e $_SH_MAIN $term $pl`
        # what this test process holds open without close-on-exec (an earlier test file's) is not the rows' business: closed first
        closed = raw"""for f in /proc/self/fd/*; do n=${f##*/}; [ "$n" -gt 2 ] && eval "exec $n>&-"; done; exec "$@" """
        cmd = addenv(`bash -c $closed bash $cmd`, "LOGICKERNEL_TERM" => LK_TERM_IMPL)
        out = tempname()
        p = run(
            pipeline(
                ignorestatus(cmd); stdin=IOBuffer("from_stdin\n"), stdout=out, stderr=stderr
            );
            wait=false
        )
        ended = timedwait(() -> process_exited(p), 900.0) === :ok
        ended || kill(p, Base.SIGKILL)
        wait(p)
        @test ended && p.exitcode == 0
        got = _sh_lines(read(out, String))
        want = _sh_lines(read(joinpath(@__DIR__, "test_s13shell_swipl.out"), String))
        @test length(got) == length(want)
        for i in 1:min(length(got), length(want))
            got[i] == want[i] || println(
                "  s13shell\tline ",
                i,
                "\tswipl ",
                repr(want[i]),
                "\tours ",
                repr(got[i])
            )
            @test got[i] == want[i]
        end
    end
end
