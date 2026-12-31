# ORIGINAL: a differential of the library as .qlf against the library as .pl (audit D-1742), against swipl 11.1.0: one program
# (test_s13qlflib_swipl.pl: rows t(Name, Line)), the kernel's lines compared with test_s13qlflib_swipl.out, written from swipl
# 11.1.0 (af9e2e7e). t01: a copy of library(lists) from .qlf and one from .pl give the same answers, and the only messages that
# differ are the arithmetic errors, whose context names the predicate in optimised code. t02, t03: a .qlf older than a changed
# .pl is not loaded (writable: written again; read-only: the source, with a warning). t04: a .pl that is only newer keeps its .qlf.
# NOT RUN on the kernel when written (S13QLFLIB): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _QQ = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _QQ_PL = joinpath(@__DIR__, "test_s13qlflib_swipl.pl")
const _QQ_OUT = joinpath(@__DIR__, "test_s13qlflib_swipl.out")
const _QQ_NROWS = 4

"The kernel's lines `NAME LINE` of the rows."
function _qq_kernel(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _QQ_PL)
    @test st === :ok && ball === nothing
    lines = String[]
    for i in 1:_QQ_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
        n = 0
        for a in LK.query_answers(ld, q)
            n += 1
            line = LK.child(LK.child(a, 3), 3)
            push!(
                lines,
                name * " " *
                (kind(line) === GND ? String(lk_value(line)) : LK.sym_text(line))
            )
            break
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

@testset "S13QLFLIB: the library as .qlf == swipl's answers (the .out)" begin
    want = readlines(_QQ_OUT)
    # non-vacuity: every row answered; the .qlf of t01 is the optimised one and the .pl the plain one
    @test length(want) == _QQ_NROWS && !any(endswith("NOROW"), want)
    @test startswith(want[1], "t01 optimised plain ")
    got = _qq_kernel(_QQ)
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end
