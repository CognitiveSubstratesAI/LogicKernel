# ORIGINAL: S13TAB: library(table)'s foreign half, order.c, against swipl 11.1.0 (test_s13tab_swipl.pl and .out).
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TAB = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _TAB_PL = joinpath(@__DIR__, "test_s13tab_swipl.pl")
const _TAB_OUT = joinpath(@__DIR__, "test_s13tab_swipl.out")
const _TAB_NROWS = 43

"Load the program into a fresh database: its engine."
function _tab_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _TAB_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_tab_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _tab_kernel(::Type{T}) where {T}
    ld = _tab_load(T)
    lines = String[]
    for i in 1:_TAB_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _tab_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _tab_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13TAB: order tables and string comparison == swipl's answers (the .out), through a program" begin
    want = readlines(_TAB_OUT)
    # non-vacuity: every row answered, failures, errors and values among them
    @test length(want) == _TAB_NROWS
    @test count(endswith(" []"), want) >= 12
    @test count(contains(" raised("), want) >= 2
    @test count(contains("-break"), want) >= 1
    cd(mktempdir()) do
        _tab_same(_tab_kernel(_TAB), want)
    end
end
