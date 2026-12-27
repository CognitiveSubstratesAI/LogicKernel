# ORIGINAL: a differential of library(md5) (packages/clib/md54pl.c, md5.c) against swipl at the pin
# test/library/test_s13chash_swipl.jl — md5_hash/3, through ONE program (test_s13chash_swipl.pl: rows t(Name, Line)),
# the kernel's lines compared with test_s13chash_swipl.out, written from swipl 10.1.20. Lengths 55/56/63/64/65 are the
# padding boundaries of md5_finish.
# NOT RUN when written (edit-only, S13CHASH): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _CH = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _CH_PL = joinpath(@__DIR__, "test_s13chash_swipl.pl")
const _CH_OUT = joinpath(@__DIR__, "test_s13chash_swipl.out")
const _CH_NROWS = 24
const _CH_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)

# what swipl runs over the same program
const _CH_DRIVER = raw"""
main :- current_prolog_flag(argv, [P]), consult(P),
    forall(( between(1, 24, I), format(atom(N), "t~|~`0t~d~2+", [I]) ),
           ( findall(L, t(N, L), Ls), Ls \== []
           -> forall(member(L, Ls), format("~w ~w~n", [N, L]))
           ;  format("~w NOROW~n", [N]) )).
"""

"Load the program into a fresh database: its engine."
function _ch_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _CH_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_ch_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _ch_kernel(::Type{T}) where {T}
    ld = _ch_load(T)
    lines = String[]
    for i in 1:_CH_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _ch_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _ch_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13CHASH: md5_hash/3 == swipl's answers (the .out), through a program" begin
    want = readlines(_CH_OUT)
    @test length(want) == _CH_NROWS && !any(endswith("NOROW"), want)
    @test count(contains(" yes("), want) == 15 && count(endswith(" no"), want) == 1
    @test count(contains(" ex("), want) == 8
    _ch_same(_ch_kernel(_CH), want)
end

@testset "S13CHASH oracle: swipl prints the .out again" begin
    @test length(readlines(_CH_OUT)) == _CH_NROWS
    if _CH_SWIPL === nothing
        @test_skip "swipl not on PATH (the pin: test_s13chash_swipl.out)"
    else
        drv = joinpath(mktempdir(), "drv.pl")
        write(drv, _CH_DRIVER)
        cmd = `$(_CH_SWIPL) -f none -q -g main -t halt $drv -- $(_CH_PL)`
        live = String.(
            split(chomp(read(pipeline(cmd; stdin=devnull, stderr=devnull), String)), '\n')
        )
        _ch_same(live, readlines(_CH_OUT))
    end
end
