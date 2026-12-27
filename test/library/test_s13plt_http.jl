# ORIGINAL: upstream's own tests of packages/http, the files byte for byte the pin's, run by test/library/pk_tests_runner.jl.
# NOT RUN when written (edit-only, S13PLT): every expectation on the kernel is UNVERIFIED: gate decides.
# In swipl (10.1.13, the one here with every package) every file passes with the pin's http and json Prolog files in front
# of its own, test_proxy.pl with certificates beside it (S13DIVHTTP3).
# The units that start a server need several Julia threads (`pk_enough_threads`): three wait at a time (the server's accept,
# its worker and the client), six in test_proxy.pl (four servers, a worker, the client).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
include("ssl_test_keys.jl")
const _PKHTTP = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "packages/http/test_cgi_stream.pl [$(nameof(_PKHTTP))]" begin
    pk_run_test_file(_PKHTTP, "http", "test_cgi_stream.pl", :test_cgi_stream)
end

@testset "packages/http/test_graphql.pl [$(nameof(_PKHTTP))]" begin
    pk_run_test_file(_PKHTTP, "http", "test_graphql.pl", :test_graphql)
end

@testset "packages/http/test_http.pl [$(nameof(_PKHTTP))]" begin
    pk_enough_threads(4, "test_http.pl") &&
        pk_run_test_file(_PKHTTP, "http", "test_http.pl", :test_http)
end

@testset "packages/http/test_multipart.pl [$(nameof(_PKHTTP))]" begin
    pk_run_test_file(_PKHTTP, "http", "test_multipart.pl", :test_multipart)
end

# test_proxy.pl reads ../ssl/etc/server/server-{cert,key}.pem of its own directory. No key is committed
# (docs/divergence_audit.md): the file is loaded from a copy, with an etc/ made at test time (ssl_test_keys.jl).
@testset "packages/http/test_proxy.pl [$(nameof(_PKHTTP))]" begin
    if pk_enough_threads(6, "test_proxy.pl")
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
            pk_run_test_file(_PKHTTP, dir, "test_proxy.pl", :test_proxy)
        end
    end
end

@testset "packages/http/test_sse.pl [$(nameof(_PKHTTP))]" begin
    if pk_enough_threads(4, "unit sse_http of test_sse.pl")
        pk_run_test_file(_PKHTTP, "http", "test_sse.pl", :test_sse)
    else
        pk_run_test_file(_PKHTTP, "http", "test_sse.pl", :test_sse; units=[:sse_format])
    end
end

@testset "packages/http/test_term_html.pl [$(nameof(_PKHTTP))]" begin
    pk_run_test_file(_PKHTTP, "http", "test_term_html.pl", :test_term_html)
end

@testset "packages/http/test_websocket.pl [$(nameof(_PKHTTP))]" begin
    if pk_enough_threads(4, "unit http of test_websocket.pl")
        pk_run_test_file(_PKHTTP, "http", "test_websocket.pl", :test_websocket)
    else
        pk_run_test_file(
            _PKHTTP, "http", "test_websocket.pl", :test_websocket; units=[:serialization]
        )
    end
end
