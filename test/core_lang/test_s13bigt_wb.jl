# ORIGINAL: S13PKGC — white-box rows of two kernel commits whose steps wrote no rows of their own:
#   * 77c3148da, the flag gc_code and module GC (step S13BIG4): PL_context(), PL_strip_module_flags() and PL_register_foreign() pin the context
#     module they give to foreign code, so `gc_code` = `module` cannot collect it and give its index to another module;
#   * 25ebf765d (step S13BIG3): the walk over the engines records nothing for a thread that is exiting.
# The expected values are read from the C (pl-fli.c pinnedContextModule(), pl-gc.c markPredicatesInEnvironments()): swipl shows neither flag, and
# `current_module/1` after a collection answers the same for a pinned and an unpinned module that the running clause names (asked: 11.1.0).
# NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — module GC and the marking of clause GC: src/pl-fli.jl, src/pl-modul.jl, src/pl-gc.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _BT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"""
Call the system predicate `name` with the arguments `args` (texts) in the context module `mname`, which is made and then
unpinned: the answer of the call, and whether the call pinned the module.
"""
function _bt_pins(name::String, args::Vector{String}, mname::Symbol)::Tuple{Bool, Bool}
    gd = LK.PL_global_data{_BT}()
    ld = LK.PL_local_data{_BT}(gd)
    ld.GD = gd
    m = LK.lookupModule(gd, lk_sym(_BT, mname))
    proc = LK.isCurrentProcedure(
        LK.sym_key(lk_sym(_BT, Symbol(name))), length(args), LK.MODULE_system(gd)
    )
    fid = LK.PL_open_foreign_frame(ld)
    h = LK.PL_new_term_refs(ld, length(args))
    for (i, a) in enumerate(args)
        b = Vector{UInt8}(a)
        LK.PL_put_term_from_chars(ld, h + i - 1, UInt32(LK.REP_UTF8), length(b), b) ||
            error("no term: $a")
    end
    @atomic m.gc_flags &= ~LK.MG_PINNED
    rc = LK.PL_call_predicate(gd, ld, m, LK.PL_Q_CATCH_EXCEPTION, proc, h)
    pinned = (@atomic m.gc_flags) & LK.MG_PINNED != 0
    LK.PL_discard_foreign_frame(ld, fid)
    return (rc, pinned)
end

@testset "foreign code pins the context module it is given" begin
    # the control: context_module/1 reads the frame's module and keeps nothing
    @test _bt_pins("context_module", ["_"], :bt_m1) == (true, false)
    # PL_context() in thread_create/3; the CPU does not exist, so the thread is not started and cannot pin the module itself
    @test _bt_pins("thread_create", ["true", "_", "[affinity([100000])]"], :bt_m2) ==
        (false, true)
    # PL_strip_module_flags() with SM_NOCREATE, a head without a module
    @test _bt_pins("\$c_current_predicate", ["_", "bt_nosuch(_)"], :bt_m3) == (false, true)
    # the module an install function works in: pinned before the extension is looked up
    @test _bt_pins("\$activate_static_extension", ["bt_nosuch"], :bt_m4) == (false, true)
end

@testset "an exiting thread's generation is not recorded" begin
    gd = LK.PL_global_data{_BT}()
    ld = LK.PL_local_data{_BT}(gd)
    ld.GD = gd
    ld.transaction.gen_start = 5
    ld.transaction.generation = LK.GEN_TRANSACTION_BASE + 9
    magic = @atomic ld.magic
    starts = LK.gen_t[]
    @atomic ld.magic = UInt64(0)
    LK.markPredicatesInEnvironments!(ld, gd, starts)
    @test isempty(starts)
    # not vacuous: the same engine while its thread runs
    @atomic ld.magic = LK.LD_MAGIC
    LK.markPredicatesInEnvironments!(ld, gd, starts)
    @test starts == [LK.GEN_TRANSACTION_BASE + 9]
    @atomic ld.magic = magic
    ld.transaction.gen_start = 0
    ld.transaction.generation = 0
end
