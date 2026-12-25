# ORIGINAL: upstream's own tests of packages/utf8proc, the files byte for byte the pin's, run by test/library/pk_tests_runner.jl.
# NOT RUN when written (edit-only, S13PLT): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
const _PKUTF8PROC = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "packages/utf8proc/test_uniname.pl [$(nameof(_PKUTF8PROC))]" begin
    pk_run_test_file(_PKUTF8PROC, "utf8proc", "test_uniname.pl", :test_uniname)
end

@testset "packages/utf8proc/test_utf8proc.pl [$(nameof(_PKUTF8PROC))]" begin
    pk_run_test_file(_PKUTF8PROC, "utf8proc", "test_utf8proc.pl", :test_utf8proc)
end

@testset "packages/utf8proc/test_uts39.pl [$(nameof(_PKUTF8PROC))]" begin
    pk_run_test_file(_PKUTF8PROC, "utf8proc", "test_uts39.pl", :test_uts39)
end
