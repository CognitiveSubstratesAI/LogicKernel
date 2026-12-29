# ORIGINAL: upstream's own test files of tests/thread
# that are new or changed between 18168e629eab (10.1.20) and af9e2e7e (11.1.0), byte for byte (vendor/swipl-devel/tests), run by
# test/core_lang/up_tests_runner.jl. 7 files.
# A Prolog thread is a Julia task: with one Julia thread a test that waits for another one by polling may not end.
# NOT RUN when written (edit-only, S13TGTN): swipl 11.1.0 passes every file here; every kernel answer is UNVERIFIED: gate decides.
# SYNC 11.0.4 (S13S1104T): `passed` is the number of the file's test clauses whose condition holds here, counted in V11.0.4's text,
# Confirmed by running the files in swipl 11.0.4 (S13S1104P).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "up_tests_runner.jl"))
const _UPT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "upstream tests/thread, the races [$(nameof(_UPT))]" begin
    if pk_enough_threads(4, "upstream tests/thread, the races")
        up_run_test_file(_UPT, "thread", "assert_abolish_race.pl"; passed=4)
        up_run_test_file(_UPT, "thread", "assert_retract_race.pl"; plunit=false)
        up_run_test_file(_UPT, "thread", "autoimport_assert_race.pl")
        up_run_test_file(_UPT, "thread", "functor_create_race.pl"; plunit=false)
        up_run_test_file(_UPT, "thread", "mutex_destroy_race.pl"; plunit=false)
        up_run_test_file(_UPT, "thread", "queue_destroy_race.pl"; plunit=false)
        up_run_test_file(_UPT, "thread", "set_base_race.pl")
    end
end
