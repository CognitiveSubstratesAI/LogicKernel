# ORIGINAL: a differential of the foreign library double_metaphone (packages/nlp/double_metaphone.c) against swipl
# 10.1.20 with this C file built by swipl-ld.
# test/library/test_s13dmeta_swipl.jl — one program (test_s13dmeta_swipl.pl: rows t(Name, Line)), the kernel's lines
# compared with test_s13dmeta_swipl.out. The .out is written by that swipl, and is swipl 11.1.0's with the same C file too (t32
# and t33, a text with a 0 code, are its answers only: 10.1.21 refuses the text); the swipl on PATH has no nlp package, so
# no live run.
# NOT RUN when written (edit-only, S13NLP3): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _DMETA = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _DMETA_PL = joinpath(@__DIR__, "test_s13dmeta_swipl.pl")
const _DMETA_OUT = joinpath(@__DIR__, "test_s13dmeta_swipl.out")
const _DMETA_NROWS = 33

"Load the program into a fresh database: its engine."
function _dmeta_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _DMETA_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_dmeta_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _dmeta_kernel(::Type{T}) where {T}
    ld = _dmeta_load(T)
    lines = String[]
    for i in 1:_DMETA_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _dmeta_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _dmeta_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13NLP3: double_metaphone == swipl's answers (the .out), through a program" begin
    want = readlines(_DMETA_OUT)
    # non-vacuity: every row answered, successes and errors among them
    @test length(want) == _DMETA_NROWS
    @test count(contains(" yes("), want) >= 22
    @test count(contains(" ex("), want) >= 5
    _dmeta_same(_dmeta_kernel(_DMETA), want)
end
