# ORIGINAL: upstream's own test files of tests/core_lang, tests/core_text and tests/files
# that are new or changed between 18168e629eab (10.1.20) and af9e2e7e (11.1.0), unchanged, run by
# test/core_lang/up_tests_runner.jl. 9 files.
# The scan of added lines (tools/githooks/dterm.sh) does not read these files: tools/swipl_test_blobs.txt names each one, by path and blob id.
# NOT RUN when written (edit-only, S13TGTN): swipl 11.1.0 passes every file here; every kernel answer is UNVERIFIED: gate decides.
# SYNC 11.0.4 (S13S1104T): `passed` is the number of the file's test clauses whose condition holds here, counted in V11.0.4's text,
# Confirmed by running the files in swipl 11.0.4 (S13S1104P).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("up_tests_runner.jl")
const _UPT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "upstream core_lang, core_text and files tests [$(nameof(_UPT))]" begin
    up_run_test_file(_UPT, "core_lang", "test_arith.pl")
    up_run_test_file(_UPT, "core_lang", "test_bips.pl")
    up_run_test_file(_UPT, "core_lang", "test_gc.pl")
    up_run_test_file(_UPT, "core_lang", "test_hash.pl")
    up_run_test_file(_UPT, "core_lang", "test_wrap_predicate.pl"; passed=15)
    up_run_test_file(_UPT, "core_text", "test_fastrw.pl")
    up_run_test_file(_UPT, "core_text", "test_io.pl")
    up_run_test_file(_UPT, "core_text", "test_write.pl"; passed=115)
    # tmp_directory_halt starts prolog(swipl), the program `swipl` beside the flag `executable`; `nul` is of Windows
    up_run_test_file(_UPT, "files", "test_files.pl"; executable=true, passed=22)
end
