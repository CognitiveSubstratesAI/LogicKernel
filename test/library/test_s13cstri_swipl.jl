# ORIGINAL: a differential of library(streaminfo) (packages/clib/streaminfo.c and .pl) against swipl at the pin
# test/library/test_s13cstri_swipl.jl — `$stream_info/2` (its errors and the buffer dump of input and output
# streams) and stream_info/1, through ONE program (test_s13cstri_swipl.pl: rows t(Name, Line), each row printing its
# own answer), the kernel's lines compared with test_s13cstri_swipl.out, written from swipl 10.1.20.
# NOT RUN when written (edit-only, S13CSTRI): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SI = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _SI_PL = joinpath(@__DIR__, "test_s13cstri_swipl.pl")
const _SI_OUT = joinpath(@__DIR__, "test_s13cstri_swipl.out")
const _SI_NROWS = 20
const _SI_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)

# what swipl runs over the same program
const _SI_DRIVER = raw"""
main :- current_prolog_flag(argv, [P]), consult(P),
    forall(( between(1, 20, I), format(atom(N), "t~|~`0t~d~2+", [I]) ),
           ( findall(L, t(N, L), Ls), Ls \== []
           -> forall(member(L, Ls), format("~w ~w~n", [N, L]))
           ;  format("~w NOROW~n", [N]) )).
"""

"Load the program into a fresh database: its engine."
function _si_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _SI_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_si_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _si_kernel(::Type{T}) where {T}
    ld = _si_load(T)
    lines = String[]
    for i in 1:_SI_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _si_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _si_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13CSTRI: library(streaminfo) == swipl's answers (the .out), through a program" begin
    want = readlines(_SI_OUT)
    # non-vacuity: every row answered, successes, a failure and errors among them
    @test length(want) == _SI_NROWS && !any(endswith("NOROW"), want)
    @test count(contains(" yes("), want) == 12 && count(endswith(" no"), want) == 1
    @test count(contains(" ex("), want) == 7
    _si_same(_si_kernel(_SI), want)
end

@testset "S13CSTRI oracle: swipl prints the .out again" begin
    # the inert-testset guard (audit D-0411 item 8): an assertion without swipl too
    @test length(readlines(_SI_OUT)) == _SI_NROWS
    if _SI_SWIPL === nothing
        @test_skip "swipl not on PATH (the pin: test_s13cstri_swipl.out)"
    else
        drv = joinpath(mktempdir(), "drv.pl")
        write(drv, _SI_DRIVER)
        cmd = `$(_SI_SWIPL) -f none -q -g main -t halt $drv -- $(_SI_PL)`
        live = String.(
            split(chomp(read(pipeline(cmd; stdin=devnull, stderr=devnull), String)), '\n')
        )
        _si_same(live, readlines(_SI_OUT))
    end
end
