# ORIGINAL: S13AGM2's mutant list — the atom GC's marks outside the stacks (pl-trie.c, pl-rec.c, pl-thread.c at swipl-devel 18168e629eab).
# TARGETS (audit D-0238): the test files that run the mutated code; the marks have no caller before the collector is switched on.
W = "test/core_lang/test_s13agm2.jl"
TARGETS = [W, "test/core_lang/test_trie_swipl.jl", "test/core_lang/test_baggap1.jl"]
P = "src/pl-trie.jl"


def m(id, old, new, file=P):
    return dict(id=id, file=file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m("S13AGM2-1 mark_new_key marks nothing", '        (@atomic atoms.gc_active) && markAtom(atoms, key)\n', ''),
    m("S13AGM2-2 mark_new_key marks without a collection", '(@atomic atoms.gc_active) && markAtom(atoms, key)', 'markAtom(atoms, key)'),
    m("S13AGM2-3 a chunk is never registered", "register = c.scans >= TRIE_REGISTER_SCANS", "register = false"),
    m("S13AGM2-4 a chunk is registered at the first full scan", "c.scans >= TRIE_REGISTER_SCANS", "c.scans >= 0"),
    m("S13AGM2-5 the scan marks no key", "                    isAtomW(key) && markAtom(atoms, key)\n", ""),
    m("S13AGM2-6 registering takes no reference", "        isAtomW(key) && PL_register_atom(atoms, key)\n    end\n", "    end\n"),
    m("S13AGM2-7 a registered chunk is not flagged", "    c.flags |= CHUNK_REGISTERED\n", ""),
    m("S13AGM2-8 deleting a registered node keeps the reference",
      '(c.flags & CHUNK_REGISTERED) != 0 && release_key(gd.atoms, n.key, ld)', 'nothing'),
    m("S13AGM2-9 reusing a registered node takes no reference",
      "acquire_key(ld.atoms, key, ld)                  # an", "nothing                  # an"),
    m("S13AGM2-10 clearing a registered chunk keeps the references",
      '(c.flags & CHUNK_REGISTERED) != 0 && release_chunk_keys(gd.atoms, c, ld)', 'nothing'),
    m("S13AGM2-11 a chunk cleared during a collection is no zombie", "                    c.flags |= CHUNK_ZOMBIE ",
      "                    unlink_chunk(l, c) "),
    m("S13AGM2-12 unlink_chunk leaves the back link", "    next === nothing || (next.gprev = prev)\n", ""),
    m("S13AGM2-13 freeZombieTrieChunks leaves the zombies in the list of all chunks",
      "        while c !== nothing\n            unlink_chunk(l, c)\n", "        while c !== nothing\n"),
    m("S13AGM2-14 markAtomsRecord marks nothing", "markAtomsRecord(ld, record, a -> markAtom(atoms, a), true)", "nothing", "src/pl-rec.jl"),
    m("S13AGM2-15 the thread queue is not marked by default",
      "ld::PL_local_data{T}, mark::F=r -> markAtomsRecord(ld, r)", "ld::PL_local_data{T}, mark::F=_mark_record_nothing", "src/pl-thread.jl"),
    m("S13AGM2-16 the queues of the table are not marked by default",
      "gd::PL_global_data{T}, mark::F=r -> markAtomsRecord(gd, r)", "gd::PL_global_data{T}, mark::F=_mark_record_nothing", "src/pl-thread.jl"),
]
