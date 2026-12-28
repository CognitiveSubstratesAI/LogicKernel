# ORIGINAL: white-box rows of S13THIN14: what the foreign packages give back on their failure paths. Each expected value
# is read from the C function that the row names; no Prolog program can see it.
# NOT RUN when written (edit-only).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _THIN14 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _thin14_engine(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    return gd, ld
end

"A term reference holding the term `text` reads as."
function _thin14_term(ld, text::String)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_term_from_chars(ld, t, UInt32(LK.REP_UTF8), -1, codeunits(text))
    return t
end

"The pending exception as text, cleared."
function _thin14_error(ld)
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return "none"
    s = String(copy(LK.PL_get_chars(ld, ex, UInt32(LK.CVT_WRITEQ))))
    LK.PL_clear_exception(ld)
    return s
end

# crypto4pl.c unify_hash_context: a context that does not unify is freed.
@testset "S13THIN14: a hash context that does not unify is given back" begin
    gd, ld = _thin14_engine(_THIN14)
    bound = _thin14_term(ld, "a")
    opts = _thin14_term(ld, "[]")

    @test LK.pl_crypto_hash_context_new(ld, bound, opts) == LK.FFALSE
    @test startswith(_thin14_error(ld), "error(uninstantiation_error(a),")
    @test length(gd.crypto_hash_contexts) == 1
    @test gd.crypto_hash_contexts[1] === nothing

    kept = LK.PL_new_term_ref(ld)
    @test LK.pl_crypto_hash_context_new(ld, kept, opts) == LK.FTRUE
    @test LK.pl_crypto_hash_context_copy(ld, kept, bound) == LK.FFALSE
    @test startswith(_thin14_error(ld), "error(uninstantiation_error(a),")
    @test [c === nothing for c in gd.crypto_hash_contexts] == [true, false, true]
    @test LK.get_hash_context(ld, kept) === gd.crypto_hash_contexts[2]

    c = LK.new_crypto_hash_context()
    c.ctx = ccall((:EVP_MD_CTX_new, LK.libcrypto), Ptr{Cvoid}, ())
    @test c.ctx != C_NULL
    @test !LK.unify_hash_context(ld, bound, c)
    @test c.ctx == C_NULL
    LK.PL_clear_exception(ld)
end
