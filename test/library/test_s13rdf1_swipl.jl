# ORIGINAL: a differential of the foreign library ntriples (packages/semweb/ntriples.c) and library(semweb/rdf_ntriples)
# against swipl 11.1.0 with this C file (swipl-ld -shared) and the vendored rdf_ntriples.pl.
# test/library/test_s13rdf1_swipl.jl — one program (test_s13rdf1_swipl.pl: rows t(Name, Line)), the kernel's lines
# compared with test_s13rdf1_swipl.out. The .out is written by that swipl; the swipl on PATH has no semweb package, so
# no live run. The rows read and write files, in a temporary working directory.
# NOT RUN when written (edit-only, S13RDF1): every expectation on the kernel is UNVERIFIED: gate decides.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RDF1 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _RDF1_PL = joinpath(@__DIR__, "test_s13rdf1_swipl.pl")
const _RDF1_OUT = joinpath(@__DIR__, "test_s13rdf1_swipl.out")
const _RDF1_NROWS = 47

"Load the program into a fresh database: its engine."
function _rdf1_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _RDF1_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_rdf1_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _rdf1_kernel(::Type{T}) where {T}
    ld = _rdf1_load(T)
    lines = String[]
    for i in 1:_RDF1_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _rdf1_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _rdf1_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13RDF1: the N-Triples reader == swipl's answers (the .out), through a program" begin
    want = readlines(_RDF1_OUT)
    # non-vacuity: every row answered, successes and errors among them
    @test length(want) == _RDF1_NROWS
    @test count(contains(" yes("), want) >= 20
    @test count(contains(" ex("), want) >= 18
    @test count(contains(" no"), want) >= 1
    cd(mktempdir()) do
        _rdf1_same(_rdf1_kernel(_RDF1), want)
    end
end
