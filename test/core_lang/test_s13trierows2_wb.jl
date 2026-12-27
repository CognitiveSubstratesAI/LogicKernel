# ORIGINAL: S13TRIEROWS2 — white-box rows for the remaining sites of pl-trie.c that hand `ld` to the atom releases (pl-atom.c
# `unregister_atom`: with an LD the atom whose count reaches 0 is recorded in `LD->atoms.unregistering`): trie_insert, the exits of
# trie_gen_raw, trie_lookup_delete, trie_restore_nodes and release_trie_ref. swipl shows no such field, so the expected values are
# read from the C text at the pin 18168e629eab. The functions are called directly; where the state cannot be reached from a
# program it is set by hand, and the testset says so.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — atom releases of the tries: src/pl-trie.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _T2 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A database, its local data (with `ld.GD` set, as `PL_open_query` does) and an open foreign frame."
function _t2_new()
    gd = LK.PL_global_data{_T2}()
    ld = LK.PL_local_data{_T2}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"The references of the atom of the word `w`, without the flags of the word."
_t2_refs(ld, w) =
    LK.ATOM_REF_COUNT(@atomic LK.fetchAtomArray(ld.atoms, LK.indexAtom(w)).references)

"The word of a new atom named `name`, registered `refs` times (0: whoever takes it holds the only reference)."
function _t2_atom(ld, name::String, refs::Int=0)
    a = LK.PL_new_atom(ld, Vector{UInt8}(codeunits(name)))
    w = LK._atom_word!(ld, a)
    LK.PL_register_atom(ld.atoms, w)                    # the word of an engine's cache holds no reference
    @test LK.indexAtom(w) >= ld.atoms.builtin
    refs == 0 && LK.PL_unregister_atom(ld.atoms, w)
    return w
end

"A new term reference holding the atom of the word `w`."
function _t2_ref(ld, w)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_atom(ld, t, LK._atom_value(ld, w))
    return t
end

"A new term reference holding the integer `i`."
function _t2_int(ld, i::Int)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_integer(ld, t, i)
    return t
end

"A trie the database knows, and a term reference holding its blob."
function _t2_trie(gd, ld)
    tr = LK.trie_create(_T2)
    LK.trie_serial!(gd, tr)
    return tr, _t2_ref(ld, LK.trie_symbol(gd, tr))
end

# ---- trie_insert ----------------------------------------------------------------------------------------------------------------

@testset "trie_insert with update releases the old value's atom (S13TRIEAG-44)" begin
    gd, ld = _t2_new()
    _, t = _t2_trie(gd, ld)
    v = _t2_atom(ld, "t2_old_value")
    k = _t2_int(ld, 1)
    @test LK.trie_insert(gd, ld, t, k, _t2_ref(ld, v), false, nothing)[1]
    @test _t2_refs(ld, v) == 1
    new = _t2_int(ld, 2)
    @atomic ld.atoms_unregistering = LK.word(0)
    @test LK.trie_insert(gd, ld, t, k, new, true, nothing)[1]
    @test _t2_refs(ld, v) == 0
    @test (@atomic ld.atoms_unregistering) == v
end

# The atom stands in for the clause reference of a compiled trie (set by hand, with no clause behind it): the discard gives it up.
@testset "trie_insert discards the compiled clause with ld, on update and on a new key (S13TRIEAG-45, -46)" begin
    for update in (true, false)
        gd, ld = _t2_new()
        tr, t = _t2_trie(gd, ld)
        @test LK.trie_insert(gd, ld, t, _t2_int(ld, 1), _t2_int(ld, 2), false, nothing)[1]
        c = _t2_atom(ld, "t2_clause_$(update)")
        LK.PL_register_atom(ld.atoms, c)
        tr.clause = c
        k = _t2_int(ld, update ? 1 : 3)
        new = _t2_int(ld, 4)
        @atomic ld.atoms_unregistering = LK.word(0)
        @test LK.trie_insert(gd, ld, t, k, new, update, nothing)[1]
        @test tr.clause == 0
        @test _t2_refs(ld, c) == 0
        @test (@atomic ld.atoms_unregistering) == c
    end
end

# ---- trie_gen_raw -------------------------------------------------------------------------------------------------------------

"A child of the root keyed by a new atom that only the node holds; with `value` it is an answer of the trie."
function _t2_child(ld, tr, name::String, value::Bool)
    w = _t2_atom(ld, name)
    nid = LK.insert_child(tr, 1, w, ld)
    if value
        tr.nodes[nid].value = LK.ATOM_trienode
        tr.nodes[nid].flags |= LK.TN_PRIMARY
        tr.value_count += 1
    end
    @test _t2_refs(ld, w) == 1
    return w
end

"Call the enumeration of `tr` from its root with the control `action` and the context word `context`."
_t2_gen(ld, tr, key, action, context::UInt=UInt(0)) = LK.trie_gen_raw(
    ld, tr, 1, key, LK.term_t(0), LK.term_t(0), 0,
    LK.foreign_context{_T2}(action, context, nothing)
)

"""
A destroyed trie with two answers whose first one has been given: the enumeration holds the only reference of the trie. Returns
the trie, the atoms, the key term, the frame to rewind to (what backtracking does), the context word and the state.
"""
function _t2_enum(gd, ld, name::String)
    tr = LK.trie_create(_T2)
    ws = [_t2_child(ld, tr, "t2_$(name)_$(i)", true) for i in 1:2]
    key = LK.PL_new_term_ref(ld)
    mark = LK.PL_open_foreign_frame(ld)
    context = _t2_gen(ld, tr, key, LK.FRG_FIRST_CALL)
    @test context > LK.FTRUE                                # PL_retry_address
    LK.trie_destroy(gd, tr, ld)
    @test all(w -> _t2_refs(ld, w) == 1, ws)                # not emptied while the enumeration holds it
    st = ld.trie_gens.states[Int(context >> LK.FRG_REDO_BITS)]
    LK.PL_rewind_foreign_frame(ld, mark)
    @atomic ld.atoms_unregistering = LK.word(0)
    return tr, ws, key, context, st
end

"The exit freed the state, and the trie was emptied with `ld`."
function _t2_emptied(ld, ws, st)
    @test st.tr === nothing
    @test all(w -> _t2_refs(ld, w) == 0, ws)
    @test (@atomic ld.atoms_unregistering) in ws
end

# `magic` is set by hand: a program cannot start the enumeration of a destroyed trie.
@testset "trie_gen: a first call that finds no answer releases the trie with ld (S13TRIEAG-52, -53)" begin
    gd, ld = _t2_new()
    tr = LK.trie_create(_T2)
    w = _t2_child(ld, tr, "t2_no_answer", false)
    tr.magic = LK.TRIE_CMAGIC
    key = LK.PL_new_term_ref(ld)
    @atomic ld.atoms_unregistering = LK.word(0)
    @test _t2_gen(ld, tr, key, LK.FRG_FIRST_CALL) == LK.FFALSE
    @test (@atomic tr.references) == 0
    @test _t2_refs(ld, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end

# The choice stack is emptied by hand, with `resume` set: the redo then finds no next choice before its loop.
@testset "trie_gen: a redo with no choice left releases the trie with ld (S13TRIEAG-54, -55)" begin
    gd, ld = _t2_new()
    _, ws, key, context, st = _t2_enum(gd, ld, "resume")
    st.resume = true
    st.nch = 0
    @test _t2_gen(ld, st.tr, key, LK.FRG_REDO, context) == LK.FFALSE
    _t2_emptied(ld, ws, st)
end

# The first choice's key is replaced by hand with a pop key, which `unify_key` cannot take off its empty stack.
@testset "trie_gen: an exception in the answer loop releases the trie with ld (S13TRIEAG-59)" begin
    gd, ld = _t2_new()
    _, ws, key, context, st = _t2_enum(gd, ld, "throw")
    st.choices[1].key = LK.TRIE_KEY_POP(1)
    @test_throws BoundsError _t2_gen(ld, st.tr, key, LK.FRG_REDO, context)
    _t2_emptied(ld, ws, st)
end

@testset "trie_gen: answers deleted after they were found end the loop, which releases the trie with ld (S13TRIEAG-60)" begin
    gd, ld = _t2_new()
    tr, ws, key, context, st = _t2_enum(gd, ld, "deleted")
    nid = LK.gen_state_leaf(st)
    tr.nodes[nid].flags &= ~LK.TN_PRIMARY
    @test _t2_gen(ld, tr, key, LK.FRG_REDO, context) == LK.FFALSE
    _t2_emptied(ld, ws, st)
end

# ---- trie_lookup_delete, trie_restore_nodes, release_trie_ref -------------------------------------------------------------------

@testset "trie_lookup_delete deletes the value's node with ld (S13TRIEAG-61)" begin
    gd, ld = _t2_new()
    tr, t = _t2_trie(gd, ld)
    w = _t2_atom(ld, "t2_nested_value")
    index = _t2_int(ld, 1)
    value = _t2_ref(ld, w)
    args = LK.PL_new_term_refs(ld, 3)
    for (i, h) in enumerate((t, index, value))
        @test LK.PL_put_term(ld, args + i - 1, h)
    end
    rc, root = LK.trie_lookup(ld, tr, 0, -(index + 1), true, nothing)
    @test rc == 1
    rc, nid = LK.trie_lookup(ld, tr, root, -(value + 1), true, nothing)
    @test rc == 1
    tr.nodes[nid].value = LK.ATOM_trienode
    tr.nodes[nid].flags |= LK.TN_PRIMARY
    tr.value_count = 1
    @test _t2_refs(ld, w) == 1
    @atomic ld.atoms_unregistering = LK.word(0)
    ctx = LK.foreign_context{_T2}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    @test LK.pl_trie_lookup_delete3_va(ld, args, 3, ctx) == LK.FTRUE
    @test _t2_refs(ld, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end

# The atom in `clause` is no clause reference (set by hand), so running `trie_gen_compiled/2` over it raises: the restore fails
# and clears what it had built, here the node put in the trie before the call.
@testset "trie_restore_nodes clears the nodes of a failed restore with ld (S13TRIEAG-9)" begin
    f = joinpath(mktempdir(), "t2_restore.pl")
    write(f, "t2_loaded.\n")
    gd = LK.PL_global_data{_T2}()
    ld = LK.PL_local_data{_T2}(gd)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    tr = LK.trie_create(_T2)
    w = _t2_child(ld, tr, "t2_restore_key", false)
    tr.clause = _t2_atom(ld, "t2_no_clause", 1)
    tr.flags |= LK.TRIE_DISCARDED
    @atomic ld.atoms_unregistering = LK.word(0)
    @test !LK.trie_restore_nodes(gd, ld, tr)
    @test _t2_refs(ld, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end

@testset "release_trie_ref destroys the trie with ld (S13TRIEAG-64)" begin
    gd, ld = _t2_new()
    tr, _ = _t2_trie(gd, ld)
    w = _t2_child(ld, tr, "t2_released_trie", false)
    symbol = LK.trie_symbol(gd, tr)
    @atomic ld.atoms_unregistering = LK.word(0)
    @test LK.release_trie_ref(gd, symbol, ld)
    @test tr.magic == LK.TRIE_CMAGIC
    @test _t2_refs(ld, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end
