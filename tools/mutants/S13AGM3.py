# ORIGINAL: S13AGM3's mutant list (steps S13AGM3 and S13AGM4) — the check mode of the atom GC and the holders that forget a freed atom; no
# swipl-devel counterpart. pushVolatileAtom has its rows in S13AGC1.py (V1, V2).
# TARGETS (audit D-0238): the test files that run the mutated code; no collector runs yet, so only the sweep tests reach it.
W = "test/core_lang/test_s13agm3_wb.jl"
TARGETS = [W, "test/core_lang/test_atom2_swipl.jl", "test/core_lang/test_atomgap1_swipl.jl", "test/core_lang/test_s13agc1_swipl.jl",
           "test/core_lang/test_s13agm1_swipl.jl"]
A = "src/pl-atom.jl"
I = "src/pl-inline.jl"


def m(id, old, new, file=A):
    return dict(id=id, file=file, targets=TARGETS, old=old, new=new)


CLEAR = "    clear === nothing || clear(invalid)                 # before a slot is free for another atom\n"
DESTROY = """
    unnamed = (@atomic atoms.unnamed_readers) != 0
    buckets = gd === nothing ? UInt64[] : pl_atom_buckets_in_use(gd)

    # after the buckets: an engine that cleared the word of another before they were read is seen here
    shared = gd !== nothing && _host_engines_share_bucket(gd)

    j = unnamed || shared ? 0 : length(invalid)         # newest first, as upstream's list
    while j >= 1
        if destroyAtom(atoms, invalid[j], buckets)
            reclaimed += 1
            deleteat!(invalid, j)
        end
        j -= 1
    end
"""

MUTANTS = [
    m("S13AGM3-1 clearAtomSymbol! clears nothing", "    b === nothing || (b[index - (1 << idx) + 1] = nothing)\n", ""),
    m("S13AGM3-2 clear_atom_holders!: the generation stays", "    @atomic atoms.freed_generation += 1 ", "    nothing "),
    m("S13AGM3-3 clear_atom_holders!: the generation goes up with nothing freed", "    isempty(freed) && return nothing\n", ""),
    m("S13AGM3-4 collectAtoms does not call clear", CLEAR, ""),
    m("S13AGM3-5 collectAtoms calls clear after the slots are free", CLEAR + DESTROY,
      DESTROY.replace("    j = unnamed ||", "    gone = copy(invalid)\n    j = unnamed ||") + CLEAR.replace("clear(invalid)", "clear(gone)")),
    m("S13AGM3-6 _atom_word!: the word cache is not emptied",
      "    ld.atom_words_generation == (@atomic atoms.freed_generation) || _forget_atom_words!(ld)\n    k = sym_key(v)\n    w = get(",
      "    k = sym_key(v)\n    w = get(", I),
    m("S13AGM3-7 _forget_atom_words! keeps the words", "    empty!(ld.atom_words)\n    ld.atom_words_generation",
      "    ld.atom_words_generation", I),
    m("S13AGM3-8 _forget_atom_words! does not note the generation",
      "    empty!(ld.atom_words)\n    ld.atom_words_generation = @atomic ld.atoms.freed_generation\n", "    empty!(ld.atom_words)\n", I),
    m("S13AGM3-9 a new engine starts at generation 0", "        (@atomic gd.atoms.freed_generation),    # atom_words_generation",
      "        0,                                      # atom_words_generation", "src/pl-global.jl"),
    m("S13AGM3-10 invalidateAtom: the check mode loses the name", "    atoms.check_freed || (a.length = 0) ", "    (a.length = 0) "),
    m("S13AGM3-11 destroyAtom: the check mode frees the slot", "    atoms.check_freed && return true ", "    false && return true "),
    m("S13AGM3-12 atomValue does not report a freed atom", "    atoms.check_freed && check_freed_atom(a)\n", "", "src/pl-incl.jl"),
    m("S13AGM3-13 the blob branch of _atom_word! does not report a freed atom",
      "        atoms.check_freed && check_freed_atom(fetchAtomArray(atoms, i)) ", "        nothing ", I),
    m("S13AGM3-14 unregister_atom does not report a freed atom", "        atoms.check_freed && check_freed_atom(p) ", "        nothing "),
    # The generation arm of the second check, and the order of its two reads (VALID first), have no row: under one thread nothing runs
    # between the first check and the second.
    m("SR-M6 a hit of the word cache does not check the VALID bit",
      "        ATOM_IS_VALID(@atomic fetchAtomArray(atoms, indexAtom(w)).references) &&\n            ld.atom_words_generation",
      "        true &&\n            ld.atom_words_generation", I),
    m("SR-M7 a stale hit is returned after the cache is emptied",
      "            ld.atom_words_generation == (@atomic atoms.freed_generation) && return w\n        _forget_atom_words!(ld)\n",
      "            ld.atom_words_generation == (@atomic atoms.freed_generation) && return w\n        return w\n", I),
]
