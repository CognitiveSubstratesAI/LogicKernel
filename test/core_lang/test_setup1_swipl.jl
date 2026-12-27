# ORIGINAL: SETUP1's gate: `initPrologLocalData!`, `alert_handler` and `freePrologLocalData!` of pl-setup.c (src/pl-setup.jl), swipl-devel 18168e629eab.
# test/core_lang/test_setup1_swipl.jl — the three functions, each against the C at the pin.
#   * EXPECTED VALUES: none of the three is reachable from a predicate (swipl 10.1.20 cannot be asked: they are C-only or static), so every value is derived from
#     the C at the pin (src/pl-setup.c: initPrologLocalData 189-212, alert_handler 877-889, freePrologLocalData 1770-1838) and from the constants it names
#     (src/pl-incl.h DEPTH_NO_LIMIT, INFERENCE_NO_LIMIT, GEN_INFINITE; src/SWI-Prolog.h PL_WRT_ATTVAR_IGNORE).
#   * `freePrologLocalData!` is read through the three effects of its calls that have an owner here: the coverage count (`free_coverage_data`), the scheduled undo
#     goals (`free_undo_data`) and the reset hooks (`cleanAbortHooks`).
# UNVERIFIED on the kernel: gate decides (nothing was run when this file was written).
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
const _S1 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A database and a local data of it."
function _s1_dbs()
    gd = LK.PL_global_data{_S1}()
    ld = LK.PL_local_data{_S1}(gd)
    return gd, ld
end

"The handler records of a new database, all empty."
_s1_handlers() = [LK.sig_handler{_S1}() for _ in 1:LK.NUM_SIGNALS]

@testset "initPrologLocalData!: the start-up values (pl-setup.c:189-212)" begin
    gd, ld = _s1_dbs()
    # every field away from its start-up value
    ld.depth_info_limit = 7
    ld.inference_limit_limit = 9
    ld.break_level = 3
    ld.prolog_flag_write_attributes = 0
    ld.transaction.gen_base = 5
    @test LK.initPrologLocalData!(ld) === nothing
    @test ld.depth_info_limit == LK.DEPTH_NO_LIMIT              # LD->depth_info.limit = DEPTH_NO_LIMIT
    @test ld.inference_limit_limit == LK.INFERENCE_NO_LIMIT     # LD->inference_limit.limit = INFERENCE_NO_LIMIT
    @test ld.break_level == -1                                  # LD->break_level = -1
    @test ld.prolog_flag_write_attributes == LK.PL_WRT_ATTVAR_IGNORE   # LD->prolog_flag.write_attributes
    @test ld.transaction.gen_base == LK.GEN_INFINITE            # LD->transaction.gen_base = GEN_INFINITE
    # the values themselves, from the C headers
    @test LK.PL_WRT_ATTVAR_IGNORE == 0x040
    @test LK.DEPTH_NO_LIMIT == typemax(UInt)
    @test LK.INFERENCE_NO_LIMIT == typemax(Int)
    @test LK.GEN_INFINITE == typemax(LK.gen_t)
end

@testset "initPrologLocalData!: updateAlerted(LD) is the last call" begin
    gd, ld = _s1_dbs()
    # the limit bits of `alerted` are recomputed from the (reset) limits, so a stale bit goes
    @atomic ld.alerted = LK.ALERT_DEPTHLIMIT | LK.ALERT_INFERENCELIMIT
    LK.initPrologLocalData!(ld)
    @test ((@atomic ld.alerted) & (LK.ALERT_DEPTHLIMIT | LK.ALERT_INFERENCELIMIT)) == 0
    # a signal that is pending stays visible: the bit is rebuilt, not cleared
    @atomic ld.gc.sig_pending = UInt64(1)
    @atomic ld.alerted = Int32(0)
    LK.initPrologLocalData!(ld)
    @test ((@atomic ld.alerted) & LK.ALERT_SIGNAL) != 0
    # the order: the limits are written before `updateAlerted` reads them
    ld.depth_info_limit = 11
    @atomic ld.gc.sig_pending = UInt64(0)
    LK.initPrologLocalData!(ld)
    @test ((@atomic ld.alerted) & LK.ALERT_DEPTHLIMIT) == 0
    @test ((@atomic ld.alerted) & LK.ALERT_SIGNAL) == 0
end

@testset "alert_handler: the saved handler token (pl-setup.c:877-889)" begin
    h = _s1_handlers()
    # no saved handler: `sh->saved_handler` is NULL, nothing is called
    @test LK.alert_handler(h, 12) == LK.SIGH_NONE
    # one saved: answered, the record of the signal asked about and no other
    h[LK.SIGNAL_INDEX(12)].saved_handler = LK.SIGH_HUP
    h[LK.SIGNAL_INDEX(10)].saved_handler = LK.SIGH_TERMINATE
    @test LK.alert_handler(h, 12) == LK.SIGH_HUP
    @test LK.alert_handler(h, 10) == LK.SIGH_TERMINATE
    @test LK.alert_handler(h, 13) == LK.SIGH_NONE
    # the handler token of the record is not the saved one: the alert handler's own token is never answered
    h[LK.SIGNAL_INDEX(12)].handler = LK.SIGH_ALERT
    @test LK.alert_handler(h, 12) == LK.SIGH_HUP
    h[LK.SIGNAL_INDEX(12)].saved_handler = LK.SIGH_NONE
    @test LK.alert_handler(h, 12) == LK.SIGH_NONE
end

@testset "alert_handler: the records initSignals! builds" begin
    h = LK.initSignals!(_S1)
    # `prepareSignal` found no OS handler before ours: `saved_handler` stays 0 for the alert signal (SIGUSR2, 12)
    @test h[LK.SIGNAL_INDEX(12)].handler == LK.SIGH_ALERT
    @test LK.alert_handler(h, 12) == LK.SIGH_NONE
    # and the answer is read from the table's own record
    h[LK.SIGNAL_INDEX(12)].saved_handler = LK.SIGH_INTERRUPT
    @test LK.alert_handler(h, 12) == LK.SIGH_INTERRUPT
end

@testset "freePrologLocalData!: coverage, undo goals, reset hooks (pl-setup.c:1770-1838)" begin
    gd, ld = _s1_dbs()
    ld.coverage.active = 2
    push!(ld.undo_scheduled, UInt64(11))
    push!(ld.undo_scheduled, UInt64(12))
    LK.PL_abort_hook(ld, () -> nothing)
    LK.PL_abort_hook(ld, () -> nothing)
    @test length(ld.fli_unwind_hooks) == 2                      # non-vacuity
    serr = LK.Suser_error(ld)
    refs = serr.references[]
    @test LK.freePrologLocalData!(ld) === nothing
    @test serr.references[] == refs - 1                           # unreferenceStandardStreams(ld)
    @test ld.coverage.active == 0                               # free_coverage_data(ld)
    @test ld.coverage.data === nothing
    @test isempty(ld.undo_scheduled)                            # free_undo_data(ld)
    @test isempty(ld.fli_unwind_hooks)                          # cleanAbortHooks(ld)
    # upstream's order, pinned: `free_coverage_data` recomputes `alerted` (updateAlerted) while the undo goals are still scheduled, `free_undo_data` comes
    # after it and does not recompute: ALERT_UNDO is still set (the value follows from the C order, pl-setup.c:1773-1810 against pl-coverage.c)
    @test ((@atomic ld.alerted) & LK.ALERT_UNDO) != 0
    # a second call finds nothing to release and does no harm
    @test LK.freePrologLocalData!(ld) === nothing
    @test ld.coverage.active == 0
    @test isempty(ld.undo_scheduled)
    @test isempty(ld.fli_unwind_hooks)
end

@testset "freePrologLocalData!: one local data's state, not another's" begin
    gd, ld = _s1_dbs()
    ld2 = LK.PL_local_data{_S1}(gd)
    hook1() = nothing
    hook2() = nothing
    LK.PL_abort_hook(ld, hook1)
    LK.PL_abort_hook(ld2, hook2)
    push!(ld2.undo_scheduled, UInt64(21))
    ld2.coverage.active = 1
    LK.freePrologLocalData!(ld)
    @test isempty(ld.fli_unwind_hooks)
    @test ld2.fli_unwind_hooks == [hook2]
    @test ld2.undo_scheduled == [UInt64(21)]
    @test ld2.coverage.active == 1
end
