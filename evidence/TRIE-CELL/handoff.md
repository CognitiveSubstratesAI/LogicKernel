# TRIE-CELL-FIX-1 handoff (edit-only step)

Branch `wip/trie-cell` in ~/code/lk-triecell, base eeeaa8e6. Commits: 339ba618 (the fix, rows, mutants), 741e66d6 (the kill row of t54 in the .jl).
Diagnosis: ~/backups/lk-reports/trie_cell_diag1.md.

## Done
1. `src/pl-prims.jl` `_deref_loc`, cold else branch only: `tagex(c) == TAGEX_VAR && return (DU_CELL, word(0), p)` before the `_is_vword` assertion,
   with a `# PORT:` comment naming pl-trie.c trie_lookup_abstract, pl-prims.c ph_acyclic_mark (`deRef(p); isTerm(*p)`), is_acyclic at pl-trie.c:1822 and pl-data.h deRef.
   Read first: upstream ph_acyclic_mark (pl-prims.c at 18168e62) derefs and tests `isTerm`; deRef follows references only; a TAG_VAR word is a non-term.
   The exact test is `tagex == TAGEX_VAR` (consTagged(n, TAG_VAR|STG_STATIC)), so TAGEX_TRIE_RESERVED (TAG_VAR|STG_LOCAL) and every other word still reach the error.
   Callers: every `_deref_loc` caller that sees DU_CELL treats the word as an unbound cell; the ph_acyclic_* callers ask only `k == DU_WORD && _is_gcompound(w)`.
   A numbered cell exists only between the numbering and the restore loop of trie_lookup_abstract (pl-trie.jl:1386-1411), so the depth check is the one reader that meets one.
   The hot path (`isVar(c)` first, then ref, atom/compound, tagged int, attvar) is unchanged.
2. Pin row `t54` in `test/core_lang/test_trie_gen_swipl.pl` (helpers shl/2, shl_row/2): keys t(L,N), L a palindrome of N/2 shared variables, N in 998, 999, 1000, 1001, 1500;
   inserted, enumerated, the count of answers, `=@=` to the original, the variables left in the original. The .out line was printed by swipl 10.1.20 (the DRIVER of the .jl,
   run on the .pl for t54 only; swipl answers `1-variant-<N/2 rounded up>` for each N). The .jl got the kill testset "TRIE-CELL-FIX-1 kill row ... (t54)".
3. White-box testset in `test/core_lang/test_acyclic_cells.jl`: numbers the variable cells of f(X, g(Y, X), Z) and of [X, Y, X|a] as `consTagged(n, TAGEX_VAR)`, asserts
   `_deref_loc` answers `(DU_CELL, 0, p)`, `is_acyclic_cells` is true with no mark left and the numbers untouched, and a TAGEX_TRIE_RESERVED word still throws.
4. Mutants `tools/mutants/TRIECELL.py`: TCF-1 (line removed), TCF-2 (DU_VALUE instead of DU_CELL), TCF-3 (`tag(c) == TAG_VAR`, the wider test). TARGETS are the six test files that
   insert into tries or test the acyclic walk (test_acyclic_cells, test_trie_gen_swipl, test_trie_swipl, test_trie_preds_swipl, test_trie_compiled_swipl, test_trie_attvar_swipl).
   Each `old` occurs exactly once (python3 -I count); `new` differs.
5. End checks run: `git diff --check` clean; pubscan 0/0/0 over eeeaa8e6..741e66d6 (~/backups/lk-reports/trie_cell_fix1_pubscan.log); field counts gd 87/87, ld 179/179
   (measure15_fieldcount.py with the tree path set to this worktree); `python3 -I tools/test_mutate_ci.py` OK (25 tests).

## What a Julia step must run (in this order)
- fmt (`tools/warm.sh fmt`), then `tools/warm.sh check` (includes the Pkg.test-way run, D-0222).
- Per file, three term types: test/core_lang/test_acyclic_cells.jl, test/core_lang/test_trie_gen_swipl.jl; test/test_type_discipline.jl.
- `tools/pkgtest_way.sh <file>` for each changed test file, one at a time.
- The probe of section 6 of the diagnosis (`shared_list(N,K), trie_new(T), trie_insert(T,K,true)` for N = 998, 999, 1000, 1001): all four succeed after the fix; then check
  that the cells read 0 after the insert (the restore loop ran), which t54's `term_variables` count covers.
- The kernel's answers for t54 must equal the .out line (the .jl compares row by row).
- Then run tests 12-32 of tabling/test_trie.pl (J1 file run): the file stopped at test 11 (rescale_cars) before, so tests 12-32 have never run and may show the next failure.
- The mutants TCF-1..3 in CI (`mutants/TRIECELL` at the gate SHA): TCF-1 and TCF-2 must be killed by the white-box testset; TCF-3 by its @test_throws.
- A second site with the same shape: pl-trie.jl:3473 (compile_trie's depth check) goes through the same `is_acyclic_cells`, so the one fix covers it; a compiled-trie key of
  1000+ compounds is a candidate row for the step after.

## Not done (open)
- The new rows await their first execution (this step ran swipl only, never Julia); the expected values of t54 are swipl's.
- The commits stay local on wip/trie-cell (the hook accepted them as WIP; pre-push refuses that branch): the gate step re-commits on its gate branch.
