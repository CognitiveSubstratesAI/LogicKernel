# ORIGINAL: S13DIVWAM3's mutant list: no swipl-devel counterpart.
# tools/mutants/S13DIVWAM3.py: the mutation battery of S13DIVWAM3 (what the comparison of src/pl-vmi.c with src/pl-wam.jl repaired). Run ONCE, in
# CI. Format: tools/mutate_drive.py's (`id`, `file`, `old` (EXACTLY once), `new`, `targets`). Written, not run.
GEN = "test/core_lang/test_s13divwam3_swipl.jl"
TARGETS = [GEN]
W = "src/pl-wam.jl"
MUTANTS = [
    dict(id="S13DIVWAM3-1 trie_gen_compiled does not count its calls (KILL: [0,0,0,0,0,0,1])",
         file=W, targets=[GEN],
         old="        stg_tr.gen_call += 1                        # TRIE_STAT_INC(t, gen_call)\n", new=""),
]
