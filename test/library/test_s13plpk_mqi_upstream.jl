# ORIGINAL: upstream's own test of packages/mqi, unchanged, run by test/library/pk_tests_runner.jl as CMake runs it (test_libs(mqi ..):
# test_mqi/0). Its unit py_mqi_fast has python3 run python/test_prologserver.py, which starts the program in the directory of the
# flag `executable`: the script of pk_prolog_executable. Without python3 the file runs its own units alone, as upstream's does, and
# then no child answers: the runner fails on that.
# NOT RUN when written (edit-only, S13UPLEFT): swipl's CTest expects every unit to pass; every kernel answer is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
const _PK = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "packages/mqi/test_mqi.pl [$(nameof(_PK))]" begin
    pk_run_test_file(
        _PK, "mqi", "test_mqi.pl", :test_mqi; executable=true,
        prelude=[joinpath(@__DIR__, "test_s13plpk_mqi_upstream.pl")]
    )
end
