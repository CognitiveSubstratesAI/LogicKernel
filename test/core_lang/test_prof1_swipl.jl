# ORIGINAL: PROF1's rows — pl-prof.c `sig_profile` (the sampler's tick) of swipl-devel 18168e629eab and the sampler's chain around it
# (`profile`, `thread_prof_ticks`, `stopProfiler`, `startProfiler`, `activateProfiler`, `resetProfiler`). `sig_profile` and `profile`
# are C internals that the profiler's signal handler runs: nothing in Prolog reads them, so swipl 10.1.20 cannot answer these rows and
# they are hand-written from the C (pl-prof.c:664-680 `profile`, 736-752 `sig_profile`, 759-800 `startProfiler`, 820-840
# `stopProfiler`); the Prolog-visible state of the same profiler (`profiler/2`, `'$profile'/4`, `'$prof_*'`) is the .out of
# test/core_lang/test_prof_swipl.jl, which swipl answers. The other gap names of the file (`check_thread_cycles`,
# `callTimer`, the Windows `stopItimer`, `prof_clear_environments`, `prof_clear_choicepoints`, `prof_clear_stacks`, and the three
# classified in note 6) are Windows-only, CPUID, signal-timer or frame-walking code and have no row: evidence/PROF1/table.md.
# test/core_lang/test_prof1_swipl.jl — on every term type:
#   * `profile!`: a tick is counted as a sample and added to the total; it goes to the current node, or to the accounting when that is
#     on, and to no node when there is no current node;
#   * `sig_profile`: nothing happens while the profiler is inactive (either signal number); in every active mode it is one sample of
#     the time since the last tick, by the clock of the mode, and 0 when that clock went backwards;
#   * the chain around it: `activateProfiler` sets and clears the profiled thread, the status and `ALERT_PROFILE`; `startProfiler`
#     (the sample period default, not for the exact modes, a preset period kept, the armed timer); `stopProfiler` (inactive: true;
#     another engine of the same global data stops the profiled one), `resetProfiler` (stops first; every counter and the tree
#     cleared).
# Mutation-tested by tools/mutants/PROF1B.py.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P1 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh local data of a fresh global data."
_p1ld() = LK.PL_local_data{_P1}(LK.PL_global_data{_P1}())

"The profiler's counters a tick could change: samples, ticks, accounting ticks, nodes, current, the first node's ticks."
function _p1state(ld)
    n = LK.prof_node_at(ld, 1)
    return (
        ld.profile.samples,
        ld.profile.ticks,
        ld.profile.accounting_ticks,
        ld.profile.nodes,
        ld.profile.current,
        n === nothing ? -1 : n.ticks
    )
end

const _P1_MODES = (LK.PROF_CPU, LK.PROF_WALL, LK.PROF_WALL_EXACT, LK.PROF_CPU_EXACT)
const _P1_SIGPROF = 27
const _P1_SIGALRM = 14

@testset "PROF1: profile! counts a sample and gives the ticks to the current node or to the accounting" begin
    ld = _p1ld()
    @test _p1state(ld) == (0, 0, 0, 0, 0, -1)
    a = LK.new_call_node!(ld, nothing, LK.PROF_TYPE_DEFAULT)
    b = LK.new_call_node!(ld, nothing, LK.PROF_TYPE_DEFAULT)
    @test (a, b) == (1, 2) && _p1state(ld) == (0, 0, 0, 2, 0, 0)
    # no current node: the tick is counted, no node is charged
    @test LK.profile!(ld, 5) === nothing
    @test _p1state(ld) == (1, 5, 0, 2, 0, 0)
    # a current node gets the ticks of its own, not the other node
    ld.profile.current = a
    LK.profile!(ld, 7)
    @test _p1state(ld) == (2, 12, 0, 2, a, 7)
    @test LK.prof_node_at(ld, b).ticks == 0
    ld.profile.current = b
    LK.profile!(ld, 11)
    @test _p1state(ld) == (3, 23, 0, 2, b, 7) && LK.prof_node_at(ld, b).ticks == 11
    # while accounting, the ticks go to the accounting and no node
    ld.profile.accounting = true
    LK.profile!(ld, 3)
    @test _p1state(ld) == (4, 26, 3, 2, b, 7) && LK.prof_node_at(ld, b).ticks == 11
    ld.profile.accounting = false
    LK.profile!(ld, 1)
    @test _p1state(ld) == (5, 27, 3, 2, b, 7) && LK.prof_node_at(ld, b).ticks == 12
    # a stale current pointer (a freed node) charges no node
    ld.profile.current = 99
    LK.profile!(ld, 2)
    @test _p1state(ld) == (6, 29, 3, 2, 99, 7) && LK.prof_node_at(ld, b).ticks == 12
end

@testset "PROF1: sig_profile does nothing while the profiler is inactive" begin
    ld = _p1ld()
    a = LK.new_call_node!(ld, nothing, LK.PROF_TYPE_DEFAULT)
    ld.profile.current = a
    before = _p1state(ld)
    for sig in (_P1_SIGPROF, _P1_SIGALRM)
        @test ld.profile.active == LK.PROF_INACTIVE
        @test LK.sig_profile(ld, sig) === nothing
        @test _p1state(ld) == before == (0, 0, 0, 1, a, 0)
    end
    # accounting does not matter: inactive stays inactive
    ld.profile.accounting = true
    LK.sig_profile(ld, _P1_SIGPROF)
    @test _p1state(ld) == before && ld.profile.active == LK.PROF_INACTIVE
end

@testset "PROF1: sig_profile is one sample of the time since the last tick, by the mode's clock" begin
    for mode in _P1_MODES, sig in (_P1_SIGPROF, _P1_SIGALRM)
        ld = _p1ld()
        a = LK.new_call_node!(ld, nothing, LK.PROF_TYPE_DEFAULT)
        ld.profile.current = a
        ld.profile.active = mode
        cpu = LK.PROF_IS_CPU(mode)
        ld.profile.time_at_start = cpu ? LK.ThreadCPUTime(LK.CPU_USER) : LK.WallTime()
        ld.profile.time_at_last_tick = 0
        t0 = LK.MonotonicTimeNS()
        while LK.MonotonicTimeNS() - t0 < 2_000_000
        end
        @test LK.sig_profile(ld, sig) === nothing
        first = ld.profile.ticks
        @test first >= (cpu ? 0 : 1_000_000)
        @test _p1state(ld) == (1, first, 0, 1, a, first)
        @test ld.profile.time_at_last_tick == first
        # the second tick gets only what passed since the first
        LK.sig_profile(ld, sig)
        @test ld.profile.samples == 2 && ld.profile.ticks >= first
        @test ld.profile.ticks == ld.profile.time_at_last_tick
        # a clock that went backwards: a sample of 0 nsec, the last tick is kept
        ticks = ld.profile.ticks
        ld.profile.time_at_last_tick = typemax(Int)
        LK.sig_profile(ld, sig)
        @test ld.profile.samples == 3 && ld.profile.ticks == ticks
        @test ld.profile.time_at_last_tick == typemax(Int)
        @test ld.profile.active == mode
    end
end

@testset "PROF1: activateProfiler sets and clears the profiled thread, the status and ALERT_PROFILE" begin
    for how in _P1_MODES
        ld = _p1ld()
        how == LK.PROF_CPU_EXACT && !LK.precise_thread_cpu_clock(ld)[1] && continue    # no precise thread CPU clock here
        @test ld.GD.profile.thread === nothing
        @test (@atomic ld.alerted) & LK.ALERT_PROFILE == 0
        @test LK.activateProfiler(ld, how)
        @test ld.profile.active == how && ld.profile.mode == how
        @test ld.GD.profile.thread === ld
        @test (@atomic ld.alerted) & LK.ALERT_PROFILE != 0
        @test ld.profile.statics.itimer == -1                   # startProfiler arms the timer
        @test LK.activateProfiler(ld, LK.PROF_INACTIVE)
        @test ld.profile.active == LK.PROF_INACTIVE && ld.profile.mode == how
        @test ld.GD.profile.thread === nothing
        @test (@atomic ld.alerted) & LK.ALERT_PROFILE == 0
    end
end

@testset "PROF1: stopProfiler: true when inactive, and it stops what startProfiler started" begin
    ld = _p1ld()
    ld.profile.samples = 4
    @test LK.stopProfiler(ld) === true
    @test ld.profile.samples == 4 && ld.profile.active == LK.PROF_INACTIVE
    for how in _P1_MODES
        ld = _p1ld()
        how == LK.PROF_CPU_EXACT && !LK.precise_thread_cpu_clock(ld)[1] && continue    # no precise thread CPU clock here
        other = LK.PL_local_data{_P1}(ld.GD)
        for stopper in (ld, other)                              # any engine of the global data stops the profiled one
            try
                @test LK.startProfiler(ld, how)
                @test ld.profile.active == how && ld.GD.profile.thread === ld
                @test (@atomic ld.alerted) & LK.ALERT_PROFILE != 0
                timer = if how == LK.PROF_CPU
                    LK.ITIMER_PROF
                elseif how == LK.PROF_WALL
                    LK.ITIMER_REAL
                else
                    -1
                end
                @test ld.profile.statics.itimer == timer
            finally
                @test LK.stopProfiler(stopper) === true
            end
            @test ld.profile.active == LK.PROF_INACTIVE && ld.GD.profile.thread === nothing
            @test (@atomic ld.alerted) & LK.ALERT_PROFILE == 0
            @test ld.profile.statics.itimer == -1
            @test other.profile.active == LK.PROF_INACTIVE
        end
    end
end

@testset "PROF1: startProfiler: the sample period default, not for the exact modes, a preset period kept" begin
    for how in (LK.PROF_CPU, LK.PROF_WALL)
        for (preset, period) in ((0, LK.DEFAULT_SAMPLE_PERIOD), (1234, 1234))  # 1234: set by '$profile'/4
            ld = _p1ld()
            ld.profile.sample_period = preset
            try
                @test LK.startProfiler(ld, how)
                @test ld.profile.sample_period == period
            finally
                LK.stopProfiler(ld)
            end
        end
    end
    for how in (LK.PROF_WALL_EXACT, LK.PROF_CPU_EXACT)
        ld = _p1ld()
        how == LK.PROF_CPU_EXACT && !LK.precise_thread_cpu_clock(ld)[1] && continue    # no precise thread CPU clock here
        try
            @test LK.startProfiler(ld, how)
            @test ld.profile.sample_period == 0 && ld.profile.statics.itimer == -1
        finally
            LK.stopProfiler(ld)
        end
    end
    @test LK.DEFAULT_SAMPLE_PERIOD == 5000
end

@testset "PROF1: resetProfiler clears the tree and every counter" begin
    ld = _p1ld()
    a = LK.new_call_node!(ld, nothing, LK.PROF_TYPE_DEFAULT)
    b = LK.new_call_node!(ld, nothing, LK.PROF_TYPE_DEFAULT)
    LK.prof_node_at(ld, a).siblings = b
    LK.prof_node_at(ld, b).parent = a
    ld.profile.roots = a
    ld.profile.current = b
    ld.profile.samples = 9
    ld.profile.ticks = 90
    ld.profile.accounting_ticks = 5
    ld.profile.time = 1.5
    ld.profile.mode = LK.PROF_CPU
    ld.profile.accounting = true
    @test LK.resetProfiler(ld) === true
    @test ld.profile.nodes == 0 && ld.profile.roots == 0 && ld.profile.current == 0
    @test isempty(ld.profile.node_table)
    @test ld.profile.samples == 0 && ld.profile.ticks == 0 &&
        ld.profile.accounting_ticks == 0
    @test ld.profile.time == 0.0 && ld.profile.mode == LK.PROF_INACTIVE &&
        !ld.profile.accounting
    # an active profiler is stopped first
    ld = _p1ld()
    try
        @test LK.startProfiler(ld, LK.PROF_WALL)
        ld.profile.samples = 9
        @test LK.resetProfiler(ld) === true
        @test ld.profile.active == LK.PROF_INACTIVE && ld.GD.profile.thread === nothing
        @test ld.profile.statics.itimer == -1
        @test ld.profile.samples == 0 && ld.profile.time == 0.0
    finally
        LK.stopProfiler(ld)
    end
end
