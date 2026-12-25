# ORIGINAL: S13TAB6 — functions of pl-trie.c and pl-tabling.c that differed from the pin 18168e629eab, each with the state upstream's code
# leaves. swipl shows none of these fields, so the expected values are read from the C text; a row that swipl answers says so.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — tries, their nodes and the table trail: src/pl-trie.jl, src/pl-tabling.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _T6 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _t6_world()
    gd = LK.PL_global_data{_T6}()
    ld = LK.PL_local_data{_T6}(gd)
    ld.GD = gd
    return gd, ld
end

"The word of a new atom named `name`, registered once."
function _t6_atom(ld, name)
    w = LK._atom_word!(ld, LK.PL_new_atom(ld, Vector{UInt8}(codeunits(name))))
    LK.PL_register_atom(ld.atoms, w)                    # the word of an engine's cache holds no reference
    return w
end
"The references of the atom of the word `w`, without the flags of the word."
_t6_refs(ld, w) =
    LK.ATOM_REF_COUNT(@atomic LK.fetchAtomArray(ld.atoms, LK.indexAtom(w)).references)

@testset "S13TAB6: a nested trail keeps the references of its tables when it is merged (pl-tabling.c merge_tabling_trail)" begin
    gd, ld = _t6_world()
    w = _t6_atom(ld, "s13tab6_merge")
    r = _t6_refs(ld, w)
    into, from = LK.tbl_trail(), LK.tbl_trail()
    from.tables[w] = LK.TT_TBL_INVALIDATE
    push!(from.actions, LK.tbl_trail_answer(1, 1, 7))
    LK.merge_tabling_trail(into, from)
    @test _t6_refs(ld, w) == r
    @test isempty(into.tables)
    @test length(into.actions) == 1 && isempty(from.actions)
end

@testset "S13TAB6: trie_discard_nodes asks for a clause and for no reference (pl-trie.c trie_discard_nodes)" begin
    gd, ld = _t6_world()
    tr = LK.trie_create(_T6)
    LK.insert_child(tr, 1, _t6_atom(ld, "s13tab6_discard"), ld)
    tr.flags |= LK.TRIE_DISCARDABLE
    @test_throws AssertionError LK.trie_discard_nodes(gd, tr, ld)       # no clause
    tr.clause = LK.ATOM_trienode
    LK.acquire_trie(tr)
    @test_throws AssertionError LK.trie_discard_nodes(gd, tr, ld)       # somebody walks the nodes
    @test (tr.flags & LK.TRIE_DISCARDABLE) != 0
    @test LK.trie_has_children(tr.nodes[1])
    LK.release_trie(gd, tr, ld)
    LK.trie_discard_nodes(gd, tr, ld)
    @test (tr.flags & (LK.TRIE_DISCARDABLE | LK.TRIE_DISCARDED)) == LK.TRIE_DISCARDED
    @test !LK.trie_has_children(tr.nodes[1])
end

@testset "S13TAB6: trie_restore_nodes without a foreign frame gives the trie back as it was (pl-trie.c trie_restore_nodes)" begin
    gd, ld = _t6_world()
    LK.PL_open_foreign_frame(ld)
    tr = LK.trie_create(_T6)
    tr.clause = LK.ATOM_trienode
    tr.value_count = 3
    tr.flags |= LK.TRIE_DISCARDED
    top, context = ld.lTop, ld.fli_context
    ld.atoms_gc_active = true                               # PL_open_foreign_frame() answers 0
    @test !LK.trie_restore_nodes(gd, ld, tr)
    ld.atoms_gc_active = false
    @test tr.value_count == 3
    @test (tr.flags & LK.TRIE_DISCARDED) != 0
    @test (ld.lTop, ld.fli_context) == (top, context)
end

@testset "S13TAB6: stat_trie holds the trie while it counts (pl-trie.c stat_trie)" begin
    gd, ld = _t6_world()
    tr = LK.trie_create(_T6)
    LK.insert_child(tr, 1, _t6_atom(ld, "s13tab6_stat"), ld)
    @test LK.stat_trie(gd, tr, ld).nodes == 2
    @test (@atomic tr.references) == 0
    @test LK.trie_has_children(tr.nodes[1])
    tr.magic = LK.TRIE_CMAGIC                               # destroyed while it is counted: the last release empties it
    @test LK.stat_trie(gd, tr, ld).nodes == 2
    @test (@atomic tr.references) == 0
    @test !LK.trie_has_children(tr.nodes[1])
end

"`'\$trie_property'(Trie, size(_))` on `tr`: the answer, and what it writes to the error stream."
function _t6_size(gd, ld, tr, errors)
    args = LK.PL_new_term_refs(ld, 2)
    @test LK.unify_trie(gd, ld, args, tr)
    size1 = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, LK.mk_sym(_T6, :size)), 1)
    @test LK.PL_put_functor(ld, args + 1, size1)
    ctx = LK.foreign_context{_T6}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    rc = LK.pl_trie_property2_va(ld, args, 2, ctx)
    return rc, String(take!(errors))
end

@testset "S13TAB6: the size of a private table compares its counts with the administration (pl-trie.c \$trie_property/2)" begin
    gd, ld = _t6_world()
    errors = IOBuffer()
    LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, errors)
    LK.PL_open_foreign_frame(ld)
    tr = LK.trie_create(_T6)
    id = LK.insert_child(tr, 1, _t6_atom(ld, "s13tab6_size"), ld)
    @test LK.set_trie_value_word(gd, tr, id, LK.ATOM_trienode, ld)
    @test _t6_size(gd, ld, tr, errors) == (LK.FTRUE, "")
    tr.node_count += 1
    tr.value_count += 2
    @test _t6_size(gd, ld, tr, errors) == (LK.FTRUE, "")    # no pool of this thread: another one may add nodes
    pool = LK.new_alloc_pool("s13tab6", 1 << 20)
    tr.alloc_pool = pool
    ld.tabling.node_pool = pool
    nodes = "OOPS: trie_property/2: counted 2 nodes, admin says 3\n"
    values = "OOPS: trie_property/2: counted 1 values, admin says 3\n"
    @test _t6_size(gd, ld, tr, errors) == (LK.FTRUE, nodes * values)
    tr.flags |= LK.TRIE_DISCARDED                           # the values are in the clause
    @test _t6_size(gd, ld, tr, errors) == (LK.FTRUE, nodes)
end

@testset "S13TAB6: compile_trie without a foreign frame answers `error` and leaves the trie as it is (pl-trie.c compile_trie)" begin
    gd, ld = _t6_world()
    LK.PL_open_foreign_frame(ld)
    tr = LK.trie_create(_T6)
    id = LK.insert_child(tr, 1, _t6_atom(ld, "s13tab6_compile"), ld)
    @test LK.set_trie_value_word(gd, tr, id, LK.ATOM_trienode, ld)
    ld.atoms_gc_active = true                               # PL_open_foreign_frame() answers 0
    def = gd.procedures_trie_gen_compiled2.definition
    @test LK.compile_trie(gd, ld, def, tr) == LK._atom_word!(ld, LK.mk_sym(_T6, :error))
    ld.atoms_gc_active = false
    @test tr.clause == 0
end
