# ORIGINAL: upstream's own tests of packages/sgml, the files byte for byte the pin's, run by test/library/pk_tests_runner.jl.
# NOT RUN when written (edit-only, S13PLT): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
const _PKSGML = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "packages/sgml/test_sgml.pl [$(nameof(_PKSGML))]" begin
    pk_run_test_file(_PKSGML, "sgml", "test_sgml.pl", :test_sgml; plunit=false)
end

@testset "packages/sgml/test_sgml_write.pl [$(nameof(_PKSGML))]" begin
    # the round trip of every file, then the plunit unit; utf8-ru.xml has Cyrillic names, written since packages-sgml's change of valid_name/1
    pk_run_test_file(
        _PKSGML, "sgml", "test_sgml_write.pl", :test_sgml_write; units=[:sgml_write_escape]
    )
end

@testset "packages/sgml/test_xsd.pl [$(nameof(_PKSGML))]" begin
    pk_run_test_file(_PKSGML, "sgml", "test_xsd.pl", :test_xsd)
end

@testset "packages/sgml/test_c14n.pl [$(nameof(_PKSGML))]" begin
    pk_run_test_file(_PKSGML, "sgml", "test_c14n.pl", :test_c14n)
end
