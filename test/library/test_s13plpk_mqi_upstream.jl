# ORIGINAL: upstream's own test of packages/mqi, unchanged, run by test/library/pk_tests_runner.jl as CMake runs it (test_libs(mqi ..):
# test_mqi/0). Its unit py_mqi_fast has python3 run python/test_prologserver.py, which starts the program in the directory of the
# flag `executable`: the script of pk_prolog_executable. Without python3 the file runs its own units alone, as upstream's does, and
# then no child answers: the runner fails on that.
# THE DIRECTORY IS THE UPSTREAM CHECKOUT'S packages/mqi: python/ (test_prologserver.py and the client swiplserver) is not in this
# repository, and test_mqi.pl starts it from its own directory. The .pl files there are the ones vendored here
# (test/test_vendored_packages.jl), and library(mqi) is ours. CI checks the checkout out (CI=true: a missing one fails); a local run
# without one runs the file's own units alone, and says so. swipl 11.1.0 passes all 4 tests (3 of mqi_security, py_mqi_fast:mqi).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
const _PK = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _MQ_UP = joinpath(
    get(
        ENV,
        "LOGICKERNEL_UPSTREAM_SWIPL_DEVEL",
        joinpath(homedir(), "dev-zone", "swipl-devel")
    ),
    "packages"
)
const _MQ_PYTHON = isfile(joinpath(_MQ_UP, "mqi", "python", "test_prologserver.py"))

@testset "packages/mqi/test_mqi.pl [$(nameof(_PK))]" begin
    prelude = [joinpath(@__DIR__, "test_s13plpk_mqi_upstream.pl")]
    if _MQ_PYTHON || get(ENV, "CI", "") == "true"
        @test _MQ_PYTHON
        pk_run_test_file(
            _PK, "mqi", "test_mqi.pl", :test_mqi; root=_MQ_UP, executable=true, prelude
        )
    else
        @warn "test_mqi.pl: no upstream checkout with packages/mqi/python: py_mqi_fast NOT run"
        pk_run_test_file(
            _PK, "mqi", "test_mqi.pl", :test_mqi; units=[:mqi_security], executable=true,
            answers=false, prelude
        )
    end
end
