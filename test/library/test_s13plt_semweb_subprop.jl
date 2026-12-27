# ORIGINAL: upstream's own test packages/semweb/test_subprop.pl, byte for byte the pin's, run by test/library/pk_tests_runner.jl.
# It makes 100 times 100 random changes of a subproperty graph in snapshots and checks the closure after them: 20 s in
# /usr/local/bin/swipl 10.1.12, where it succeeds, 5 to 50 times the other files of the package. So it is a unit of its own, and
# its row in the cost tables gives it a limit above the usual 600 s (`lk_unit_limit`, test/ci_resume.jl). The seed is random; the
# file prints it on standard error (`Seed: N:`), and `test_subprop(N)` repeats the run.
# NOT RUN on the kernel when written (edit-only, S13CIFIX32): the expectation here is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
const _PKSUBPROP = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "packages/semweb/test_subprop.pl [$(nameof(_PKSUBPROP))]" begin
    pk_run_test_file(_PKSUBPROP, "semweb", "test_subprop.pl", :test_subprop; plunit=false)
end
