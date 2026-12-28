"""Mutants of S13PKLOCK9 (loads and stores of fields another thread changes).

No row for the memory order of one load, store or fence: no test can show it for certain, and on x86-64 the machine code of a plain load
and of a sequentially consistent one is the same."""

T = "test/core_lang/test_s13pklock9_wb.jl"
PROC, FUNCT, TAB = "src/pl-proc.jl", "src/pl-funct.jl", "src/pl-tabling.jl"
TARGETS = [T]


def m(id_, file, old, new, targets):
    return dict(id="S13PKLOCK9-" + id_, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m("L1 releaseDefinition! frees a definition a clause holds (KILL the LOAD_SEQ_CST row)", PROC,
      "    if LOAD_SEQ_CST(def, Val(:clause_refs)) <= 1 ||\n", "    if LOAD_SEQ_CST(def, Val(:clause_refs)) <= 2 ||\n", TARGETS),
    m("F1 is_live_functor takes a functor that is not valid (KILL the is_live_functor row)", FUNCT,
      "           FUNCTOR_IS_VALID(LOAD_SEQ_CST(f, Val(:flags))) &&\n           f.name == atom", "           f.name == atom", TARGETS),
    m("S1 trie_serial! gives a trie a second number (KILL the trie number row)", TAB,
      "    serial != 0 && return serial\n    lock(gd.tries.lock)\n    try\n        if tr.serial == 0\n",
      "    lock(gd.tries.lock)\n    try\n        if true\n", TARGETS),
    m("S2 _shared_variant_table looks for the trie number 0 (KILL the trie number row)", TAB,
      "    return vi == 0 ? nothing : gd.tries[vi]\n", "    return gd.tries[vi]\n", TARGETS),
]
