# ORIGINAL: LK-ONLY — a minor collection of the generational collector (25ebf765d) and the numbers of the value table, white box (S13G1F).
# test/core_lang/test_s13g1f_minor_boxes_wb.jl
# A float, a string and a big integer are words that hold the NUMBER of a table entry, whose box is one cell of the global stack. A collection
# moves the live entries to the front of the table and gives every word its entry's new number (`gc_renumber_boxes!`, src/pl-gccompact.jl). A
# minor one leaves the entries boxed in the old generation alone, as upstream leaves the old cells, and renumbers the young ones, also
# in the old cells that hold them. swipl has no such table (an indirect's cells are on its stack), so no goal shows these internals: the values are
# the ones put in, the counts follow from what each row keeps alive.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-gccompact.jl, src/pl-gcsweep.jl, src/pl-gcmark.jl, src/pl-gcdriver.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _GF = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"The word of a new value-table entry that holds `x`."
_gf_put(ld, x) = LK._word_of!(ld, LK.mk_gnd(_GF, x))

"The word of the entry with number `i`."
_gf_vw(i) = LK.consPtr(i, LK.TAG_COMPOUND | LK.STG_RESERVED)

"The value the value-table word `w` names; `nothing` for any other word."
_gf_get(ld, w) = LK._is_vword(w) ? lk_value(ld.vtable[LK.valPtr(w)]) : nothing

"Garbage: twenty cells and a box nobody refers to."
function _gf_dead!(ld)
    LK.allocGlobalCells!(ld, 20)
    _gf_put(ld, "nobody refers to this")
    return nothing
end

"""
An engine that collects by generations, a term reference `t` to an old `f/n`, a second one `u`, and the position of `f/n`; its first
arguments hold the old values `vals`, the others are unbound. No choice point: a binding is not trailed.
"""
function _gf_old(n, vals...)
    gd = LK.PL_global_data{_GF}()
    ld = LK.PL_local_data{_GF}(gd)
    ld.GD = gd
    LK.ensureGlobalSpace(ld, 256)
    LK.PL_open_foreign_frame(ld)
    ld.mark_bar = 0
    LK.setPrologFlagMask!(ld, LK.PLFLAG_GC_GENERATIONAL)
    t, u = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    f = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, LK.mk_sym(_GF, :f)), n)
    a = LK._alloc_compound!(ld, f, n)
    ld.slots[t + 1] = LK.consPtr(a, LK.TAG_COMPOUND | LK.STG_GLOBAL)
    foreach(((i, x),) -> LK._bind_const!(ld, a + i, _gf_put(ld, x)), enumerate(vals))
    _gf_major(ld)
    return ld, t, u, LK.valPtr(ld.slots[t + 1])
end

function _gf_major(ld)
    LK.garbageCollect(ld, Int(LK.GC_USER))
    ld.mark_bar = 0
    return nothing
end
_gf_minor(ld) = LK.garbageCollect(ld, Int(LK.GC_GLOBAL_OVERFLOW))

@testset "the entries boxed in the old generation are the first of the table" begin
    ld, _, _, a = _gf_old(4, 1.5, "old")
    nv = length(ld.vtable)
    @test nv >= 2 && issorted(ld.vbox) && last(ld.vbox) <= ld.gen_bar
    old, young = ld.gstack[a + 1], _gf_put(ld, 2.5)
    @test LK.valPtr(young) == nv + 1 && _gf_get(ld, old) == 1.5
    LK.gen_young_base!(ld, ld.gen_bar)
    @test (ld.gc.young_base, ld.gc.old_boxes) == (ld.gen_bar, nv)
    @test !LK._gc_is_global_ref(ld, old) && LK._gc_is_global_ref(ld, young)
    LK.gen_assign(ld, a + 3, young)
    ld.gstack[a + 4] = _gf_vw(nv + 2)                   # an entry the table no longer has
    @test [LK.gen_points_young(ld, a + i) for i in 1:4] == [false, false, true, false]
    b = ld.vbox[nv]                                     # a height is the last cell of what lies below it
    LK.gen_young_base!(ld, b)
    @test ld.gc.old_boxes == nv
    LK.gen_young_base!(ld, b - 1)
    @test ld.gc.old_boxes == nv - 1
    LK.gen_young_base!(ld, 0)                           # a major collection: everything is young
    @test (ld.gc.young_base, ld.gc.old_boxes) == (0, 0)
    @test LK._gc_is_global_ref(ld, old)
end

@testset "gc_renumber_boxes!: a minor collection keeps the old entries, unmarked, and moves the young ones over the dead" begin
    ld, _, _, _ = _gf_old(2, 1.5, "old")
    nv = length(ld.vtable)
    foreach(x -> _gf_put(ld, x), ("dead", 2.5, "dead as well", "live"))
    for i in (nv + 2, nv + 4)
        ld.gstack[ld.vbox[i]] = LK.set_marked(ld.gstack[ld.vbox[i]])
    end
    box, val, blob, gblob = copy(ld.vbox), copy(ld.vtable), copy(ld.vblob), ld.gblob
    kept = vcat(1:nv, nv + 2, nv + 4)
    sw = LK.gc_sweep_counts()
    LK.gen_young_base!(ld, ld.gen_bar)
    @test LK.gc_renumber_boxes!(ld, sw) == 2
    @test sw.box_index == [0, nv + 1, 0, nv + 2]        # the young entries only: the old ones are not walked
    @test ld.vbox == box[kept] && ld.vblob == blob[kept]
    @test length(ld.vtable) == nv + 2 && all(k -> ld.vtable[k] === val[kept[k]], 1:(nv + 2))
    @test ld.gblob == gblob - blob[nv + 1] - blob[nv + 3]
    @test [LK.gc_renumbered(ld, sw, _gf_vw(i)) for i in kept] == _gf_vw.(1:(nv + 2))
    # a word that is not swept yet holds the old number: young, although the table has no such entry now
    @test LK._gc_is_global_ref(ld, _gf_vw(nv + 4)) && !LK._gc_is_global_ref(ld, _gf_vw(nv))
    @test LK.gc_renumber_boxes!(ld, sw) == 0 && isempty(sw.box_index)
    @test LK.gc_renumbered(ld, sw, _gf_vw(nv + 2)) == _gf_vw(nv + 2)
    LK.gen_young_base!(ld, 0)
end

@testset "one minor collection, a young value in every kind of holder" begin
    ld, t, u, a = _gf_old(8, 1.5, "old", 3.5)
    name = LK._atom_word!(ld, LK.mk_sym(_GF, :s13g1f))
    c = LK.allocGlobalCells!(ld, 1)
    ld.gstack[c] = LK.consInt(1)
    LK.put_new_attvar(ld, a + 4, name, LK._deref_loc(ld, c))
    _gf_major(ld)                                       # the attributed variable is old too
    a = LK.valPtr(ld.slots[t + 1])
    av = LK.unRef(ld.gstack[a + 4])
    ld.gstack[a + 3] = ld.atom_nil_w                    # the old 3.5 is dead: a minor collection does not see it
    nv = length(ld.vtable)

    ka, kb, kc = (
        LK._atom_word!(ld, LK.mk_sym(_GF, k)) for k in (:s13g1f_a, :s13g1f_b, :s13g1f_c)
    )
    _gf_dead!(ld)
    LK._bind_const!(ld, a + 5, _gf_put(ld, 2.5))        # an old cell, not trailed
    _gf_dead!(ld)
    v = LK.allocGlobalCells!(ld, 1)
    ld.gstack[v] = _gf_put(ld, "attribute")
    @test LK.put_attr(ld, av, name, LK._deref_loc(ld, v))   # the value of an old attributed variable
    _gf_dead!(ld)
    ld.slots[u + 1] = _gf_put(ld, "term reference")
    _gf_dead!(ld)
    ld.gvar_nb_vars[ka] = ld.gstack[a + 1]              # an old value, a young one, the old cell of a b_setval/2
    ld.gvar_nb_vars[kb] = _gf_put(ld, big(2)^70)
    LK.TrailAssignment!(ld, a + 6)
    ld.gstack[a + 6] = _gf_put(ld, 6.5)
    ld.gvar_nb_vars[kc] = LK.makeRefG(a + 6)
    ld.gvar_grefs = 3
    _gf_dead!(ld)
    LK._bind_const!(ld, a + 7, _gf_put(ld, "saved"))
    fid = LK.PL_open_foreign_frame(ld)                  # from here on an old cell is trailed
    @test ld.mark_bar >= a + 8
    _gf_dead!(ld)
    LK.TrailAssignment!(ld, a + 7)
    ld.gstack[a + 7] = _gf_put(ld, "assigned")
    _gf_dead!(ld)
    LK._bind_const!(ld, a + 8, _gf_put(ld, "bound"))
    @test length(ld.vtable) == nv + 7 + 8                  # seven dead ones, eight held

    held() = Any[
        _gf_get(ld, ld.gstack[a + 1]), _gf_get(ld, ld.gstack[a + 2]),
        _gf_get(ld, ld.gstack[a + 5]),
        _gf_get(ld, ld.gstack[LK.find_attr(ld, av, name)[2]]),
        _gf_get(ld, ld.slots[u + 1]), _gf_get(ld, ld.gvar_nb_vars[ka]),
        _gf_get(ld, ld.gvar_nb_vars[kb]),
        _gf_get(ld, ld.gstack[LK.unRef(ld.gvar_nb_vars[kc])]),
        _gf_get(ld, ld.gstack[a + 7]), _gf_get(ld, ld.gstack[a + 8])
    ]
    want = Any[
        1.5, "old", 2.5, "attribute", "term reference", 1.5, big(2) ^ 70, 6.5, "assigned",
        "bound"
    ]
    @test held() == want
    olds = (ld.gstack[a + 1], ld.gstack[a + 2])
    moved = ld.gstack[a + 8]
    _gf_minor(ld)
    @test ld.gc.minor_count == 1 && LK.valPtr(ld.slots[t + 1]) == a
    @test held() == want
    @test (ld.gstack[a + 1], ld.gstack[a + 2]) == olds  # the old entries keep their numbers
    @test ld.gstack[a + 8] != moved                     # the young ones do not
    @test length(ld.vtable) == length(ld.vbox) == length(ld.vblob) == nv + 8
    @test ld.gblob == sum(ld.vblob)
    @test (ld.gc.young_base, ld.gc.old_boxes) == (0, 0)
    @test LK.check_stacks!(ld) > 0

    LK.PL_discard_foreign_frame(ld, fid)                # undo: the value the trail saved, and the binding gone
    want[9], want[10] = "saved", nothing
    @test held() == want && ld.gstack[a + 8] == LK.word(0)
    @test length(ld.vtable) == nv + 6                   # "assigned" and "bound" lay above the frame's mark
    _gf_major(ld)
    a = LK.valPtr(ld.slots[t + 1])
    av = LK.unRef(ld.gstack[a + 4])
    @test held() == want
    @test length(ld.vtable) == nv + 6 - 1               # the dead old 3.5 goes with a major collection
    @test LK.check_stacks!(ld) > 0
    empty!(ld.gvar_nb_vars)
    ld.gvar_grefs = 0
end

# The table's growth between two major collections: a value that a minor collection promoted and that died since keeps its entry, as its cells
# stay on upstream's stack. `gen_minor_gc` asks for a major one after 50; the count is put back here, so that all hundred are minor.
@testset "10^5 rounds with minor collections only: what each of them kept, no entry of the dead young boxes" begin
    ld, t, u, a = _gf_old(3, 1.5, "old")
    nv = length(ld.vtable)
    totals = ld.gc.stats.totals
    all0, minor0 = totals.collections, totals.minor_collections
    every, peak = 1000, 0
    for i in 1:100_000
        ld.slots[u + 1] = _gf_put(ld, string("round ", i))
        LK.gen_assign(ld, a + 3, _gf_put(ld, i + 0.5))
        if i % every == 0
            peak = max(peak, length(ld.vtable))
            ld.gc.minor_count = 0
            _gf_minor(ld)
        end
    end
    @test totals.collections - all0 == totals.minor_collections - minor0 == 100
    @test length(ld.vtable) == length(ld.vbox) == length(ld.vblob) == nv + 200
    @test peak <= nv + 200 + 2 * every
    held() = Any[
        _gf_get(ld, ld.gstack[a + 1]), _gf_get(ld, ld.gstack[a + 2]),
        _gf_get(ld, ld.gstack[a + 3]), _gf_get(ld, ld.slots[u + 1])
    ]
    want = Any[1.5, "old", 100000.5, "round 100000"]
    @test held() == want
    @test ld.gblob == sum(ld.vblob) && LK.check_stacks!(ld) > 0
    _gf_major(ld)
    a = LK.valPtr(ld.slots[t + 1])
    @test length(ld.vtable) == nv + 2 && held() == want
end
