# ORIGINAL: S13OWED4 — white-box test for the five calls of S13TRIEAG that leave `ld` out and that no row saw (pl-atom.c unregister_atom:
# GET_LD, HAS_LD): a dropped reference that reaches 0 is noted in `LD->atoms.unregistering` only when the engine is passed. swipl shows no
# such field, so the expected values are read from the C code (pl-trie.c trie_discard_clause, trie_new), on every term type.
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — atom releases of a trie: src/pl-trie.jl, src/pl-atom.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"The reference count of the atom of the word `w`."
_o4_refs(gd, w) =
    Int(
        LK.ATOM_REF_COUNT((@atomic LK.fetchAtomArray(gd.atoms, LK.indexAtom(w)).references))
    )

"The word of a new atom named `name`, registered once: a trie never releases it to 0."
function _o4_atom(ld::LK.PL_local_data{T}, name::String) where {T}
    a = LK.PL_new_atom(ld, Vector{UInt8}(codeunits(name)))
    w = LK._atom_word!(ld, a)
    LK.PL_register_atom(ld.atoms, w)
    return w
end

"A compiled trie with one value node, whose clause holds the only reference of the clause symbol `dbref`."
function _o4_compiled(::Type{T}, name::String) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    def = gd.procedures_trie_gen_compiled2.definition
    tr = LK.trie_create(T)
    n = LK.insert_child(tr, 1, _o4_atom(ld, "$(name)_key"), ld)
    tr.nodes[n].value = LK.ATOM_trienode                    # a set trie's value: a built-in atom
    tr.nodes[n].flags |= LK.TN_PRIMARY
    tr.value_count = 1
    dbref = LK.compile_trie(gd, ld, def, tr)
    while _o4_refs(gd, dbref) > 1
        LK.PL_unregister_atom(gd.atoms, dbref)
    end
    @test _o4_refs(gd, dbref) == 1
    return gd, ld, tr, n, dbref
end

# each op discards the clause of the trie and releases no other atom to 0: the word noted last is the clause symbol
@testset "a change of a compiled trie releases the clause symbol for the thread's LD" begin
    ops = (
        # pl-trie.c empty_trie
        ("empty_trie", (gd, tr, n, ld) -> LK.empty_trie(gd, tr, nothing, ld)),
        # pl-trie.c set_trie_value_word, the value replaced
        (
            "value_replaced",
            (gd, tr, n, ld) -> LK.set_trie_value_word(gd, tr, n, LK.ATOM_nil, ld)
        ),
        # pl-trie.c set_trie_value_word, a node that had no value
        (
            "value_new",
            (gd, tr, n, ld) -> begin
                tr.nodes[n].value = LK.word(0)
                tr.value_count = 0
                LK.set_trie_value_word(gd, tr, n, LK.ATOM_nil, ld)
            end
        ),
        # pl-trie.c trie_delete
        ("trie_delete", (gd, tr, n, ld) -> LK.trie_delete(gd, tr, n, false, ld))
    )
    for (name, op) in ops
        gd, ld, tr, n, dbref = _o4_compiled(_TT, "s13owed4_$(name)")
        @atomic ld.atoms_unregistering = LK.word(0)
        op(gd, tr, n, ld)
        @test tr.clause == 0
        @test _o4_refs(gd, dbref) == 0
        @test (@atomic ld.atoms_unregistering) == dbref
    end
end

# pl-trie.c trie_new: PL_unregister_atom(symbol) drops the only reference of the new trie's symbol
@testset "trie_new releases the symbol's reference for the thread's LD" begin
    gd = LK.PL_global_data{_TT}()
    ld = LK.PL_local_data{_TT}(gd)
    ld.GD = gd
    t0 = LK.PL_new_term_ref(ld)
    ctx = LK.foreign_context{_TT}(0, UInt(0), nothing)
    @atomic ld.atoms_unregistering = LK.word(0)
    @test LK.pl_trie_new1_va(ld, t0, 1, ctx) == LK.FTRUE
    noted = @atomic ld.atoms_unregistering
    tr = LK.get_trie(gd, ld, t0)
    @test tr !== nothing && noted != 0 && noted == tr.symbol
    @test _o4_refs(gd, noted) == 0
end
