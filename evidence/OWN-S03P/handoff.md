# OWN-S03P, lane S03 (audit D-1459 item 3)

Done
- S03 (tip 153c14c38) already carries ONE body of each name with its marker directly above the definition: src/pl-prims.jl line 1681 `# PORT: pl-prims.c compareStandardOrder as compareStandardOrder_cells` (+ DIVERGES: culprit pair as a Vector{Int} of two locations) and line 1694 `# PORT: pl-prims.c raiseIncomparable as raiseIncomparable_cells`. Marker count for the two names: before 2, after 2 (zero edits to src).
- Read against pl-prims.c at pin 18168e629eab (lines 2205-2236): `compareStandardOrder` = `compare_std(..., CMP_MODE_ORDER, c1, c2)`, `raiseIncomparable` = `PL_error(NULL, 0, NULL, ERR_INCOMPARABLE, c1, c2); return CMP_ERROR`. The S03 bodies match both. `compare_std_cells` matches `compare_std` (the `mode == PARTIAL || (rc2 == INCOMPARABLE && flag error)` test, the culprit copy, "else keep the fast result"); the only difference is that upstream's `rc != CMP_ERROR` guard has no cell counterpart (no error return in compare_fast_cells), unchanged by this step. `compareStandard_cells` matches `compareStandard` (culprit vector made only under the flag, noted as a DIVERGES).
- No file is needed from S07 or S14: the S03 bodies use CMP_ERROR, CMP_INCOMPARABLE, ERR_INCOMPARABLE, `ld.prolog_flag_incomparable_error`, all inside S03.

Doubtful
- At the rebase of S14: its `compareStandardOrder` callers (PRO2 test rows in test/core_lang/test_acyclic_cells.jl, manifest line 300, mutants tools/mutants/PRO2.py PRO2-28..31) move to `compareStandardOrder_cells`.
- STACKPLAN counts 1 for pl-prims.c in S03 for these two names in COMP-S03C's handoff; with this ruling it is 2 (both names), the plan's S03 row should read that.

Gate owes
- Nothing new: edit-only, no src edit on S03.

# OWN-S03P, lane S14 (audit D-1459 item 3)

Done
- The `# PORT: pl-prims.c compareStandardOrder` marker and the `# DIVERGES:` line under it are gone from src/pl-prims.jl; a plain comment names S03 as the owner. Marker count for the two names (compareStandardOrder, raiseIncomparable) in the lane's src: before 1, after 0.
- The body `compareStandardOrder(ld, l1, l2, cul)` is KEPT: this stack's callers use it (test/core_lang/test_acyclic_cells.jl PRO2 rows, test/static_analysis_manifest.jl line 300, tools/mutants/PRO2.py PRO2-28..31). S03's body is `compareStandardOrder_cells` (same arguments, same result), so it is a drop-in only after a rename.

Doubtful
- The rebase on S03: S03 names the function `compareStandardOrder_cells`, S14 `compareStandardOrder`. At the rebase the S14 definition goes and the callers (the test rows, the manifest row, the mutant rows) take the `_cells` name. S03 needs no file from S14.
- raiseIncomparable: S14 never carried it.

Gate owes
- Nothing run: edit-only (no Julia, no fmt/check). The lane's gate is untouched by this commit beyond one comment block.
