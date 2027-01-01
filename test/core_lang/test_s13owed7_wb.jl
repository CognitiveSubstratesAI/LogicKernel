# ORIGINAL: S13OWED7 — white-box test for the calls of S13TRIEAG that leave `ld` out (pl-atom.c unregister_atom: GET_LD, HAS_LD): a
# dropped reference that reaches 0 is noted in `LD->atoms.unregistering` only when the engine is passed. swipl shows no such field, so the
# expected values are read from the C code (pl-trie.c prune_trie, prune_node, trie_gen_raw, clear_trie_state), on every term type.
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — atom releases of a trie: src/pl-trie.jl, src/pl-atom.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"The reference count of the atom of the word `w`."
_o7_refs(gd, w) =
    Int(
        LK.ATOM_REF_COUNT((@atomic LK.fetchAtomArray(gd.atoms, LK.indexAtom(w)).references))
    )

"An engine."
function _o7_engine(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    ld.GD = gd
    return gd, ld
end

"A new atom named `name` with the word of it, without a reference."
function _o7_atom(ld::LK.PL_local_data{T}, name::String) where {T}
    a = LK.PL_new_atom(ld, Vector{UInt8}(codeunits(name)))
    return a, LK._atom_word!(ld, a)
end

"Make `nid` a value node of a set trie."
function _o7_value!(tr, nid)
    tr.nodes[nid].value = LK.ATOM_trienode
    tr.nodes[nid].flags |= LK.TN_PRIMARY
    tr.value_count += 1
    return nothing
end

"The child of `parent` under a new atom key that only the trie references."
function _o7_key!(gd, ld, tr, parent, name)
    _, w = _o7_atom(ld, name)
    n = LK.insert_child(tr, parent, w, ld)
    @test _o7_refs(gd, w) == 1
    return n, w
end

"""A trie with a handle and `keys` value nodes below the root, compiled: its clause holds the only reference of the clause
symbol. Every change that discards the clause releases that symbol."""
function _o7_compiled(::Type{T}, name::String, keys::Int=1) where {T}
    gd, ld = _o7_engine(T)
    t0 = LK.PL_new_term_ref(ld)
    ctx = LK.foreign_context{T}(0, UInt(0), nothing)
    @test LK.pl_trie_new1_va(ld, t0, 1, ctx) == LK.FTRUE
    tr = LK.get_trie(gd, ld, t0)
    atoms = Any[]
    nodes = Int[]
    for i in 1:keys
        a, w = _o7_atom(ld, "$(name)_key$(i)")
        LK.PL_register_atom(ld.atoms, w)            # never released to 0: the word noted is the clause symbol's
        n = LK.insert_child(tr, 1, w, ld)
        _o7_value!(tr, n)
        push!(atoms, a)
        push!(nodes, n)
    end
    def = gd.procedures_trie_gen_compiled2.definition
    dbref = LK.compile_trie(gd, ld, def, tr)
    while _o7_refs(gd, dbref) > 1
        LK.PL_unregister_atom(gd.atoms, dbref)
    end
    @test _o7_refs(gd, dbref) == 1
    @atomic ld.atoms_unregistering = LK.word(0)
    return (; gd, ld, t0, tr, nodes, atoms, dbref)
end

"The clause of the trie is gone and its symbol was released for this thread's `LD`."
function _o7_noted(f)
    @test f.tr.clause == 0
    @test _o7_refs(f.gd, f.dbref) == 0
    @test (@atomic f.ld.atoms_unregistering) == f.dbref
end

# pl-trie.c prune_trie: destroy_node() of a node without a value
@testset "prune_trie releases a key for the thread's LD" begin
    gd, ld = _o7_engine(_TT)
    tr = LK.trie_create(_TT)
    _, w = _o7_key!(gd, ld, tr, 1, "s13owed7_prune_trie")
    @atomic ld.atoms_unregistering = LK.word(0)
    LK.prune_trie(gd, tr, 1, nothing, ld)
    @test _o7_refs(gd, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end

# pl-trie.c insert_child: the node that add_child() cannot link is destroyed again
@testset "a child the pool refuses releases its key for the thread's LD" begin
    gd, ld = _o7_engine(_TT)
    tr = LK.trie_create(_TT)
    _o7_key!(gd, ld, tr, 1, "s13owed7_first")
    _, w = _o7_atom(ld, "s13owed7_refused")
    @test _o7_refs(gd, w) == 0                      # the new node takes the only reference
    # room for the node, none for the block of two children
    tr.alloc_pool = LK.alloc_pool(0, LK.SIZEOF_TRIE_NODE, "s13owed7", false, nothing)
    @atomic ld.atoms_unregistering = LK.word(0)
    @test LK.insert_child(tr, 1, w, ld) == 0
    @test _o7_refs(gd, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end

# pl-trie.c prune_error: prune_node() of the error node and of the nodes above it
@testset "prune_error releases a key for the thread's LD" begin
    gd, ld = _o7_engine(_TT)
    tr = LK.trie_create(_TT)
    n, w = _o7_key!(gd, ld, tr, 1, "s13owed7_prune_error")
    @atomic ld.atoms_unregistering = LK.word(0)
    LK.prune_error(gd, tr, n, ld)
    @test _o7_refs(gd, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end

# pl-trie.c set_trie_value, trie_empty, trie_delete: each discards the clause of the trie
@testset "a change through a foreign predicate releases the clause symbol for the thread's LD" begin
    f = _o7_compiled(_TT, "s13owed7_set_value")
    v = LK.PL_new_term_ref(f.ld)
    @test LK.PL_put_integer(f.ld, v, 7)
    @test LK.set_trie_value(f.gd, f.ld, f.tr, f.nodes[1], v)
    _o7_noted(f)

    f = _o7_compiled(_TT, "s13owed7_destroy")
    ctx = LK.foreign_context{_TT}(0, UInt(0), nothing)
    @test LK.pl_trie_destroy1_va(f.ld, f.t0, 1, ctx) == LK.FTRUE
    _o7_noted(f)

    f = _o7_compiled(_TT, "s13owed7_delete")
    key = LK.PL_new_term_ref(f.ld)
    LK.PL_new_term_ref(f.ld)                        # A3, unbound
    t0 = LK.PL_new_term_refs(f.ld, 3)
    @test LK.PL_put_term(f.ld, t0, f.t0)
    @test LK.PL_put_atom(f.ld, t0 + 1, f.atoms[1])
    @atomic f.ld.atoms_unregistering = LK.word(0)
    @test LK.pl_trie_delete3_va(f.ld, t0, 3, ctx) == LK.FTRUE
    _o7_noted(f)

    f = _o7_compiled(_TT, "s13owed7_lookup_delete")
    a2, w2 = _o7_atom(f.ld, "s13owed7_below")
    a1, w1 = _o7_atom(f.ld, "s13owed7_above")
    LK.PL_register_atom(f.ld.atoms, w1)
    LK.PL_register_atom(f.ld.atoms, w2)
    n1 = LK.insert_child(f.tr, 1, w1, f.ld)
    _o7_value!(f.tr, LK.insert_child(f.tr, n1, w2, f.ld))
    t0 = LK.PL_new_term_refs(f.ld, 3)
    @test LK.PL_put_term(f.ld, t0, f.t0)
    @test LK.PL_put_atom(f.ld, t0 + 1, a1)
    @test LK.PL_put_atom(f.ld, t0 + 2, a2)
    @atomic f.ld.atoms_unregistering = LK.word(0)
    @test LK.pl_trie_lookup_delete3_va(f.ld, t0, 3, ctx) == LK.FTRUE
    _o7_noted(f)
end

"Call `trie_gen_raw` for a first solution (`k == 0`) or with the control `ctl` of the state `k`."
function _o7_gen(
    f, ::Type{T}, key; k::Int=0, ctl::Int=LK.FRG_FIRST_CALL, root::Int=1, value=0
) where {T}
    ctx = LK.foreign_context{T}(ctl, UInt(k) << LK.FRG_REDO_BITS, nothing)
    tr = k == 0 ? f.tr : nothing
    return LK.trie_gen_raw(f.ld, tr, k == 0 ? root : 0, key, value, 0, 0, ctx)
end

"""A compiled trie that is being destroyed (`TRIE_CMAGIC`): the enumeration that releases the last reference empties it."""
function _o7_doomed(::Type{T}, name::String, keys::Int=1) where {T}
    f = _o7_compiled(T, name, keys)
    f.tr.magic = LK.TRIE_CMAGIC
    return f
end

"A doomed trie of two keys with an enumeration that has its first answer and a choice left."
function _o7_open(::Type{T}, name::String) where {T}
    f = _o7_doomed(T, name, 2)
    key = LK.PL_new_term_ref(f.ld)
    rc = _o7_gen(f, T, key)
    @test rc != LK.FTRUE && rc != LK.FFALSE
    k = findfirst(st -> st.tr === f.tr, f.ld.trie_gens.states)::Int
    @test f.tr.references == 1 && f.tr.clause == f.dbref
    fresh = LK.PL_new_term_ref(f.ld)
    @atomic f.ld.atoms_unregistering = LK.word(0)
    return f, k, f.ld.trie_gens.states[k], fresh
end

# pl-trie.c trie_gen_raw: every road out releases the trie with the engine (clear_trie_state, release_trie)
@testset "the end of an enumeration releases the clause symbol for the thread's LD" begin
    # the only answer
    f = _o7_doomed(_TT, "s13owed7_one")
    @test _o7_gen(f, _TT, LK.PL_new_term_ref(f.ld)) == LK.FTRUE
    _o7_noted(f)

    # no answer: the value does not unify
    f = _o7_doomed(_TT, "s13owed7_nomatch")
    v = LK.PL_new_term_ref(f.ld)
    @test LK.PL_put_integer(f.ld, v, 1)
    @test _o7_gen(f, _TT, LK.PL_new_term_ref(f.ld); value=v) == LK.FFALSE
    _o7_noted(f)

    # no answer: no node has a value
    f = _o7_doomed(_TT, "s13owed7_novalue")
    f.tr.nodes[f.nodes[1]].flags &= ~LK.TN_PRIMARY
    @test _o7_gen(f, _TT, LK.PL_new_term_ref(f.ld)) == LK.FFALSE
    _o7_noted(f)

    # the first call raises: there is no node 999
    f = _o7_doomed(_TT, "s13owed7_first_raise")
    @test_throws BoundsError _o7_gen(f, _TT, LK.PL_new_term_ref(f.ld); root=999)
    _o7_noted(f)

    # redo: the choices that are left have no answer
    f, k, st, key = _o7_open(_TT, "s13owed7_redo_none")
    st.resume = true
    st.nch = 0
    @test _o7_gen(f, _TT, key; k=k, ctl=LK.FRG_REDO) == LK.FFALSE
    _o7_noted(f)

    # redo: the step to the next choice raises
    f, k, st, key = _o7_open(_TT, "s13owed7_redo_raise")
    st.resume = true
    st.nch = length(st.choices) + 1
    @test_throws BoundsError _o7_gen(f, _TT, key; k=k, ctl=LK.FRG_REDO)
    _o7_noted(f)

    # redo: the answer loop raises
    f, k, st, key = _o7_open(_TT, "s13owed7_loop_raise")
    st.resume = false
    st.nch = length(st.choices) + 1
    @test_throws BoundsError _o7_gen(f, _TT, key; k=k, ctl=LK.FRG_REDO)
    _o7_noted(f)

    # cut
    f, k, st, key = _o7_open(_TT, "s13owed7_cut")
    @test _o7_gen(f, _TT, key; k=k, ctl=LK.FRG_CUTTED) == LK.FTRUE
    _o7_noted(f)
end

# S13TRIEAG-57 (S13OWED8): the resource-error road of trie_gen_raw (pl-trie.c trie_gen_raw: `makeMoreStackSpace()` refuses, clear_trie_state(state)).
# A doomed compiled trie whose second key is a list: its answer needs the global stack, which is full and may not grow. The enumeration then holds the
# last reference, so clearing it empties the trie and notes the clause symbol in LD (white-box).
@testset "trie_gen_raw: no stack space clears the enumeration state with LD (S13OWED8)" begin
    f = _o7_compiled(_TT, "s13owed8_full")
    t = LK.PL_new_term_ref(f.ld)
    LK.PL_put_nil(f.ld, t)
    h = LK.PL_new_term_ref(f.ld)
    LK.PL_put_integer(f.ld, h, 1)
    LK.PL_cons_list(f.ld, t, h, t)
    _, n = LK.trie_lookup(f.ld, f.tr, 0, -(t + 1), true, nothing)
    _o7_value!(f.tr, n)
    f.tr.magic = LK.TRIE_CMAGIC
    f.tr.nodes[f.nodes[1]].flags &= ~LK.TN_PRIMARY
    key = LK.PL_new_term_ref(f.ld)
    size, limit = f.ld.global_size, f.ld.stacks_limit
    f.ld.global_size = f.ld.gTop
    f.ld.stacks_limit = 1
    @atomic f.ld.atoms_unregistering = LK.word(0)
    @test _o7_gen(f, _TT, key) == LK.FFALSE
    @test (@atomic f.ld.atoms_unregistering) == f.dbref
    f.ld.global_size, f.ld.stacks_limit = size, limit
end
