# ORIGINAL: upstream's own tests of packages/archive, the files byte for byte the pin's, run by test/library/pk_tests_runner.jl.
# NOT RUN when written (edit-only, S13PLT): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
const _PKARCHIVE = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "packages/archive/test_archive.pl [$(nameof(_PKARCHIVE))]" begin
    pk_run_test_file(_PKARCHIVE, "archive", "test_archive.pl", :test_archive)
end
