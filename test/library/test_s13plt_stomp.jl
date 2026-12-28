# ORIGINAL: upstream's own tests of packages/stomp (test_stomp.pl, new in 10.1.21), the file byte for byte V10.1.21's, run by
# test/library/pk_tests_runner.jl. The broker of the tests is a thread of the program on a loopback port the system picks.
# NOT RUN when written (edit-only, S13SYNCB): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
const _PKSTOMP = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "packages/stomp/test_stomp.pl [$(nameof(_PKSTOMP))]" begin
    pk_run_test_file(_PKSTOMP, "stomp", "test_stomp.pl", :test_stomp)
end
