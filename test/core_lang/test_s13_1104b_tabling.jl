# ORIGINAL: upstream's own test files of tests/tabling and tests/library that the tabling commits after af9e2e7e (11.1.0) add or
# change, as they are in V11.0.4, byte for byte (vendor/swipl-devel/tests), run by test/core_lang/up_tests_runner.jl. 12 files.
# `passed` is the number of the file's test/1,2 clauses. Asked of 11.0.4: all pass, the same numbers. NOT RUN when written (edit-only, S13S1104B): every kernel answer is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("up_tests_runner.jl")
const _UPT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "upstream tests/tabling of 11.0.4 [$(nameof(_UPT))]" begin
    up_run_test_file(_UPT, "tabling", "test_abolish_prune.pl"; passed=3)        # a7ed11c0f
    up_run_test_file(_UPT, "tabling", "test_tabling_cut.pl"; passed=6)          # ebcaef9c1, a8ffd3ccb
    up_run_test_file(_UPT, "tabling", "test_wfs_model.pl"; passed=8)            # 029c140d3, 8c0816087, 565eb39b8, b943f6d78
    up_run_test_file(_UPT, "tabling", "test_incr_subsumptive.pl"; passed=5)     # 317e57a63
    up_run_test_file(_UPT, "tabling", "test_subsumptive_lookup.pl"; passed=21)  # 66e539327, 156a6ed00
    up_run_test_file(_UPT, "tabling", "test_shift_barrier.pl"; passed=5)        # 0434f6498
    up_run_test_file(_UPT, "tabling", "test_monotonic_lazy.pl"; passed=23)      # c7ca1aff8, 04b9284af, dd910ca8a
    up_run_test_file(_UPT, "tabling", "test_transact_mono.pl"; passed=9)        # d2d35e358
    up_run_test_file(_UPT, "tabling", "test_wfs.pl"; passed=11)                 # 96fd74db4, 294730baa
    up_run_test_file(_UPT, "tabling", "test_answer_subsumption.pl"; passed=3)   # fac115783
    up_run_test_file(_UPT, "tabling", "test_auto_table.pl"; passed=21)          # 6d1c85f4d, 47fc286c7, 06f778616, 1cb4e9064
    up_run_test_file(_UPT, "library", "test_call_cycles.pl"; passed=36)         # 06f778616
end

@testset "tabling rows of 11.0.4 without a file in V11.0.4 [$(nameof(_UPT))]" begin
    up_run_test_file(
        _UPT, "tabling", "test_mono_shared.pl"; passed=2,           # bf890687e, aaf3a0596
        root=joinpath(@__DIR__, "s13_1104b")
    )
end
