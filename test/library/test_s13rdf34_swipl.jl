# ORIGINAL: a differential of library(semweb/rdf_db): the numeric literal matches (match_numerical), the monitor
# events (do_broadcast, rdf_broadcast), duplicates (mark_duplicate, update_duplicates), the patterns
# (get_partial_triple), graphs and the unify_* functions, rdf_update/4,5.
# test/library/test_s13rdf34_swipl.jl — one program (test_s13rdf34_swipl.pl: rows t(Name, Line)), the kernel's lines
# compared with test_s13rdf34_swipl.out. Every expectation is the .out, written by swipl 10.1.12
# (/usr/local/bin/swipl; not the pin 10.1.20, whose install on the PATH has no semweb). Row t21 keeps the count of 3
# after two retracts: C's update_duplicates() walks erased triples that no GC has taken out.
# NOT RUN on the kernel when written (edit-only, S13RDF34): every expectation on the kernel is UNVERIFIED.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RDF34 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _RDF34_PL = joinpath(@__DIR__, "test_s13rdf34_swipl.pl")
const _RDF34_OUT = joinpath(@__DIR__, "test_s13rdf34_swipl.out")
const _RDF34_NAMES = [
    "t01", "t02", "t03", "t04", "t05", "t06", "t07", "t08",
    "t09", "t10", "t11", "t12", "t13", "t14", "t15", "t16",
    "t17", "t20", "t21", "t22", "t23", "t24", "t25", "t26",
    "t27", "t30", "t31", "t32",
    "t33", "t34", "t35", "t36", "t37", "t38", "t39", "t40",
    "t41", "t42", "t43", "t44", "t50", "t51", "t52", "t53",
    "t54", "t55", "t56", "t57", "t58", "t59", "t60", "t61",
    "t62", "t63", "t64", "t65", "t70", "t71", "t72", "t73",
    "t74", "t75", "t76", "t77", "t78", "t79"
]

"Load the program into a fresh database: its engine."
function _rdf34_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _RDF34_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_rdf34_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _rdf34_kernel(::Type{T}) where {T}
    ld = _rdf34_load(T)
    lines = String[]
    for name in _RDF34_NAMES
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _rdf34_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _rdf34_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13RDF34: library(semweb/rdf_db) == swipl's answers (the .out), through a program" begin
    want = readlines(_RDF34_OUT)
    # non-vacuity: every row answered, successes and errors among them
    @test length(want) == length(_RDF34_NAMES)
    @test !any(contains("NOROW"), want)
    @test count(contains(" yes("), want) >= 45
    @test count(contains(" ex("), want) >= 9
    @test count(endswith(" no"), want) >= 2
    cd(mktempdir()) do
        _rdf34_same(_rdf34_kernel(_RDF34), want)
    end
end
