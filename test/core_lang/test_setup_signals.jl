# ORIGINAL: the unit test of the pl-setup.c ports of LEFT-ROWS4 (src/pl-setup.jl); swipl's `pl_signal_handler`, `resetSignals`,
# `initPrologStacks` and `no_local_ld` are not callable from Prolog, so the expected values are the C text's own (read at the pin
# 18168e62): the pending word, the stacks of a fresh engine, the module table.
# test/core_lang/test_setup_signals.jl — pl_signal_handler!, resetSignals!, no_local_ld, initPrologStacks!, get_module_setup. NOT RUN when written (edit-only lane, nothing compiled).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _S = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_snew() = (gd=LK.PL_global_data{_S}(); (gd, LK.PL_local_data{_S}(gd)))

# A collection raises SIG_TUNE_GC pending when it took more than 20% of the CPU time of its window (pl-gc.c gc_stat_end:
# `if ( gc_percentage(this) > 0.2 ) PL_raise(SIG_TUNE_GC)`, a TIMING outcome: a tiny collection may or may not). "Nothing pending"
# therefore means: no signal pending but possibly SIG_TUNE_GC, and the alert word follows the pending word exactly.
const _TUNE_BIT = UInt64(1) << (LK.SIG_TUNE_GC - LK.MINSIGNAL)
_quiet(ld) =
    ((@atomic ld.gc.sig_pending) & ~_TUNE_BIT) == 0 &&
    LK.is_signalled(ld) == ((@atomic ld.gc.sig_pending) != 0)

@testset "pl-setup.c: pl_signal_handler! raises a PLSIG_SYNC signal pending, the sync path serves it" begin
    gd, ld = _snew()
    c0 = Int(ld.gc.stats.totals.collections)
    @test (@atomic ld.gc.sig_pending) == 0
    for sig in (LK.SIG_GC, LK.SIG_TUNE_GC)
        @test (gd.signals_handlers[LK.SIGNAL_INDEX(sig)].flags & LK.PLSIG_SYNC) != 0   # the table of initSignals!
        cl = Int(ld.gc.stats.totals.collections)                    # SIG_GC's pass below has collected once when SIG_TUNE_GC comes
        LK.pl_signal_handler!(gd, ld, sig)                          # dispatch_signal(sig, false): sync flag, not sync
        @test LK.pendingGcSignal(ld, sig)                           # raised, not run
        @test ((@atomic ld.alerted) & LK.ALERT_SIGNAL) != 0 && LK.is_signalled(ld)
        @test Int(ld.gc.stats.totals.collections) == cl             # no collection at the signal
        @test LK.handleSignals(ld) >= 1                             # the sync path runs the handler
        @test _quiet(ld)
    end
    @test Int(ld.gc.stats.totals.collections) == c0 + 1             # SIG_GC's handler collected once (SIG_TUNE_GC's is a no-op here)

    # without PLSIG_SYNC the handler runs at once and nothing stays pending; dispatch_signal blocks the collector around an asynchronous
    # handler (`if ( !sync ) blockGC(0)`), so SIG_GC's collects nothing
    sh = gd.signals_handlers[LK.SIGNAL_INDEX(LK.SIG_GC)]
    saved = sh.flags
    try
        sh.flags = saved & ~LK.PLSIG_SYNC
        LK.pl_signal_handler!(gd, ld, LK.SIG_GC)
        @test _quiet(ld) && !LK.pendingGcSignal(ld, LK.SIG_GC)
        @test Int(ld.gc.stats.totals.collections) == c0 + 1
        @test ld.gc.status.blocked == 0 && ld.shift_status.blocked == 0     # unblockGC(0)
    finally
        sh.flags = saved
    end

    # the same for SIG_TUNE_GC (LEFTROWS4 mutant LR4-H6: the handler is looked up by the signal's OWN table entry): without PLSIG_SYNC its
    # handler (a no-op here) runs at once, so nothing is raised; were the table of SIG_GC (which has PLSIG_SYNC) read, it would stay pending
    shT = gd.signals_handlers[LK.SIGNAL_INDEX(LK.SIG_TUNE_GC)]
    savedT = shT.flags
    try
        shT.flags = savedT & ~LK.PLSIG_SYNC
        LK.handleSignals(ld)                                        # serve a SIG_TUNE_GC a collection above left pending (timing)
        LK.pl_signal_handler!(gd, ld, LK.SIG_TUNE_GC)
        @test !LK.pendingGcSignal(ld, LK.SIG_TUNE_GC)               # run at once, not raised
        @test _quiet(ld)                                            # (a TUNE_GC bit left by SIG_GC's collections is not this signal's: drained first)
    finally
        shT.flags = savedT
    end

    # a handler of SIGH_INTERRUPT (PL_interrupt) runs at once even with PLSIG_SYNC: `sh->handler != PL_interrupt` of dispatch_signal
    # (LEFTROWS4 mutant LR4-H5); the C text's condition is `ison(sh, PLSIG_SYNC) && !sync && sh->handler != PL_interrupt`
    savedH = sh.handler
    try
        @test (sh.flags & LK.PLSIG_SYNC) != 0
        sh.handler = LK.SIGH_INTERRUPT
        ld.thread_exit_requested = 1                                # interruptHandler returns before it reads a key
        LK.pl_signal_handler!(gd, ld, LK.SIG_GC)
        @test _quiet(ld) && !LK.pendingGcSignal(ld, LK.SIG_GC)
        @test Int(ld.gc.stats.totals.collections) == c0 + 1             # PL_interrupt ran, not the collector
    finally
        ld.thread_exit_requested = 0
        sh.handler = savedH
    end

    # a signal without a handler: nothing happens, nothing raised
    @test LK.pl_signal_handler!(gd, ld, LK.SIG_PROLOG_OFFSET + 20) === nothing
    @test ld.exception_term == 0
    @test _quiet(ld)
end

@testset "pl-setup.c: resetSignals! forgets the pending signals" begin
    gd, ld = _snew()
    c0 = Int(ld.gc.stats.totals.collections)
    LK.raiseSignal(ld, LK.SIG_GC)
    LK.raiseSignal(ld, LK.SIG_TUNE_GC)
    @test (@atomic ld.gc.sig_pending) != 0 && LK.is_signalled(ld)
    ld.signal_current = 10
    @test LK.resetSignals!(ld) === nothing
    @test ld.signal_current == 0                                    # LD->signal.current = 0
    @test (@atomic ld.gc.sig_pending) == 0 && !LK.is_signalled(ld)
    @test !LK.pendingGcSignal(ld, LK.SIG_GC) && !LK.pendingGcSignal(ld, LK.SIG_TUNE_GC)
    @test LK.handleSignals(ld) == 0                                 # nothing to serve: no handler runs
    @test Int(ld.gc.stats.totals.collections) == c0
    @test LK.resetSignals!(ld) === nothing && (@atomic ld.gc.sig_pending) == 0   # idempotent on a clean engine
end

@testset "pl-setup.c: no_local_ld answers no engine" begin
    @test LK.no_local_ld() === nothing
end

@testset "pl-setup.c: initPrologStacks! gives the engine fresh empty stacks and the limit" begin
    gd, fresh = _snew()                                             # the constructor ran allocStacks! and emptyStacks!
    base = (
        fresh.gTop, fresh.lTop, fresh.exception_bin, fresh.attvar_head, fresh.fli_context,
        fresh.local_spare, fresh.trail_size, length(fresh.trail), fresh.environment_frame
    )
    ld = LK.PL_local_data{_S}(gd)
    LK.allocGlobalCells!(ld, 4)                                     # leave it dirty: cells, term references, a limit
    LK.PL_new_term_ref(ld)
    LK.PL_new_term_ref(ld)
    ld.stacks_limit = 5
    @test LK.initPrologStacks!(ld, 1 << 24)
    @test ld.stacks_limit == (1 << 24) ÷ 8                          # LD->stacks.limit = limit, in positions
    got = (
        ld.gTop, ld.lTop, ld.exception_bin, ld.attvar_head, ld.fli_context,
        ld.local_spare, ld.trail_size, length(ld.trail), ld.environment_frame
    )
    @test got == base                                               # allocStacks! then emptyStacks!: the fresh engine's state
    @test ld.exception_term == 0 && ld.query == 0
    @test ld.local_spare == LK.LOCAL_SPARE && ld.global_spare == LK.GLOBAL_SPARE &&
        ld.trail_spare == LK.TRAIL_SPARE

    # the engine is usable afterwards: a term reference is the first one past the base frame's
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_variable(ld, t)
    @test LK.PL_is_variable(ld, t)
end

@testset "pl-setup.c: get_module_setup (the static get_module of \$on_signal/4)" begin
    gd, ld = _snew()
    name = lk_sym(_S, :lk_setup_signal_mod)
    @test LK.isCurrentModule(gd.modules, name) === nothing
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_atom(ld, t, name)
    m = LK.get_module_setup(gd, ld, t)                              # PL_new_module(a): created when there is none
    @test m !== nothing
    @test LK.isCurrentModule(gd.modules, name) === m
    @test LK.get_module_setup(gd, ld, t) === m                      # a second call finds the same module
    @test LK.get_module_setup(gd, ld, t) === LK.lookupModule(gd, name)
    @test ld.exception_term == 0

    # not an atom: nothing, type_error(atom, 1) raised
    t2 = LK.PL_new_term_ref(ld)
    @test LK.PL_put_int64(ld, t2, 1)
    @test LK.get_module_setup(gd, ld, t2) === nothing
    @test ld.exception_term != 0
end
