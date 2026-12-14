# THREAD2 handoff (state at the cap; NOT complete: th1-clean, lane-thrk1 and the mutex lanes are owed)

Worktree /home/shivaji1012/code/lk-lane-s02, branch wip/s02-thread over origin/main 202366c80. 94 commits over main at the commit that adds this file
(79 thra3 + thrb1 T8..T11, b1-b17, mutants, pl-global note + 3 fix commits of THREAD2 + this handoff).
Helper scripts: evidence/THREAD2/tools/ (drv.py pick+reword driver, cont.py continue+reword, res.py `FILE h|t|b ...` resolves conflict hunks in order,
hunks.py, dupm.py (duplicate PORT markers), mdup.py / mfix.py (duplicate manifest rows; mfix drops the 2nd), newdefs.py (names the staged diff
defines that HEAD already defines), mutcheck.py (mutant files: rows, ids, new != old, each old once), lb*.txt lists). The scripts hard-code the scratch
dir /tmp/claude-1000/s/999818198650/scratchpad/ for the message file only (drv.py `S`); cont.py/drv.py import path points at that scratch copy: adjust.
NOTE: the commit hook refuses a commit while untracked files exist: keep evidence/ out of the worktree during picks (or add it first), and never `git add -A`
over evidence/ in a pick (cont.py adds only src test tools docs).
No Python may use `dict(os.environ ...)` (hook no-environment-dump): cont.py uses `env GIT_EDITOR=true git ...`.

## Done in THREAD2
- T9 (fc2b7e91e -> a023d0bed): the four Task uses of `info.tid` changed to `info.task`; duplicate manifest row for unify_thread_status dropped.
- thrb1 after T9: T9 test (4abd8a2ec), T10 (1c9aa7fef), T10 test, T11 (+test), b1-b17 (fc4a5dc45), b16 fix, mutants THR-T8..T11, pl-global note (a15110584).
  Fix commit bd12cd7c0: the T10, T11 and b1 tests read `info.task::Task` (thra3's model: `tid::Int` = OS id, `task` = the Task).
- Last uncommitted-at-write edits, committed with this file: src/os/pl-os.jl (thra3's THR-A19 `CpuCount` sysconf form dropped: main's `CpuCount() = Sys.CPU_THREADS`
  stays) and tools/mutants/THR-A19.py (A19-M1 removed, A19-M2 re-fit onto main's CpuCount).
- Conflicts per file (picks that conflicted): test_thr_t8 test (T9 test pick: `.tid` -> `.task`), pl-thread.jl at T10 (the predicate table: thread_signal/2, sig_pending/1, sig_remove/2,
  `$sig_unblock/0` added next to thra3's thread_wait/update; comment and docstring lists extended), test/unit_costs.tsv (b1 row kept in sort order).
- T10 duplicates resolved: thra3's `is_alive` and `_thread_ld` kept (thrb1's copies dropped); thra3's REFUSAL STUB `pl_sig_unblock0_va` (a NotPortedError throw, not registered)
  REPLACED by thrb1's real `unblock_signals` version (the stub is the placeholder this commit exists to fill; no test of the stub exists). Say so to the dispatcher.
- Manifest: the lane's duplicate rows dropped each time (mfix.py). Generated files: test/pkgtest_costs.tsv (+19 rows) and test/unit_costs.tsv (+8 rows) carry the
  lane's cost lines (thra3's and thrb1's tests): they are needed for the new test files; main's regeneration is owed at gating. docs/ is untouched vs main so far.

## th1-clean (74f44b05d): STOPPED, not picked: a DESIGN MERGE, not a conflict list
`git cherry-pick 74f44b05d` conflicts in 17 files (hunk counts): docs/architecture.md 9 (generated dashboards: take ours/main), docs/port_inventory.md 8 (take main's),
docs/r2_owners.tsv 3 (ours), src/gd_template.jl 2, src/os/pl-option.jl 4 (all HEAD: main/thra3 already have OPT_SIZE/OPT_DOUBLE), src/pl-event.jl 2, src/pl-ext.jl 1,
src/pl-global.jl 6, src/pl-pro.jl 1, src/pl-setup.jl 1, src/pl-thread.jl 5 (hunk 4: 53k chars of engine code vs 4.5k), src/pl-wam.jl 1, test/db/test_boot_image_swipl.jl 1,
test/static_analysis_manifest.jl 3, test/test_r2_status.jl 1, test/test_type_discipline.jl 1, tools/mutants/BOOTPRED3.py 1.
Resolutions found (reusable): gd_template.jl = HEAD's statistics_errors/warnings/paths_CWDdir `:reset` rows + theirs `thread=:main_thread` policy row, GD_COPY_RESET = HEAD's;
pl-option.jl = HEAD everywhere. The real problem: th1-clean's model is `thread_state` with `thread_info::Union{Nothing,PL_thread_info}` (nothing = main thread) and a
`:main_thread` copy policy; main/thra3's is `ld.thread_info::PL_thread_info` always set (gd.thread.infos[1]) with a much larger thread_state (mutexes, handles, gc fields).
The engine code (engine_create/next/destroy, thread events PLEV_THREAD_*) must be rewritten against thra3's records (`_create_engine`, `_copy_main_thread` need thra3's thread_state
constructor and its main record). STOP/DESIGN: recommend a dedicated Opus-or-careful step (allow-opus needed) for TH1 after lane-thrk1 and the mutex lanes land on this branch.

## Owed lanes (new agents, one piece each)
1. lane-thrk1 (wip/lane-thrk1, list in cherry_thrk1.txt; 87 '+', subjects were read): DROP T1-T7 + QTS (first 12, on main), DROP T8-T11 and their first-run test fixes (thrb1 replays them; the first-run
   fixes 92d70863f 6564121f6 2365e0505 f2c26fbfb 8b94133a4 3c2a08749 are hand-checked, not blind picks), DROP T16 (40ed8c9cf 9a9e344a4 be8d93d96 6e8926e77 40db347ce 7df081c1d c6d30815f 6a0605c90 940867517, thra3's
   A26/A27/A30 own thread_wait/thread_update; but T17 7b4b251a5 ed95cff87 and T18 e3d3c511a use the wait area: check). TAKE once: T12 (1e19a5f31 52ba14858 d0d5d5849 a961d74df), T13 (f9c9a6da2 0c1ba37fc 52ddab255 3a837947d 2a522161e d2aa8ee60)
   (single copy: here or mutex4's: the same patches). T14 (e302f8963 f9300e7b4 44259b102 4eb041989 80e3e08fb), T15 (ee9c5421e 86845ac5c d4b4f1e8a 95b4fb54e), SUP1 (80c2f7c84 323514f21), REST1 (5203a4b04 7a9e697f2 ccf613ff7 b917ae6a3 e9488b8fc 788c7ed81):
   check each name against thra3's `# PORT:` markers (`newdefs.py` after `git cherry-pick -n`), keep thra3's where it defines the name.
   The format/regenerate/first-CI-fix commits (6b1d91bf7 f4fe5cd88 718029547 8f011a534 d08f3b83c ddc6178c9 346b206b2 b2d53f601 1cefc24de d8534a4a7 48371de4b 5d2ef1d0b b4c6aa68b a91053a4a 1c03605d8 8f8338626 c1e1d2d40) belong to the dropped
   and taken pieces: apply only those whose files exist after the picks. DOC-only commits (1c2253a49 e8041de77 d35a66f0a 8f8a90dd9 e04355c33): do not take.
2. mutex lanes: take wip/mutex4 only (mutex1 inside mutex3 inside mutex4): minus its T1-T11 and QTS picks and T12/T13 if taken, plus MUTEX1 (1fb6ec62e f64bfec61 7279d4e7e 6b9f2b017 7aeab913d), MUTEX3 (bc18644c4 4d869b641 e4847e460),
   MUTEX4 (0b93bf6f5 a9414646c f51c44523 69c537e78 fbcf96487 525972437). C-order ranks in initMessageQueues/initZip!: message_queue -2, thread -3, record -4, clause -5, trie -6, zipper -7, undo -8, closure -9.
   The new atom `zipper` shifts later atom indices by 1: re-measure the boot-image constants (test/db/test_boot_image_swipl.jl: the atom-count lines) at gating.

## Checks run at this tip (python3 -I over git; no Julia)
- No conflict markers in src/ test/ tools/ (git grep). `# PORT:` markers added over main: 231 distinct (evidence/THREAD2/added_markers.txt); STACKPLAN's S02 = 259: 28 short because th1-clean, lane-thrk1 (T12-T15, SUP1, REST1,
  ~80 names) and the mutex lanes are not on yet (the 5 dropped thra3 commits and main's overlaps lower the count further): recount at the end.
  Duplicate added marker: `pl-os.c CpuCount` fixed (above). PL_thread_self has two markers: main's own two forms (leave). Five marker/definition "nodef" hits are multi-line docstrings (checkASCII, PL_put_term_from_chars, prolog_choice_attribute,
  put_frame_port, put_frame_message): not stacked.
- Mutant files the stack adds (evidence/THREAD2/mutcheck_wip.txt, 1010 rows at the file write, 17 files; THR-A19 now 53 rows): 45 rows do not apply on this tree and must be re-fit (old x0 or x2):
  THR-A17 M1-M4 (x0), THR-A18 M8 M61 (x0), THR-A20 M45 M47 M49 M50 (x2), THR-A3 M64 (x2: `_thread_ld`, thrb1's copy dropped, thra3's text), THR-A7 M55-M58 (x0: trace_if_space/set_max_len dropped for main's),
  THR-A9 M1-M11, M41.. (x0: port masks/skip_level are main's), THR-T9 M8 M10, THRA26 M150. Run `python3 -I evidence/THREAD2/tools/mutcheck.py` after the picks. `tools/mutate_ci.py plan` exits 0 for THR-T8..T11.
  Each file is <= 256 rows (largest THRA26 167).
- D-1447 (j): `lock_children`/`unlock_children` in src/pl-trie.jl are main's `(tr, nid)` form and no code of the stack calls them (the S16 idg2 change owns the `ld` first form); no `idg_set_` caller of the stack outside pl-idgset/pl-tabling/pl-trie;
  `outOfCore` stays (src/pl-alloc.jl); `xos_access_state`: no match in src/ at this tip (check again after lane-thrk1: the name must be one definition if it comes).
- Term scan: messages were reworded by drv.py (the banned-word forms replaced; the attribution line is `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`); a scan over the ADDED LINES of the diff (not only messages) is owed at the end.

## Struct fields added over main (daemon restart at gating): evidence/THREAD2/struct_fields_added.txt (61 lines) and struct_diff.txt (full diff of src/pl-incl.jl, src/pl-global.jl)
PL_thread_info: tid::Int, return_value, in_exit_hooks, joined_by_creator, joining_by, symbol, statistics (PL_thread_final_statistics), task, access_kvs/atom_table/atom_bucket/predicate/functor_table, c_stack_low, goal, module_;
thread_state: debug_classes, ld_free_list, gc_id, gc_starting, gc_initialized, gc_requests, gc_mutex, gc_cond, mutexes, handles, gced_threads, thread_gc_running, gced_lock, thread_max, engines_finished, main_messages;
PL_local_data: thread_waiting_for; Definition: last_modified; new structs thread_dcell, thread_wait_area, thread_wait_channel, module_cell, thread_wait_for, PL_thread_final_statistics.

## Owed gate list, in order (nothing run yet)
fmt; check incl. the Pkg.test-way run; each new/altered test file on all three term types (test_thr_* of thra3 and thrb1: t8..t11, b1, a3..a29, thra23/24/26/29, plus lane-thrk1/mutex ones to come);
test/test_type_discipline.jl; tools/pkgtest_way.sh one file at a time; push mutants/<LIST> at the WIP SHA; then gate/ + mutants/ at the same SHA; bash workflows/lk_gate_evidence.sh <checkout>.
Regeneration owed: docs/port_inventory.md, code graph, docs/architecture.md blocks, docs/r2_owners.tsv, test/pkgtest_costs.tsv, test/unit_costs.tsv (this branch carries the lanes' cost rows; take main's and regenerate at gating); `_BI_KERNEL_MISSING_FOREIGN`:
keep main's value, measure at gating (no commit touched it so far). A thread-model decision to report: stub `$sig_unblock` replaced by the real one (above).
