# ORIGINAL: packages/swipy/xsb_tests/test_stress.pl, byte for byte the pin's, run by test/library/pk_tests_runner.jl. Upstream's
# build does not register it (test_libs(janus xsb_janus) in packages/swipy/CMakeLists.txt); it has no plunit unit: test_stress/0
# asks Python for a list of 999999 integers and asserts that it is numlist/3's.
# NOT RUN when written (edit-only, S13SLOT16), nor in swipl (no swipl here has janus): every expectation is UNVERIFIED: gate decides.
# Needs libpython3.12.so.1.0. A file of its own: the `_swipl` module serves the first database that starts Python.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
const _PKSTRESS = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "packages/swipy/xsb_tests/test_stress.pl [$(nameof(_PKSTRESS))]" begin
    dir = joinpath(_PK_PACKAGES, "swipy", "xsb_tests")
    @test isfile(joinpath(_PK_PACKAGES, "swipy", "xsb_tests", "test_stress.pl"))
    # `dir` is absolute: it is the runner's package directory
    pk_run_test_file(_PKSTRESS, dir, "test_stress.pl", :test_stress; plunit=false)
end
