# ORIGINAL: S13LEAFM2 — white-box test of packages/clib/time_types.jl, the records of library(time) (time.c 186-220 at
# 1bf95202fc6b). The predicates are packages/clib/time.jl's, a later step, whose test_s13ctime_swipl.jl asks swipl.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — packages/clib/time_types.jl, included by src/LogicKernel.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "library(time)'s records [$(nameof(_TT))]" begin
    s = LK.clib_schedule{_TT}()
    @test s.first === nothing && s.scheduled === nothing && s.scheduler === nothing     # `the_schedule = {0}`
    @test !(@atomic s.stop) && !(@atomic s.scheduler_running)
    @test !s.signal_function_set && s.sig_time == 0 && !s.thread_exit_hooked &&
        s.debuglevel == 0
    @test isempty(s.events) && eltype(s.events) == Union{Nothing, LK.clib_event{_TT}}
    # two events, linked as insertEvent links them
    e1 = LK.clib_event{_TT}(1, LK.word(0), nothing, 1, nothing, nothing, 0, 0, Int64(10), 1)
    e2 = LK.clib_event{_TT}(2, LK.word(0), nothing, 1, nothing, e1, 0, 0, Int64(20), 1)
    e1.next = e2
    s.first = e1
    push!(s.events, e1, e2)
    s.debuglevel = 3
    @atomic s.scheduler_running = true
    @test s.first.next === e2 && e2.previous === e1 && s.events[e2.serial] === e2
end

@testset "a copied database has an empty schedule of its own [$(nameof(_TT))]" begin
    s = LK.clib_schedule{_TT}()
    push!(
        s.events,
        LK.clib_event{_TT}(1, LK.word(0), nothing, 1, nothing, nothing, 0, 0, Int64(10), 1)
    )
    s.first = s.events[1]
    s.debuglevel = 3
    y, z = deepcopy((s, s))
    @test y !== s && y === z                                    # one copy for one record
    @test y.first === nothing && isempty(y.events) && y.debuglevel == 0
    @test y.cond !== s.cond && y.events !== s.events
    @test length(s.events) == 1 && s.first === s.events[1]      # the original is as it was
end
