# ORIGINAL: a differential of the parts of packages/protobufs/{demo,interop,bootstrap} that need no protoc.
# test/library/test_s13protoex_swipl.jl — one program (test_s13protoex_swipl.pl: rows t(Name, Line)), the kernel's lines
# compared with test_s13protoex_swipl.out. The .out is written by `rows/0` of swipl 10.1.20 with protobufs.c of
# 534af356789f built by swipl-ld (library(pcre), absent there, stubbed: no row calls it); the swipl on PATH has no
# protobufs package, so no live run.
# NOT RUN when written (edit-only, S13PROTOEX): every expectation on the kernel is UNVERIFIED: gate decides.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _PBEX = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _PBEX_PL = joinpath(@__DIR__, "test_s13protoex_swipl.pl")
const _PBEX_OUT = joinpath(@__DIR__, "test_s13protoex_swipl.out")
const _PBEX_NAMES = vcat(
    ["t" * lpad(i, 2, '0') for i in 1:30], ["r" * lpad(i, 2, '0') for i in 1:7]
)

"The kernel's lines `NAME ANSWER` of the rows."
function _pbex_kernel(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _PBEX_PL)
    @test st === :ok && ball === nothing
    lines = String[]
    for name in _PBEX_NAMES
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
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

@testset "packages/protobufs demo, interop and bootstrap: the rows [$(nameof(_PBEX))]" begin
    want = readlines(_PBEX_OUT)
    # non-vacuity: every row answered
    @test length(want) == length(_PBEX_NAMES)
    @test count(contains(" yes("), want) >= 30
    # round_trip writes tmp99.tmp into the working directory
    got = mktempdir(dir -> cd(() -> _pbex_kernel(_PBEX), dir))
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end
