# ORIGINAL: upstream's own tests of packages/json, the files byte for byte the pin's, run by test/library/pk_tests_runner.jl.
# NOT RUN when written (edit-only, S13PLT): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
const _PKJSON = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "packages/json/test_json.pl [$(nameof(_PKJSON))]" begin
    if pk_enough_threads(4, "unit json_http of test_json.pl")
        pk_run_test_file(_PKJSON, "json", "test_json.pl", :test_json)
    else
        pk_run_test_file(
            _PKJSON, "json", "test_json.pl", :test_json;
            units=[:json_read, :json_write, :json_convert]
        )
    end
end

@testset "packages/json/test_json_rpc.pl [$(nameof(_PKJSON))]" begin
    # three threads wait on sockets, also after the last test: the connection manager, the server and the client's reader
    pk_enough_threads(4, "test_json_rpc.pl") && pk_run_test_file(
        _PKJSON, "json", "test_json_rpc.pl", :test_json_rpc; sockets=true
    )
end

# test_json_schema.pl has no plunit unit. The suite of json-schema.org it reads is not in upstream's tree either
# (JSON_SCHEMA_TEST_SUITE names it): without it the predicate says so and succeeds, as in swipl, and the row counts as skipped.
# not run in CI: packages/json/test_json_schema.pl: missing tool: the JSON-Schema-Test-Suite of json-schema.org
@testset "packages/json/test_json_schema.pl [$(nameof(_PKJSON))]" begin
    pk_run_test_file(
        _PKJSON, "json", "test_json_schema.pl", :test_json_schema; plunit=false
    )
    if isempty(get(ENV, "JSON_SCHEMA_TEST_SUITE", ""))
        @test_skip "NOT RUN: packages/json/test_json_schema.pl, missing JSON_SCHEMA_TEST_SUITE"
    end
end
