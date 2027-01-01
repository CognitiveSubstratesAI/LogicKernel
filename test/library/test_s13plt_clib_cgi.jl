# ORIGINAL: upstream's own test_cgi.pl of packages/clib, the file byte for byte the pin's, run by test/library/pk_tests_runner.jl.
# It stands apart from test_s13plt_clib.jl: its posts start a child Prolog each, which takes about ten minutes where the package
# is built without the precompile workload (the mutation batteries). library(cgi)'s fault rows are
# tools/mutants/S13CCGI.py, with their own tests; no list names this file.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
const _PKCLIB = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "packages/clib/test_cgi.pl [$(nameof(_PKCLIB))]" begin
    pk_run_test_file(_PKCLIB, "clib", "test_cgi.pl", :test_cgi; executable=true)   # post/4 starts prolog(swipl)
end
