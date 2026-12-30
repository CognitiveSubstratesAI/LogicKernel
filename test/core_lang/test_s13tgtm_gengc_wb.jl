# ORIGINAL: LK-ONLY — the write barrier of the generational collector (pl-gc.c `gen_remember`, V10.1.21), white box (S13TGTM).
# test/core_lang/test_s13tgtm_gengc_wb.jl
# One rule at every site that writes into a cell which existed before: with everything allocated so far made old, a store of a pointer
# to a new compound leaves `gen_verify` nothing to report, and the cell is among the roots a minor collection starts from. The first
# testset shows that the check fails where a store has no barrier. `gen_verify` is upstream's own check (a debug build's
# MSG_GC_GEN_VERIFY); swipl 10.1.20 has no such collector to ask.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-gcdriver.jl, src/pl-wam.jl, src/pl-attvar.jl, src/pl-prims.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _GE = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"An engine without a program, with a foreign frame for term references, whose bindings are not trailed (no choice point)."
function _ge_engine()
    gd = LK.PL_global_data{_GE}()
    ld = LK.PL_local_data{_GE}(gd)
    ld.GD = gd
    LK.ensureGlobalSpace(ld, 256)
    LK.PL_open_foreign_frame(ld)
    ld.mark_bar = 0
    return ld
end

_ge_functor(ld, name, n) =
    LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, LK.mk_sym(_GE, name)), n)
_ge_word(p) = LK.consPtr(p, LK.TAG_COMPOUND | LK.STG_GLOBAL)

"The word of a new compound `name/n` with unbound arguments."
_ge_new(ld, name=:g, n=1) = _ge_word(LK._alloc_compound!(ld, _ge_functor(ld, name, n), n))

"Make every cell old, as the end of a collection does."
function _ge_promote!(ld)
    LK.gen_forget(ld)
    ld.gen_bar = ld.gTop
    return nothing
end

"`(roots, missing)`: the old cells a minor collection would start from, and those `gen_verify` finds beside them."
function _ge_roots(ld)
    LK.gen_young_base!(ld, ld.gen_bar)
    try
        LK.gen_scan_roots(ld, true)
        return sort(copy(ld.gc.gen_roots)), LK.gen_verify(ld)
    finally
        LK.gen_young_base!(ld, 0)
        empty!(ld.gc.gen_roots)
    end
end

"The barrier's rule for the cells `ps`, each holding a pointer to a new compound now."
function _ge_covered(ld, ps...)
    roots, absent = _ge_roots(ld)
    return issubset(ps, roots) && isempty(absent)
end

@testset "a store without the barrier is reported, and gen_assign is not" begin
    ld = _ge_engine()
    p = LK.valPtr(_ge_new(ld)) + 1
    _ge_promote!(ld)
    @test _ge_roots(ld) == (Int[], Int[])               # nothing points to a new cell yet
    w = _ge_new(ld)
    ld.gstack[p] = w                                    # by hand: no barrier
    @test _ge_roots(ld) == (Int[], [p])
    LK.gen_assign(ld, p, w)
    @test _ge_roots(ld) == ([p], Int[]) && ld.gstack[p] == w
    n = ld.gc.remembered.count
    LK.gen_assign(ld, LK.valPtr(w) + 1, w)              # a new cell is not remembered
    @test ld.gc.remembered.count == n == 1
end

@testset "a binding: remembered where it is not trailed, trailed where it was" begin
    ld = _ge_engine()
    a = LK.valPtr(_ge_new(ld, :f, 2))
    _ge_promote!(ld)
    n = length(ld.trail)
    w = _ge_new(ld)
    LK._bind_const!(ld, a + 1, w)
    @test _ge_covered(ld, a + 1)
    @test length(ld.trail) == n && ld.gc.remembered.count == 1   # the barrier does not change what is trailed
    ld.mark_bar = a + 2                                 # as if a choice point were newer than `a`
    LK._bind_const!(ld, a + 2, w)
    @test _ge_covered(ld, a + 1, a + 2)
    @test length(ld.trail) == n + 1 && ld.gc.remembered.count == 1
end

@testset "TrailAssignment, setarg/3 and nb_linkarg/3 into an old term" begin
    ld = _ge_engine()
    old = _ge_new(ld, :f, 4)
    a = LK.valPtr(old)
    nil = ld.atom_nil_w
    foreach(i -> ld.gstack[a + i] = nil, 1:4)
    _ge_promote!(ld)
    n = length(ld.trail)
    LK.TrailAssignment!(ld, a + 1)
    ld.gstack[a + 1] = _ge_new(ld)
    @test _ge_covered(ld, a + 1) && length(ld.trail) == n

    t, v = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    ld.slots[t + 1] = old
    ld.slots[v + 1] = _ge_new(ld)
    @test LK.setarg(ld, 2, t, v, LK.SETARG_BACKTRACKABLE)
    @test LK.setarg(ld, 3, t, v, LK.SETARG_LINK)
    @test ld.gstack[a + 2] == ld.gstack[a + 3] == ld.slots[v + 1]
    @test _ge_covered(ld, a + 1, a + 2, a + 3)

    ld.mark_bar = a + 4                                 # trailed: two entries, the cell and its old value
    n = length(ld.trail)
    @test LK.setarg(ld, 4, t, v, LK.SETARG_BACKTRACKABLE)
    @test length(ld.trail) == n + 2 && _ge_covered(ld, a + 4)
end

# The four state words of a compiled trie's frame are global cells here (upstream's are on the local stack: src/pl-wam.jl, TR4).
"A frame with the state cells of T_TRIE_GEN2, all old: its record, the first cell, and the old key compound `+(_)`."
function _ge_trie(ld)
    key = _ge_new(ld, :+, 1)
    s = LK.allocGlobalCells!(ld, 4)
    ld.gstack[s] = key
    ld.gstack[s + 1] = LK.consInt(1)
    ld.gstack[s + 2] = ld.atom_nil_w
    ld.gstack[s + 3] = LK.consInt(-1)
    fr = LK.pushFrame!(ld, ld.lTop)
    base = ld.frames[fr].base
    for i in 0:3
        ld.slots[LK.argFrameP(base, LK.TRIE_ARGS + i) + 1] = LK.makeRefG(s + i)
    end
    ld.slots[LK.argFrameP(base, LK.TRIE_VAR_OFFSET) + 1] = LK.word(0)    # the trie variable 1
    ld.lTop = LK.argFrameP(base, LK.TRIE_VAR_OFFSET + 1)
    _ge_promote!(ld)
    return fr, s, LK.valPtr(key)
end

@testset "the trie state cells: push, pop and unwind of the '\$targp'/3 stack" begin
    ld = _ge_engine()
    fr, s, _ = _ge_trie(ld)
    LK._trie_push_argp!(ld, fr)
    a1 = LK.valPtr(ld.gstack[s + 2])
    @test a1 > ld.gen_bar && _ge_covered(ld, s + 2)

    c = _ge_new(ld)
    LK.gen_assign(ld, s, c)
    LK._trie_push_argp!(ld, fr)
    @test _ge_covered(ld, s, s + 2)

    ld.gstack[s] = ld.atom_nil_w
    LK.gen_forget(ld)                                   # only what the pop itself remembers is left
    LK._trie_pop_argp!(ld, fr)
    @test ld.gstack[s] == c && ld.gstack[s + 2] == _ge_word(a1)
    @test _ge_covered(ld, s, s + 2)

    # unwinding goes to the outermost entry: its term is new too in this one
    ld.gstack[s + 2] = ld.atom_nil_w
    LK._trie_push_argp!(ld, fr)
    ld.gstack[s] = _ge_new(ld)
    LK._trie_push_argp!(ld, fr)
    LK.gen_forget(ld)
    LK._trie_unwind_argp!(ld, fr)
    @test ld.gstack[s] == c && ld.gstack[s + 2] == ld.atom_nil_w
    @test _ge_roots(ld) == ([s], Int[])
end

_ge_argp(ld) = LK.argp_t{_GE}(LK.ARGP_SLOT, 0, ld.placeholder)

@testset "T_FUNCTOR and T_ATTVARA set the state cells to new compounds" begin
    ld = _ge_engine()
    fr, s, key = _ge_trie(ld)
    f = _ge_functor(ld, :h, 1)
    @test LK._vmi_t_functor!(ld, 0, fr, _ge_argp(ld), LK.code[], _GE[], 1, f) == LK._TS_NEXT
    c = ld.gstack[s]
    @test LK.valPtr(c) > ld.gen_bar && ld.gstack[LK.valPtr(c)] == f &&
        ld.gstack[key + 1] == c
    @test _ge_covered(ld, s, s + 2, key + 1)            # written: a new h/1, bound to the key's variable

    ld = _ge_engine()                                   # read: the key's argument is a new h/1 already
    fr, s, key = _ge_trie(ld)
    f = _ge_functor(ld, :h, 1)
    c = _ge_new(ld, :h, 1)
    LK._bind_const!(ld, key + 1, c)
    @test LK._vmi_t_functor!(ld, 0, fr, _ge_argp(ld), LK.code[], _GE[], 1, f) == LK._TS_NEXT
    @test ld.gstack[s] == c && _ge_covered(ld, s, s + 2, key + 1)

    ld = _ge_engine()
    fr, s, key = _ge_trie(ld)
    @test LK._vmi_t_attvara!(ld, 0, fr, _ge_argp(ld), LK.code[], _GE[], 1, 1) == LK._TS_NEXT
    @test ld.gstack[LK.valPtr(ld.gstack[s])] == LK._functor_att3(ld)
    @test _ge_covered(ld, s, s + 2)
end

@testset "gen_remember: a repeat, the growth, the limit; backtracking lowers the old generation" begin
    ld = _ge_engine()
    r = ld.gc.remembered
    LK.gen_remember(ld, 5)
    LK.gen_remember(ld, 5)                              # the last one again
    @test r.count == 1 && length(r.addrs) == 256
    foreach(p -> LK.gen_remember(ld, p), 6:261)
    @test r.count == 257 && length(r.addrs) == 512 && !r.overflow
    @test r.addrs[1:257] == 5:261
    resize!(r.addrs, LK.GEN_REMEMBERED_MAX)
    r.count = LK.GEN_REMEMBERED_MAX
    r.addrs .= 1:LK.GEN_REMEMBERED_MAX                  # no duplicates: a full set is compacted before it grows (8043c926e)
    LK.gen_remember(ld, 2)
    @test r.overflow && r.count == length(r.addrs) == LK.GEN_REMEMBERED_MAX
    LK.gen_forget(ld)
    @test r.count == 0 && !r.overflow

    # a full set of few cells is compacted and does not grow (pl-gc.c gen_compact_remembered, swipl-devel 8043c926e)
    resize!(r.addrs, 256)
    foreach(i -> LK.gen_remember(ld, isodd(i) ? 7 : 3), 1:256)
    @test r.count == 256 == length(r.addrs)
    LK.gen_remember(ld, 5)
    @test r.addrs[1:(r.count)] == [3, 7, 5] && length(r.addrs) == 256
    LK.gen_remember(ld, 3)
    LK.gen_compact_remembered(ld)
    @test r.addrs[1:(r.count)] == [3, 5, 7]
    LK.gen_forget(ld)

    m = LK.Mark(ld)
    LK.allocGlobalCells!(ld, 8)
    _ge_promote!(ld)
    LK.Undo!(ld, m)
    @test ld.gen_bar == ld.gTop == m.globaltop > 0
end

@testset "gen_minor_gc: when a collection is a major one" begin
    ld = _ge_engine()
    full = Int(LK.GC_GLOBAL_OVERFLOW)
    _ge_promote!(ld)
    LK.clearPrologFlagMask!(ld, LK.PLFLAG_GC_GENERATIONAL)
    @test !LK.gen_minor_gc(ld, full)                    # the flag is off (it is on by default)
    LK.setPrologFlagMask!(ld, LK.PLFLAG_GC_GENERATIONAL)
    @test LK.gen_minor_gc(ld, full)
    @test !LK.gen_minor_gc(ld, Int(LK.GC_USER))
    ld.gc.force_major = true
    @test !LK.gen_minor_gc(ld, full) && !ld.gc.force_major && LK.gen_minor_gc(ld, full)    # once
    ld.gc.remembered.overflow = true
    @test !LK.gen_minor_gc(ld, full)
    ld.gc.remembered.overflow = false
    ld.gc.minor_count = 50
    @test !LK.gen_minor_gc(ld, full)
    ld.gc.minor_count = 49
    @test LK.gen_minor_gc(ld, full)
    ld.gen_bar = 0
    @test !LK.gen_minor_gc(ld, full)
    ld.gen_bar = ld.gTop + 1
    @test !LK.gen_minor_gc(ld, full)
end

@testset "a minor collection keeps what only an old cell refers to, and frees the rest" begin
    ld = _ge_engine()
    LK.setPrologFlagMask!(ld, LK.PLFLAG_GC_GENERATIONAL)
    t = LK.PL_new_term_ref(ld)
    ld.slots[t + 1] = _ge_new(ld, :f, 1)
    LK.garbageCollect(ld, Int(LK.GC_USER))              # a major one: f/1 is old now
    @test ld.gen_bar == ld.gTop && ld.gc.minor_count == 0
    ld.mark_bar = 0
    a = LK.valPtr(ld.slots[t + 1])
    top = ld.gTop
    LK.allocGlobalCells!(ld, 40)                        # garbage below and above the new compound
    w = _ge_new(ld, :g, 1)
    ld.gstack[LK.valPtr(w) + 1] = LK.consInt(42)
    LK.allocGlobalCells!(ld, 40)
    LK._bind_const!(ld, a + 1, w)
    LK.garbageCollect(ld, Int(LK.GC_GLOBAL_OVERFLOW))
    @test ld.gc.minor_count == 1
    @test LK.valPtr(ld.slots[t + 1]) == a               # an old cell does not move
    g = LK.valPtr(ld.gstack[a + 1])
    @test ld.gstack[g] == _ge_functor(ld, :g, 1) && ld.gstack[g + 1] == LK.consInt(42)
    @test ld.gTop == top + 2 == ld.gen_bar              # g/1 and its argument, promoted
    @test ld.gc.remembered.count == 0 && LK.gen_check_no_marks(ld) == 0
end
