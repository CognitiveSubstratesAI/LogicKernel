# ORIGINAL: upstream's own tests of packages/RDF, the files byte for byte the pin's, run by test/library/pk_tests_runner.jl.
# Oracle for test_write.pl: /usr/local/bin/swipl 10.1.12 (it has semweb and RDF), 12 of 12 tests pass.
# NOT RUN on the kernel when written (edit-only, S13PLREST, S13RDF33): every expectation here is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
const _PKRDF = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "packages/RDF/test_rdf.pl [$(nameof(_PKRDF))]" begin
    pk_run_test_file(_PKRDF, "RDF", "test_rdf.pl", :test_rdf; plunit=false)
end

@testset "packages/RDF/test_write.pl [$(nameof(_PKRDF))]" begin
    pk_run_test_file(_PKRDF, "RDF", "test_write.pl", :test_write)
end
