# ORIGINAL: upstream's own tests/tabling/test_leader_interrupt.pl of V11.0.4 (5c75c0cd1), byte for byte (vendor/swipl-devel/tests), run by
# test/core_lang/up_tests_runner.jl. 1 file; its `signal` test starts a thread and signals it.
# `passed` is the number of the file's test/1,2 clauses. Asked of 11.0.4: all pass, the same number.
# NOT RUN when written (edit-only, S13S1104B): every kernel answer is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "up_tests_runner.jl"))
const _UPT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "upstream tests/tabling of 11.0.4 with threads [$(nameof(_UPT))]" begin
    if pk_enough_threads(4, "upstream tests/tabling of 11.0.4 with threads")
        up_run_test_file(_UPT, "tabling", "test_leader_interrupt.pl"; passed=6)
    end
end
