# ORIGINAL: upstream's own tests of packages/redis, the files byte for byte the pin's, run by test/library/pk_tests_runner.jl.
# Upstream's test_redis/0 says so and succeeds where SWIPL_REDIS_SERVER names no server: the row below then counts as skipped.
# not run in CI: packages/redis/test_redis.pl: missing tool: a Redis server (SWIPL_REDIS_SERVER=host:port)
# NOT RUN when written (edit-only, S13PLT): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
const _PKREDIS = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "packages/redis/test_redis.pl [$(nameof(_PKREDIS))]" begin
    pk_run_test_file(_PKREDIS, "redis", "test_redis.pl", :test_redis)
    if isempty(get(ENV, "SWIPL_REDIS_SERVER", ""))
        @test_skip "NOT RUN: packages/redis/test_redis.pl, missing SWIPL_REDIS_SERVER"
    end
end
