# ORIGINAL: libcrypto's error queue belongs to a Prolog thread (packages/ssl/cryptolib.jl `ssl_own_errors`). The rows are
# those of swipl 10.1.12 with its ssl4pl.so and OpenSSL 3.0.13 (test_s13thin12_ssl.pl, .out): there a thread is a
# pthread, which has a queue of its own. The white-box part uses the queue of one OS thread directly. NOT RUN when
# written (edit-only, S13THIN12).
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _THIN12 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _THIN12_PL = joinpath(@__DIR__, "test_s13thin12_ssl.pl")
const _THIN12_OUT = joinpath(@__DIR__, "test_s13thin12_ssl.out")

"The kernel's lines `NAME ANSWER` of the rows, in their order, in one engine."
function _thin12_kernel(::Type{T}, nrows::Int) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _THIN12_PL)
    @test st === :ok && ball === nothing
    lines = String[]
    for i in 1:nrows
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))])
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

@testset "ssl4pl: a thread sees its own errors of libcrypto, against swipl" begin
    want = readlines(_THIN12_OUT)
    @test length(want) == 9
    @test count(contains("no start line"), want) == 4           # both kinds of error are there
    @test count(contains("passed a null parameter"), want) == 4
    got = _thin12_kernel(_THIN12, length(want))
    for (g, w) in zip(got, want)
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

# <openssl/err.h>: library 20 (SSL) with reason 134, library 9 (PEM) with reason 108, the system error 2.
const _THIN12_SSL = Culong(0x0a000086)
const _THIN12_PEM = Culong(0x0480006c)
const _THIN12_SYS = Culong(0x80000002)

_thin12_get3() = (LK.ERR_get_error(), LK.ERR_get_error(), LK.ERR_get_error())

@testset "cryptolib: the error queue of an engine" begin
    ccall((:ERR_clear_error, LK.libcrypto), Cvoid, ())
    one, two = LK.ssl_error_queue(), LK.ssl_error_queue()

    # what an engine leaves is its own, in its order; the queue of the OS thread is empty between
    LK.ssl_own_errors(one) do
        @test one.live
        LK.ssl_put_error(_THIN12_SSL)
        LK.ssl_put_error(_THIN12_SYS)
    end
    @test !one.live && one.errors == [_THIN12_SSL, _THIN12_SYS]
    @test LK.ERR_get_error() == 0
    @test LK.ssl_own_errors(LK.ERR_get_error, two) == 0
    @test LK.ssl_own_errors(_thin12_get3, one) == (_THIN12_SSL, _THIN12_SYS, 0)
    @test isempty(one.errors)

    # what other code left on the OS thread is not the engine's
    LK.ssl_put_error(_THIN12_PEM)
    @test LK.ssl_own_errors(LK.ERR_get_error, one) == 0

    # a callback: another engine uses the OS thread meanwhile, and leaves something
    LK.ssl_own_errors(one) do
        LK.ssl_put_error(_THIN12_SSL)
        lent = LK.ssl_lend_errors!(one)
        @test lent && !one.live
        seen = LK.ssl_own_errors(two) do
            e = LK.ERR_get_error()
            LK.ssl_put_error(_THIN12_PEM)
            return e
        end
        @test seen == 0
        LK.ssl_put_error(_THIN12_SYS)
        LK.ssl_reclaim_errors!(one, lent)
        @test one.live
        # a call inside the call does not empty the queue
        @test LK.ssl_own_errors(LK.ERR_get_error, one) == _THIN12_SSL
        @test LK.ERR_get_error() == 0
    end
    @test two.errors == [_THIN12_PEM]

    # a callback of code that does not own the queue, or has no engine, leaves it alone
    LK.ssl_put_error(_THIN12_PEM)
    for q in (one, nothing)
        lent = LK.ssl_lend_errors!(q)
        @test !lent
        LK.ssl_reclaim_errors!(q, lent)
    end
    @test LK.ERR_get_error() == _THIN12_PEM

    # an exception gives the queue back too
    @test_throws ErrorException LK.ssl_own_errors(() -> error("s13thin12"), one)
    @test !one.live
end

# What libcrypto finds in the queue after its callbacks have run.
@testset "cryptolib: the BIO callbacks lend the queue" begin
    gd = LK.PL_global_data{_THIN12}()
    ld = LK.PL_local_data{_THIN12}(gd)
    old = LK.GLOBAL_LD()
    LK.TLD_set_LD(ld)
    try
        @test LK.ssl_error_queue_of() === ld.ssl_errors
        ccall((:ERR_clear_error, LK.libcrypto), Cvoid, ())
        LK.ssl_own_errors(ld.ssl_errors) do
            LK.ssl_put_error(_THIN12_SSL)
            s = LK.Sopen_string(UInt8[0x61, 0x0a, 0x00], 2, "r")
            r = LK.with_read_bio(s) do bio
                buf = zeros(UInt8, 8)
                n = GC.@preserve buf LK.bio_gets(bio, pointer(buf), Cint(8))
                @test n == 2 && buf[1:2] == UInt8[0x61, 0x0a]
                @test LK.bio_control(bio, Cint(11), Clong(0), C_NULL) == 1
                C_NULL
            end
            @test r == C_NULL
            @test ld.ssl_errors.live
            @test _thin12_get3() == (_THIN12_SSL, 0, 0)
        end
    finally
        LK.TLD_set_LD(old)
    end
    @test LK.ssl_error_queue_of() === (old === nothing ? nothing : old.ssl_errors)
end
