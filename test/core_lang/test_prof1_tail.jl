# ORIGINAL: pl-prof.c's clocks and interval timer at the pin 18168e629eab (`invariant_tsc`, the clocks, `stopItimer` and the timer
# that ticks `sig_profile`); `sig_profile`'s own rows are in test/core_lang/test_prof1_swipl.jl.
# test/core_lang/test_prof1_tail.jl — KERNEL-ONLY, no swipl differential: these are C internals that no predicate shows, so the
# expected values are hand-written from pl-prof.c. Timing rows assert lower bounds only (a slow, loaded machine must pass).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _p1_ld(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    return LK.PL_local_data{T}(gd)
end

"Busy for `ns` nanoseconds of the monotonic clock."
function _p1_spin(ld, ns::Int)
    t0 = LK.MonotonicTimeNS()
    while LK.MonotonicTimeNS() - t0 < ns
    end
    return nothing
end

@testset "PROF1: invariant_tsc and the clock probes are measured once" begin
    ld = _p1_ld(_TL)
    st = ld.profile.statics
    @test st.tsc_ok == -1 && st.cost < 0.0 && st.per_ns == 0.0 && st.cpu_ok == -1
    tsc = LK.invariant_tsc(ld)
    @test st.tsc_ok == (tsc ? 1 : 0)
    @test LK.invariant_tsc(ld) == tsc
    Sys.ARCH === :x86_64 || @test !tsc

    cost = LK.prof_clock_cost_ns(ld)
    @test cost > 0.0 && st.cost == cost
    @test LK.prof_clock_cost_ns(ld) == cost

    per_ns = LK.prof_clock_per_ns(ld)
    @test per_ns > 0.0 && st.per_ns == per_ns
    @test LK.prof_clock_per_ns(ld) == per_ns

    ok, why = LK.precise_thread_cpu_clock(ld)
    @test st.cpu_ok == (ok ? 1 : 0) && occursin("thread CPU clock", why)
    @test LK.precise_thread_cpu_clock(ld) == (ok, why)
end

@testset "PROF1: the clocks advance" begin
    ld = _p1_ld(_TL)
    LK.invariant_tsc(ld)                    # prof_clock() reads the TSC only once this is known
    mono = LK.MonotonicTimeNS()
    clock = LK.prof_clock(ld)
    cpu = LK.prof_thread_cpu_ns(ld)
    _p1_spin(ld, 2_000_000)
    @test LK.MonotonicTimeNS() - mono >= 2_000_000
    @test LK.prof_clock(ld) > clock
    @test LK.prof_thread_cpu_ns(ld) >= cpu
end

@testset "PROF1: startProfiler arms the timer of its mode and stopItimer deletes it" begin
    for (how, timer) in ((LK.PROF_CPU, 2), (LK.PROF_WALL, 0))
        ld = _p1_ld(_TL)
        st = ld.profile.statics
        @test st.itimer == -1
        @test LK.stopItimer(ld) === nothing             # none armed
        @test st.itimer == -1
        try
            @test LK.startProfiler(ld, how)
            @test st.itimer == timer && st.timerid != C_NULL
            @test LK.stopItimer(ld) === nothing
            @test st.itimer == -1 && st.timerid == C_NULL
            @test LK.stopItimer(ld) === nothing
        finally
            LK.stopProfiler(ld)
        end
        @test ld.profile.active == LK.PROF_INACTIVE
    end
end

@testset "PROF1: _setitimer answers EINVAL for an interval of a whole second" begin
    ld = _p1_ld(_TL)
    @test LK._setitimer(ld, LK.ITIMER_REAL, 1_000_000) == 22
    @test ld.profile.statics.itimer == -1 && ld.profile.statics.timerid == C_NULL
end

@testset "PROF1: the timer's expiries tick the profiler at the next port, not before" begin
    ld = _p1_ld(_TL)
    a = LK.new_call_node!(ld, nothing, LK.PROF_TYPE_DEFAULT)
    ld.profile.current = a
    ld.profile.sample_period = 1000                     # usec
    try
        @test LK.startProfiler(ld, LK.PROF_WALL)
        _p1_spin(ld, 100_000_000)
        @test ld.profile.samples == 0 && ld.profile.ticks == 0
        LK.prof_accounting_begin(ld)
        @test ld.profile.samples >= 1
        @test ld.profile.ticks >= 50_000_000            # the first tick gets the time since the start
        @test ld.profile.ticks == LK.prof_node_at(ld, a).ticks
        @test ld.profile.accounting_ticks == 0 && ld.profile.accounting
        LK.prof_accounting_end(ld)
        @test !ld.profile.accounting
    finally
        LK.stopProfiler(ld)
    end
    @test ld.profile.statics.itimer == -1 && ld.profile.active == LK.PROF_INACTIVE
end

"The `prof_clock()` units per nsec seen over 20 ms of the monotonic clock."
function _p1_rate(ld)
    ns0 = LK.MonotonicTimeNS()
    r0 = LK.prof_clock(ld)
    _p1_spin(ld, 20_000_000)
    ns1 = LK.MonotonicTimeNS()
    r1 = LK.prof_clock(ld)
    return (r1 - r0) / (ns1 - ns0)
end

@testset "PROF1: prof_clock_per_ns is the rate of prof_clock() against the monotonic clock" begin
    ld = _p1_ld(_TL)
    LK.invariant_tsc(ld)                    # prof_clock() reads the TSC only once this is known
    # A preemption between two clock reads spoils one attempt, so one of five has to agree. Where prof_clock() IS the monotonic
    # clock (x86 without an invariant TSC, other CPUs than x86 and ARM64) the rate is 1.0 and a constant 1.0 passes too.
    @test any(1:5) do _
        ld.profile.statics.per_ns = 0.0                 # measure again
        per_ns = LK.prof_clock_per_ns(ld)
        isapprox(per_ns, _p1_rate(ld); rtol=0.25)
    end
end

@testset "PROF1: a clock that went backwards charges nothing (pl-prof.c: dcpu < 0, delta < 0)" begin
    ld = _p1_ld(_TL)
    c = ld.profile.clock
    saved = c.win_cpu
    try
        c.win_cpu = LK.prof_thread_cpu_ns(ld) + 10^12
        ld.profile.ticks = 1000
        LK.prof_close_window(ld, LK.prof_clock(ld), nothing, 0)
        @test ld.profile.ticks == 1000
    finally
        c.win_cpu = saved
    end
    saved = c.last
    try
        c.last = LK.prof_clock(ld) + 10^15
        c.raw = 1000
        LK.prof_charge(ld, 0, false)
        @test c.raw == 1000
    finally
        c.last = saved
        c.raw = 0
    end
end

@testset "PROF1: a cputime_exact accounting charge is added to the window's accounting" begin
    ld = _p1_ld(_TL)
    c = ld.profile.clock
    saved = (ld.profile.active, c.win_length, c.last)
    try
        ld.profile.active = LK.PROF_CPU_EXACT
        c.win_length = typemax(Int)                     # the window stays open
        c.last = LK.prof_clock(ld) - 1000
        LK.prof_charge(ld, 0, true)
        @test c.win_accounting >= 1000
    finally
        ld.profile.active, c.win_length, c.last = saved
        c.win_accounting = 0
    end
end

_p1_ctx(::Type{T}) where {T} = LK.foreign_context{T}(LK.FRG_FIRST_CALL, UInt(0), nothing)

"`'\$prof_exact_ok'(Clock)`: does it succeed?"
function _p1_exact_ok(ld::LK.PL_local_data{T}, clock::Symbol) where {T}
    t = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_atom(ld, t, LK.mk_sym(T, clock))
    return LK.pl_prof_exact_ok1_va(ld, t, 1, _p1_ctx(T)) == LK.FTRUE
end

@testset "PROF1: the measured statics are what the predicates of the clocks answer from" begin
    ld = _p1_ld(_TL)
    st = ld.profile.statics
    saved = (st.tsc_ok, st.cpu_ok, st.cost)
    try
        st.cost = 100.0                                 # above PROF_EXACT_MAX_CLOCK_NS (40.0)
        @test LK.prof_clock_cost_ns(ld) == 100.0
        st.cpu_ok = 1
        @test !_p1_exact_ok(ld, :wall)
        @test !_p1_exact_ok(ld, :cpu)
        st.cost = 1.0
        @test _p1_exact_ok(ld, :wall)
        @test _p1_exact_ok(ld, :cpu)
        st.cpu_ok = 0                                   # no precise thread CPU clock
        @test !_p1_exact_ok(ld, :cpu)
        @test _p1_exact_ok(ld, :wall)
        st.tsc_ok = 0
        @test !LK.invariant_tsc(ld)
    finally
        st.tsc_ok, st.cpu_ok, st.cost = saved
    end
end

"`profiler(_, How)`: does it succeed?"
function _p1_profiler(ld::LK.PL_local_data{T}, how::Symbol) where {T}
    t = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_atom(ld, t + 1, LK.mk_sym(T, how))
    return LK.pl_profiler2_va(ld, t, 2, _p1_ctx(T)) == LK.FTRUE
end

@testset "PROF1: profiler/2 with the mode it has succeeds and changes nothing" begin
    ld = _p1_ld(_TL)
    try
        @test _p1_profiler(ld, :cputime)
        @test _p1_profiler(ld, :cputime)                # the two atoms compare equal
        # `true` names the same mode by another atom (pl-prof.c `val == LD->profile.active`); starting again would be refused
        @test _p1_profiler(ld, Symbol("true"))
        @test ld.profile.active == LK.PROF_CPU
    finally
        LK.stopProfiler(ld)
    end
end

@testset "PROF1: '\$prof_statistics'/9 answers the walltime mode of the last profile" begin
    ld = _p1_ld(_TL)
    try
        @test _p1_profiler(ld, :walltime)
    finally
        LK.stopProfiler(ld)
    end
    t = LK.PL_new_term_refs(ld, 9)
    @test LK.pl_prof_statistics9_va(ld, t, 9, _p1_ctx(_TL)) == LK.FTRUE
    mode = something(LK.PL_get_atom(ld, t + 7))
    @test LK.sym_key(mode) == LK.sym_key(LK.mk_sym(_TL, :walltime))
end
