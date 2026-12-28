# ORIGINAL: white-box tests of packages/ssl/ssl4pl_preds.jl (packages/ssl/ssl4pl.c), whose predicates are not
# registered: each function is called on term references. Only what needs no SSL context and no connection.
# NOT RUN when written (edit-only, S13SSL9).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SSL9 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"`writeq` of the formal of the pending exception, which is cleared; `nothing` where none is pending."
function _ssl9_formal(ld)
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    formal = LK.PL_new_term_ref(ld)
    LK.PL_get_arg(ld, 1, ex, formal)
    s = String(copy(LK.PL_get_chars(ld, formal, UInt32(LK.CVT_WRITEQ))))
    LK.PL_clear_exception(ld)
    return replace(s, r"_G?[0-9]+" => "_")
end

@testset "S13SSL9 ssl4pl predicates" begin
    gd = LK.PL_global_data{_SSL9}()
    ld = LK.PL_local_data{_SSL9}(gd)

    @testset "the control function of a connection with no wire stream" begin
        instance = LK.PL_SSL_INSTANCE{_SSL9}(
            LK.ssl_new(gd), Ptr{Cvoid}(C_NULL), nothing, nothing, nothing, nothing, 2,
            false, C_NULL, C_NULL
        )
        fd = Ref(7)
        @test LK.pl_ssl_control(instance, LK.SIO_GETFILENO, fd) == -1
        @test fd[] == 7
        @test LK.pl_ssl_control(instance, LK.SIO_SETENCODING, fd) == 0
        @test LK.pl_ssl_control(instance, LK.SIO_FLUSHOUTPUT, fd) == 0
        @test LK.pl_ssl_control(instance, 12345, fd) == -1
        # the first close of two leaves the connection open
        @test LK.pl_ssl_close(instance) == 0
        @test instance.close_needed == 1
    end

    @testset "the stack of certificate authorities of the empty list" begin
        t = LK.PL_new_term_ref(ld)
        LK.PL_put_nil(ld, t)
        stack = LK.get_cacerts(gd, ld, t)
        @test stack !== nothing
        @test stack !== nothing && LK.sk_num(stack.cacerts) == 0
        @test _ssl9_formal(ld) === nothing
    end

    @testset "a revocation list file that does not open" begin
        t = LK.PL_new_term_ref(ld)
        @test LK.PL_put_term_from_chars(
            ld, t, UInt32(LK.REP_UTF8), -1, codeunits("['/nonexistent/s13ssl9.crl']")
        )
        @test LK.get_crls(ld, t) === nothing
        @test _ssl9_formal(ld) == "existence_error(file,'/nonexistent/s13ssl9.crl')"

        # get_crls gives fopen() the atom's text: it ends at the first NUL, and the error holds the whole atom
        @test LK.PL_put_term_from_chars(
            ld, t, UInt32(LK.REP_UTF8), -1, codeunits("['/nonexistent/s13\\000\\x.crl']")
        )
        @test LK.get_crls(ld, t) === nothing
        ex = LK.PL_exception(ld, 0)
        @test ex != 0
        formal, wanted = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
        LK.PL_get_arg(ld, 1, ex, formal)
        @test LK.PL_put_term_from_chars(
            ld, wanted, UInt32(LK.REP_UTF8), -1,
            codeunits("existence_error(file,'/nonexistent/s13\\000\\x.crl')")
        )
        @test LK.PL_compare(ld, formal, wanted) == 0
        LK.PL_clear_exception(ld)
    end

    # fopen() is given the whole name: a file that is there opens, and what is no list in it is a syntax error (ssl4pl.c get_crls).
    # The name is a built-in atom, whose record holds no NUL after its text.
    @testset "a revocation list file that opens and holds no list" begin
        mktempdir() do dir
            cd(dir) do
                write("user", "no revocation list\n")
                t = LK.PL_new_term_ref(ld)
                @test LK.PL_put_term_from_chars(
                    ld, t, UInt32(LK.REP_UTF8), -1, codeunits("[user]")
                )
                @test LK.get_crls(ld, t) === nothing
                @test _ssl9_formal(ld) == "syntax_error(crl)"
            end
        end
    end

    @testset "the level of the debug messages" begin
        t = LK.PL_new_term_ref(ld)
        @test LK.PL_put_term_from_chars(ld, t, UInt32(LK.REP_UTF8), -1, codeunits("a"))
        @test LK.pl_ssl_debug(ld, t) == LK.FFALSE
        @test _ssl9_formal(ld) == "type_error(integer,a)"
    end
end
