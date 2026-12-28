# ORIGINAL: upstream's own test files of tests/GC
# that are new or changed between 18168e629eab (10.1.20) and af9e2e7e (11.1.0), byte for byte (vendor/swipl-devel/tests), run by
# test/core_lang/up_tests_runner.jl. 4 files.
# NOT RUN when written (edit-only, S13TGTN): swipl 11.1.0 passes every file here; every kernel answer is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("up_tests_runner.jl")
const _UPT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "upstream tests/GC, 2 [$(nameof(_UPT))]" begin
    up_run_test_file(_UPT, "GC", "test_abolish_module.pl")
    up_run_test_file(_UPT, "GC", "test_module_gc.pl")
    up_run_test_file(_UPT, "GC", "test_proc_gc.pl")
    up_run_test_file(_UPT, "GC", "test_tmp_module_gc.pl")
end
