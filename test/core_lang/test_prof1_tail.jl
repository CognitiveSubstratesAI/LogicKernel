# ORIGINAL: PROF1's second pass over pl-prof.c at the pin 18168e629eab: the two functions it added (stopItimer, invariant_tsc); `sig_profile` has its rows in test/core_lang/test_prof1_swipl.jl.
# test/core_lang/test_prof1_tail.jl — KERNEL-ONLY, no swipl differential: each of the two needs a signal, a timer or CPUID, which swipl
# answers only by running them (a sample, an armed itimer); the kernel refuses these by name (step PROF1), so the expected values are
# hand-written from pl-prof.c:111 (invariant_tsc), :800 (stopItimer): a profiler that is inactive takes no sample,
# an armed itimer is a named refusal at `setitimer`, none armed is a no-op. UNTESTED when written: nothing compiled (edit-only step).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _p1_ld(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    return LK.PL_local_data{T}(gd)
end

@testset "PROF1: invariant_tsc is a named refusal (no CPUID)" begin
    ld = _p1_ld(_TL)
    @test_throws LK.NotPortedError LK.invariant_tsc(ld)
end

@testset "PROF1: stopItimer: no timer armed is a no-op, an armed one is refused at setitimer" begin
    ld = _p1_ld(_TL)
    @test LK._PROF_ITIMER[] == -1
    @test LK.stopItimer(ld) === nothing
    LK._PROF_ITIMER[] = 0                               # ITIMER_REAL: nothing here can arm it, a test must
    try
        @test_throws LK.NotPortedError LK.stopItimer(ld)
    finally
        LK._PROF_ITIMER[] = -1
    end
    @test LK.stopItimer(ld) === nothing
end
