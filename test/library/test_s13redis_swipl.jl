# ORIGINAL: a differential of the foreign library redis4pl (packages/redis/redis4pl.c) against swipl 11.1.0 built with
# this C file (swipl-ld -shared). Since the sync with 10.1.21 the C file is V10.1.21's (packages-redis 899d1a6), built against
# the same swipl: t03, t11, t17 and t71 changed, t72 to t102 are new. t103 and t104 are 11.0.4's (packages-redis 7d9f58d), read off
# protocol_error, redis_read_msg and redis_resync of redis4pl.c and asked of 11.0.4.
# test/library/test_s13redis_swipl.jl — one program (test_s13redis_swipl.pl: rows t(Name, Line)), the kernel's lines
# compared with test_s13redis_swipl.out. The .out is written by that swipl; the swipl on PATH has no redis package, so
# no live run. No server: the rows read and write files, in a temporary working directory.
# NOT RUN when written (edit-only, S13REDIS): every expectation on the kernel is UNVERIFIED: gate decides.
# The answers in the .out are swipl 11.0.4's, asked on 2026-12-27: the same but for t70, which is no answer of swipl (a DIVERGES of ours, see the program).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _REDIS = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _REDIS_PL = joinpath(@__DIR__, "test_s13redis_swipl.pl")
const _REDIS_OUT = joinpath(@__DIR__, "test_s13redis_swipl.out")
const _REDIS_NROWS = 104

"Load the program into a fresh database: its engine."
function _redis_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _REDIS_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_redis_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _redis_kernel(::Type{T}) where {T}
    ld = _redis_load(T)
    lines = String[]
    for i in 1:_REDIS_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _redis_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _redis_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13REDIS: the RESP protocol == swipl's answers (the .out), through a program" begin
    want = readlines(_REDIS_OUT)
    # non-vacuity: every row answered, successes and errors among them
    @test length(want) == _REDIS_NROWS
    @test count(contains(" yes("), want) >= 45
    @test count(contains(" ex("), want) >= 17
    @test count(contains(" no"), want) >= 1
    cd(mktempdir()) do
        _redis_same(_redis_kernel(_REDIS), want)
    end
end
