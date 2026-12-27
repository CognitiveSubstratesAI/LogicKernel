# ORIGINAL: S13UPTEST5's mutant list: no swipl-devel counterpart.
# Mutation battery of unify_trie_ret (src/pl-tabling.jl, pl-tabling.c 2984) for a tabled call with an attributed argument. The two
# mutants of the entry count (trie_ret_arity, the skipped attribute) are S13VP1-RA1 and S13VP1-RA2, which list the same test file.
# Format: tools/mutate_drive.py's. Run once, in CI. NOT RUN: the KILL is an EXPECTATION read off the rows f1 to f6.
TB = "src/pl-tabling.jl"
TARGETS = [
    "test/core_lang/test_uptest4_clpfd_swipl.jl",
    "test/core_lang/test_tabling_variant_swipl.jl",
]
MUTANTS = [
    dict(id="S13UPTEST5-R1 an attributed variable's word is copied into ret/N, not referenced (KILL: f1 to f6, tv_av1)", file=TB,
         targets=TARGETS,
         old="        if needsRef(c)                                  # isVar(*ap), isAttVar(*ap)\n",
         new="        if isVar(c)\n"),
]
