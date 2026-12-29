# ORIGINAL: upstream's own test files of tests/thread, and tests/debug's redo test (it runs threads),
# that are new or changed between 18168e629eab (10.1.20) and af9e2e7e (11.1.0), unchanged, run by
# test/core_lang/up_tests_runner.jl. 4 files.
# The scan of added lines (tools/githooks/dterm.sh) does not read these files: tools/swipl_test_blobs.txt names each one, by path and blob id.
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

@testset "upstream tests/thread, handles and lifecycle [$(nameof(_UPT))]" begin
    if pk_enough_threads(4, "upstream tests/thread, handles and lifecycle")
        up_run_test_file(_UPT, "thread", "test_thread_handle_gc.pl")
        up_run_test_file(_UPT, "thread", "thread_lifecycle_race.pl"; plunit=false)
        up_run_test_file(_UPT, "thread", "thread_property_race.pl")
        up_run_test_file(_UPT, "debug", "test_trace_redo_abort.pl"; passed=3)
    end
end
