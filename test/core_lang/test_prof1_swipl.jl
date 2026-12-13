# ORIGINAL: PROF1's rows — pl-prof.c `sig_profile` (the sampler's tick) of swipl-devel 18168e629eab and the sampler's chain around it
# (`profile`, `thread_prof_ticks`, `stopProfiler`, `startProfiler`, `activateProfiler`, `resetProfiler`). `sig_profile` and `profile`
# are C internals that the profiler's signal handler runs: nothing in Prolog reads them, so swipl 10.1.20 cannot answer these rows and
# they are hand-written from the C (pl-prof.c:664-680 `profile`, 736-752 `sig_profile`, 759-800 `startProfiler`, 820-840
# `stopProfiler`); the Prolog-visible state of the same profiler (`profiler/2`, `'$profile'/4`, `'$prof_*'`) is the .out of
# test/core_lang/test_prof_swipl.jl, which swipl answers. The other gap names of the file (`invariant_tsc`, `check_thread_cycles`,
# `callTimer`, the two `stopItimer`, `prof_clear_environments`, `prof_clear_choicepoints`, `prof_clear_stacks`, and the three
# classified in note 6) are Windows-only, CPUID, signal-timer or frame-walking code and have no row: evidence/PROF1/table.md.
# test/core_lang/test_prof1_swipl.jl — on every term type:
#   * `profile!`: a tick is counted as a sample and added to the total; it goes to the current node, or to the accounting when that is
#     on, and to no node when there is no current node;
#   * `sig_profile`: nothing happens while the profiler is inactive (either signal number); in every active mode it reads the
#     profiled thread's clock FIRST, so it is the named refusal `thread_prof_ticks` (PROF1) and no sample is counted;
#   * the chain around it: `stopProfiler` (inactive: true; active: the refusal that names `setitimer`), `startProfiler` (the sample
#     period default before the refusal, not for the exact modes, a preset period kept), `activateProfiler` (the refusal, the status
#     unchanged), `resetProfiler` (every counter and the tree cleared).
# Mutation-tested by tools/mutants/PROF1B.py.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P1 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh local data and the profiler fields' state."
_p1ld() = LK.PL_local_data{_P1}(LK.PL_global_data{_P1}())

"`(culprit, step)` of the named refusal `f()` raises, or `nothing` when it returns."
function _p1refused(f)::Union{Nothing, Tuple{String, String}}
    try
        f()
    catch e
        e isa LK.NotPortedError || rethrow()
        return (sym_text(e.culprit), e.step)
    end
    return nothing
end

"The `what` text of the refusal `f()` raises, or `nothing`."
function _p1what(f)::Union{Nothing, String}
    try
        f()
    catch e
        e isa LK.NotPortedError || rethrow()
        return e.what
    end
    return nothing
end

"The profiler's counters a tick or a refusal could change: samples, ticks, accounting ticks, nodes, current, the first node's ticks."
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

@testset "PROF1: sig_profile reads the profiled thread's clock first: refused by name in every active mode" begin
    for mode in _P1_MODES, sig in (_P1_SIGPROF, _P1_SIGALRM)
        ld = _p1ld()
        a = LK.new_call_node!(ld, nothing, LK.PROF_TYPE_DEFAULT)
        ld.profile.current = a
        ld.profile.active = mode
        before = _p1state(ld)
        @test _p1refused(() -> LK.sig_profile(ld, sig)) == ("thread_prof_ticks", "PROF1")
        # the refusal came before `profile`: not one sample, tick or node charge was counted
        @test _p1state(ld) == before == (0, 0, 0, 1, a, 0)
        @test ld.profile.active == mode
    end
    # the clock itself is the refusal (the callee of the tick), with its own text
    ld = _p1ld()
    @test _p1refused(() -> LK.thread_prof_ticks(ld)) == ("thread_prof_ticks", "PROF1")
    @test occursin("clock", something(_p1what(() -> LK.thread_prof_ticks(ld)), ""))
end

@testset "PROF1: stopProfiler: true when inactive, the refusal that names setitimer when active" begin
    ld = _p1ld()
    ld.profile.samples = 4
    @test LK.stopProfiler(ld) === true
    @test ld.profile.samples == 4 && ld.profile.active == LK.PROF_INACTIVE
    for mode in _P1_MODES
        ld = _p1ld()
        ld.profile.active = mode
        @test _p1refused(() -> LK.stopProfiler(ld)) == ("stopProfiler", "PROF1")
        @test occursin("setitimer", something(_p1what(() -> LK.stopProfiler(ld)), ""))
        @test ld.profile.active == mode
    end
end

@testset "PROF1: startProfiler: the sample period default comes before the refusal, and not for the exact modes" begin
    for how in (LK.PROF_CPU, LK.PROF_WALL)
        ld = _p1ld()
        @test ld.profile.sample_period == 0
        @test _p1refused(() -> LK.startProfiler(ld, how)) == ("startProfiler", "PROF1")
        @test ld.profile.sample_period == LK.DEFAULT_SAMPLE_PERIOD &&
            ld.profile.active == LK.PROF_INACTIVE
        # a period set by '$profile'/4 is kept
        ld = _p1ld()
        ld.profile.sample_period = 1234
        @test _p1refused(() -> LK.startProfiler(ld, how)) == ("startProfiler", "PROF1")
        @test ld.profile.sample_period == 1234
    end
    for how in (LK.PROF_WALL_EXACT, LK.PROF_CPU_EXACT)
        ld = _p1ld()
        @test _p1refused(() -> LK.startProfiler(ld, how)) == ("startProfiler", "PROF1")
        @test ld.profile.sample_period == 0 && ld.profile.active == LK.PROF_INACTIVE
    end
    @test LK.DEFAULT_SAMPLE_PERIOD == 5000
end

@testset "PROF1: activateProfiler is refused by name and leaves the status alone" begin
    for how in (LK.PROF_INACTIVE, _P1_MODES...)
        ld = _p1ld()
        @test _p1refused(() -> LK.activateProfiler(ld, how)) ==
            ("activateProfiler", "PROF1")
        @test ld.profile.active == LK.PROF_INACTIVE && ld.profile.mode == LK.PROF_INACTIVE
    end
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
    # an active profiler is stopped first: here that is the refusal, and nothing is cleared
    ld = _p1ld()
    ld.profile.samples = 9
    ld.profile.active = LK.PROF_CPU
    @test _p1refused(() -> LK.resetProfiler(ld)) == ("stopProfiler", "PROF1")
    @test ld.profile.samples == 9
end
