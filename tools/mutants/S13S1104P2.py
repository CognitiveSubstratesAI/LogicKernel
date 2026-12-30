# ORIGINAL: the mutant list of S13S1104P2 (the rest of the answers of swipl-devel 11.0.4) - no swipl-devel counterpart.
# NOTHING was run when this list was written.
#   tools/mutate.sh run tools/mutants/S13S1104P2.py
TG = "test/core_lang/test_trie_gen_swipl.jl"
TR = "test/core_lang/test_trie_swipl.jl"
TB = "test/core_lang/test_tabling_tb6rows_swipl.jl"
TC = "test/core_lang/test_tabling_triech_swipl.jl"
TARGETS = [TG, TR, TB, TC]


def m(id, file, old, new, targets):
    return dict(id=id, file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m("S13S1104P2-1 sizeof(trie) without the field `bytes` (40ffd489f; KILL t19 of TG, the sizes of TR)", "src/pl-incl.jl",
      "const SIZEOF_TRIE = 160\n", "const SIZEOF_TRIE = 152\n", [TG, TR, TB, TC]),
]
