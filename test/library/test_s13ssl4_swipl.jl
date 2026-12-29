# ORIGINAL: a differential of bcrypt, Ed25519, X25519, RSA and the ciphers of crypto4pl (packages/ssl/crypto4pl.c)
# against swipl 11.1.0. One program (test_s13ssl4_swipl.pl), the kernel's lines compared with
# test_s13ssl4_swipl.out, written by that swipl with its crypto4pl.so. NOT RUN when written (edit-only, S13SSL4).
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SSL4 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _SSL4_PL = joinpath(@__DIR__, "test_s13ssl4_swipl.pl")
const _SSL4_OUT = joinpath(@__DIR__, "test_s13ssl4_swipl.out")
const _SSL4_NROWS = 56

"Load the program into a fresh database: its engine."
function _ssl4_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _SSL4_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_ssl4_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _ssl4_kernel(::Type{T}, pred::Symbol=:t, nrows::Int=_SSL4_NROWS) where {T}
    ld = _ssl4_load(T)
    lines = String[]
    for i in 1:nrows
        name = string(pred) * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, pred), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _ssl4_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _ssl4_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "crypto4pl keys, signatures and ciphers against swipl" begin
    want = readlines(_SSL4_OUT)
    # non-vacuity: every row answered, successes and errors among them
    @test length(want) == _SSL4_NROWS
    @test count(contains(" yes("), want) >= 12
    @test count(contains(" ex("), want) >= 4
    # the error of a tag of 32 bytes is the first that libcrypto queues, and that depends on its version: swipl 10.1.12 on this
    # program answers the .out's with OpenSSL 3.0.13 and `newer` with 3.5.10 (Julia's own library, which a process that has it
    # loaded gets for the name libcrypto.so.3)
    newer = "t18 ex(ssl_error('07800074','common libcrypto routines','','too small buffer'))"
    i = findfirst(startswith("t18 "), want)
    minor = Int(ccall((:OPENSSL_version_minor, "libcrypto.so.3"), Cuint, ()))
    got = _ssl4_kernel(_SSL4)
    if minor >= 5 || (minor > 0 && got[i] == newer)              # between the two versions asked: either
        want[i] = newer
        # 3.5.10 queues two errors for that tag, 3.0.13 one (both asked): crypto4pl.c takes the first and leaves the second, which
        # t35, the next row that reads the queue, answers in place of its own `invalid tag`
        j = findfirst(startswith("t35 "), want)
        want[j] = "t35 ex(ssl_error('1C800067','Provider routines','','failed to get parameter'))"
    end
    _ssl4_same(got, want)
end

# swipl 11.1.0 under an OPENSSL_CONF that activates the default and the legacy provider answers this row; without the legacy
# provider it answers ssl_error('0308010C', ...). Julia ships no legacy.so: the system's is loaded (`openssl version -m` names
# its directory), beside the default provider, and unloaded again.
@testset "crypto4pl sets the key length of a variable-length cipher (the legacy provider)" begin
    modules = match(r"MODULESDIR: \"(.*)\"", readchomp(`openssl version -m`))[1]
    @test ccall(
        (:OSSL_PROVIDER_set_default_search_path, "libcrypto.so.3"), Cint,
        (Ptr{Cvoid}, Cstring),
        C_NULL, modules
    ) == 1
    legacy = ccall(
        (:OSSL_PROVIDER_try_load, "libcrypto.so.3"), Ptr{Cvoid},
        (Ptr{Cvoid}, Cstring, Cint),
        C_NULL, "legacy", 1                                     # 1: the default provider stays
    )
    @test legacy != C_NULL
    try
        ccall((:ERR_clear_error, "libcrypto.so.3"), Cvoid, ())
        @test _ssl4_kernel(_SSL4, :v, 1) == ["v01 yes([3,220,239,180,103,98,149,62])"]
    finally
        legacy == C_NULL ||
            ccall((:OSSL_PROVIDER_unload, "libcrypto.so.3"), Cint, (Ptr{Cvoid},), legacy)
    end
end
