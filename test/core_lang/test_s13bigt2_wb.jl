# ORIGINAL: LK-ONLY — the rows owed for upstream's generational collector (25ebf765d, S13BIG3), white box (S13BIGT2).
# test/core_lang/test_s13bigt2_wb.jl
# A minor collection over a foreign frame's mark, a trailed assignment into an old cell, the nb_ variables, the attvar chain; its
# statistics and trace event, the major collection forced after it, and the remembered set of freed stacks. The expected values are
# read from the C at swipl-devel af9e2e7e (the lines are named at each testset); no swipl goal shows these internals.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-gcdriver.jl, src/pl-gcwalk.jl, src/pl-gcmark.jl, src/pl-gctrail.jl, src/pl-setup.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _B2 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"An engine without a program, with a foreign frame for term references, whose bindings are not trailed (no choice point)."
function _b2_engine()
    gd = LK.PL_global_data{_B2}()
    ld = LK.PL_local_data{_B2}(gd)
    ld.GD = gd
    LK.ensureGlobalSpace(ld, 256)
    LK.PL_open_foreign_frame(ld)
    ld.mark_bar = 0
    return ld
end

_b2_atom(ld, name) = LK._atom_word!(ld, LK.mk_sym(_B2, name))
_b2_functor(ld, name, n) = LK.lookupFunctorDef(ld.functors, _b2_atom(ld, name), n)

"The word of a new compound `name/n` with unbound arguments."
function _b2_new(ld, name=:g, n=1)
    p = LK._alloc_compound!(ld, _b2_functor(ld, name, n), n)
    return LK.consPtr(p, LK.TAG_COMPOUND | LK.STG_GLOBAL)
end

"An engine that collects by generations, and a term reference to an old `f/n`."
function _b2_old(n)
    ld = _b2_engine()
    LK.setPrologFlagMask!(ld, LK.PLFLAG_GC_GENERATIONAL)
    t = LK.PL_new_term_ref(ld)
    ld.slots[t + 1] = _b2_new(ld, :f, n)
    LK.garbageCollect(ld, Int(LK.GC_USER))              # a major one
    ld.mark_bar = 0
    return ld, t, LK.valPtr(ld.slots[t + 1])
end

_b2_minor(ld) = LK.garbageCollect(ld, Int(LK.GC_GLOBAL_OVERFLOW))

# early_reset_vars, pl-gc.c:1688: `!is_marked(tard) && !isOldCell(tard)` -- an old cell is never reset early. Undo, pl-wam.c:1671:
# `if ( LD->gen_bar > ngtop ) LD->gen_bar = ngtop`.
@testset "a foreign frame's mark over a minor collection: the binding of an old cell stays" begin
    ld, t, a = _b2_old(1)
    top = ld.gTop
    fid = LK.PL_open_foreign_frame(ld)
    LK.allocGlobalCells!(ld, 20)                        # garbage
    w = _b2_new(ld)
    ld.gstack[LK.valPtr(w) + 1] = LK.consInt(42)
    LK._bind_const!(ld, a + 1, w)                       # older than the frame's mark: trailed
    _b2_minor(ld)
    @test ld.gc.minor_count == 1 && LK.valPtr(ld.slots[t + 1]) == a
    w1 = ld.gstack[a + 1]
    @test w1 != LK.word(0)                              # not reset: the frame may be closed, not discarded
    n = LK.valPtr(w1)
    @test n > top && ld.gstack[n + 1] == LK.consInt(42)
    @test ld.gen_bar == ld.gTop > top
    LK.PL_discard_foreign_frame(ld, fid)
    @test ld.gstack[a + 1] == LK.word(0)                # unbound again
    @test ld.gTop == top && ld.gen_bar == top
end

# early_reset_vars, pl-gc.c:1620: a trailed assignment whose cell is `is_marked(tard) || isOldCell(tard)` keeps its new value and
# its saved one; otherwise the saved value is written back at once (and the entries are dropped).
@testset "a trailed assignment into an old cell over a minor collection" begin
    ld, _, a = _b2_old(1)
    nil = ld.atom_nil_w
    ld.gstack[a + 1] = nil                              # an atom: no barrier needed
    fid = LK.PL_open_foreign_frame(ld)
    LK.TrailAssignment!(ld, a + 1)
    LK.allocGlobalCells!(ld, 20)
    w = _b2_new(ld)
    ld.gstack[LK.valPtr(w) + 1] = LK.consInt(7)
    ld.gstack[a + 1] = w
    _b2_minor(ld)
    @test ld.gc.minor_count == 1
    w1 = ld.gstack[a + 1]
    @test w1 != nil
    @test ld.gstack[LK.valPtr(w1) + 1] == LK.consInt(7)
    LK.PL_discard_foreign_frame(ld, fid)
    @test ld.gstack[a + 1] == nil
end

# gvars_to_term_refs, pl-gc.c:1149: `if ( isGlobalRef(w) )  /* minor GC: only the young ones */`; both values count for `found`.
@testset "gvars_to_term_refs: an old value and a young one" begin
    ld = _b2_engine()
    old = _b2_new(ld)
    LK.gen_forget(ld)
    ld.gen_bar = ld.gTop
    young = _b2_new(ld, :h)
    young2 = _b2_new(ld, :i)
    ka, kb = _b2_atom(ld, :s13bigt2_a), _b2_atom(ld, :s13bigt2_b)
    ld.gvar_nb_vars[ka] = old
    ld.gvar_nb_vars[kb] = young
    ld.gvar_grefs = 2
    LK.gen_young_base!(ld, ld.gen_bar)
    fid, sb = LK.gvars_to_term_refs(ld)
    f = ld.fliframes[LK.fliFrameOfFid(ld, fid)]
    @test sb == 0 && f.size == 1
    s = LK._gc_fli_slot(f, 0)
    @test ld.slots[s] == young
    ld.slots[s] = young2                                # as if it had moved
    LK.term_refs_to_gvars(ld, fid, sb)
    LK.gen_young_base!(ld, 0)
    @test ld.gvar_nb_vars[ka] == old && ld.gvar_nb_vars[kb] == young2
    empty!(ld.gvar_nb_vars)
    ld.gvar_grefs = 0
end

# clean_attvar_chain, pl-gc.c:2997: `for(p = LD->attvar.attvars; p && p >= LD->gc.young_base; p = next)`.
@testset "clean_attvar_chain: a minor collection leaves the old part of the chain alone" begin
    for minor in (true, false)
        ld = _b2_engine()
        name = _b2_atom(ld, :s13bigt2)
        attvar_on(w) = begin
            a = LK.valPtr(w) + 1
            c = LK.allocGlobalCells!(ld, 1)
            ld.gstack[c] = LK.consInt(1)
            LK.put_new_attvar(ld, a, name, LK._deref_loc(ld, c))
            return LK.unRef(ld.gstack[a])               # the attvar cell; its link cell is one below
        end
        old = attvar_on(_b2_new(ld))
        LK.gen_forget(ld)
        ld.gen_bar = ld.gTop
        young = attvar_on(_b2_new(ld))
        @test LK.isAttVar(ld.gstack[old]) && LK.isAttVar(ld.gstack[young])
        @test ld.attvar_attvars == young - 1
        ld.gstack[old] = LK.consInt(0)                  # both are dead
        ld.gstack[young] = LK.consInt(0)
        LK.gen_young_base!(ld, minor ? ld.gen_bar : 0)
        removed = LK.clean_attvar_chain(ld)
        LK.gen_young_base!(ld, 0)
        @test (minor, removed, ld.attvar_attvars) ==
            (minor, minor ? 1 : 2, minor ? old - 1 : 0)
    end
end

# gc_stat_end, pl-gc.c:610: `if ( minor ) stats->totals.minor_collections++;` -- garbageCollect, pl-gc.c:5164: the event of a
# verbose collection is `minor ? GC_TRACE_MINOR_GC : GC_TRACE_GC`.
@testset "a minor collection is counted and traced as one" begin
    ld, _, _ = _b2_old(1)
    totals() = (ld.gc.stats.totals.collections, ld.gc.stats.totals.minor_collections)
    c0, m0 = totals()
    @test m0 == 0
    LK.setPrologFlagMask!(ld, LK.PLFLAG_TRACE_GC)
    empty!(ld.gc.trace.events)
    _b2_minor(ld)
    @test totals() == (c0 + 1, 1)
    LK.garbageCollect(ld, Int(LK.GC_USER))              # a major one
    @test totals() == (c0 + 2, 1)
    @test [ev.type for ev in ld.gc.trace.events] == [LK.GC_TRACE_MINOR_GC, LK.GC_TRACE_GC]
end

# garbageCollect, pl-gc.c:5176-5181: a minor collection that started above `major_live + major_live/4` and leaves a stack tight
# sets `force_major` and collects again; gen_minor_gc (pl-gc.c:4667) takes the flag down.
@testset "the major collection forced after a minor one that freed too little: tight=$tight" for tight in
                                                                                                 (
    true, false
)
    ld, t, a = _b2_old(1)
    c0 = ld.gc.stats.totals.collections
    ld.gc.major_live = 0                                # any old generation is above a quarter more
    if tight                                            # min_free: as many words as the stack has
        ld.gc.global_policy.min_free = LK._size_stack(ld, :global) ÷ 8
    end
    _b2_minor(ld)
    s = ld.gc.stats.totals
    @test (tight, s.collections - c0, s.minor_collections) == (tight, tight ? 2 : 1, 1)
    @test ld.gc.minor_count == (tight ? 0 : 1) && !ld.gc.force_major
    @test (ld.gc.major_live == ld.gTop) == tight
    @test ld.gstack[LK.valPtr(ld.slots[t + 1])] == _b2_functor(ld, :f, 1)
end

# freeStacks, pl-setup.c:1751-1757 (e7955051e): the remembered set is freed with the stacks.
@testset "freeStacks! empties the remembered set" begin
    ld = _b2_engine()
    a = LK.valPtr(_b2_new(ld))
    LK.gen_remember(ld, a + 1)
    ld.gc.remembered.overflow = true
    @test ld.gc.remembered.count == 1
    append!(ld.gc.gen_roots, 1:300)                     # as a minor collection of 300 roots leaves the buffer
    empty!(ld.gc.gen_roots)
    old = ld.gc.gen_roots
    LK.freeStacks!(ld)
    @test isempty(ld.gc.gen_roots) && ld.gc.gen_roots !== old   # the buffer goes too (swipl-devel 30ff2866c)
    r = ld.gc.remembered
    @test (r.count, r.overflow, isempty(r.addrs)) == (0, false, true)
end
