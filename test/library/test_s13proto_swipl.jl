# ORIGINAL: a differential of the foreign library protobufs (packages/protobufs/protobufs.c) and of library(protobufs)
# over it against swipl 11.1.0 with protobufs.c of 534af356789f built by swipl-ld.
# test/library/test_s13proto_swipl.jl — one program (test_s13proto_swipl.pl: rows t(Name, Line)), the kernel's lines
# compared with test_s13proto_swipl.out. The .out is written by that swipl; the swipl on PATH has no protobufs package,
# so no live run.
# NOT RUN when written (edit-only, S13PROTO): every expectation on the kernel is UNVERIFIED: gate decides.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _PROTO = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _PROTO_PL = joinpath(@__DIR__, "test_s13proto_swipl.pl")
const _PROTO_OUT = joinpath(@__DIR__, "test_s13proto_swipl.out")
const _PROTO_NROWS = 69

"Load the program into a fresh database: its engine."
function _proto_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _PROTO_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_proto_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _proto_kernel(::Type{T}) where {T}
    ld = _proto_load(T)
    lines = String[]
    for i in 1:_PROTO_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _proto_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _proto_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "protobufs.c and library(protobufs): the rows" begin
    want = readlines(_PROTO_OUT)
    # non-vacuity: every row answered, successes and errors among them
    @test length(want) == _PROTO_NROWS
    @test count(contains(" yes("), want) >= 30
    @test count(contains(" ex("), want) >= 20
    _proto_same(_proto_kernel(_PROTO), want)
end
