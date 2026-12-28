# ORIGINAL: a differential of library(semweb/rdf_db) as a user calls it: assert, rdf/3,4 in every instantiation
# pattern, literals, rdf_has, rdf_reachable, transactions, snapshots, retract, update, the binary database format,
# graphs, statistics, prefixes, the monitor.
# test/library/test_s13rdf32_swipl.jl — one program (test_s13rdf32_swipl.pl: rows t(Name, Line)), the kernel's lines
# compared with test_s13rdf32_swipl.out. Every expectation is the .out, written by swipl 10.1.12
# (/usr/local/bin/swipl; not the pin 10.1.20, whose install on the PATH has no semweb). Between 10.1.12's
# packages/semweb (965f4f9b) and the pin's (273ae2b) rdf_db.c differs only in two unused atoms and rdf_db.pl not at
# all. Answers whose order the C does not fix are sorted in the program. Row t65 pins only that the estimate is an
# integer. The rows write database files in a temporary working directory.
# NOT RUN on the kernel when written (edit-only, S13RDF32): every expectation on the kernel is UNVERIFIED.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RDF32 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _RDF32_PL = joinpath(@__DIR__, "test_s13rdf32_swipl.pl")
const _RDF32_OUT = joinpath(@__DIR__, "test_s13rdf32_swipl.out")
const _RDF32_NROWS = 112

"Load the program into a fresh database: its engine."
function _rdf32_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _RDF32_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_rdf32_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _rdf32_kernel(::Type{T}) where {T}
    ld = _rdf32_load(T)
    lines = String[]
    for i in 1:_RDF32_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _rdf32_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _rdf32_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13RDF32: library(semweb/rdf_db) == swipl's answers (the .out), through a program" begin
    want = readlines(_RDF32_OUT)
    # non-vacuity: every row answered, successes and errors among them
    @test length(want) == _RDF32_NROWS
    @test !any(contains("NOROW"), want)
    @test count(contains(" yes("), want) >= 65
    @test count(contains(" ex("), want) >= 4
    @test count(endswith(" no"), want) >= 2
    cd(mktempdir()) do
        _rdf32_same(_rdf32_kernel(_RDF32), want)
    end
end
