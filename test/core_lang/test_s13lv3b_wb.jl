# ORIGINAL: S13LV3B — an unbound LOCAL variable (the word 0 in a frame slot) in tries, tabling, frame goals, the decompiler, dicts and
# records (swipl-devel 18168e629eab: pl-trie.c `trie_lookup_abstract`/`trie_lookup_flat`/`compile_trie_value`, pl-tabling.c
# `put_supervisor_goal`/`flat_skeleton`, pl-trace.c `put_frame_goal`, pl-comp.c `unifyVar`, pl-dict.c `assign_in_dict`, pl-rec.c).
# test/core_lang/test_s13lv3b_wb.jl — white-box, on every term type: the word 0 is put into a slot by hand, so that each arm is reached
# alone, with no swipl answer to compare with (B_VOID and L_VOID leave such slots: test_s13lv5_swipl.jl); each expected value is read off the C function named in its testset.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _LB = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_lb_aw(ld, n) = LK._atom_word!(ld, lk_sym(_LB, Symbol(n)))

"An engine with a foreign frame and `n` slots set to the word 0; `(gd, ld, i)`: the slots are `i + 1` to `i + n`."
function _lb_engine(n::Int)
    gd = LK.PL_global_data{_LB}()
    ld = LK.PL_local_data{_LB}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, n)
    for k in 1:n
        ld.slots[t + k] = LK.word(0)
    end
    return gd, ld, t
end

"A frame of the user predicate `p/n`, its arguments the word 0, below a new foreign frame; `(definition, frame, i)`: slots `i + 1`..."
function _lb_frame(gd, ld, n::Int)
    def = LK.lookupProcedure(lk_sym(_LB, :p), n, LK.MODULE_user(gd)).definition
    base = ld.lTop
    fr = LK.pushFrame!(ld, base)
    ld.frames[fr].predicate = def
    argv = LK.argFrameP(base, 0)
    for k in 1:n
        ld.slots[argv + k] = LK.word(0)
    end
    ld.lTop = argv + n
    LK.PL_open_foreign_frame(ld)
    return def, fr, argv
end

"The trail entries above `n`, as `(stack code, position)`."
_lb_trail(ld, n) = [(LK._trail_stack(e), LK._trail_pos(e)) for e in ld.trail[(n + 1):end]]

@testset "trie_lookup: a key that is a local variable is numbered and restored" begin
    _, ld, i = _lb_engine(1)
    tr = LK.trie_create(_LB)
    m = LK.Mark(ld)
    vars = Int[]
    _, node = LK.trie_lookup_abstract(ld, tr, 0, -(i + 1), true, nothing, vars)
    @test node > 1 && tr.nodes[node].key == LK.consTagged(1, LK.TAGEX_VAR)
    @test vars == [-(i + 1)]                                     # &vars holds the variable's address
    @test ld.slots[i + 1] == 0                                   # setVar(*vp)
    @test length(ld.trail) == m.trailtop && ld.gTop == m.globaltop
    g = LK.allocGlobalCells!(ld, 1)
    @test LK.trie_lookup(ld, tr, 0, g, false, nothing)[2] == node   # the same key as a global variable
end

@testset "trie_lookup_flat: two local variables are two, one shared cell is one" begin
    gd, ld, i = _lb_engine(2)
    def = LK.lookupProcedure(lk_sym(_LB, :p), 2, LK.MODULE_user(gd)).definition
    tr = LK.trie_create(_LB)
    v1, v2 = LK.consTagged(1, LK.TAGEX_VAR), LK.consTagged(2, LK.TAGEX_VAR)
    n1 = LK.follow_node(tr, 1, v1, true, ld)
    n11 = LK.follow_node(tr, n1, v1, true, ld)
    n12 = LK.follow_node(tr, n1, v2, true, ld)
    vars = Int[]
    @test LK.trie_lookup_flat(gd, ld, tr, 1, def, [-(i + 1), -(i + 2)], vars) == (1, 1, n12)
    @test vars == [-(i + 1), -(i + 2)] && ld.slots[i + 1] == 0 && ld.slots[i + 2] == 0
    g = LK.allocGlobalCells!(ld, 1)
    ld.slots[i + 1] = ld.slots[i + 2] = LK.makeRefG(g)
    empty!(vars)
    @test LK.trie_lookup_flat(gd, ld, tr, 1, def, [-(i + 1), -(i + 2)], vars) == (1, 1, n11)
    @test vars == [g]
end

@testset "compile_trie_value: a local variable compiles as a global one and is restored" begin
    _, ld, i = _lb_engine(2)
    ld.slots[i + 2] = LK.makeRefG(LK.allocGlobalCells!(ld, 1))
    tr = LK.trie_create(_LB)
    s1, s2 = LK.init_trie_compile_state(tr), LK.init_trie_compile_state(tr)
    @test LK.compile_trie_value(ld, i, s1) && LK.compile_trie_value(ld, i + 1, s2)
    @test ld.slots[i + 1] == 0
    @test !isempty(s1.codes) && s1.codes == s2.codes && s1.maxvar == s2.maxvar > 0
end

@testset "flat_skeleton: a local variable is bound to ret/N's argument, a global one is referenced" begin
    _, ld, i = _lb_engine(1)
    g = LK.allocGlobalCells!(ld, 1)
    m = LK.Mark(ld)
    p = LK.valPtr(LK.flat_skeleton(ld, [-(i + 1), g]))
    @test ld.gstack[p + 1] == 0 && ld.slots[i + 1] == LK.makeRefG(p + 1)
    @test ld.gstack[p + 2] == LK.makeRefG(g) && ld.gstack[g] == 0
    @test _lb_trail(ld, m.trailtop) == [(LK.TRAIL_LOCAL, i + 1)]     # LTrail(vp)
    LK.Undo!(ld, m)
    @test ld.slots[i + 1] == 0
end

@testset "trie_ret_arity, unify_trie_ret: variables by location, an abstracted compound by its word" begin
    _, ld, i = _lb_engine(2)
    g1, g2 = LK.allocGlobalCells!(ld, 1), LK.allocGlobalCells!(ld, 1)
    @test LK.trie_ret_arity(ld, [-(i + 1), g1]) == 2
    c = LK.flat_skeleton(ld, [g1])
    ld.gstack[g2] = c
    r = LK.PL_new_term_ref(ld)
    @test LK.unify_trie_ret(ld, r, [g2, g1]) == LK.BOOLEX_TRUE
    _, w, _ = LK._deref_loc(ld, -(r + 1))
    @test ld.gstack[LK.valPtr(w) + 1] == c && ld.gstack[LK.valPtr(w) + 2] == LK.makeRefG(g1)
    @test_throws AssertionError LK.unify_trie_ret(ld, LK.PL_new_term_ref(ld), [-(i + 1)])
end

@testset "put_supervisor_goal, put_frame_goal: a local argument is bound to the goal's argument, trailed" begin
    for put! in (
        (ld, t, def, fr) -> LK.put_supervisor_goal(ld, t, def, fr, false),
        (ld, t, def, fr) -> LK.put_frame_goal(ld, t, fr)
    )
        gd, ld, _ = _lb_engine(1)
        def, fr, argv = _lb_frame(gd, ld, 2)
        a = _lb_aw(ld, :a)
        ld.slots[argv + 2] = a
        t = LK.PL_new_term_ref(ld)
        m = LK.Mark(ld)
        @test put!(ld, t, def, fr)
        @test LK.isRef(ld.slots[argv + 1])
        p = LK.unRef(ld.slots[argv + 1])
        @test ld.gstack[p] == 0 && ld.gstack[p + 1] == a         # the goal p(_, a)
        @test ld.gstack[p - 1] == LK.lookupFunctorDef(ld.functors, _lb_aw(ld, :p), 2)
        @test (LK.TRAIL_LOCAL, argv + 1) in _lb_trail(ld, m.trailtop)
        LK.Undo!(ld, m)
        @test ld.slots[argv + 1] == 0 && ld.slots[argv + 2] == a
    end
end

@testset "unifyVar: a clause variable in a slot is bound to the cell" begin
    gd, ld, i = _lb_engine(1)
    g = LK.allocGlobalCells!(ld, 1)
    m = LK.Mark(ld)
    def = LK.lookupProcedure(lk_sym(_LB, :uv), 0, LK.MODULE_user(gd)).definition
    cl = LK.Clause{_LB}(
        def, LK.gen_t(0), LK.GEN_INFINITE, LK.clsize_t(1), LK.clsize_t(1), UInt32(0),
        LK.code[], _LB[],
        LK.Procedure{_LB}[], UInt32(0), UInt32(0), UInt32(0), LK.clsize_t(0)
    )
    @test LK.unifyVar(LK.decompileInfo{_LB}(ld, cl, 1, i), g, LK.VAROFFSET(0))
    @test ld.slots[i + 1] == LK.makeRefG(g) && ld.gstack[g] == 0     # v < var fails: Trail(v, makeRefG(var))
    @test _lb_trail(ld, m.trailtop) == [(LK.TRAIL_LOCAL, i + 1)]
end

@testset "import_cells!: no word names a slot" begin
    _, ld, i = _lb_engine(1)
    ex = LK.cell_export{_LB}()
    v = LK.export_cells(ld, ex, -(i + 1))
    @test_throws AssertionError LK.import_cells!(ld, ex, v)
end

@testset "assign_in_dict: a local or younger variable is bound to the dict's cell, an older one referenced" begin
    _, ld, i = _lb_engine(1)
    old = LK.allocGlobalCells!(ld, 1)
    dp = LK.allocGlobalCells!(ld, 3)
    young = LK.allocGlobalCells!(ld, 1)
    m = LK.Mark(ld)
    LK.assign_in_dict(ld, dp, -(i + 1))
    @test ld.gstack[dp] == 0 && ld.slots[i + 1] == LK.makeRefG(dp)
    @test _lb_trail(ld, m.trailtop) == [(LK.TRAIL_LOCAL, i + 1)]
    LK.assign_in_dict(ld, dp + 1, young)
    @test ld.gstack[dp + 1] == 0 && ld.gstack[young] == LK.makeRefG(dp + 1)
    LK.assign_in_dict(ld, dp + 2, old)
    @test ld.gstack[dp + 2] == LK.makeRefG(old) && ld.gstack[old] == 0
    LK.Undo!(ld, m)
    @test ld.slots[i + 1] == 0 && ld.gstack[young] == 0
end

@testset "_dict_link!: a local variable is globalised; a cell and a word are linked" begin
    _, ld, i = _lb_engine(1)
    g = LK.allocGlobalCells!(ld, 1)
    dp = LK.allocGlobalCells!(ld, 3)
    ld.gstack[dp + 2] = _lb_aw(ld, :a)
    top = ld.gTop
    LK._dict_link!(ld, dp, -(i + 1))
    @test ld.gTop == top + 1 && ld.gstack[top + 1] == 0
    @test ld.gstack[dp] == ld.slots[i + 1] == LK.makeRefG(top + 1)
    LK._dict_link!(ld, dp + 1, g)
    @test ld.gstack[dp + 1] == LK.makeRefG(g)
    LK._dict_link!(ld, dp + 1, dp + 2)
    @test ld.gstack[dp + 1] == _lb_aw(ld, :a)
end

@testset "compile_term_to_heap: a root variable in a slot records as a global one and stays unbound" begin
    _, ld, i = _lb_engine(2)
    g = LK.allocGlobalCells!(ld, 1)
    ld.slots[i + 2] = LK.makeRefG(g)
    r1 = LK.compileTermToHeap(ld, i, LK.R_NOLOCK)
    r2 = LK.compileTermToHeap(ld, i + 1, LK.R_NOLOCK)
    @test ld.slots[i + 1] == 0 && ld.gstack[g] == 0
    @test r1.nvars == r2.nvars == 1 && r1.code == r2.code && r1.gsize == r2.gsize
    c = LK.PL_new_term_ref(ld)
    @test LK.copyRecordToGlobal(ld, c, r1) && LK._slot_is_var(ld, c + 1)
end
