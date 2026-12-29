# ORIGINAL: S13SWP5 — packages/ltx2htm/latex2html.pl itself loads and translates. test_s13swp5_l2h.pl (rows
# t(Name, Line)) is run on the kernel and compared with test_s13swp5_l2h.out, written by swipl 11.1.0 from the same
# program (with `foreign` pointing at the directory of its tex.so).
# NOT RUN on the kernel when written (edit-only, S13SWP5): every expectation on the kernel is UNVERIFIED: gate decides.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _L2H = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _L2H_PL = joinpath(@__DIR__, "test_s13swp5_l2h.pl")
const _L2H_OUT = joinpath(@__DIR__, "test_s13swp5_l2h.out")
const _L2H_NROWS = 8

"The kernel's lines `NAME ANSWER` of the rows, run in a temporary directory."
function _l2h_kernel(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    lines = String[]
    cd(mktempdir()) do
        st, ball = LK.load_file!(gd, ld, _L2H_PL)
        @test st === :ok && ball === nothing
        for i in 1:_L2H_NROWS
            name = "t" * lpad(i, 2, '0')
            g = LK.mk_expr(
                T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
            )
            q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
            n = 0
            for a in LK.query_answers(ld, q)
                n += 1
                push!(
                    lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3))
                )
            end
            n == 0 && push!(lines, name * " NOROW")
        end
    end
    return lines
end

@testset "S13SWP5: latex2html.pl loads and translates" begin
    got = _l2h_kernel(_L2H)
    want = readlines(_L2H_OUT)
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test length(want) == _L2H_NROWS
    @test got == want
end
