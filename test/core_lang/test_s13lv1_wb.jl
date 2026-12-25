# ORIGINAL: S13LV1 — an unbound LOCAL variable (the word 0 in a frame slot) as upstream's: read, bound, trailed, undone, unified and
# ordered (swipl-devel 18168e629eab: pl-inline.h `Trail`, pl-attvar.h `varBindConst`, pl-prims.c `unify_simple_ptrs`, pl-wam.c
# `TrailAssignment`/`__do_undo`, pl-vmi.c `globaliseVar`, pl-fli.c `linkValG`/`globalizeTermRef`, pl-write.c `var_name_ptr`).
# test/core_lang/test_s13lv1_wb.jl — white-box, on every term type: the word 0 is put into a slot by hand, so that each arm is reached
# alone, with no swipl answer to compare with (B_VOID and L_VOID leave such slots: test_s13lv5_swipl.jl); each expected value is read off the C function named in its testset.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _LV = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_lv_aw(ld, n) = LK._atom_word!(ld, lk_sym(_LV, Symbol(n)))

"An engine with a foreign frame and `n` slots set to the word 0; `(ld, i)`: the slots are `i + 1` to `i + n`."
function _lv_engine(n::Int)
    ld = LK.PL_local_data{_LV}(LK.PL_global_data{_LV}())
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, n)
    for k in 1:n
        ld.slots[t + k] = LK.word(0)
    end
    return ld, t
end

"No word on the global stack is a reference to the local stack."
_lv_no_local_ref(ld) =
    all(
        p -> !(LK.isRef(ld.gstack[p]) && LK.storage(ld.gstack[p]) == LK.STG_LOCAL),
        1:(ld.gTop)
    )

"The trail entries above `n`, as `(stack code, position)`."
_lv_trail(ld, n) = [(LK._trail_stack(e), LK._trail_pos(e)) for e in ld.trail[(n + 1):end]]

@testset "_loc_before: upstream's address order, every slot above every cell" begin
    @test LK._loc_before(3, 7) && !LK._loc_before(7, 3)          # two global cells: by position
    @test LK._loc_before(-3, -7) && !LK._loc_before(-7, -3)      # two slots: the lower slot first
    @test LK._loc_before(7, -3) && !LK._loc_before(-3, 7)        # a cell before a slot, whatever the numbers
    @test LK._loc_before(3, -7) && !LK._loc_before(-7, 3)
    @test !LK._loc_before(4, 4) && !LK._loc_before(-4, -4)
end

@testset "deRef: the word 0 in a slot is an unbound variable at that slot" begin
    ld, i = _lv_engine(1)
    @test LK._deref_loc(ld, -(i + 1)) == (LK.DU_CELL, LK.word(0), -(i + 1))
    @test LK._slot_is_var(ld, i + 1) && LK._slot_can_bind(ld, i + 1)
end

@testset "varBindConst, bindConst: a slot is always trailed; Undo resets it" begin
    for bind! in (LK._bind_const!, LK.bindConst)
        ld, i = _lv_engine(2)
        m = LK.Mark(ld)
        a = _lv_aw(ld, :a)
        g = LK.allocGlobalCells!(ld, 1)                          # younger than the mark: not trailed
        bind!(ld, g, a)
        @test ld.gstack[g] == a && length(ld.trail) == m.trailtop
        bind!(ld, -(i + 2), a)
        @test ld.slots[i + 2] == a && ld.slots[i + 1] == 0
        @test _lv_trail(ld, m.trailtop) == [(LK.TRAIL_LOCAL, i + 2)]
        @test LK._deref_loc(ld, -(i + 2)) == (LK.DU_WORD, a, 0)
        LK.Undo!(ld, m)
        @test ld.slots[i + 2] == 0 && length(ld.trail) == m.trailtop
    end
end

@testset "TrailAssignment on a slot: the old value comes back" begin
    ld, i = _lv_engine(1)
    a, b = _lv_aw(ld, :a), _lv_aw(ld, :b)
    ld.slots[i + 1] = a
    m = LK.Mark(ld)
    LK.TrailAssignment!(ld, -(i + 1))
    @test length(ld.trail) == m.trailtop + 2 && LK.isTrailVal(ld.trail[end])
    @test LK._trail_stack(ld.trail[end - 1]) == LK.TRAIL_LOCAL
    @test LK._trail_pos(ld.trail[end - 1]) == i + 1
    ld.slots[i + 1] = b
    LK.Undo!(ld, m)
    @test ld.slots[i + 1] == a && length(ld.trail) == m.trailtop && ld.gTop == m.globaltop
end

@testset "unify a local and a global variable: the slot points at the cell, in both orders" begin
    for swap in (false, true)
        ld, i = _lv_engine(1)
        g = LK.allocGlobalCells!(ld, 1)
        m = LK.Mark(ld)
        l1, l2 = swap ? (g, -(i + 1)) : (-(i + 1), g)
        @test LK.do_unify_cells(ld, l1, l2) == LK.BOOLEX_TRUE
        @test ld.slots[i + 1] == LK.makeRefG(g) && ld.gstack[g] == 0
        @test ld.gTop == m.globaltop                             # no fresh cell
        @test _lv_trail(ld, m.trailtop) == [(LK.TRAIL_LOCAL, i + 1)]
        @test _lv_no_local_ref(ld)
        LK.Undo!(ld, m)
        @test ld.slots[i + 1] == 0 && ld.gstack[g] == 0
    end
end

@testset "unify two local variables: both point at one fresh global cell, in both orders" begin
    for swap in (false, true)
        ld, i = _lv_engine(2)
        m = LK.Mark(ld)
        l1, l2 = swap ? (-(i + 2), -(i + 1)) : (-(i + 1), -(i + 2))
        @test LK.do_unify_cells(ld, l1, l2) == LK.BOOLEX_TRUE
        v = m.globaltop + 1
        @test ld.gTop == v && ld.gstack[v] == 0
        @test ld.slots[i + 1] == LK.makeRefG(v) && ld.slots[i + 2] == LK.makeRefG(v)
        @test _lv_trail(ld, m.trailtop) ==
            [(LK.TRAIL_LOCAL, i + 1), (LK.TRAIL_LOCAL, i + 2)]
        LK.Undo!(ld, m)
        @test ld.slots[i + 1] == 0 && ld.slots[i + 2] == 0 && ld.gTop == m.globaltop
    end
    ld, i = _lv_engine(1)                                        # t1 == t2: nothing is bound
    n, top = length(ld.trail), ld.gTop
    @test LK.do_unify_cells(ld, -(i + 1), -(i + 1)) == LK.BOOLEX_TRUE
    @test ld.slots[i + 1] == 0 && length(ld.trail) == n && ld.gTop == top
end

@testset "unify a local variable with an atom, in both orders" begin
    for swap in (false, true)
        ld, i = _lv_engine(2)
        a = _lv_aw(ld, :a)
        ld.slots[i + 2] = a
        m = LK.Mark(ld)
        l1, l2 = swap ? (-(i + 2), -(i + 1)) : (-(i + 1), -(i + 2))
        @test LK.do_unify_cells(ld, l1, l2) == LK.BOOLEX_TRUE
        @test ld.slots[i + 1] == a
        LK.Undo!(ld, m)
        @test ld.slots[i + 1] == 0 && ld.slots[i + 2] == a
    end
end

@testset "compareStandard: a local variable follows every global one, two by slot" begin
    ld, i = _lv_engine(2)
    g = LK.allocGlobalCells!(ld, 1)
    s1, s2 = -(i + 1), -(i + 2)
    @test LK.compareStandard_cells(ld, s1, s2, false) == LK.CMP_LESS
    @test LK.compareStandard_cells(ld, s2, s1, false) == LK.CMP_GREATER
    @test LK.compareStandard_cells(ld, g, s1, false) == LK.CMP_LESS
    @test LK.compareStandard_cells(ld, s1, g, false) == LK.CMP_GREATER
    @test LK.compareStandard_cells(ld, s1, s1, false) == LK.CMP_EQUAL
end

@testset "linkValI, linkValG, globalizeTermRef: a local variable is globalised, trailed" begin
    links = (
        (ld, i) -> (LK._slot_link!(ld, i + 2, i + 1); ld.slots[i + 2]),
        (ld, i) ->
            (g=LK.allocGlobalCells!(ld, 1); LK._cell_link!(ld, g, i + 1); ld.gstack[g]),
        (ld, i) -> (LK.linkValG(ld, i + 2, LK._deref_loc(ld, -(i + 1))); ld.slots[i + 2]),
        (ld, i) -> LK.linkValG(ld, -(i + 1)),
        (ld, i) -> (LK.globalizeTermRef(ld, i); ld.slots[i + 1])      # term reference i is slot i + 1
    )
    for link in links
        ld, i = _lv_engine(2)
        m = LK.Mark(ld)
        w = link(ld, i)
        v = ld.gTop                                              # v = gTop++
        @test v > m.globaltop && ld.gstack[v] == 0
        @test w == LK.makeRefG(v) && ld.slots[i + 1] == LK.makeRefG(v)
        @test _lv_trail(ld, m.trailtop) == [(LK.TRAIL_LOCAL, i + 1)]
        @test _lv_no_local_ref(ld)
        LK.Undo!(ld, m)
        @test ld.slots[i + 1] == 0
    end
    ld, i = _lv_engine(1)                                        # linkValNoG: unlinked, nothing allocated
    top = ld.gTop
    @test LK.linkValNoG(ld, -(i + 1)) == 0 && ld.slots[i + 1] == 0 && ld.gTop == top
end

@testset "B_ARGVAR, H_VAR: a variable in a slot is bound to the argument cell" begin
    ld, i = _lv_engine(1)
    g = LK.allocGlobalCells!(ld, 1)
    m = LK.Mark(ld)
    ld.gstack[g] = _lv_aw(ld, :old)                              # what setVar(*ARGP) clears
    LK._cell_link_lower!(ld, g, i + 1)
    @test ld.gstack[g] == 0 && ld.slots[i + 1] == LK.makeRefG(g)
    @test ld.gTop == m.globaltop
    @test _lv_trail(ld, m.trailtop) == [(LK.TRAIL_LOCAL, i + 1)]
end

@testset "var_name_ptr: even for a global cell, odd for a slot" begin
    @test LK.var_name_ptr(1) == "_0" && LK.var_name_ptr(2) == "_2"
    @test LK.var_name_ptr(-1) == "_1" && LK.var_name_ptr(-2) == "_3" &&
        LK.var_name_ptr(-9) == "_17"
end
