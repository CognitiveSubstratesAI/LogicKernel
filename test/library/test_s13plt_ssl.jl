# ORIGINAL: upstream's own tests of packages/ssl, run by test/library/pk_tests_runner.jl. test_ssl.pl differs from the
# pin's in one thing: its three test keys are made here, not held in the file (docs/divergence_audit.md).
# NOT RUN when written (edit-only, S13SSLT2): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
include("ssl_test_keys.jl")
const _PKSSL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "ssl test keys" begin
    mktempdir() do dir
        err = try
            ssl_test_keys(dir; program="openssl-not-installed")
            nothing
        catch e
            e
        end
        @test err isa ErrorException && occursin("openssl-not-installed", err.msg)
        @test isempty(readdir(dir))
        err = try
            ssl_test_certificates(
                dir, joinpath(_PK_PACKAGES, "ssl"); program="openssl-not-installed"
            )
            nothing
        catch e
            e
        end
        @test err isa ErrorException && occursin("openssl-not-installed", err.msg)
        @test isempty(readdir(dir))
    end
end

# NOT RUN when written (S13SSLT3, edit-only): the certificate units on the kernel are UNVERIFIED. https_open is blocked
# unless SWIPL_PUBLIC_NETWORK_TESTS is set (test_ssl.pl:78).
@testset "packages/ssl/test_ssl.pl [$(nameof(_PKSSL))]" begin
    if pk_files_here("test_ssl.pl", "packages/ssl/test_ssl.pl")
        used = mktempdir() do work
            ssl_test_certificates(work, joinpath(_PK_PACKAGES, "ssl"))
            # the files made, before test_ssl.pl reads them (one making: it takes minutes)
            certs = joinpath(work, "tests", "test_certs")
            made(f) = isfile(joinpath(certs, f)) && filesize(joinpath(certs, f)) > 0
            @test all(made, ["$i-cert.pem" for i in 1:27])
            @test all(made, ["rootCA/cacert.pem", "server-cert.pem", "server-key.pem"])
            @test all(made, ["client-cert.pem", "client-key.pem", "rootCA-crl.pem"])
            @test all(made, ["25-crl.pem", "26-crl.pem", "27-crl.pem"])
            @test !any(endswith(".old"), readdir(joinpath(certs, "rootCA")))
            for who in ("server", "client"), what in ("cert", "key")
                @test isfile(joinpath(work, "etc", who, "$who-$what.pem"))
            end
            # what mkcerts.pl does to certificates 11 and 15 by hand, and the chain files of the intermediate CAs
            der = read(`openssl x509 -in $(joinpath(certs, "11-cert.pem")) -outform DER`)
            @test findfirst(UInt8[0x00, 0x00, 0x00, 0x00], der) !== nothing
            verify(f) = success(
                pipeline(
                    `openssl verify -CAfile $(joinpath(certs, "rootCA", "cacert.pem")) $(joinpath(certs, f))`;
                    stdout=devnull,
                    stderr=devnull
                )
            )
            @test verify("1-cert.pem")
            @test verify("11-cert.pem")
            @test !verify("15-cert.pem")
            @test !verify("14-cert.pem")
            @test length(
                findall("CERTIFICATE", read(joinpath(certs, "25-cert.pem"), String))
            ) == 4
            keys = mkpath(joinpath(work, "keys"))
            ssl_test_keys(keys)
            @test sort(readdir(keys)) == ["ec.key", "ed25519.key", "ed25519.pub"]
            withenv("LK_SSL_TEST_KEYS" => keys) do
                # `work` is absolute: the runner's package directory is then `work` itself, with the copy of test_ssl.pl
                pk_run_test_file(_PKSSL, work, "test_ssl.pl", :test_ssl)
            end
            work
        end
        @test !ispath(used)
    end
    # nothing was written into the package
    @test !ispath(joinpath(_PK_PACKAGES, "ssl", "etc"))
    @test !ispath(joinpath(_PK_PACKAGES, "ssl", "tests", "test_certs"))
end
