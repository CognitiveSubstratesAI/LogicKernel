# ORIGINAL: S13DIVEDIT3, the 16 stemmers of packages/nlp/stemmer (generated from libstemmer_c's C by tools/snowball_c2jl.py)
# against swipl 11.1.0: every suffix of their tables behind four stems (test_s13snowsuf_swipl.pl and .out).
# NOT RUN when written (edit-only): every expectation on the kernel is UNVERIFIED: gate decides.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SUF = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _SUF_PL = joinpath(@__DIR__, "test_s13snowsuf_swipl.pl")
const _SUF_OUT = joinpath(@__DIR__, "test_s13snowsuf_swipl.out")
const _SUF_NROWS = 64

"Load the program into a fresh database: its engine."
function _suf_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _SUF_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_suf_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME STEMS` of the rows."
function _suf_kernel(::Type{T}) where {T}
    ld = _suf_load(T)
    lines = String[]
    for i in 1:_SUF_NROWS
        g = LK.mk_expr(T, T[lk_sym(T, :t), lk_gnd(T, i), lk_var(T, UInt64(1))])
        n = 0
        for a in LK.query_answers(ld, _suf_qualified(T, :user, g))
            n += 1
            push!(lines, LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, "row $i NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _suf_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13DIVEDIT3: every suffix of the stemmers' tables == swipl's stems (the .out)" begin
    want = readlines(_SUF_OUT)
    # non-vacuity: every row answered, 16 languages, and the stems differ from row to row
    @test length(want) == _SUF_NROWS
    @test length(unique(first(split(l, '-')) for l in want)) == 16
    @test allunique(want)
    _suf_same(_suf_kernel(_SUF), want)
end
