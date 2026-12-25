# ORIGINAL: S13TRIEROWS — white-box rows for the sites that hand `ld` to the trie atom releases (pl-atom.c `unregister_atom`: with
# an LD the atom whose count reaches 0 is recorded in `LD->atoms.unregistering`), left untested by S13TRIEAGT and S13TRIEAGB: the
# trie built-ins and the enumeration state of pl-trie.c, `prune_trie`, `prune_error`, a refused `add_child`, and the pl-tabling.c
# release, abolish, rollback and re-evaluation functions. swipl shows no such field, so the expected values are read from the C text
# at the pin 18168e629eab. The built-ins run as clauses of a consulted program; the rest is called directly.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — atom releases of the tries: src/pl-trie.jl, src/pl-tabling.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _tr_new(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    return gd, LK.PL_local_data{T}(gd)
end

"The references of the atom of the word `w`, without the flags of the word."
_tr_refs(ld, w) =
    LK.ATOM_REF_COUNT(@atomic LK.fetchAtomArray(ld.atoms, LK.indexAtom(w)).references)

"The word of a new atom named `name`, registered once."
function _tr_atom(ld::LK.PL_local_data{T}, name::String) where {T}
    a = LK.PL_new_atom(ld, Vector{UInt8}(codeunits(name)))
    w = LK._atom_word!(ld, a)
    LK.PL_register_atom(ld.atoms, w)                    # the word of an engine's cache holds no reference
    @test LK.indexAtom(w) >= ld.atoms.builtin
    return w
end

"A trie with a child of the root keyed by a new atom; the node holds the only reference of it."
function _tr_node(ld::LK.PL_local_data{T}, name::String) where {T}
    tr = LK.trie_create(T)
    w = _tr_atom(ld, name)
    nid = LK.insert_child(tr, 1, w, ld)
    LK.PL_unregister_atom(ld.atoms, w)
    @test _tr_refs(ld, w) == 1
    return tr, nid, w
end

# ---- the built-ins of pl-trie.c, as clauses -------------------------------------------------------------------------------------
# `c_all` destroys the trie at the first answer only: the last answer releases the trie, and nothing after it may publish another atom
# in `atoms_unregistering` (a goal called through catch/3 does).

const _TR_PROGRAM = raw"""
c_new(T) :- trie_new(T).
c_destroy(K) :- trie_new(T), trie_insert(T, K, 1), trie_destroy(T).
c_delete(K) :- trie_new(T), trie_insert(T, K, 1), trie_delete(T, K, 1).
c_cut(K1, K2) :-
    trie_new(T), trie_insert(T, K1, 1), trie_insert(T, K2, 2),
    trie_gen(T, _, _), trie_destroy(T), !.
c_all(K1, K2) :-
    S = s(0), trie_new(T), trie_insert(T, K1, 1), trie_insert(T, K2, 2),
    (   trie_gen(T, _, _), arg(1, S, 0), nb_setarg(1, S, 1), trie_destroy(T), fail
    ;   true
    ).
"""

function _tr_program()
    f = joinpath(mktempdir(), "trie_rows.pl")
    write(f, _TR_PROGRAM)
    gd, ld = _tr_new(_TT)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    return gd, ld
end

"Run `name` of user with the atom words `ws` as arguments; `(succeeded, the first argument's handle)`."
function _tr_call(gd, ld, name::String, ws::Vector{LK.word}, arity::Int=length(ws))
    proc = LK.PL_predicate(ld, name, arity, "user")
    LK.PL_open_foreign_frame(ld)
    h = LK.PL_new_term_refs(ld, arity)
    for (i, w) in enumerate(ws)
        @test LK.PL_put_atom(ld, h + i - 1, LK._atom_value(ld, w))
    end
    @atomic ld.atoms_unregistering = LK.word(0)
    rc = LK.PL_call_predicate(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, h)
    return rc, h
end

"Atoms named `names` with no reference of the test's own: the trie that takes one holds the only one."
function _tr_loose(ld, names::String...)
    ws = LK.word[_tr_atom(ld, n) for n in names]
    foreach(w -> LK.PL_unregister_atom(ld.atoms, w), ws)
    @atomic ld.atoms_unregistering = LK.word(0)
    return ws
end

@testset "trie_new/1 gives back the reference of the symbol's lookup" begin
    gd, ld = _tr_program()
    rc, h = _tr_call(gd, ld, "c_new", LK.word[], 1)
    @test rc
    a = LK.PL_get_atom(ld, h)
    @test a !== nothing && (@atomic ld.atoms_unregistering) == LK.blob_handle(a)
end

@testset "trie_destroy/1 and trie_delete/3 release the key's atom" begin
    for name in ("c_destroy", "c_delete")
        gd, ld = _tr_program()
        w = only(_tr_loose(ld, "tr_key_" * name))
        rc, _ = _tr_call(gd, ld, name, [w])
        @test rc
        @test _tr_refs(ld, w) == 0
        @test (@atomic ld.atoms_unregistering) == w
    end
end

@testset "the last holder of a destroyed trie empties it: trie_gen cut and exhausted" begin
    for name in ("c_cut", "c_all")
        gd, ld = _tr_program()
        ws = _tr_loose(ld, "tr_gen1_" * name, "tr_gen2_" * name)
        rc, _ = _tr_call(gd, ld, name, ws)
        @test rc
        @test all(w -> _tr_refs(ld, w) == 0, ws)
        @test (@atomic ld.atoms_unregistering) in ws
    end
end

# ---- pl-trie.c functions --------------------------------------------------------------------------------------------------------

@testset "insert_child destroys the refused child for the thread's LD (pl-trie.c add_child failing)" begin
    gd, ld = _tr_new(_TT)
    pool = LK.new_alloc_pool("table_space", 1_000_000)
    tr = LK.trie_create(ld, _TT, pool)
    first = LK.consTagged(1, LK.TAG_ATOM | LK.STG_STATIC)
    @test LK.insert_child(tr, 1, first, ld) != 0
    w = only(_tr_loose(ld, "tr_refused"))
    pool.limit = pool.size + LK.SIZEOF_TRIE_NODE         # the node fits, the block of two children does not
    @test LK.insert_child(tr, 1, w, ld) == 0
    @test _tr_refs(ld, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end

@testset "prune_trie and prune_error release the keys of the nodes they destroy" begin
    for (i, op) in enumerate((
            (gd, tr, nid, l) -> LK.prune_trie(gd, tr, 1, nothing, l),
            (gd, tr, nid, l) -> LK.prune_error(gd, tr, nid, l)
        )),
        with_ld in (true, false)

        gd, ld = _tr_new(_TT)
        tr, nid, w = _tr_node(ld, "tr_prune_$(i)_$(with_ld)")
        @atomic ld.atoms_unregistering = LK.word(0)
        op(gd, tr, nid, with_ld ? ld : nothing)
        @test _tr_refs(ld, w) == 0
        @test (@atomic ld.atoms_unregistering) == (with_ld ? w : LK.word(0))
    end
end

# ---- pl-tabling.c ---------------------------------------------------------------------------------------------------------------

"A variant table whose one node holds the answer table `atrie`, which holds the atom `name`."
function _tr_variant(gd, ld, name::String)
    vtrie = LK.trie_create(_TT)
    vtrie.flags |= LK.TRIE_ISVARIANT
    vtrie.registry = gd.tries
    nid = LK.insert_child(vtrie, 1, LK.consTagged(1, LK.TAG_ATOM | LK.STG_STATIC), ld)
    atrie, _, w = _tr_node(ld, name)
    LK.trie_serial!(gd, atrie)
    vtrie.nodes[nid].value = LK.triePtrValue(atrie)
    vtrie.nodes[nid].flags |= LK.TN_PRIMARY
    atrie.variant = nid
    return vtrie, nid, atrie, w
end

@testset "release_node of a variant table resets the answer table with ld" begin
    for with_ld in (true, false)
        gd, ld = _tr_new(_TT)
        vtrie, nid, atrie, w = _tr_variant(gd, ld, "tr_chain_$(with_ld)")
        @atomic ld.atoms_unregistering = LK.word(0)
        LK.release_node(gd, vtrie, nid, with_ld ? ld : nothing)
        @test atrie.variant == 0
        @test _tr_refs(ld, w) == 0
        @test (@atomic ld.atoms_unregistering) == (with_ld ? w : LK.word(0))
    end
end

@testset "reset_answer_table empties the table with ld" begin
    for with_ld in (true, false)
        gd, ld = _tr_new(_TT)
        atrie, _, w = _tr_node(ld, "tr_reset_$(with_ld)")
        @atomic ld.atoms_unregistering = LK.word(0)
        LK.reset_answer_table(gd, atrie, 0, with_ld ? ld : nothing)
        @test _tr_refs(ld, w) == 0
        @test (@atomic ld.atoms_unregistering) == (with_ld ? w : LK.word(0))
    end
end

@testset "reset_shared_answer_table and empty_variant_table empty with the thread's LD" begin
    for (i, op) in enumerate((
        (ld, tr) -> LK.reset_shared_answer_table(ld, tr),
        (ld, tr) -> LK.empty_variant_table(ld, tr, true)
    ))
        gd, ld = _tr_new(_TT)
        tr, _, w = _tr_node(ld, "tr_shared_$(i)")
        @atomic ld.atoms_unregistering = LK.word(0)
        op(ld, tr)
        @test _tr_refs(ld, w) == 0
        @test (@atomic ld.atoms_unregistering) == w
    end
end

@testset "clear_shared_variant_table empties the shared variant table with the thread's LD" begin
    gd, ld = _tr_new(_TT)
    vtrie, _, w = _tr_node(ld, "tr_clear_shared")
    gd.tabling_variant_table = LK.trie_serial!(gd, vtrie)
    symbol = LK.trie_symbol(gd, vtrie)
    LK.PL_register_atom(ld.atoms, symbol)          # so that the release of the symbol, after the nodes, is not the last one
    @atomic ld.atoms_unregistering = LK.word(0)
    LK.clear_shared_variant_table(ld)
    @test gd.tabling_variant_table == 0
    @test _tr_refs(ld, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end

@testset "destroy_answer_trie and delete_dynamic_table delete the variant node with the thread's LD" begin
    for (i, op) in enumerate((
        (ld, atrie) -> LK.destroy_answer_trie(ld, atrie),
        (ld, atrie) -> LK.delete_dynamic_table(ld, atrie)
    ))
        gd, ld = _tr_new(_TT)
        vtrie = LK.trie_create(_TT)
        vtrie.flags |= LK.TRIE_ISVARIANT
        vtrie.registry = gd.tries
        ld.tabling.variant_table = LK.trie_serial!(gd, vtrie)
        key = only(_tr_loose(ld, "tr_variant_key_$(i)"))
        nid = LK.insert_child(vtrie, 1, key, ld)
        atrie = LK.trie_create(_TT)
        LK.trie_serial!(gd, atrie)
        vtrie.nodes[nid].value = LK.triePtrValue(atrie)
        vtrie.nodes[nid].flags |= LK.TN_PRIMARY
        vtrie.value_count = 1
        atrie.variant = nid
        @atomic ld.atoms_unregistering = LK.word(0)
        op(ld, atrie)
        @test _tr_refs(ld, key) == 0
        @test (@atomic ld.atoms_unregistering) == key
    end
end

@testset "tt_rollback_answer deletes the rolled back answer with the thread's LD" begin
    gd, ld = _tr_new(_TT)
    atrie, nid, w = _tr_node(ld, "tr_rollback")
    LK.set_trie_value_word(gd, atrie, nid, LK.ATOM_trienode, ld)
    @atomic ld.atoms_unregistering = LK.word(0)
    LK.tt_rollback_answer(ld, atrie, nid)
    @test _tr_refs(ld, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end

@testset "reset_evaluate_node deletes an IDG-added answer with the thread's LD" begin
    gd, ld = _tr_new(_TT)
    atrie, nid, _ = _tr_node(ld, "tr_reeval_key")
    v = _tr_atom(ld, "tr_reeval_value")
    LK.set_trie_value_word(gd, atrie, nid, v, ld)
    LK.PL_unregister_atom(ld.atoms, v)                  # the node's value holds the only reference
    @test _tr_refs(ld, v) == 1
    atrie.nodes[nid].flags |= LK.TN_IDG_ADDED
    @atomic ld.atoms_unregistering = LK.word(0)
    LK.reset_evaluate_node(ld, atrie, nid)              # not pruned: the value goes, the key stays
    @test _tr_refs(ld, v) == 0
    @test (@atomic ld.atoms_unregistering) == v
end

@testset "prune_answers_worklist prunes the deleted answers with the thread's LD" begin
    gd, ld = _tr_new(_TT)
    answers, nid, w = _tr_node(ld, "tr_pruned_answer")
    LK.trie_serial!(gd, answers)
    wl = LK.new_worklist(ld, answers)
    c = LK.new_answer_cluster(ld, wl, LK.answer(nid))   # the node has no value: a deleted answer
    LK.wkl_append_left(wl, c)
    @atomic ld.atoms_unregistering = LK.word(0)
    @test LK.prune_answers_worklist(ld, wl) == 1
    @test _tr_refs(ld, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end

@testset "idg_destroy and idg_destroy_private release the monotonic index with the thread's LD" begin
    for (i, op) in enumerate((LK.idg_destroy, LK.idg_destroy_private))
        gd, ld = _tr_new(_TT)
        answers = LK.trie_create(_TT)
        LK.trie_serial!(gd, answers)
        src = LK.idg_new(ld, answers)::LK.idg_node{_TT}
        index = LK.trie_create(_TT)
        j = LK.trie_serial!(gd, index)
        symbol = LK.trie_symbol(gd, index)
        src.mono = LK.idg_mono{_TT, LK.idg_node{_TT}}(nothing, j, nothing)
        @atomic ld.atoms_unregistering = LK.word(0)
        op(ld, src)
        @test _tr_refs(ld, symbol) == 0
        @test (@atomic ld.atoms_unregistering) == symbol
    end
end
