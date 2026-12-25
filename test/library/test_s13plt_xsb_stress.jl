# ORIGINAL: packages/swipy/xsb_tests/test_stress.pl, byte for byte the pin's, run by test/library/pk_tests_runner.jl. Upstream's
# build does not register it (test_libs(janus xsb_janus) in packages/swipy/CMakeLists.txt); it has no plunit unit. test_stress/0
# is to ask Python for a list of 999999 integers; it calls XSB's py_dot/4, which raises instantiation_error in swipl.
# test_s13plt_xsb_stress.pl pins that and asks for the list by py_dot/3; both goals hold in swipl 10.1.13 with its janus.so.
# NOT RUN here when written (edit-only, S13SLOT16, S13CIFIX33).
# Needs libpython3.12.so.1.0. A file of its own: the `_swipl` module serves the first database that starts Python.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
const _PKSTRESS = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "packages/swipy/xsb_tests/test_stress.pl [$(nameof(_PKSTRESS))]" begin
    dir = joinpath(_PK_PACKAGES, "swipy", "xsb_tests")
    @test isfile(joinpath(_PK_PACKAGES, "swipy", "xsb_tests", "test_stress.pl"))
    # `dir` is absolute: it is the runner's package directory
    pk_run_test_file(_PKSTRESS, dir, "test_stress.pl", :stress_raises; plunit=false,
        also=:stress_list, prelude=[joinpath(@__DIR__, "test_s13plt_xsb_stress.pl")])
end
