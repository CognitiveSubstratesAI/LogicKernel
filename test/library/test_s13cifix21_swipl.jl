# ORIGINAL: a differential of the predicates that compare an atom with names, given an atom without text (a stream
# blob): the kernel raised a Julia error there. test_s13cifix21_swipl.pl has the rows t(Name, Line); its .out was
# written by swipl 11.1.0 (~/.local/bin/swipl) from the same program.
# NOT RUN when written (edit-only, S13CIFIX21): every expectation on the kernel is UNVERIFIED: the gate decides.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _CIFIX21 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"The kernel's lines `NAME ANSWER` of the rows `names`."
function _cifix21_kernel(::Type{T}, names::Vector{String})::Vector{String} where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13cifix21_swipl.pl"))
    @test st === :ok && ball === nothing
    lines = String[]
    for name in names
        row = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        goal = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), row])
        line = name * " NOROW"
        for a in LK.query_answers(ld, goal; limit=1)
            line = name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3))
        end
        push!(lines, line)
    end
    return lines
end

@testset "S13CIFIX21: a blob where a name is compared == swipl's answers (the .out)" begin
    want = readlines(joinpath(@__DIR__, "test_s13cifix21_swipl.out"))
    @test length(want) == 13
    @test count(contains(" ex("), want) == 10
    got = _cifix21_kernel(_CIFIX21, String[first(split(l, ' ')) for l in want])
    for (g, w) in zip(got, want)
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end
