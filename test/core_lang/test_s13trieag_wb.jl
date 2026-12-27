# ORIGINAL: S13TRIEAG — white-box test: an atom released by a trie is marked `LD->atoms.unregistering` (pl-atom.c unregister_atom: GET_LD,
# HAS_LD), on every term type. swipl shows no such field, so the expected values are read from the C code at the pin 18168e629eab: per row of
# the balance of new_trie_node the reference count before and after, then the released word with the engine and 0 without it.
# `release_node` hands `ld` to `tbl_release_node` for a tabled trie only; none here is tabled (the B half of the step tests that side).
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — atom releases of a trie: src/pl-trie.jl, src/pl-atom.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"The reference count of the atom of the word `w`."
_tk_refs(gd, w) =
    Int(
        LK.ATOM_REF_COUNT((@atomic LK.fetchAtomArray(gd.atoms, LK.indexAtom(w)).references))
    )

function _tk_new(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    return gd, LK.PL_local_data{T}(gd)
end

"The word of a new atom named `name`, registered once."
function _tk_atom(ld::LK.PL_local_data{T}, name::String) where {T}
    a = LK.PL_new_atom(ld, Vector{UInt8}(codeunits(name)))
    w = LK._atom_word!(ld, a)
    LK.PL_register_atom(ld.atoms, w)                    # the word of an engine's cache holds no reference
    @test LK.indexAtom(w) >= ld.atoms.builtin
    return w
end

"Drop references of `w` without an engine until one, the trie's, is left."
function _tk_only(gd, w)
    while _tk_refs(gd, w) > 1
        LK.PL_unregister_atom(gd.atoms, w)
    end
    @test _tk_refs(gd, w) == 1
    return nothing
end

"Run `op(l...)` with `ld.atoms_unregistering` cleared; it drops the last reference of `w`, marked only when the engine is passed."
function _tk_check(gd, ld, w, with_ld::Bool, op)
    @atomic ld.atoms_unregistering = LK.word(0)
    with_ld ? op(ld) : op()
    @test _tk_refs(gd, w) == 0
    @test (@atomic ld.atoms_unregistering) == (with_ld ? w : LK.word(0))
    return nothing
end

"A trie with one child of the root, an individual node, holding the only reference of its key."
function _tk_single(::Type{T}, name::String) where {T}
    gd, ld = _tk_new(T)
    tr = LK.trie_create(T)
    w = _tk_atom(ld, name)
    r0 = _tk_refs(gd, w)
    id = LK.insert_child(tr, 1, w, ld)
    @test _tk_refs(gd, w) == r0 + 1                             # +1 new_trie_node
    @test (tr.nodes[id].flags & LK.TN_CHUNKED) == 0
    _tk_only(gd, w)
    return gd, ld, tr, id, w
end

# every operation that clears an individual node: -1 in clear_node
function _tk_individual(::Type{T}) where {T}
    ops = (
        (gd, tr, id, l...) -> LK.prune_node(gd, tr, id, l...),
        (gd, tr, id, l...) -> LK.destroy_node(gd, tr, id, l...),
        (gd, tr, id, l...) -> LK.clear_node(gd, tr, 1, LK.CN_ALL, nothing, l...),
        (gd, tr, id, l...) -> LK.clear_nodes(gd, tr, nothing, l...),
        (gd, tr, id, l...) -> LK.trie_clear_nodes(gd, tr, l...),
        (gd, tr, id, l...) -> LK.empty_trie(gd, tr, nothing, l...),
        (gd, tr, id, l...) -> LK.trie_empty(gd, tr, l...),
        (gd, tr, id, l...) -> LK.trie_empty_take(gd, tr, identity, l...),
        (gd, tr, id, l...) -> LK.trie_destroy(gd, tr, l...),
        (gd, tr, id, l...) -> begin                                 # assert(trie->clause && !trie->references)
            tr.clause = LK.ATOM_trienode
            LK.trie_discard_nodes(gd, tr, l...)
        end,
        (gd, tr, id, l...) -> begin                                 # a discardable compiled trie
            tr.flags |= LK.TRIE_DISCARDABLE
            tr.clause = LK.ATOM_trienode
            LK.trie_maybe_discard_nodes(gd, tr, l...)
        end,
        (gd, tr, id, l...) -> LK.release_trie_value(gd, tr, l...)
    )
    for (i, op) in enumerate(ops), with_ld in (true, false)
        gd, ld, tr, id, w = _tk_single(T, "s13trieag_ind_$(i)")
        _tk_check(gd, ld, w, with_ld, (l...) -> op(gd, tr, id, l...))
    end
    return nothing
end

# a trie destroyed while held is cleared by the last release; the atom collector's release of its blob
function _tk_held_and_blob(::Type{T}) where {T}
    for with_ld in (true, false)
        gd, ld, tr, id, w = _tk_single(T, "s13trieag_held")
        LK.acquire_trie(tr)
        tr.magic = LK.TRIE_CMAGIC
        _tk_check(gd, ld, w, with_ld, (l...) -> LK.release_trie(gd, tr, l...))

        gd, ld, tr, id, w = _tk_single(T, "s13trieag_blob")
        symbol = LK.trie_symbol(gd, tr)
        _tk_check(gd, ld, w, with_ld, (l...) -> LK.release_trie_ref(gd, symbol, l...))

        # release_trie_value of a trie with a symbol drops the symbol's reference
        gd, ld = _tk_new(T)
        t = LK.trie_create(T)
        symbol = LK.trie_symbol(gd, t)
        _tk_only(gd, symbol)
        _tk_check(gd, ld, symbol, with_ld, (l...) -> LK.release_trie_value(gd, t, l...))
    end
    return nothing
end

# value set or replaced: +1 new, -1 old
function _tk_values(::Type{T}) where {T}
    ops = (
        (gd, tr, id, b, l...) -> LK.set_trie_value_word(gd, tr, id, b, l...),
        (gd, tr, id, b, l...) -> LK.trie_delete(gd, tr, id, false, l...),
        (gd, tr, id, b, l...) -> LK.trie_delete(gd, tr, id, true, l...),
        (gd, tr, id, b, l...) -> LK.trie_empty(gd, tr, l...)
    )
    for (i, op) in enumerate(ops), with_ld in (true, false)
        gd, ld = _tk_new(T)
        tr = LK.trie_create(T)
        key = _tk_atom(ld, "s13trieag_key_$(i)")                    # keeps its own reference: never released to 0
        id = LK.insert_child(tr, 1, key, ld)
        a, b = _tk_atom(ld, "s13trieag_old_$(i)"), _tk_atom(ld, "s13trieag_new_$(i)")
        ra, rb = _tk_refs(gd, a), _tk_refs(gd, b)
        @test LK.set_trie_value_word(gd, tr, id, a, ld)
        @test _tk_refs(gd, a) == ra + 1 && _tk_refs(gd, b) == rb
        _tk_only(gd, a)
        _tk_check(gd, ld, a, with_ld, (l...) -> op(gd, tr, id, b, l...))
        i == 1 && @test _tk_refs(gd, b) == rb + 1
    end
    for with_ld in (true, false)
        gd, ld = _tk_new(T)
        tr = LK.trie_create(T)
        a = _tk_atom(ld, "s13trieag_release_value")
        LK.acquire_key(gd.atoms, a)
        _tk_only(gd, a)
        _tk_check(gd, ld, a, with_ld, (l...) -> LK.trie_release_value(gd, tr, a, l...))
    end
    return nothing
end

"Twelve children of the root of `tr`; their nodes and words."
function _tk_children(ld, tr, prefix::String)
    words = [_tk_atom(ld, "$(prefix)_$(i)") for i in 1:12]
    return [LK.insert_child(tr, 1, w, ld) for w in words], words
end

# chunk node: 0 while the chunk is not registered; +1 once found full twice, -1 in free_trie_node or in release_chunk_keys
function _tk_chunks(::Type{T}) where {T}
    # not registered: the node holds no reference and pruning it releases none
    gd, ld = _tk_new(T)
    tr = LK.trie_create(T)
    ids, words = _tk_children(ld, tr, "s13trieag_plain")
    j = findfirst(id -> (tr.nodes[id].flags & LK.TN_CHUNKED) != 0, ids)
    n0 = _tk_refs(gd, words[j])
    @atomic ld.atoms_unregistering = LK.word(0)
    LK.prune_node(gd, tr, ids[j], ld)
    @test _tk_refs(gd, words[j]) == n0 && (@atomic ld.atoms_unregistering) == LK.word(0)

    for with_ld in (true, false), clearing in (false, true)
        gd, ld = _tk_new(T)
        tr = LK.trie_create(T)
        ids, words = _tk_children(ld, tr, "s13trieag_chunk")
        c = tr.chunks
        chunked = findall(id -> (tr.nodes[id].flags & LK.TN_CHUNKED) != 0, ids)
        @test c !== nothing && !isempty(chunked)
        k = 0
        while (@atomic c.used) < c.size || !LK.chunk_is_full(c)
            k += 1
            LK.insert_child(tr, 1, _tk_atom(ld, "s13trieag_fill_$(k)"), ld)
        end
        j = chunked[1]
        w = words[j]
        r0 = _tk_refs(gd, w)
        LK.markAtomsInTries(gd)
        LK.markAtomsInTries(gd)
        @test (c.flags & LK.CHUNK_REGISTERED) != 0 && _tk_refs(gd, w) == r0 + 1
        LK.unmarkAtoms(gd.atoms)
        _tk_only(gd, w)
        op = if clearing
            (l...) -> LK.trie_clear_nodes(gd, tr, l...)
        else
            (l...) -> LK.prune_node(gd, tr, ids[j], l...)
        end
        _tk_check(gd, ld, w, with_ld, op)
    end
    return nothing
end

# trie_discard_clause: PL_unregister_atom(dbref), the reference of `lookup_clref`
function _tk_clause(::Type{T}) where {T}
    for with_ld in (true, false)
        gd, ld = _tk_new(T)
        def = gd.procedures_trie_gen_compiled2.definition
        tr = LK.trie_create(T)
        n = LK.insert_child(tr, 1, LK._atom_word!(ld, lk_sym(T, :s13trieag_clause_key)))
        tr.nodes[n].value = LK.ATOM_trienode                        # a set trie's value: a built-in atom
        tr.nodes[n].flags |= LK.TN_PRIMARY
        tr.value_count = 1
        w = LK.compile_trie(gd, ld, def, tr)
        _tk_only(gd, w)
        _tk_check(gd, ld, w, with_ld, (l...) -> LK.trie_discard_clause(gd, tr, l...))
    end
    return nothing
end

@testset "a trie releases its atoms for the thread's LD (pl-atom.c unregister_atom)" begin
    @testset "individual node" begin
        _tk_individual(_TT)
    end
    @testset "held trie and blob release" begin
        _tk_held_and_blob(_TT)
    end
    @testset "value set, replaced, deleted" begin
        _tk_values(_TT)
    end
    @testset "chunk node" begin
        _tk_chunks(_TT)
    end
    @testset "compiled clause" begin
        _tk_clause(_TT)
    end
end
