# ORIGINAL: upstream's own tests of packages/swipy (test_xsb_janus.pl, with its Python modules), the files byte for byte the
# pin's, run by test/library/pk_tests_runner.jl. Expected values: the ones in the upstream file.
# NOT RUN when written (edit-only, S13JANUS11): every expectation on the kernel is UNVERIFIED: gate decides.
# Needs libpython3.12.so.1.0. A file of its own: the `_swipl` module serves the first database that starts Python.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
const _PKXSBJANUS = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "packages/swipy/test_xsb_janus.pl [$(nameof(_PKXSBJANUS))]" begin
    pk_run_test_file(_PKXSBJANUS, "swipy", "test_xsb_janus.pl", :test_xsb_janus)
end
