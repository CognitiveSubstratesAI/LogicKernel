# ORIGINAL: upstream's own tests of packages/clpqr, the files byte for byte the pin's, run by test/library/pk_tests_runner.jl.
# NOT RUN when written (edit-only, S13CHR): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
const _PKCLPQR = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "packages/clpqr/test_clpq.pl [$(nameof(_PKCLPQR))]" begin
    pk_files_here("test_clpq.pl", "packages/clpqr/") &&
        pk_run_test_file(_PKCLPQR, "clpqr", "test_clpq.pl", :test_clpq)
end

@testset "packages/clpqr/test_clpr.pl [$(nameof(_PKCLPQR))]" begin
    pk_files_here("test_clpr.pl", "packages/clpqr/") &&
        pk_run_test_file(_PKCLPQR, "clpqr", "test_clpr.pl", :test_clpr)
end
