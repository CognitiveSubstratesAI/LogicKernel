# ORIGINAL: upstream's own test files of tests/thread of 18168e629eab (10.1.20) that
# start several threads, byte for byte (vendor/swipl-devel/tests), run by test/core_lang/up_tests_runner.jl. 5 files.
# A Prolog thread is a Julia task: with one Julia thread a test that waits for another one by polling may not end.
# `passed` is what plunit's summary gives in swipl 10.1.20; a program without plunit succeeds or fails as a whole.
# NOT RUN when written (edit-only, S13THRUP): swipl passes every file here; every kernel answer is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "up_tests_runner.jl"))
const _UPT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "upstream tests/thread, queues, locks and library(thread) [$(nameof(_UPT))]" begin
    if pk_enough_threads(4, "upstream tests/thread, queues, locks and library(thread)")
        up_run_test_file(_UPT, "thread", "qpattern.pl"; plunit=false)
        up_run_test_file(_UPT, "thread", "queue_send.pl"; plunit=false)
        up_run_test_file(_UPT, "thread", "test_dynamic.pl"; passed=1)
        up_run_test_file(_UPT, "thread", "test_libthread.pl"; passed=5)
        up_run_test_file(_UPT, "thread", "test_rwlocks.pl"; passed=5)
    end
end
