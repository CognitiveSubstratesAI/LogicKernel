# ORIGINAL: a differential of library(unix)'s foreign predicates (packages/clib/unix.c) against swipl at the pin
# test/library/test_s13cunix_swipl.jl — sysconf/1, environ/1, prctl/1, exec/1, kill/2, wait/2, pipe/2, dup/2 and detach_IO/1,
# through ONE program (test_s13cunix_swipl.pl: rows t(Name, Line), each row printing its own answer), the kernel's lines
# compared with test_s13cunix_swipl.out, written from swipl 10.1.20. fork_/1 is refused by name (pinned below). The successful
# paths of exec/1, wait/2, kill/2, dup/2 and detach_IO/1 change the test process and have no row.
# NOT RUN when written (edit-only, S13CUNIX): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "child_run.jl"))
const _UX = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _UX_PL = joinpath(@__DIR__, "test_s13cunix_swipl.pl")
const _UX_OUT = joinpath(@__DIR__, "test_s13cunix_swipl.out")
const _UX_NROWS = 36
const _UX_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)

# what swipl runs over the same program
const _UX_DRIVER = raw"""
main :- current_prolog_flag(argv, [P]), consult(P),
    forall(( between(1, 36, I), format(atom(N), "t~|~`0t~d~2+", [I]) ),
           ( findall(L, t(N, L), Ls), Ls \== []
           -> forall(member(L, Ls), format("~w ~w~n", [N, L]))
           ;  format("~w NOROW~n", [N]) )).
"""

"Load the program into a fresh database: its engine."
function _ux_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _UX_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_ux_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _ux_kernel(::Type{T}) where {T}
    ld = _ux_load(T)
    lines = String[]
    for i in 1:_UX_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _ux_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _ux_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13CUNIX: unix.c's predicates == swipl's answers (the .out), through a program" begin
    want = readlines(_UX_OUT)
    # non-vacuity: every row answered, successes, failures and errors among them
    @test length(want) == _UX_NROWS && !any(endswith("NOROW"), want)
    @test count(contains(" yes("), want) == 11 && count(endswith(" no"), want) == 3
    @test count(contains(" ex("), want) == 22
    _ux_same(_ux_kernel(_UX), want)
end

@testset "S13CUNIX oracle: swipl prints the .out again" begin
    # the inert-testset guard (audit D-0411 item 8): an assertion without swipl too
    @test length(readlines(_UX_OUT)) == _UX_NROWS
    if _UX_SWIPL === nothing
        @test_skip "swipl not on PATH (the pin: test_s13cunix_swipl.out)"
    else
        drv = joinpath(mktempdir(), "drv.pl")
        write(drv, _UX_DRIVER)
        cmd = `$(_UX_SWIPL) -f none -q -g main -t halt $drv -- $(_UX_PL)`
        live = String.(
            split(chomp(read(pipeline(cmd; stdin=devnull, stderr=devnull), String)), '\n')
        )
        _ux_same(live, readlines(_UX_OUT))
    end
end

# exec/1 replaces the process, so a child Julia process calls it. A mask outlives `execve`: swipl's program has an empty one.
const _UX_CHILD = raw"""
using LogicKernel
const LK = LogicKernel
include(ARGS[1])
const T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
gd = LK.PL_global_data{T}()
ld = LK.PL_local_data{T}(gd)
exit(LK.main(gd, ld, vcat(["swipl", "-q", "-f", "none", "-F", "none"], ARGS[2:end])))
"""
@testset "S13DIVCLIB2: exec/1 starts the program with swipl's signal mask" begin
    goal = "use_module(library(unix)),exec(grep('^SigBlk','/proc/self/status'))"
    want = "SigBlk:\t0000000000000000\n"                    # swipl 10.1.20
    term = joinpath(@__DIR__, "..", "term_under_test.jl")
    project = dirname(Base.active_project())
    # (no coverage: with it the start took about 155 s in CI, see pk_prolog_executable in pk_tests_runner.jl)
    cmd = addenv(
        `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --project=$project -e $_UX_CHILD $term -g $goal`,
        "LOGICKERNEL_TERM" => "reference"       # the signal mask is the same for each term type
    )
    out = IOBuffer()
    p, _ = lk_run_child("S13DIVCLIB2 exec/1", cmd; stdout=out)
    @test String(take!(out)) == want
    @test p.exitcode == 0
    if _UX_SWIPL !== nothing
        @test read(pipeline(`$(_UX_SWIPL) -q -f none -g $goal`; stdin=devnull), String) ==
            want
    end
end

@testset "S13DIVCLIB2: a failed exec/1 leaves the signal mask as it was" begin
    function mask()
        m = zeros(UInt64, 16)
        ccall(:pthread_sigmask, Cint, (Cint, Ptr{UInt64}, Ptr{UInt64}), 0, C_NULL, m)
        return m
    end
    before = mask()
    @test LK._execvp(["/no_such_lk_program"]) == Libc.ENOENT
    @test mask() == before
end

# KNOWN DIFFERENCE: swipl forks; the kernel runs in a Julia process with several threads and refuses (DIVERGES (4) of
# packages/clib/unix.jl).
@testset "S13CUNIX: fork_/1 is refused by name" begin
    ld = _ux_load(_UX)
    g = LK.mk_expr(_UX, _UX[lk_sym(_UX, :fork_), lk_var(_UX, UInt64(1))])
    @test_throws LK.NotPortedError{_UX} collect(
        LK.query_answers(ld, _ux_qualified(_UX, :unix, g))
    )
end

# unix.c `dummy` names `seek_error` as its `seek`: a detached stream has a seek function, which fails. swipl reaches it
# only after `fork_daemon` with a terminal, so the two functions are asked here.
@testset "S13PKGNB: a detached stream's seek" begin
    @test LK.Sfilter_seek_slots(LK.unix_dummy()) == LK.SSLOT_SEEK
    @test first(LK.Sfilter_seek64(LK.unix_dummy(), Int64(0), 0)) == -1
end
