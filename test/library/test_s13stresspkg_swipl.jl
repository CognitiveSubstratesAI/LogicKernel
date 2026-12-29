# ORIGINAL: LK-ONLY (S13STRESS): threads on the tables the foreign libraries share, as test/thread/test_s13stress_swipl.jl does for the
# kernel's own. In the C a handle is a pointer; here it is a number in a table all threads look into.
# test_s13stresspkg_swipl.out: lines 1 to 9 are swipl 11.1.0's (af9e2e7e); that build has no semweb and no table package, so lines 10
# to 14 are swipl 10.1.12's; no swipl here has library(pcre), so line 15 is written by hand from its documentation. Lines 1 to 14 were
# the same in 20 runs of 20.
# A missing lock turns a row red with some chance, not always. LOGICKERNEL_STRESS=<n>: n times as many steps.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "pk_tests_runner.jl"))
include(joinpath(@__DIR__, "..", "thread", "s13stress_runner.jl"))
const _S13SP = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "S13STRESS: threads on what the packages share [$(nameof(_S13SP))]" begin
    if pk_enough_threads(4, "the packages' stress rows")
        s13stress_file(_S13SP, joinpath(@__DIR__, "test_s13stresspkg_swipl"), 15)
    end
end
