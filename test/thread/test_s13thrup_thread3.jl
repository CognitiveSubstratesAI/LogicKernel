# ORIGINAL: upstream's own test files of tests/thread of 18168e629eab (10.1.20) that
# start several threads, byte for byte (vendor/swipl-devel/tests), run by test/core_lang/up_tests_runner.jl. 3 files.
# A Prolog thread is a Julia task: with one Julia thread a test that waits for another one by polling may not end.
# `passed` is what plunit's summary gives in swipl 10.1.20; a program without plunit succeeds or fails as a whole.
# NOT RUN when written (edit-only, S13THRUP): swipl passes every file here; every kernel answer is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "up_tests_runner.jl"))
const _UPT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "upstream tests/thread, atom collection and signals [$(nameof(_UPT))]" begin
    if pk_enough_threads(4, "upstream tests/thread, atom collection and signals")
        up_run_test_file(_UPT, "thread", "agc3.pl"; plunit=false)
        up_run_test_file(_UPT, "thread", "test_gc_thread_startup.pl"; plunit=false)
        up_run_test_file(_UPT, "thread", "test_signal.pl"; plunit=false)
    end
end
