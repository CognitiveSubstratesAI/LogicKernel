# COMP3C2 handoff (edit-only, nothing run: no Julia, no daemon, no push)

Branch `wip/comp3c2` (worktree ~/code/lk-lane-comp3c2), base main 202366c8013c4f78e80f6a1dd83521474dee29ef.
Carried over from wip/comp3 (tip 241a9e166): the two functions `$xr_member/2` (`pl_xr_member2_va`, helper `_xr_data_literal`, pl-comp.c:7703)
and `not_breakable` (pl-comp.c:8621). 2 carried over, 0 new. The two DOC commits of wip/comp3 (5d94abcb3, 241a9e166) were not taken.

## SHAs
| old (wip/comp3) | new (wip/comp3c2) | subject |
|---|---|---|
| 765c8676b | 286174110 | ADDED: $xr_member/2 and not_breakable, testsets c11/c12, 17 mutant rows |
| 1bdab9fa1 | 04ac5dc18 (amended once, see below) | FIXED: test_comp3_swipl keeps its REFERENCE header |

## Conflicts and resolution
- `docs/port_inventory.md`: content conflict, main's version taken (generated file). REGENERATION OWED (pl-comp rows for the two new markers).
- `test/static_analysis_manifest.jl`: auto-merged, 3 rows added (`_xr_data_literal`, `pl_xr_member2_va`, `not_breakable`), main's rows kept.
- `test/db/test_boot_image_swipl.jl`: the cherry-pick edited `_BI_KERNEL_MISSING_FOREIGN` 132 -> 131 (derived on another base). Reverted to main's
  value 132 (file identical to main). PIN TO BE MEASURED AT GATING (2 more foreign names defined by the picks; by reading only
  `$xr_member`/2 is registered, by the table entry at src/pl-comp.jl:5027, `not_breakable` has no table entry), so the derived value is 131 but it is
  NOT measured; until it is pinned, test_boot_image_swipl.jl fails on all three term types (`missing_foreign` 131 vs 132). The commit message of
  286174110 and the comment in evidence/COMP3/handoff.md still say "boot pin 131": read them as "derived 131, pin not in this branch".
- `src/pl-comp.jl`, `test/core_lang/test_comp3_swipl.jl`, `tools/mutants/COMP3B.py`: applied without conflict.
- `evidence/COMP3/handoff.md`: the cherry-pick appended the old COMP3C/COMP3C2 sections (stale where it mentions the boot pin and the base 90454472c); this file supersedes them.

## Mutant file tools/mutants/COMP3B.py (same name as on main)
52 rows (<= 256), ids unique, new != old on every row, each `old` exactly once in src/pl-comp.jl on THIS tree (python3 -I), `python3 -I tools/mutate_ci.py plan
tools/mutants/COMP3B.py` exits 0 (count=52). No row needed re-fitting. TARGETS = test_comp3_swipl.jl + test_boot_image_swipl.jl.

## Checks done (git grep / python only)
- no conflict markers in src/ test/ tools/.
- `# PORT: pl-comp.c xr_member as pl_xr_member2_va` (src/pl-comp.jl:4820) and `# PORT: pl-comp.c not_breakable` (:6738): once each; each is followed by its
  DIVERGES block, a docstring and the definition (the style of the other markers); no stacked markers. Not run: port_check (needs Julia).
- term scan over the added lines and the three messages: one hit, a test comment with the word for a stuck run (test_comp3_swipl.jl:412), reworded to "cannot loop the test
  forever" and folded into 04ac5dc18 (amend, local branch). Messages: no hits.
- no new struct, no `@enum`: no daemon restart expected.

## Regeneration owed (not hand-merged)
docs/port_inventory.md (take main's, regenerate at gating); code graph, test/pkgtest_costs.tsv, test/unit_costs.tsv untouched by the picks (nothing owed unless
the gate run rewrites them).

## Owed gate list, in order
1. `tools/warm.sh fmt` (the new test text in c12 is not Blue-formatted; re-fit any XR*/NB* mutant `old` that fmt rewraps, then re-run the python check above).
2. `tools/warm.sh check` (includes the Pkg.test-way run, D-0222).
3. test/core_lang/test_comp3_swipl.jl on all three term types; test/db/test_boot_image_swipl.jl on all three (expect `missing_foreign` 131; set the pin to the
   measured value, with a dated comment as the sibling pins have).
4. test/test_type_discipline.jl.
5. `tools/pkgtest_way.sh test/core_lang/test_comp3_swipl.jl`, then the same for test_boot_image_swipl.jl, one at a time.
6. push `mutants/COMP3B` at the WIP SHA once the list and TARGETS exist; branch-gate; D-0164 term grep over diff and message; then `gate/comp3c2` and `mutants/COMP3B` at
   the SAME SHA; `bash workflows/lk_gate_evidence.sh <checkout>` before the gate push; regenerate docs/port_inventory.md first.
7. Read first when a testset is red: the expected values were written from pl-comp.c, not measured (see evidence/COMP3/handoff.md "What a daemon lane runs", item 3).

Daemon: none used by this step.
