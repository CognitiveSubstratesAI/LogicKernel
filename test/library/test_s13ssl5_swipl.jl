# ORIGINAL: a differential of the modular inverse, primes, elliptic curves, crypto_set_debug and ECDSA of crypto4pl
# (packages/ssl/crypto4pl.c) against swipl 10.1.20. One program (test_s13ssl5_swipl.pl), the kernel's lines compared
# with test_s13ssl5_swipl.out, written by that swipl with its crypto4pl.so. NOT RUN when written (edit-only, S13SSL5).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SSL5 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _SSL5_PL = joinpath(@__DIR__, "test_s13ssl5_swipl.pl")
const _SSL5_OUT = joinpath(@__DIR__, "test_s13ssl5_swipl.out")
const _SSL5_NROWS = 29

"Load the program into a fresh database: its engine."
function _ssl5_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _SSL5_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_ssl5_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _ssl5_kernel(::Type{T}, pred::Symbol=:t, nrows::Int=_SSL5_NROWS) where {T}
    # no error left in libcrypto's queue by an earlier test file: a row reports the earliest one
    ccall((:ERR_clear_error, LK.libcrypto), Cvoid, ())
    ld = _ssl5_load(T)
    lines = String[]
    for i in 1:nrows
        name = string(pred) * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, pred), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _ssl5_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _ssl5_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "crypto4pl inverse, primes, curves and ECDSA against swipl" begin
    want = readlines(_SSL5_OUT)
    # non-vacuity: every row answered, successes and errors among them
    @test length(want) == _SSL5_NROWS
    @test count(contains(" yes("), want) >= 14
    @test count(contains(" ex("), want) >= 10
    _ssl5_same(_ssl5_kernel(_SSL5), want)
end

# The rows u/2 of the program: the kernel's own answers. u01 and u02 give a key and an IV shorter than aes-256-cbc
# takes: the bytes are those swipl gives for the same key and IV extended with zero bytes to the full length
# (crypto4pl.jl `crypto_padded`). u03 names a curve into a bound argument.
@testset "crypto4pl short key and IV, and a bound curve argument" begin
    _ssl5_same(
        _ssl5_kernel(_SSL5, :u, 3),
        [
            "u01 yes([92,88,219,186,107,89,165,75,134,224,9,4,150,236,17,221,162,156,122,99,185,28,245,216,67,96,222,65,161,15,195,230])",
            "u02 yes(\"some secret text\")",
            "u03 ex(uninstantiation_error(foo))"
        ]
    )
end
