# ORIGINAL: upstream's own tests of packages/http, the files byte for byte the pin's, run by test/library/pk_tests_runner.jl.
# NOT RUN when written (edit-only, S13PLT): every expectation on the kernel is UNVERIFIED: gate decides.
# In swipl (10.1.13, the one here with every package) every file passes with the pin's http and json Prolog files in front
# of its own. test_proxy.pl is run by test_s13plt_http_proxy.jl.
# The units that start a server need several Julia threads (`pk_enough_threads`): three wait at a time (the server's accept,
# its worker and the client).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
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
    if !pk_files_here("test_websocket.pl", "packages/http/websocket.pl")
        # its library is not in this tree
    elseif pk_enough_threads(4, "unit http of test_websocket.pl")
        pk_run_test_file(_PKHTTP, "http", "test_websocket.pl", :test_websocket)
    else
        pk_run_test_file(
            _PKHTTP, "http", "test_websocket.pl", :test_websocket; units=[:serialization]
        )
    end
end
