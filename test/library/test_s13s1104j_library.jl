# ORIGINAL: upstream's own test files for the changes of boot/ and library/ after af9e2e7e (11.1.0), as they are in V11.0.4, byte for byte
# (vendor/swipl-devel/tests), run by test/core_lang/up_tests_runner.jl. 6 files. test_persistency.pl and test_prolog_xref.pl of 11.0.4 are run by
# test_s13up_library.jl, test_transactions.pl by test/thread/test_s13thrup_shared1.jl.
# `passed` is the number of the file's test/1,2 clauses. Asked of 11.0.4: all pass, the same numbers.
# NOT RUN when written (edit-only, S13S1104J): every kernel answer is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "up_tests_runner.jl"))
const _UPT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "upstream tests of boot/ and library/ of 11.0.4 [$(nameof(_UPT))]" begin
    up_run_test_file(_UPT, "library", "test_aggregate.pl"; passed=33)           # 19dfef4da
    up_run_test_file(_UPT, "library", "test_dicts.pl"; passed=3)                # d99ac25e5
    up_run_test_file(_UPT, "library", "test_strings.pl"; passed=57)             # 0d8a6a56e
    up_run_test_file(_UPT, "library", "test_versions.pl"; passed=14)            # 513a80f64
    up_run_test_file(_UPT, "core_lang", "test_meta_arg_compile.pl"; passed=117)  # a5a714fbf, 0dddf2995, 281501df4 (22 tests, each of a forall counts)
    up_run_test_file(_UPT, "compile", "test_load_context.pl"; passed=4)         # 509a00c96
end
