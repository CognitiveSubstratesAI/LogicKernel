# ORIGINAL: a differential of the foreign library porter_stem (packages/nlp/porter_stem.c) against swipl 11.1.0 with
# that C file built by swipl-ld.
# test/library/test_s13porter_swipl.jl — one program (test_s13porter_swipl.pl: rows t(Name, Line)), the kernel's lines
# compared with test_s13porter_swipl.out. The .out is written by that swipl; the swipl on PATH has no nlp package, so no
# live run.
# NOT RUN when written (edit-only, S13NLP2): every expectation on the kernel is UNVERIFIED: gate decides.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _PORTER = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _PORTER_PL = joinpath(@__DIR__, "test_s13porter_swipl.pl")
const _PORTER_OUT = joinpath(@__DIR__, "test_s13porter_swipl.out")
const _PORTER_NROWS = 60

"Load the program into a fresh database: its engine."
function _porter_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _PORTER_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_porter_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _porter_kernel(::Type{T}) where {T}
    ld = _porter_load(T)
    lines = String[]
    for i in 1:_PORTER_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _porter_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _porter_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13NLP2: porter_stem == swipl's answers (the .out), through a program" begin
    want = readlines(_PORTER_OUT)
    # non-vacuity: every row answered, successes and errors among them
    @test length(want) == _PORTER_NROWS
    @test count(contains(" yes("), want) >= 28
    @test count(contains(" ex("), want) >= 7
    _porter_same(_porter_kernel(_PORTER), want)
end
