# ORIGINAL: LK-ONLY (S13STRESS): a net for tables that threads share without a lock. test_s13stress_swipl.pl has a row for each table:
# threads that work on it at the same time, and an answer that does not depend on who came first (what is missing, wrong, counted).
# test_s13stress_swipl.out is swipl 11.1.0's output (af9e2e7e), the same in 20 runs of 20; a row asks only what
# swipl answers the same way each time.
# A missing lock turns a row red with some chance, not always: the white-box rows of the steps that repaired one stay the proof.
# LOGICKERNEL_STRESS=<n> runs n times as many steps, with the same answers (for a run by hand or at night).
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "library", "pk_tests_runner.jl"))
include(joinpath(@__DIR__, "s13stress_runner.jl"))
const _S13ST = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "S13STRESS: threads on one shared table each [$(nameof(_S13ST))]" begin
    if pk_enough_threads(4, "the stress rows")
        s13stress_file(_S13ST, joinpath(@__DIR__, "test_s13stress_swipl"), 37)
    end
end
