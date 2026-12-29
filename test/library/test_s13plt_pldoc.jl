# ORIGINAL: upstream's own tests of packages/pldoc, the files byte for byte the pin's, run by test/library/pk_tests_runner.jl.
# upstream's build runs test_man_links.pl and, from 10.1.21 on, test_doc_access.pl (test_libs); test_wiki.pl is vendored beside
# them and exports nothing.
# not run in CI: packages/pldoc/test_wiki.pl: missing tool: a web browser (it serves a page on port 4040 for a person to read)
# NOT RUN when written (edit-only, S13PLDOC): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
const _PKPLDOC = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "packages/pldoc/test_man_links.pl [$(nameof(_PKPLDOC))]" begin
    pk_run_test_file(_PKPLDOC, "pldoc", "test_man_links.pl", :test_man_links)
end

# 10.1.21 (packages/pldoc 1bd6128ee): the access of the edit handler
@testset "packages/pldoc/test_doc_access.pl [$(nameof(_PKPLDOC))]" begin
    pk_run_test_file(_PKPLDOC, "pldoc", "test_doc_access.pl", :test_doc_access)
end
