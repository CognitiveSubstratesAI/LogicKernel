# ORIGINAL: S13AGM2 — white-box test of the atom GC's marks outside the stacks, read from the mark bit of the atom, on every term type:
#   * markAtomsRecord (pl-rec.c), markAtomsFindall (pl-bag.c), markAtomsThreadMessageQueue and markAtomsMessageQueues (pl-thread.c);
#   * the trie chunks (pl-trie.c): markAtomsInTries, mark_new_key, the registration of a chunk found full twice, a node freed or reused in
#     a registered chunk, chunks cleared while the collection is active (freeZombieTrieChunks), a copy of the database.
# The mark bit is no answer of swipl, so the expected values are read from the C code at the pin 18168e629eab.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the atom GC marks outside the stacks: src/pl-rec.jl, src/pl-bag.jl, src/pl-thread.jl, src/pl-trie.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_am_ap(ld, w) = LK.fetchAtomArray(ld.atoms, LK.indexAtom(w))
"Whether the atom of the word `w` is marked."
_am_marked(ld, w) = LK.ATOM_IS_MARKED(@atomic _am_ap(ld, w).references)
"The references of the atom of the word `w`, without the flags of the word."
_am_refs(ld, w) = LK.ATOM_REF_COUNT(@atomic _am_ap(ld, w).references)

"The word of a new atom named `name`, and a term reference to it."
function _am_atom(ld::LK.PL_local_data{T}, name::String) where {T}
    a = LK.PL_new_atom(ld, Vector{UInt8}(codeunits(name)))
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, a)
    w = LK._atom_word!(ld, a)
    @test LK.indexAtom(w) >= ld.atoms.builtin
    return w, t
end

function _am_new(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    return gd, LK.PL_local_data{T}(gd)
end

"The atoms of `n` children of the root of `tr` (nodes and words)."
function _am_children(ld, tr, prefix::String, n::Int)
    words = [_am_atom(ld, "$(prefix)_$(i)")[1] for i in 1:n]
    return [LK.insert_child(tr, 1, w, ld) for w in words], words
end

function _am_records(::Type{T}) where {T}
    gd, ld = _am_new(T)
    w, t = _am_atom(ld, "agm2_rec")
    other, _ = _am_atom(ld, "agm2_other")
    r = LK.compileTermToHeap(ld, t, LK.R_NOLOCK)
    for db in (ld, gd)
        LK.unmarkAtoms(ld.atoms)
        @test LK.markAtomsRecord(db, r) === nothing
        @test _am_marked(ld, w) && !_am_marked(ld, other)
    end

    bag = LK.findall_bag{T}(LK.FINDALL_MAGIC, false, 0, 1, 0, [r])
    push!(ld.bags, bag)
    LK.unmarkAtoms(ld.atoms)
    LK.markAtomsFindall(ld)
    @test _am_marked(ld, w) && !_am_marked(ld, other)

    # an unread message of the thread's queue, and of a queue of the table
    q = LK.message_queue{T}()
    LK.init_message_queue!(q, 0)
    m1, t1 = _am_atom(ld, "agm2_thread_message")
    @test LK.queue_message!(ld, q, LK.create_thread_message(ld, t1), nothing, nothing) == 1
    ld.thread_messages = q
    LK.unmarkAtoms(ld.atoms)
    @test LK.markAtomsThreadMessageQueue(ld) === nothing
    @test _am_marked(ld, m1) && !_am_marked(ld, w)

    # the main thread keeps its queue in the database, not in its local data
    @test ld.GD === gd && ld.thread_info.pl_tid == 1
    ld.thread_messages = nothing
    main_queue = gd.thread.main_messages
    gd.thread.main_messages = q
    LK.unmarkAtoms(ld.atoms)
    @test LK.markAtomsThreadMessageQueue(ld) === nothing
    @test _am_marked(ld, m1) && !_am_marked(ld, w)
    LK.unmarkAtoms(ld.atoms)
    LK.markAtomsOnStacks(ld)                          # the walk of a collection reaches it
    @test _am_marked(ld, m1)
    gd.thread.main_messages = main_queue

    qt = LK.unlocked_message_queue_create(ld, LK.PL_new_term_ref(ld), 0)
    m2, t2 = _am_atom(ld, "agm2_queue_message")
    @test LK.queue_message!(ld, qt, LK.create_thread_message(ld, t2), nothing, nothing) == 1
    LK.unmarkAtoms(ld.atoms)
    @test LK.markAtomsMessageQueues(gd) === nothing
    @test _am_marked(ld, m2) && !_am_marked(ld, w)
    return nothing
end

function _am_tries(::Type{T}) where {T}
    gd, ld = _am_new(T)
    atoms, l = gd.atoms, gd.trie_chunks
    @test l.chunks === nothing && l.zombies === nothing
    tr = LK.trie_create(T)
    ids, words = _am_children(ld, tr, "agm2_key", 12)
    c = tr.chunks
    @test c !== nothing && l.chunks === c && c.gprev === nothing && c.gnext === nothing
    chunked(id) = (tr.nodes[id].flags & LK.TN_CHUNKED) != 0
    inchunk = words[findall(chunked, ids)]
    single = words[findall(!chunked, ids)]
    @test !isempty(inchunk) && !isempty(single)

    # the keys of chunk nodes are marked; those of individual nodes hold a reference
    LK.unmarkAtoms(atoms)
    @test LK.markAtomsInTries(gd) === nothing
    @test all(w -> _am_marked(ld, w), inchunk) && !any(w -> _am_marked(ld, w), single)
    @test c.scans == 0 && (c.flags & LK.CHUNK_REGISTERED) == 0       # not full

    # a key added while the collection is active is marked at once
    LK.unmarkAtoms(atoms)
    late, _ = _am_atom(ld, "agm2_late")
    LK.unmarkAtoms(atoms)
    LK.mark_new_key(atoms, late)
    @test !_am_marked(ld, late)                                       # not active
    @atomic atoms.gc_active = true
    LK.insert_child(tr, 1, late, ld)
    @atomic atoms.gc_active = false
    @test _am_marked(ld, late)

    # full: scanned once, registered by the second scan, not marked from then on
    k = 0
    while (@atomic c.used) < c.size
        k += 1
        LK.insert_child(tr, 1, _am_atom(ld, "agm2_fill_$(k)")[1], ld)
    end
    @test tr.chunks === c && LK.chunk_is_full(c)
    w = inchunk[1]
    id = ids[findfirst(==(w), words)]
    refs = _am_refs(ld, w)
    LK.unmarkAtoms(atoms)
    LK.markAtomsInTries(gd)
    @test c.scans == 1 && _am_marked(ld, w) && _am_refs(ld, w) == refs
    LK.unmarkAtoms(atoms)
    LK.markAtomsInTries(gd)
    @test (c.flags & LK.CHUNK_REGISTERED) != 0 && !_am_marked(ld, w)
    @test _am_refs(ld, w) == refs + 1
    LK.markAtomsInTries(gd)
    @test _am_refs(ld, w) == refs + 1 && c.scans == 1

    # a node of a registered chunk: deleting it drops the reference, reusing it takes one
    LK.prune_node(gd, tr, id)
    @test _am_refs(ld, w) == refs && !(w in c.keys)
    new, _ = _am_atom(ld, "agm2_reuse")
    nrefs = _am_refs(ld, new)
    @test LK.insert_child(tr, 1, new, ld) == id && new in c.keys
    @test _am_refs(ld, new) == nrefs + 1

    # a copy of the database has a list of its own
    gd2 = deepcopy(gd)
    c2 = gd2.trie_chunks.chunks
    @test c2 !== nothing && c2 !== c && c2.keys == c.keys && c2.keys !== c.keys

    # cleared while the collection is active: a zombie, still in the list, ignored by the scan; its references are dropped
    last = _am_refs(ld, new)
    @atomic atoms.gc_active = true
    LK.trie_clear_nodes(gd, tr)
    @test tr.chunks === nothing && l.zombies === c && l.chunks === c
    @test (c.flags & LK.CHUNK_ZOMBIE) != 0 && _am_refs(ld, new) == last - 1
    @atomic atoms.gc_active = false
    @test LK.freeZombieTrieChunks(gd) === nothing
    @test l.zombies === nothing && l.chunks === nothing

    # not active: unlinked at once, the neighbours in the list stay linked
    trs = [LK.trie_create(T) for _ in 1:3]
    for (i, x) in enumerate(trs)
        _am_children(ld, x, "agm2_list$(i)", 12)
    end
    a, b, d = trs[1].chunks, trs[2].chunks, trs[3].chunks
    @test l.chunks === d && d.gnext === b && b.gnext === a && a.gprev === b
    LK.trie_clear_nodes(gd, trs[2])
    @test l.chunks === d && d.gnext === a && a.gprev === d && l.zombies === nothing
    LK.trie_clear_nodes(gd, trs[3])
    @test l.chunks === a && a.gprev === nothing
    LK.trie_clear_nodes(gd, trs[1])
    @test l.chunks === nothing
    return nothing
end

@testset "S13AGM2: atoms of a record, a findall bag and unread messages" begin
    _am_records(_TT)
end

@testset "S13AGM2: atom keys of the trie chunks" begin
    _am_tries(_TT)
end
