# ORIGINAL: upstream's own test files of tests/library
# that are new or changed between 18168e629eab (10.1.20) and af9e2e7e (11.1.0), byte for byte (vendor/swipl-devel/tests), run by
# test/core_lang/up_tests_runner.jl. 5 files.
# NOT RUN when written (edit-only, S13TGTN): swipl 11.1.0 passes every file here; every kernel answer is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "up_tests_runner.jl"))
const _UPT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "upstream tests/library [$(nameof(_UPT))]" begin
    up_run_test_file(_UPT, "library", "test_assoc.pl")
    up_run_test_file(_UPT, "library", "test_edit.pl")
    up_run_test_file(_UPT, "library", "test_persistency.pl")
    up_run_test_file(_UPT, "library", "test_profile.pl")
    up_run_test_file(_UPT, "library", "test_prolog_xref.pl")
end
