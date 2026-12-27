# ORIGINAL: S13TRIEROWS3 — white-box rows for the sites of pl-tabling.c that hand `ld` to the atom releases (pl-atom.c
# `unregister_atom`: with an LD the atom whose count reaches 0 is recorded in `LD->atoms.unregistering`): drop_intermediate_tables,
# abolish_table, reset_table_bulk, the `!delays_done` arm of empty_variant_table, the answer-adding functions, table_complete_all,
# reeval_complete and its node form. swipl shows no such field, so the expected values are read from the C text at the pin
# 18168e629eab. The functions are called directly and the state is set by hand: no program reaches these states one at a time.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — atom releases of the tables: src/pl-tabling.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _T3 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A database, its local data (with `ld.GD` set, as `PL_open_query` does) and an open foreign frame."
function _t3_new()
    gd = LK.PL_global_data{_T3}()
    ld = LK.PL_local_data{_T3}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"The references of the atom of the word `w`, without the flags of the word."
_t3_refs(ld, w) =
    LK.ATOM_REF_COUNT(@atomic LK.fetchAtomArray(ld.atoms, LK.indexAtom(w)).references)

"The word of a new atom named `name`, registered once (by the test)."
function _t3_atom(ld, name::String)
    a = LK.PL_new_atom(ld, Vector{UInt8}(codeunits(name)))
    w = LK._atom_word!(ld, a)
    LK.PL_register_atom(ld.atoms, w)                    # the word of an engine's cache holds no reference
    @test LK.indexAtom(w) >= ld.atoms.builtin
    @test _t3_refs(ld, w) == 1
    return w
end

"A new atom whose only reference is for whoever is given it (the test keeps none)."
function _t3_loose(ld, name::String)
    w = _t3_atom(ld, name)
    LK.PL_unregister_atom(ld.atoms, w)
    return w
end

"An atom word that is never counted: a key or a variant that releases nothing."
const _T3_STATIC = LK.consTagged(1, LK.TAG_ATOM | LK.STG_STATIC)

"A trie the database knows with a child of the root keyed by a new atom; the node holds the only reference of it."
function _t3_node(gd, ld, name::String)
    tr = LK.trie_create(_T3)
    w = _t3_atom(ld, name)
    nid = LK.insert_child(tr, 1, w, ld)
    LK.PL_unregister_atom(ld.atoms, w)
    @test _t3_refs(ld, w) == 1
    LK.trie_serial!(gd, tr)
    return tr, nid, w
end

"A variant table with one variant, keyed by `key`, whose value is the answer trie `atrie`."
function _t3_variant(gd, ld, atrie, key::LK.word=_T3_STATIC)
    vtrie = LK.trie_create(_T3)
    vtrie.flags |= LK.TRIE_ISVARIANT
    vtrie.registry = gd.tries
    ld.tabling.variant_table = LK.trie_serial!(gd, vtrie)
    nid = LK.insert_child(vtrie, 1, key, ld)
    vtrie.nodes[nid].value = LK.triePtrValue(atrie)
    vtrie.nodes[nid].flags |= LK.TN_PRIMARY
    vtrie.value_count = 1
    atrie.variant = nid
    return vtrie
end

"A completed child of a new root component that may drop the answer trie `atrie`, its cost set so that it is dropped."
function _t3_droppable(ld, atrie)
    root = LK.tbl_component{_T3}()
    c = LK.tbl_component{_T3}()
    c.status = LK.SCC_COMPLETED
    c.inferences = 100
    root.children = LK.component_set{LK.tbl_component{_T3}}([c])
    ld.table_flags_drop_intermediate = 1
    LK.droppable_table(ld, c, atrie)                # the symbol: trie_symbol's reference and the component's
    c.drop_size = LK.TABLE_DROP_MIN_SIZE
    return root, c
end

"A new term reference holding the integer `i`."
function _t3_int(ld, i::Int)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_integer(ld, t, i)
    return t
end

"A new term reference holding `[]`."
function _t3_nil(ld)
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_nil(ld, t)
    return t
end

# ---- drop_intermediate_tables -------------------------------------------------------------------------------------------------

@testset "drop_intermediate_tables deletes the dropped table's variant with ld (S13TRIEROWS3-1)" begin
    gd, ld = _t3_new()
    atrie, _, w = _t3_node(gd, ld, "t3_drop_key")
    _t3_variant(gd, ld, atrie)
    root, c = _t3_droppable(ld, atrie)
    symbol = LK.trie_symbol(gd, atrie)
    LK.PL_register_atom(ld.atoms, symbol)           # neither release of the symbol is the last one
    @atomic ld.atoms_unregistering = LK.word(0)
    LK.drop_intermediate_tables(ld, root)
    @test c.drop_symbol === nothing
    @test atrie.variant == 0
    @test _t3_refs(ld, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end

@testset "drop_intermediate_tables releases the component's symbol with ld (S13TRIEROWS3-2)" begin
    gd, ld = _t3_new()
    atrie = LK.trie_create(_T3)
    LK.trie_serial!(gd, atrie)
    root, c = _t3_droppable(ld, atrie)              # no variant table: nothing is deleted
    symbol = LK.trie_symbol(gd, atrie)
    LK.PL_unregister_atom(ld.atoms, symbol)         # the component's reference is the last
    @test _t3_refs(ld, symbol) == 1
    @atomic ld.atoms_unregistering = LK.word(0)
    LK.drop_intermediate_tables(ld, root)
    @test c.drop_symbol === nothing
    @test _t3_refs(ld, symbol) == 0
    @test (@atomic ld.atoms_unregistering) == symbol
end

# ---- abolish_table, reset_table_bulk, empty_variant_table ---------------------------------------------------------------------

@testset "abolish_table deletes the variant with ld (S13TRIEROWS3-3)" begin
    gd, ld = _t3_new()
    atrie = LK.trie_create(_T3)
    LK.trie_serial!(gd, atrie)
    key = _t3_loose(ld, "t3_abolish_variant")
    _t3_variant(gd, ld, atrie, key)
    @atomic ld.atoms_unregistering = LK.word(0)
    @test LK.abolish_table(ld, atrie)
    @test _t3_refs(ld, key) == 0
    @test (@atomic ld.atoms_unregistering) == key
end

@testset "reset_table_bulk resets the answer table with ld (S13TRIEROWS3-4)" begin
    gd, ld = _t3_new()
    atrie, _, w = _t3_node(gd, ld, "t3_bulk_key")
    @atomic ld.atoms_unregistering = LK.word(0)
    LK.reset_table_bulk(ld, LK.triePtrValue(atrie), nothing, Ref(0))
    @test _t3_refs(ld, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end

@testset "empty_variant_table with delays to do takes the values with ld (S13TRIEROWS3-5)" begin
    gd, ld = _t3_new()
    atrie = LK.trie_create(_T3)                     # no symbol and no keys: its release records nothing
    LK.trie_serial!(gd, atrie)
    key = _t3_loose(ld, "t3_take_variant")
    vtrie = _t3_variant(gd, ld, atrie, key)
    @atomic ld.atoms_unregistering = LK.word(0)
    LK.empty_variant_table(ld, vtrie, false)
    @test _t3_refs(ld, key) == 0
    @test (@atomic ld.atoms_unregistering) == key
end

@testset "empty_variant_table with delays to do releases the taken values with ld (S13TRIEROWS3-6)" begin
    gd, ld = _t3_new()
    atrie = LK.trie_create(_T3)
    symbol = LK.trie_symbol(gd, atrie)              # the variant table's reference
    @test _t3_refs(ld, symbol) == 1
    vtrie = _t3_variant(gd, ld, atrie)
    @atomic ld.atoms_unregistering = LK.word(0)
    LK.empty_variant_table(ld, vtrie, false)
    @test _t3_refs(ld, symbol) == 0
    @test (@atomic ld.atoms_unregistering) == symbol
end

# ---- the answer-adding functions ----------------------------------------------------------------------------------------------

# The atom stands in for the clause reference of a compiled answer trie: the new value discards the clause.
@testset "tbl_add_answer_found sets the new answer's value with ld (S13TRIEROWS3-7)" begin
    gd, ld = _t3_new()
    atrie = LK.trie_create(_T3)
    LK.trie_serial!(gd, atrie)
    nid = LK.insert_child(atrie, 1, _T3_STATIC, ld)
    wl = LK.new_worklist(ld, atrie)
    wl.predicate = gd.procedures_trie_gen_compiled2.definition::LK.Definition{_T3}
    wl.executing = true                             # not added to the component's global worklist
    cl = _t3_atom(ld, "t3_found_clause")            # the trie takes over the reference, as `lookup_clref`'s (pl-trie.c:5130)
    atrie.clause = cl
    answer = _t3_int(ld, 1)
    delays = _t3_nil(ld)
    @atomic ld.atoms_unregistering = LK.word(0)
    @test LK.tbl_add_answer_found(ld, wl, answer, delays, 1, nid) == LK.TBL_ANSWER_NEW
    @test atrie.clause == 0
    @test _t3_refs(ld, cl) == 0
    @test (@atomic ld.atoms_unregistering) == cl
end

@testset "add_subsuming_answer deletes the subsumed answer with ld (S13TRIEROWS3-8)" begin
    gd, ld = _t3_new()
    atrie = LK.trie_create(_T3)
    LK.trie_serial!(gd, atrie)
    old = LK.insert_child(atrie, 1, _T3_STATIC, ld)
    v = _t3_atom(ld, "t3_subsumed_value")
    LK.set_trie_value_word(gd, atrie, old, v, ld)
    LK.PL_unregister_atom(ld.atoms, v)              # the old answer holds the only reference
    skel = _t3_int(ld, 1)
    margs = _t3_int(ld, 2)
    delays = _t3_nil(ld)
    @atomic ld.atoms_unregistering = LK.word(0)
    @test LK.add_subsuming_answer(ld, nothing, atrie, 1, skel, old, margs, delays) != 0
    @test _t3_refs(ld, v) == 0
    @test (@atomic ld.atoms_unregistering) == v
end

@testset "wkl_mode_add_answer sets the new root's value with ld (S13TRIEROWS3-9)" begin
    gd, ld = _t3_new()
    atrie = LK.trie_create(_T3)
    LK.trie_serial!(gd, atrie)
    av = LK.PL_new_term_refs(ld, 2)
    @test LK.PL_put_integer(ld, av, 1)
    @test LK.PL_put_integer(ld, av + 1, 2)
    answer = LK.PL_new_term_ref(ld)
    slash = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, LK.mk_sym(_T3, :/)), 2)
    LK.PL_cons_functor_v(ld, answer, slash, av)
    delays = _t3_nil(ld)
    cl = _t3_atom(ld, "t3_mode_clause")             # the trie takes over the reference
    atrie.clause = cl
    @atomic ld.atoms_unregistering = LK.word(0)
    @test LK.wkl_mode_add_answer(ld, nothing, atrie, answer, delays) != 0
    @test atrie.clause == 0
    @test _t3_refs(ld, cl) == 0
    @test (@atomic ld.atoms_unregistering) == cl
end

# ---- table_complete_all -------------------------------------------------------------------------------------------------------

# The leader has a clause already (an atom the test keeps) and no clause behind it, so completion discards its nodes.
@testset "table_complete_all discards the compiled leader's nodes with ld (S13TRIEROWS3-10)" begin
    gd, ld = _t3_new()
    leader, _, w = _t3_node(gd, ld, "t3_leader_key")
    leader.clause = _t3_atom(ld, "t3_leader_clause")
    leader.flags |= LK.TRIE_DISCARDABLE
    c = LK.tbl_component{_T3}()
    c.leader = leader.serial
    ld.tabling.component = c
    ld.tabling.has_scheduling_component = true
    ld.tabling.active_components = 1
    ld.table_flags_drop_intermediate = 0
    a = LK.PL_new_term_refs(ld, 3)
    LK.PL_put_int64(ld, a, LK.tbl_pointer!(ld, c))
    @atomic ld.atoms_unregistering = LK.word(0)
    @test LK.table_complete_all(ld, a, a + 1, a + 2, 0)
    @test (leader.flags & LK.TRIE_DISCARDED) != 0
    @test _t3_refs(ld, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end

# ---- reeval_complete ----------------------------------------------------------------------------------------------------------

"Make `atrie` a table that is being re-evaluated and had one answer before."
function _t3_reevaluating!(atrie)
    n = LK.idg_node{_T3}(atrie.serial)
    n.reevaluating = true
    n.answer_count = 1
    atrie.IDG = n
    return n
end

@testset "reeval_complete discards the changed table's clause with ld (S13TRIEROWS3-11)" begin
    gd, ld = _t3_new()
    atrie = LK.trie_create(_T3)                     # no nodes: the pruning that follows releases nothing
    LK.trie_serial!(gd, atrie)
    n = _t3_reevaluating!(atrie)
    cl = _t3_atom(ld, "t3_reeval_clause")           # the trie takes over the reference
    atrie.clause = cl
    @atomic ld.atoms_unregistering = LK.word(0)
    LK.reeval_complete(ld, atrie)
    @test n.reevaluating && !n.force_reeval && !n.aborted   # `wls_reeval_complete` clears it (pl-tabling.c:6251)
    @test atrie.clause == 0
    @test _t3_refs(ld, cl) == 0
    @test (@atomic ld.atoms_unregistering) == cl
end

@testset "reeval_complete prunes the changed table with ld" begin
    gd, ld = _t3_new()
    atrie, _, w = _t3_node(gd, ld, "t3_reeval_pruned_key")   # a node without a value
    _t3_reevaluating!(atrie)
    @atomic ld.atoms_unregistering = LK.word(0)
    LK.reeval_complete(ld, atrie)
    @test _t3_refs(ld, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end

@testset "reeval_complete_node deletes a removed answer with ld (S13TRIEROWS3-12)" begin
    gd, ld = _t3_new()
    atrie = LK.trie_create(_T3)
    LK.trie_serial!(gd, atrie)
    nid = LK.insert_child(atrie, 1, _T3_STATIC, ld)
    v = _t3_atom(ld, "t3_removed_value")
    LK.set_trie_value_word(gd, atrie, nid, v, ld)
    LK.PL_unregister_atom(ld.atoms, v)              # the answer holds the only reference
    atrie.nodes[nid].flags |= LK.TN_IDG_DELETED | LK.TN_IDG_UNCONDITIONAL
    @atomic ld.atoms_unregistering = LK.word(0)
    LK.reeval_complete_node(ld, atrie, nid)
    @test _t3_refs(ld, v) == 0
    @test (@atomic ld.atoms_unregistering) == v
end
