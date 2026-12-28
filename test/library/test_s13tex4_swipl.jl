# ORIGINAL: a differential of the foreign library tex (packages/ltx2htm/tex.c) against swipl 11.1.0's tex.so.
# test/library/test_s13tex4_swipl.jl — one program (test_s13tex4_swipl.pl: rows t(Name, Line); t32 the guard of an empty environment name) that loads the library with
# use_foreign_library/1 and goes through the parser; the kernel's lines are compared with test_s13tex4_swipl.out, written by
# that swipl from the same program (the directive naming tex.so with install_tex, `--no-debug`).
# NOT RUN on the kernel when written (edit-only, S13TEX4): every expectation on the kernel is UNVERIFIED: gate decides.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TX4 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _TX4_PL = joinpath(@__DIR__, "test_s13tex4_swipl.pl")
const _TX4_OUT = joinpath(@__DIR__, "test_s13tex4_swipl.out")
const _TX4_NROWS = 32

"The kernel's lines `NAME ANSWER` of the rows, run in a temporary directory."
function _tex4_kernel(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    lines = String[]
    cd(mktempdir()) do
        st, ball = LK.load_file!(gd, ld, _TX4_PL)
        @test st === :ok && ball === nothing
        for i in 1:_TX4_NROWS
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

@testset "S13TEX4: library tex through use_foreign_library/1, its parser and \\prolog commands" begin
    got = _tex4_kernel(_TX4)
    want = readlines(_TX4_OUT)
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test length(want) == _TX4_NROWS
    @test got == want
end
