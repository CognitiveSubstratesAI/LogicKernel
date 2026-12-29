# ORIGINAL: upstream's own test files of tests/tabling
# that are new or changed between 18168e629eab (10.1.20) and af9e2e7e (11.1.0), byte for byte (vendor/swipl-devel/tests), run by
# test/core_lang/up_tests_runner.jl. 5 files.
# NOT RUN when written (edit-only, S13TGTN): swipl 11.1.0 passes every file here; every kernel answer is UNVERIFIED: gate decides.
# SYNC 11.0.4 (S13S1104T): `passed` is the number of the file's test clauses whose condition holds here, counted in V11.0.4's text,
# Confirmed by running the files in swipl 11.0.4 (S13S1104P).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("up_tests_runner.jl")
const _UPT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "upstream tests/tabling [$(nameof(_UPT))]" begin
    up_run_test_file(_UPT, "tabling", "test_answer_discard.pl"; passed=23)
    up_run_test_file(_UPT, "tabling", "test_answer_insert.pl")
    up_run_test_file(_UPT, "tabling", "test_tbl_handles.pl")
    up_run_test_file(_UPT, "tabling", "test_trie.pl")
    up_run_test_file(_UPT, "tabling", "test_trie_children.pl")
end
