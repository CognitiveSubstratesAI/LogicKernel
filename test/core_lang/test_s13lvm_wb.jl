# ORIGINAL: S13LVM2 — three pins of the local-variable commits as merged with the engine line (swipl-devel 18168e629eab: pl-rec.c
# `compileTermToHeap__LD`, pl-alloc.c's local stack, whose new frame words are made variables by `setVar`, pl-prims.c
# `term_variables_to_termv`, whose term reference `makeRefG(p)` names a local variable that `deRef` follows).
# S13LVFOL adds one set per function that follows a reference from slot to slot (pl-data.h `deRef`, pl-inline.h `linkValI`).
# test/core_lang/test_s13lvm_wb.jl — white-box, on every term type.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _LM = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"An engine with a foreign frame and two term references set to the word 0: `(ld, t)`, the slots `t + 1` and `t + 2`."
function _lm_engine()
    gd = LK.PL_global_data{_LM}()
    ld = LK.PL_local_data{_LM}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, 2)
    ld.slots[t + 1] = ld.slots[t + 2] = LK.word(0)
    return ld, t
end

@testset "compileTermToHeap: a variable in a slot at the root is recorded and stays unbound" begin
    ld, t = _lm_engine()
    r = LK.compileTermToHeap(ld, t, LK.R_NOLOCK)
    @test r.nvars == 1
    @test ld.slots[t + 1] == 0
end

@testset "_resize_local!: every new position of the local stack is an unbound variable" begin
    ld, _ = _lm_engine()
    n = length(ld.slots)
    LK._resize_local!(ld, n + 64)
    @test all(==(LK.word(0)), view(ld.slots, (n + 1):(n + 64)))
    @test LK._deref_loc(ld, -(n + 1))[1] == LK.DU_CELL
end

@testset "term_variables of a local variable: the new term reference names the slot, and unification follows it" begin
    ld, t = _lm_engine()
    n, v0 = LK.term_variables_to_termv_cells(ld, t, typemax(Int), 0)
    @test n == 1
    @test ld.slots[v0 + 1] == LK.makeRefLok(t + 1)
    a = t + 1
    ld.slots[a + 1] = LK._atom_word!(ld, lk_sym(_LM, :x))
    @test LK.PL_unify(ld, v0, a)
    k, w, _ = LK._deref_loc(ld, -(t + 1))
    @test k == LK.DU_WORD && w == ld.slots[a + 1]
end

# S13LVFOL: a reference to a slot, handed to each function that dereferences. The expected results are `deRef`'s (pl-data.h:323)
# and `linkValI`'s (pl-inline.h:589); swipl cannot be asked, no predicate shows where a reference lies.
"""
`_lm_engine` with three term references of its own: slot `t + 2` references slot `t + 1`, which holds the word 0; `b` is the third.
The global stack has an unbound cell at the position `t + 1`, so a function that takes the slot number for a global position
reads that cell and answers wrongly.
"""
function _lm_ref_engine()
    ld, _ = _lm_engine()
    n = ld.gTop                                             # the engine's own cells: `t + 1` lies above them
    t = LK.PL_new_term_refs(ld, n + 2) + n
    b = LK.PL_new_term_ref(ld)
    LK.allocGlobalCells!(ld, t + 4)
    ld.slots[t + 1] = LK.word(0)
    ld.slots[t + 2] = LK.makeRefLok(t + 1)
    return ld, t, b
end
_lm_atom(ld)::LK.word = LK._atom_word!(ld, lk_sym(_LM, :x))

"`f(ld, t, b)` returns the word that a link of slot `t + 2` stored: the three answers of `linkValI`, and a chain of two."
function _lm_link_rows(f)
    ld, t, b = _lm_ref_engine()                             # unbound: the slot named is globalised, its new cell referenced
    n = ld.gTop
    w = f(ld, t, b)
    @test LK.isRef(w) && LK.storage(w) == LK.STG_GLOBAL
    @test LK.unRef(w) > n && ld.slots[t + 1] == w
    @test ld.slots[t + 2] == LK.makeRefLok(t + 1)

    ld, t, b = _lm_ref_engine()                             # bound to an atom: its word
    ld.slots[t + 1] = _lm_atom(ld)
    @test f(ld, t, b) == _lm_atom(ld)

    ld, t, b = _lm_ref_engine()                             # a side value: an indirect of the same value
    lk_side_value!(ld, t + 1, lk_gnd(_LM, 4.75))
    @test lk_value(LK._indirect_value(ld, f(ld, t, b))) == 4.75

    ld, t, b = _lm_ref_engine()                             # on to a global cell, over two slots
    c = LK.PL_new_term_ref(ld)
    g = LK.allocGlobalCells!(ld, 1)
    ld.slots[c + 1] = LK.makeRefG(g)
    ld.slots[t + 1] = LK.makeRefLok(c + 1)
    @test f(ld, t, b) == LK.makeRefG(g)
end

@testset "_slot_link! follows a reference to a slot" begin
    _lm_link_rows((ld, t, b) -> (LK._slot_link!(ld, b + 1, t + 2); ld.slots[b + 1]))
end

@testset "_cell_link! follows a reference to a slot" begin
    _lm_link_rows() do ld, t, b
        g = LK.allocGlobalCells!(ld, 1)
        LK._cell_link!(ld, g, t + 2)
        return ld.gstack[g]
    end
end

@testset "PL_put_term follows a reference to a slot" begin
    _lm_link_rows((ld, t, b) -> (LK.PL_put_term(ld, b, t + 1); ld.slots[b + 1]))
end

@testset "PL_copy_term_ref follows a reference to a slot" begin
    _lm_link_rows((ld, t, b) -> (r=LK.PL_copy_term_ref(ld, t + 1); ld.slots[r + 1]))
end

@testset "_cell_link_lower! follows a reference to a slot: the variable there is bound to the cell" begin
    ld, t, _ = _lm_ref_engine()
    g = LK.allocGlobalCells!(ld, 1)
    LK._cell_link_lower!(ld, g, t + 2)
    @test ld.gstack[g] == 0
    @test ld.slots[t + 1] == LK.makeRefG(g)
    @test ld.slots[t + 2] == LK.makeRefLok(t + 1)

    ld, t, _ = _lm_ref_engine()                             # bound: its word, as `_cell_link!`
    ld.slots[t + 1] = _lm_atom(ld)
    g = LK.allocGlobalCells!(ld, 1)
    LK._cell_link_lower!(ld, g, t + 2)
    @test ld.gstack[g] == _lm_atom(ld)
end

@testset "compile_term_to_heap follows the root's reference to a slot" begin
    ld, t, _ = _lm_ref_engine()                             # unbound: a variable, and neither slot is changed
    r = LK.compileTermToHeap(ld, t + 1, LK.R_NOLOCK)
    @test r.nvars == 1
    @test ld.slots[t + 1] == 0
    @test ld.slots[t + 2] == LK.makeRefLok(t + 1)
    @test all(==(LK.word(0)), view(ld.gstack, (ld.gTop - t - 3):(ld.gTop)))

    ld.slots[t + 1] = _lm_atom(ld)                          # an atom: the record of the slot itself
    r1 = LK.compileTermToHeap(ld, t + 1, LK.R_NOLOCK)
    r2 = LK.compileTermToHeap(ld, t, LK.R_NOLOCK)
    @test r1.nvars == 0 && r1.code == r2.code

    lk_side_value!(ld, t + 1, lk_gnd(_LM, 4.75))                         # a side value
    r = LK.compileTermToHeap(ld, t + 1, LK.R_NOLOCK)
    @test length(r.values) == 1 && lk_value(r.values[1]) == 4.75
end

@testset "_fz_deref and trie_deref follow a reference to a slot" begin
    ld, t, _ = _lm_ref_engine()
    @test LK._fz_deref(ld, -(t + 2)) == -(t + 1)            # unbound: the location of the slot named
    @test LK.trie_deref(ld, -(t + 2)) == (-(t + 1), LK.word(0))

    ld.slots[t + 1] = _lm_atom(ld)
    @test LK._fz_deref(ld, -(t + 2)) == -(t + 1)
    @test LK.trie_deref(ld, -(t + 2)) == (0, _lm_atom(ld))

    g = LK.allocGlobalCells!(ld, 1)                         # on to a global cell
    ld.slots[t + 1] = LK.makeRefG(g)
    @test LK._fz_deref(ld, -(t + 2)) == g
    @test LK.trie_deref(ld, -(t + 2)) == (g, LK.word(0))

    lk_side_value!(ld, t + 1, lk_gnd(_LM, 4.75))
    @test LK._fz_deref(ld, -(t + 2)) == -(t + 1)
    @test LK.trie_deref(ld, -(t + 2)) == (0, LK._side_word(t + 1))
end
