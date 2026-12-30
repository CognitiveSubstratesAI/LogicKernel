# ORIGINAL: upstream's own test files of tests/tabling of 18168e629eab (10.1.20) that
# start several threads, byte for byte (vendor/swipl-devel/tests), run by test/core_lang/up_tests_runner.jl. 5 files.
# A Prolog thread is a Julia task: with one Julia thread a test that waits for another one by polling may not end.
# `passed` is what plunit's summary gives in swipl 10.1.20; a program without plunit succeeds or fails as a whole.
# NOT RUN when written (edit-only, S13THRUP): swipl passes every file here; every kernel answer is UNVERIFIED: gate decides.
# SYNC 11.0.4 (S13S1104T): `passed` is the number of the file's test clauses whose condition holds here, counted in V11.0.4's text,
# Confirmed by running the files in swipl 11.0.4 (S13S1104P).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "up_tests_runner.jl"))
const _UPT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "upstream tests/tabling with threads [$(nameof(_UPT))]" begin
    if pk_enough_threads(4, "upstream tests/tabling with threads")
        up_run_test_file(_UPT, "tabling", "test_abolish_bulk.pl"; passed=8)
        up_run_test_file(_UPT, "tabling", "test_idg_sets.pl"; passed=18)
        up_run_test_file(_UPT, "tabling", "test_table_symbols.pl"; passed=5)
        up_run_test_file(_UPT, "tabling", "test_tabled_supervisor.pl"; passed=33)
        up_run_test_file(_UPT, "tabling", "test_tbl_sdg.pl"; passed=19)
    end
end
