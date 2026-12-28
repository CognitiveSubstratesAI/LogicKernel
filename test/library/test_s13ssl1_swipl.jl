# ORIGINAL: a differential of the foreign library crypto4pl (packages/ssl/crypto4pl.c) against swipl 11.1.0.
# test/library/test_s13ssl1_swipl.jl — one program (test_s13ssl1_swipl.pl: rows t(Name, Line)), the kernel's lines
# compared with test_s13ssl1_swipl.out. The .out is written by that swipl with its crypto4pl.so, loaded by its path.
# Needs libcrypto.so.3. NOT RUN when written (edit-only, S13SSL1): every expectation on the kernel is UNVERIFIED.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SSL1 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _SSL1_PL = joinpath(@__DIR__, "test_s13ssl1_swipl.pl")
const _SSL1_OUT = joinpath(@__DIR__, "test_s13ssl1_swipl.out")
const _SSL1_NROWS = 78

"Load the program into a fresh database: its engine."
function _ssl1_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _SSL1_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_ssl1_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _ssl1_kernel(::Type{T}, pred::Symbol=:t, nrows::Int=_SSL1_NROWS) where {T}
    ld = _ssl1_load(T)
    lines = String[]
    for i in 1:nrows
        name = string(pred) * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, pred), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _ssl1_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _ssl1_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "crypto4pl against swipl" begin
    want = readlines(_SSL1_OUT)
    # non-vacuity: every row answered, successes and errors among them
    @test length(want) == _SSL1_NROWS
    @test count(contains(" yes("), want) >= 6
    @test count(contains(" ex("), want) >= 4
    @test count(endswith(" no"), want) >= 3
    _ssl1_same(_ssl1_kernel(_SSL1), want)
    # forced differences: upstream reads the handle of any stream as a context, and frees the context at close
    own = _ssl1_kernel(_SSL1, :d, 3)
    @test own[1] == "d01 yes(hash_stream)"
    @test own[2] == replace(want[16], "t16 " => "d02 ")         # the SHA-256 of "abc"
    @test own[3] == "d03 ex(domain_error(algorithm,foo))"
end
