# ORIGINAL: TRIE-CELL-FIX-1's mutant list — no swipl-devel counterpart.
# allow-new-artifact: TRIE-CELL-FIX-1, the mutant list of the numbered-trie-variable read in `_deref_loc` (after tools/mutants/TRIE4.py)
# tools/mutants/TRIECELL.py — the mutation battery of the cold branch added to `_deref_loc` (src/pl-prims.jl): a variable cell holding a numbered trie
# variable (`consTagged(n, TAGEX_VAR)`, written by pl-trie.c trie_lookup_abstract; read by pl-prims.c ph_acyclic_mark through `deRef` + `isTerm`) answers as a
# variable cell. Run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's (as TRIE4.py): `id`,
# `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`. Written with no Julia run: the CI battery is the verdict.
# KILL: AC = test/core_lang/test_acyclic_cells.jl, the testset "is_acyclic_cells over variable cells holding numbered trie variables" (white box: the
#   answer `(DU_CELL, 0, p)` of `_deref_loc`, `is_acyclic_cells` over numbered cells, the error kept for TAGEX_TRIE_RESERVED); TG = test/core_lang/test_trie_gen_swipl.jl,
#   its row t54 (keys of 998..1500 list cells with shared variables inserted and enumerated: the depth check of trie_lookup_abstract runs while the variables are numbered).
# TARGETS (audit D-0238): every test file that can read a numbered cell through `_deref_loc`, that is, every file that inserts keys into a trie (the depth check
#   is the one reader that meets a numbered cell during a lookup; only AC and TG hold a key deep enough, the others cannot see the mutant's effect but run the code).
AC = "test/core_lang/test_acyclic_cells.jl"
TG = "test/core_lang/test_trie_gen_swipl.jl"
TW = "test/core_lang/test_trie_swipl.jl"
TP = "test/core_lang/test_trie_preds_swipl.jl"
TC = "test/core_lang/test_trie_compiled_swipl.jl"
TA = "test/core_lang/test_trie_attvar_swipl.jl"
TARGETS = [AC, TG, TW, TP, TC, TA]           # mutate_ci.py plan reads TARGETS
P = "src/pl-prims.jl"
OLD = "            tagex(c) == TAGEX_VAR && return (DU_CELL, word(0), p)\n"
MUTANTS = [
    dict(id="TCF-1 the numbered trie variable is no variable cell again (the added line removed; KILL AC testset, TG t54)", file=P, targets=TARGETS,
         old=OLD,
         new=""),
    dict(id="TCF-2 a numbered trie variable answers as a value word, not a variable cell (KILL AC: k == DU_CELL; TG t54: the depth check reads it as a non-term either way, so the AC row alone kills)", file=P, targets=TARGETS,
         old="            tagex(c) == TAGEX_VAR && return (DU_CELL, word(0), p)\n",
         new="            tagex(c) == TAGEX_VAR && return (DU_VALUE, c, p)\n"),
    dict(id="TCF-3 every word of tag TAG_VAR is read as a variable cell: a TAGEX_TRIE_RESERVED word no longer throws (KILL AC: the @test_throws)", file=P, targets=TARGETS,
         old="            tagex(c) == TAGEX_VAR && return (DU_CELL, word(0), p)\n",
         new="            tag(c) == TAG_VAR && return (DU_CELL, word(0), p)\n"),
]
