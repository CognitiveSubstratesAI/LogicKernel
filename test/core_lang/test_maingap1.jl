# ORIGINAL: MAINGAP1 — rows of pl-main.c `main`, `force_malloc_dependency` and `__asan_default_options` (src/pl-main.jl), against swipl 10.1.20
# where it can be queried.
# test/core_lang/test_maingap1.jl — NOT RUN when written (edit-only lane):
#   * `main`: the oracle rows of evidence/MAINGAP1/main_rows.out (swipl 10.1.20, `swipl -f none -F none <args>`, LC_ALL=C: exit status and the standard
#     output of the `-g` goal); the kernel's `main(gd, ld, argv)` runs with `gd.halt_exit = false` (the seam: statuses are recorded in
#     `gd.halt_exited`, not the process ended) and must answer the same status and print the same output; a failing option parse halts with 1 and
#     answers 1; `epilog = true` sets the `epilog` flag (pl-main.c: `PL_set_prolog_flag("epilog", PL_BOOL, true)`, SWIPL_EPILOG builds), swipl
#     itself has none (`n`).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the term layer: src/pl-main.jl (main) over the engine
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _MG = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# swipl 10.1.20, `swipl -f none -F none <args> </dev/null`, LC_ALL=C: (args, exit status, standard output); evidence/MAINGAP1/main_rows.out
const _MG_ROWS = Tuple{Vector{String}, Int, String}[
    (["-t", "halt"], 0, ""),
    (["-g", "halt(3)"], 3, ""),
    (["-g", "true", "-t", "halt"], 0, ""),
    (["-g", "fail", "-t", "halt"], 1, ""),
    (["-g", "write(hello),nl", "-t", "halt"], 0, "hello\n"),
    (
        ["-g", "(current_prolog_flag(epilog,true)->write(y);write(n)),nl", "-t", "halt"],
        0,
        "n\n"
    ),
    (["-t", "true"], 0, ""),
    (["-t", "fail"], 1, ""),
    (["-t", "halt(4)"], 4, ""),
    (["--no-such-option-x"], 1, ""),
    (["--on-error=bogus"], 1, "")
]

"""
A run of the kernel's `main` on `args` (the words after `swipl -f none -F none`) with the exit seam off and the three standard streams in
buffers: `(answer, statuses recorded by the seam, standard output)`.
"""
function _mg_run(args::Vector{String}; epilog::Bool=false)
    gd = LK.PL_global_data{_MG}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_MG}(gd)
    bufs = (IOBuffer(), IOBuffer(), IOBuffer())
    LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, bufs[1])
    uo = LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, bufs[2])
    ue = LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, bufs[3])
    r = LK.main(gd, ld, String["swipl", "-f", "none", "-F", "none", args...]; epilog=epilog)
    LK.Sflush(uo)
    LK.Sflush(ue)
    return r, copy(gd.halt_exited), String(take!(bufs[2]))
end

@testset "MAINGAP1 pl-main.c main against swipl 10.1.20 ($(LK_TERM_IMPL))" begin
    @test !isempty(_MG_ROWS)
    for (args, status, out) in _MG_ROWS
        @testset "swipl -f none -F none $(join(args, ' '))" begin
            r, exited, o = _mg_run(args)
            @test r == status
            @test !isempty(exited)
            @test first(exited) == status
            @test o == out
        end
    end
    # a command line `parseCommandLineOptions` refuses (pl-init.c:1231-1236, `--on-error=` with a style that is none of print, halt, status;
    # swipl 10.1.20: status 1, usage on stderr, nothing on stdout): `PL_initialise!` answers false, `main` does `PL_halt(1)` once and answers 1
    # (the seam returned where `exit` does not). `--no-such-option-x` is NOT such a line: the C parse leaves it for the application and
    # `$initialise` halts with 1 from Prolog (it is a table row above, not this one).
    r, exited, _ = _mg_run(["--on-error=bogus"])
    @test r == 1
    @test exited == [1]
    # `-g halt(3)` ends inside `PL_initialise!`: the toplevel does not run and no second halt is recorded
    r, exited, _ = _mg_run(["-g", "halt(3)"])
    @test r == 3
    @test exited == [3]
end

# pl-main.c, SWIPL_EPILOG builds: PL_set_prolog_flag("epilog", PL_BOOL, true) before PL_initialise. swipl itself has no `epilog` flag.
@testset "MAINGAP1 pl-main.c main: epilog sets the epilog flag ($(LK_TERM_IMPL))" begin
    goal = "(current_prolog_flag(epilog,true)->write(y);write(n)),nl"
    r, exited, o = _mg_run(["-g", goal, "-t", "halt"]; epilog=true)
    @test o == "y\n"
    @test r == 0
    r, exited, o = _mg_run(["-g", goal, "-t", "halt"]; epilog=false)
    @test o == "n\n"
end

# pl-main.c force_malloc_dependency (`_PL_tc_malloc_base = malloc(1)`: a non-NULL pointer, never freed upstream) and __asan_default_options.
@testset "MAINGAP1 pl-main.c force_malloc_dependency and __asan_default_options" begin
    p = LK.force_malloc_dependency()
    @test p != C_NULL
    Libc.free(p)
    @test LK.__asan_default_options() == "detect_leaks=0"
end
