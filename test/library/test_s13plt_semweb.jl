# ORIGINAL: upstream's own tests of packages/semweb, the files byte for byte the pin's, run by test/library/pk_tests_runner.jl.
# Oracle: /usr/local/bin/swipl 10.1.12 (it has semweb; the pin's build has no packages), each file consulted and name/0
# called: test_con 26 cases, test_litmap and test_subprop succeed, test_load 2 of 2, test_rdf11 86 of 86, test_rdf_db
# its own cases and 22 plunit tests. test_turtle2 is a load check only, as in upstream's build: its W3C Turtle cases are
# those of the manifest named by the environment variable TEST_TURTLE_MANIFEST, which the package does not carry, and
# without it the file prints that it skips them and succeeds.
# NOT RUN on the kernel when written (edit-only, S13PLDOC, S13RDF33): every expectation here is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
const _PKSEMWEB = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "packages/semweb/test_con.pl [$(nameof(_PKSEMWEB))]" begin
    pk_run_test_file(
        _PKSEMWEB,
        "semweb",
        "test_con.pl",
        :test_con;
        plunit=false,
        also=:pk_con_all_passed
    )
end

@testset "packages/semweb/test_litmap.pl [$(nameof(_PKSEMWEB))]" begin
    pk_run_test_file(_PKSEMWEB, "semweb", "test_litmap.pl", :test_litmap; plunit=false)
end

@testset "packages/semweb/test_load.pl [$(nameof(_PKSEMWEB))]" begin
    pk_run_test_file(_PKSEMWEB, "semweb", "test_load.pl", :test_load)
end

@testset "packages/semweb/test_ntriples.pl [$(nameof(_PKSEMWEB))]" begin
    pk_run_test_file(_PKSEMWEB, "semweb", "test_ntriples.pl", :test_ntriples)
end

@testset "packages/semweb/test_rdf11.pl [$(nameof(_PKSEMWEB))]" begin
    pk_run_test_file(_PKSEMWEB, "semweb", "test_rdf11.pl", :test_rdf11)
end

@testset "packages/semweb/test_rdf_db.pl [$(nameof(_PKSEMWEB))]" begin
    pk_run_test_file(_PKSEMWEB, "semweb", "test_rdf_db.pl", :test_rdf_db)
end

@testset "packages/semweb/test_subprop.pl [$(nameof(_PKSEMWEB))]" begin
    pk_run_test_file(_PKSEMWEB, "semweb", "test_subprop.pl", :test_subprop; plunit=false)
end

@testset "packages/semweb/test_turtle.pl [$(nameof(_PKSEMWEB))]" begin
    pk_run_test_file(_PKSEMWEB, "semweb", "test_turtle.pl", :test_turtle; plunit=false)
end

@testset "packages/semweb/test_turtle2.pl [$(nameof(_PKSEMWEB))]" begin
    pk_run_test_file(_PKSEMWEB, "semweb", "test_turtle2.pl", :test_turtle2; plunit=false)
end
