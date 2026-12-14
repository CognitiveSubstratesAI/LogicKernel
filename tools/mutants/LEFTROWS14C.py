# ORIGINAL: LEFTROWS14c's mutant list — no swipl-devel counterpart.
# tools/mutants/LEFTROWS14C.py — the mutation battery of the pl-trie.c / pl-tabling.c / pl-gc.c functions the LEFTROWS14c lane added. Format:
# tools/mutate_drive.py's (as LEFTROWS11.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`.
# Each id names the testset that kills it (KILL). Verdicts: written by the battery, not yet run. The `old` strings are code-only substrings,
# each counted once in its file at write time (no Julia was run by the coding agent).
# TARGETS (audit D-0238): every test file that exercises the mutated code; `write_trie_ref` has no caller in src/ and no other test file
# calls it (grep over test/*/*.jl at write time), so the new file is the only one.
TTRIE = ["test/core_lang/test_trie_leftrows14c.jl"]
TARGETS = TTRIE                                # the baseline's (mutate_ci.py plan reads TARGETS)
R = "src/pl-trie.jl"
MUTANTS = [
    # pl-trie.c write_trie_ref
    dict(id="LEFTROWS14C-T1 write_trie_ref writes another frame (KILL `write_trie_ref`)", file=R, targets=TTRIE,
         old="Sfprintf(s, \"<trie>(%p)\", tr.serial)",
         new="Sfprintf(s, \"<trie>[%p]\", tr.serial)"),
    dict(id="LEFTROWS14C-T2 write_trie_ref writes the number one too big (KILL `write_trie_ref`)", file=R, targets=TTRIE,
         old="Sfprintf(s, \"<trie>(%p)\", tr.serial)",
         new="Sfprintf(s, \"<trie>(%p)\", tr.serial + 1)"),
    dict(id="LEFTROWS14C-T3 write_trie_ref answers false (KILL `write_trie_ref`)", file=R, targets=TTRIE,
         old="Sfprintf(s, \"<trie>(%p)\", tr.serial)\n    return true",
         new="Sfprintf(s, \"<trie>(%p)\", tr.serial)\n    return false"),
    dict(id="LEFTROWS14C-T4 write_trie_ref takes the first trie of the database (KILL `write_trie_ref`, the second and later tries)", file=R, targets=TTRIE,
         old="tr = trie_of_word(gd, aref)::trie{T}",
         new="tr = gd.tries[1]::trie{T}"),
]
