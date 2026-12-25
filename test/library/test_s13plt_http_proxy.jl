# ORIGINAL: upstream's own test of packages/http/test_proxy.pl, byte for byte the pin's, run by test/library/pk_tests_runner.jl.
# NOT RUN when written (edit-only, S13DIVHTTP3): every expectation on the kernel is UNVERIFIED: gate decides.
# In swipl (10.1.13, the one here with every package) it passes with the pin's http and json Prolog files in front of its own
# and certificates beside it.
# Six Prolog threads wait at a time (four servers, a worker, the client), so it needs six Julia threads. A CI job has four and
# an evidence worker one: there the file runs itself in a Julia of its own (`pk_own_threads`). It was one testset of
# test_s13plt_http.jl before, skipped in every job (S13SLOT16).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
include("ssl_test_keys.jl")
const _PKPROXY = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# test_proxy.pl reads ../ssl/etc/server/server-{cert,key}.pem of its own directory. No key is committed
# (docs/divergence_audit.md): the file is loaded from a copy, with an etc/ made at test time (ssl_test_keys.jl).
@testset "packages/http/test_proxy.pl [$(nameof(_PKPROXY))]" begin
    if pk_own_threads(6, @__FILE__)
        mktempdir() do work
            _ssl_test_etc(_ssl_program("openssl"), mkpath(joinpath(work, "ssl")))
            @test isfile(joinpath(work, "ssl", "etc", "server", "server-cert.pem"))
            @test isfile(joinpath(work, "ssl", "etc", "server", "server-key.pem"))
            dir = mkpath(joinpath(work, "http"))
            cp(
                joinpath(_PK_PACKAGES, "http", "test_proxy.pl"),
                joinpath(dir, "test_proxy.pl")
            )
            # `dir` is absolute: it is the runner's package directory
            pk_run_test_file(_PKPROXY, dir, "test_proxy.pl", :test_proxy)
        end
    end
end
