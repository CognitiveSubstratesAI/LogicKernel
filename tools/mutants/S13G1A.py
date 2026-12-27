# ORIGINAL: S13G1A's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13G1A.py - the atom collector `pl_garbage_collect_atoms` (pl-atom.c) and its guard. NOT RUN (edit-only).
TARGETS = [
    "test/core_lang/test_s13g1a_wb.jl",
    "test/core_lang/test_q10b_swipl.jl",
    "test/core_lang/test_atom2_swipl.jl",
    "test/core_lang/test_atomgc_swipl.jl",
    "test/core_lang/test_s13agm2.jl",
    "test/core_lang/test_s13agm3_wb.jl",
    "test/core_lang/test_gc_upstream_swipl.jl",
    "test/core_lang/test_tabling_abolish_bulk_upstream_swipl.jl",
]
F = "src/pl-fli.jl"
A = "src/pl-atom.jl"


def m(i, file, old, new):
    return dict(id=i, file=file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m('G1A-M1 the stacks of the caller are not marked (KILL one holder: local stack, global stack, findall bag)', F,
      "        markAtomsOnStacks(ld)\n"
      "        markAtomsHostEngines",
      "        markAtomsHostEngines"),
    m('G1A-M2 the stacks of engines at rest are not marked (KILL an engine at rest is marked)', F,
      "    forThreadLocalDataUnsuspended(ld, (e, _) -> markAtomsOnStacks(e), nothing)\n",
      ""),
    m('G1A-M3 the queues of the table are not marked (KILL one holder: a queue of the table)', F,
      "        markAtomsMessageQueues(gd)\n"
      "        markAtomsInTries(gd) ",
      "        markAtomsInTries(gd) "),
    m('G1A-M4 the trie keys are not marked (KILL the keys of a trie)', F,
      "    markAtomsInTries(gd)                        # after the stacks\n",
      ""),
    m('G1A-M5 gc_active stays set (KILL _g1_collect!)', F,
      '    finally\n        @atomic atoms.gc_active = false\n    end\n    rc === nothing && return false\n    freeZombieTrieChunks(gd)\n',
      '    finally\n        nothing\n    end\n    rc === nothing && return false\n    freeZombieTrieChunks(gd)\n'),
    m('G1A-M6 the flag of the local data stays set (KILL _g1_collect!)', F,
      "        PL_UNLOCK(gd, L_REHASH_ATOMS)\n"
      "        ld.atoms_gc_active = false\n",
      "        PL_UNLOCK(gd, L_REHASH_ATOMS)\n"),
    m('G1A-M7 an atom with references is freed (KILL an atom nothing holds goes: s13g1a_referenced)', A,
      '                if !ATOM_IS_MARKED(ref) && ATOM_REF_COUNT(ref) == 0\n                    invalidateAtom(',
      '                if !ATOM_IS_MARKED(ref)\n                    invalidateAtom('),
    m('G1A-M11 the chunks of tries cleared meanwhile are never freed (KILL the chunks of a trie that was cleared)', F,
      '    freeZombieTrieChunks(gd)\n\n    return rc\n',
      '    return rc\n'),
    m('G1A-M12 the symbols and the word caches keep the freed atoms (KILL an atom nothing holds goes)', F,
      'invalid -> clear_atom_holders!(atoms, gd.atom_symbols, invalid)',
      'invalid -> nothing'),
]
