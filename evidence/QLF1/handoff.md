# QLF1 — stack S04 QLF on origin/main 202366c80 (edit-only; nothing run, nothing pushed)

Branch `wip/s04-qlf`, worktree `~/code/lk-lane-s04`. 63 commits over main: 59 of wip/qlfb, 2 of wip/qlf2a, 1 fit commit (re-anchored rows, QLFB split, wording), and this note on top.
No Julia, no daemon, no push. Author and committer are the repo identity; every message ends with the Sonnet 5.5 line.

## Lanes
- TAKEN: `wip/qlfb` cdffa2a47 over main-base 6852d28f6: `git cherry origin/main wip/qlfb` = 59 `+`, 0 `-` (none already on main). All 59 applied with NO conflict
  (first pick 6c2ba149f's predecessors a27926156.. to cdffa2a47; its QLF2A part is the first 5 commits: a27926156, 24570e43f, 6c2ba149f, 3dee64b27, 9c6d9630d).
- TAKEN from `wip/qlf2a` (52b569f0e), the two commits that wip/qlfb does not contain: 826a8c37c (manifest rows of the 26 class-A functions) and
  52b569f0e (tools/mutants/QLF2A.py, 37 rows, 1 declared equivalent). wip/qlf2a otherwise = the first 5 commits of wip/qlfb (dropped as duplicates).
- DROPPED: none else. Source branches untouched.

## Conflicts
- test/static_analysis_manifest.jl, pick of 826a8c37c: two hunks (both sides added rows at the same place). Resolution: keep both; dropped from the class-A side the three rows
  the lane already had: `src_file_status(SourceFile{T})`, `zigzag_decode(UInt64)`, `hashStreamContent(IOSTREAM)`. A scan of the whole file finds no `(LK.` row added twice.
- No other conflict. No marker left in any file.

## Generated files (regeneration owed, main's kept)
- docs/port_inventory.md (+ docs/r2_owners.tsv), test/pkgtest_costs.tsv, test/unit_costs.tsv: the lane did not touch main's versions on this tree; REGENERATION OWED
  (inventory for the ~171 new C names; the cost tsv rows for the new test files test_qlf2_classa.jl, test_qlfb.jl, test_qlfb_save.jl, test_qlfb_save2.jl, test_qlfb9_load.jl).
- `_BI_KERNEL_MISSING_FOREIGN` (test/db/test_boot_image_swipl.jl): main's value kept (the file is not in the diff): MEASURE AT GATING (more foreign preds are real now:
  `$qlf_*`, `$file_hash`, ...; the boot-image test may count a different set).

## Markers
- `# PORT:` lines over main: 196 added, 21 removed (the 21 are the `$qlf_*` predicate markers of main, rewritten by QLFB9 with the quoted predicate name): 171 distinct C names new
  (pl-qlf.c 164, pl-fli.c 3, pl-proc.c 1, SWI-Prolog.h 2, pl-vmi.h 1). STACKPLAN says 115 for QLFB4..10; the lane also carries the QLF2A class A (26) and QLFB..QLFB3 names.
- Each added marker is followed by its definition (a scan of the next 40 lines; 6 sub-block markers of loadPredicate/saveWicClause name a block of the function, zigzag_decode/Qgetc are one-line definitions);
  no marker stacked on another. Four names have a marker per method on purpose (the `Nothing` methods of main and the `wic_state` methods of the lane): addClauseWic, addDirectiveWic,
  qlfStartFile, qlfEndPart (pl-qlf.jl 166-230 and 4512+). No function, const or struct defined twice in src/ (scanned).
- Functions written (b): 0.

## Struct fields over main
`git diff origin/main -- src/pl-incl.jl src/pl-global.jl`: empty. New Julia structs of the lane, all in src/pl-qlf.jl (source_mark, xr_table, path_translated{T}, qlf_state{T}, wic_state{T},
qlf_clause_code{T}, vm_rlabel, vm_rlabel_state, vm_wlabel, vm_wlabel_state): no field of GD/LD/queryFrame etc. src/pl-modul.jl `declareModule` takes `Union{Nothing,T}` for class and super
(callers pass T, still fine).

## Mutant files (python3 -I tools/mutate_ci.py plan exits 0 for each; every `old` counted once on THIS tree; unique ids; new != old)
| file | rows | equivalent | plan |
|---|---|---|---|
| tools/mutants/QLF2A.py | 37 | 1 | 0 |
| tools/mutants/QLFB.py | 235 | 4 | 0 |
| tools/mutants/QLFB6.py (new: the QLFB6* rows moved out of QLFB.py, which held 288) | 53 | 0 | 0 |
| tools/mutants/QLFB7.py | 56 | 0 | 0 |
| tools/mutants/QLFB8.py | 112 | 0 | 0 |
| tools/mutants/QLFB9.py | 39 | 4 | 0 |
Also run: LB3C (53), LB4B2 (84), LEFTROWS13 (61), STACK-LANES1C (210) plan exit 0; tools/test_mutate_ci.py OK (25 tests).
Re-fitted rows (old text now occurs twice on the stacked tree; a neighbouring line added):
- LB3C: LB3-F8, F10, F11, L5, P1 (the `Nothing` methods of addClauseWic, startConsult, setAccessLevel!, the NULL branch of `$qlf_include/5`, next to the new wic_state/`$qlf_dependency` code);
  LB3-P5 was already removed by the lane (QLFB10: `$qlf_load/2` loads now).
- LB4B2-W2 (addClauseWic `pl_write(term)` of the Nothing method); LEFTROWS13-W2/W3/W4 (qlfPutInt64 beside qlfPutUInt32; STACK-LANES1C derives them from LEFTROWS13).
- QLF2A-S6, QLFB-T3, QLFB6c-A18, QLFB6c-A22, QLFB7-S5, QLFB7-S6 (the lane's own rows, duplicated by its later code).
- QLFB.py TARGETS gained test/core_lang/test_declare_destroy_swipl.jl (rows QLFB5-X8/X9 named it; plan refused otherwise).
Rows deleted: none (main owns no code the rows target). Still unusable but NOT this stack's (also on main, untouched): ENG3d ENG3-3, ENG3-5 (old twice), Q10C Q10-43, Q10-48 (old absent).
TARGETS review owed (D-0238): QLFB7/QLFB8/QLFB9 list only their own test files; the save and load functions are also run by test_qlfb9_load.jl, test_qlfb_save2.jl and test_qlf_swipl.jl:
widen before the push if the dispatcher wants the wider list (a survivor with narrow TARGETS proves nothing).

## Term scan (added lines over main and all 62 messages)
The brief's term list and D-0164's: none left (checked with a script over `git diff origin/main` and every message). Rewording done on the old text: past-tense and noun forms of the
verb "to alter" by a plain synonym, the gate-step name "D-0164 grep", "has no code yet" for the absence phrase, "damaged input", "would never end"; the messages were reworded with
git filter-branch --msg-filter on this new branch (trees untouched).
`NotPortedError` is an identifier (the kernel's error type) in added lines: src/pl-qlf.jl 11 lines (4 are `NotPortedError{T}(...)` constructor/type uses in code, the rest comments),
test_qlfb.jl 6, test_qlfb9_load.jl 3, test_qlfb_save2.jl 2, tools/mutants QLFB6 2, QLFB8 2, QLFB9 2, evidence/QLFB (state.md 16, qlfb8_rows_gen.py 1). Commit messages: reworded to "the refusal error", 0 left.

## Owed gate list (in order; nothing below was run)
1. `tools/warm.sh fmt`.
2. `tools/warm.sh check` (includes the Pkg.test-way run, D-0222).
3. Every new or altered test file on all three term types (`warm.sh file <f>`): test/core_lang/test_qlf2_classa.jl, test_qlfb.jl, test_qlfb_save.jl, test_qlfb_save2.jl, test_qlfb9_load.jl,
   test/files/test_qlf_swipl.jl; also test_srcfile_qlf_leftrows13.jl, test_declare_destroy_swipl.jl (run by the mutant TARGETS; pl-modul.jl declareModule altered).
4. `test/test_type_discipline.jl`.
5. `tools/pkgtest_way.sh <file>`, one at a time, for each altered test file above.
6. Regenerate docs/port_inventory.md (+ r2_owners.tsv) and the cost tsv rows; measure `_BI_KERNEL_MISSING_FOREIGN`; commit.
7. Push `mutants/QLF2A`, `mutants/QLFB`, `mutants/QLFB6`, `mutants/QLFB7`, `mutants/QLFB8`, `mutants/QLFB9` (one list per name; the battery cap is 6 in flight) at the WIP SHA once the lists exist.
8. Branch-gate, the D-0164 grep over diff and message, then `gate/<step>` and each `mutants/<LIST>` at the SAME SHA; `bash workflows/lk_gate_evidence.sh <checkout>`.
LB3C, LB4B2, LEFTROWS13 were re-fitted: they are in the diff and their battery rows need a run only if the dispatcher re-batteries them (their old rows still target the same tests).
