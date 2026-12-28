# ORIGINAL: LK-ONLY — the debug topic MSG_GC_GEN_VERIFY switches the checks of the generational collector on (pl-gc.c
# `gen_verify_enabled`, swipl-devel af9e2e7e src/pl-gc.c:4795), white box (audit D-1699 item 5). swipl has the topic in a debug
# build only, so there is nothing to ask it.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-gcdriver.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _GV = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"An engine with a foreign frame and one old cell; `sysError` records its exit status in `gd.halt_exited` and ends nothing."
function _gv_engine()
    gd = LK.PL_global_data{_GV}()
    ld = LK.PL_local_data{_GV}(gd)
    ld.GD = gd
    gd.halt_exit = false
    gd.vsysError_active = 1                     # pl-init.c:2245: a system error while one is reported only ends the process
    LK.ensureGlobalSpace(ld, 256)
    LK.PL_open_foreign_frame(ld)
    ld.mark_bar = 0
    return gd, ld
end

"The word of a new compound `g/1` with an unbound argument."
function _gv_new(ld)
    f = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, LK.mk_sym(_GV, :g)), 1)
    return LK.consPtr(LK._alloc_compound!(ld, f, 1), LK.TAG_COMPOUND | LK.STG_GLOBAL)
end

"An old cell that refers to a new compound, stored by hand (no barrier) or through `gen_assign`; answers the cell."
function _gv_old_to_young!(ld; barrier::Bool)
    p = LK.valPtr(_gv_new(ld)) + 1
    LK.gen_forget(ld)
    ld.gen_bar = ld.gTop
    w = _gv_new(ld)
    barrier ? LK.gen_assign(ld, p, w) : (ld.gstack[p] = w)
    return p
end

"Run `gen_roots_to_term_refs` of a minor collection and undo it; the exit statuses recorded."
function _gv_roots(gd, ld)
    LK.gen_young_base!(ld, ld.gen_bar)
    fid = LK.gen_roots_to_term_refs(ld)
    fid == 0 || LK.PL_close_foreign_frame(ld, fid)
    LK.gen_young_base!(ld, 0)
    empty!(ld.gc.gen_roots)
    return copy(gd.halt_exited)
end

@testset "without the topic nothing is checked, as before" begin
    gd, ld = _gv_engine()
    @test !LK.gen_verify_enabled(ld)
    p = _gv_old_to_young!(ld; barrier=false)
    @test _gv_roots(gd, ld) == Int[]
    ld.gstack[p] |= LK.MARK_MASK
    @test _gv_roots(gd, ld) == Int[]
end

@testset "the topic switches the check of the barrier on and off" begin
    gd, ld = _gv_engine()
    _gv_old_to_young!(ld; barrier=false)
    @test LK.PL_prolog_debug(gd, "MSG_GC_GEN_VERIFY")
    @test LK.gen_verify_enabled(ld)
    @test _gv_roots(gd, ld) == [134]            # one missing old-to-young pointer
    @test LK.PL_prolog_nodebug(gd, "MSG_GC_GEN_VERIFY")
    @test !LK.gen_verify_enabled(ld)
    empty!(gd.halt_exited)
    @test _gv_roots(gd, ld) == Int[]
end

@testset "with the topic on, a complete barrier reports nothing and a mark bit is reported" begin
    gd, ld = _gv_engine()
    LK.PL_prolog_debug(gd, "MSG_GC_GEN_VERIFY")
    p = _gv_old_to_young!(ld; barrier=true)
    @test _gv_roots(gd, ld) == Int[]
    ld.gstack[p] |= LK.MARK_MASK                # found at the start, before the major collection's early return too
    LK.gen_young_base!(ld, 0)
    @test LK.gen_roots_to_term_refs(ld) == 0
    @test gd.halt_exited == [134]
end

@testset "an engine with no database has no topic" begin
    _, ld = _gv_engine()
    ld.GD = nothing
    @test !LK.gen_verify_enabled(ld)
end
