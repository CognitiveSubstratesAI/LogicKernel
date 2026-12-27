# ORIGINAL: rows of S13THIN16: the foreign packages' functions read beside the C. The values are those of swipl 10.1.12
# with its packages (test_s13thin16_swipl.pl, .out). NOT RUN when written (edit-only).
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _THIN16 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _THIN16_PL = joinpath(@__DIR__, "test_s13thin16_swipl.pl")
const _THIN16_OUT = joinpath(@__DIR__, "test_s13thin16_swipl.out")

"The kernel's lines `NAME ANSWER` of the rows, in their order, in one engine."
function _thin16_kernel(::Type{T}, nrows::Int) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _THIN16_PL)
    @test st === :ok && ball === nothing
    lines = String[]
    for i in 1:nrows
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))])
        q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
        n = 0
        for a in LK.query_answers(ld, q)
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

@testset "S13THIN16: the order of blobs of the packages' types, against swipl" begin
    want = readlines(_THIN16_OUT)
    @test length(want) == 7
    @test count(contains(" > "), want) == 6      # both orders are there
    @test count(contains(" < "), want) == 1
    got = _thin16_kernel(_THIN16, length(want))
    for (g, w) in zip(got, want)
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end
