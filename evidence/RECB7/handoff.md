# RECB7 handoff: second local run of the RECB stack (wip/recb5), PROVISIONAL (written before the Pkg.test-way runs and the message edit ended)

Worktree ~/code/lk-lane-recb5, branch wip/recb5. Nothing pushed. Functions written (b): 0. Daemon: this lane's single warm daemon (pid 2973288), idle once the
runs below ended; the dispatcher decides whether to stop it.

## Commits of this step (over b7689a4f7)
- d98a0ea42 test_boot_image_swipl.jl: `_BI_KERNEL_MISSING_FOREIGN` 132 -> 129 (dated 2026-12-14 comment), alone.
- 7372c47bf cost rows of test_recb.jl (49.1) and test_rec_helpers.jl (16.5) in test/pkgtest_costs.tsv and test/unit_costs.tsv. HAND-ADDED: tools/pkgtest_costs.py
  and the Verdict table's unit-costs artifact read CI runs, this branch has none; same as TAB2E's rows (1e062a3d8). Seconds = local warm run, three types summed.

## Results (tree of 7372c47bf)
| step | result |
|---|---|
| test/core_lang/test_findall_swipl.jl (the brief said test/db/, the file is in core_lang), 3 types | PASS 125 x 3 = 375 (50.8 s), no SKIP, no Warning |
| test/db/test_boot_image_swipl.jl, 3 types, before the pin edit | 225 pass, 3 fail: only `missing_foreign == _BI_KERNEL_MISSING_FOREIGN`, `PIN (_BI_KERNEL_MISSING_FOREIGN): 129`, `Evaluated: 129 == 132` on reference, alt, alt_interned |
| the same after the pin edit | PASS 76 x 3 = 228 (43 s) |
| test/test_type_discipline.jl (not term-generic: one run) | PASS 57/57, 10m54s |
| `tools/warm.sh fmt` | "no changed .jl file" (tree clean; the pin edit is comment lines plus a number) |
| `tools/warm.sh check` | PASS in 393 s (format, port_check clean 492 files, manifest 7737 entries, term scopes, meta files, inert guard, source greps). The Pkg.test-way step was "over budget (estimate 333 s > 120 s), left to the branch-gate" for the three files; run by hand, see below. WARN: the Julia pin is 1.13.4, CI resolves '1.13' to 1.13.5. |
| Pkg.test-way, `tools/pkgtest_way.sh`, one at a time | SEE THE LAST SECTION |

Measured pin: `_BI_KERNEL_MISSING_FOREIGN` = 129 (132 - 3: fast_term_serialized/2, fast_write/2, fast_read/2), identical on all three term types.

## Owed
1. The message edit of f0b5e9ade and 07da456c4 (filter-branch, tree equality asserted): NOT DONE here if the last section says so.
2. push `mutants/RECB` at the WIP SHA, branch-gate, D-0164 term grep (diff and messages checked at 7372c47bf: 0 matches over the added lines and all commit messages),
   then `gate/recb5` and `mutants/RECB` at the SAME SHA, `bash workflows/lk_gate_evidence.sh`.
3. bench of copy_record needs the dispatcher's go.

## Last section: state at hand-back
(see the final report; this file is rewritten at the end of the step if context allows)
