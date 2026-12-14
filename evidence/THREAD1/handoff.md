# THREAD1 handoff (state at the 150k cap; NOT complete)

Worktree: /home/shivaji1012/code/lk-lane-s02, branch wip/s02-thread over origin/main 202366c80.
Scratch dir with the drivers: /tmp/claude-1000/s/999818198650/scratchpad (drv.py cherry-picks a SHA list and rewrites each message:
terms replaced, ends with the Sonnet 5.5 attribution; cont.py <sha> = add -A, cherry-pick --continue, reword; rest.py/lst.py list helpers;
dupm.py = duplicate PORT markers of one file; mdup.py = duplicate manifest rows; hunks.py = list conflict hunks of a file).

## Lane analysis (git cherry origin/main, plus subject match against main)
- thra3 (tip 0764f6110): 84 '+', 5 of them are on main under other SHAs (258f547ca T2, 4858c437f, 1732b3197 QTS, 40ca99999, 349d392da): DROPPED.
  Taken: 79 (0f39e2649 .. 0764f6110). DONE: all 79 picked, tip after them 4274839d6.
- thrb1 (tip 33527a36a): 14 '+', none on main. IN PROGRESS: T8 (a6371c704) + its test (0e188342f) picked (4b4b1e990 is the T8 pick; T8 test next).
  T9 UPSTREAM fc2b7e91e is a CHERRY-PICK IN PROGRESS (not committed): pl-thread.jl and pl-incl.jl conflicts resolved (no markers), nothing added yet.
- lane-thrk1 (tip e04355c33): 87 '+'. 12 of its first picks (T1-T7, QTS, ...) are on main under other SHAs: DROP. T8-T11 (e3e734fca 3b6113f4c 9c2b94e04 94165d636 685d104a2 dec4d32f1 b2cf6db77 bbed4e8db)
  duplicate thrb1's replay: DROP; the later "first-run fix" commits to T8-T11 tests (92d70863f 6564121f6 2365e0505 f2c26fbfb ...) conflict with thrb1's final tests: drop or hand-check.
  T12 (1e19a5f31 52ba14858 d0d5d5849 a961d74df) and T13 (f9c9a6da2 0c1ba37fc 52ddab255 3a837947d 2a522161e d2aa8ee60) are the same patches as in the mutex chain: take ONCE, from here or from mutex4.
  T14-T18, REST1 (is_thread/thread_statistics/..., set_thread, thread_setconcurrency: overlap with thra3 A4/A5/A25), T16 (thread_wait/thread_update: OVERLAP with thra3 A26/A27: drop the T16 code, keep thra3's) need a name-by-name check against PORT markers.
- th1-clean (74f44b05d): 1 '+' (UPSTREAM pl-thread.c pl-event.c engines and thread events [WIP]); not yet picked.
- mutex1/mutex3/mutex4: mutex1 ⊂ mutex3 ⊂ mutex4 (35/38/44 '+'); take only mutex4's. Its first 12 picks (T1-T7, QTS) are on main: DROP; T8-T11 = thrb1's replay: DROP;
  T12 (b29b696ef b535182b7 862966f7b 241a18ed0) and T13 (b77e1d449 38f1637ce 62a2ff774 d057ef92a e208474e5 b40d06a7f): TAKE (if not already taken from lane-thrk1);
  then MUTEX1 1fb6ec62e f64bfec61 7279d4e7e 6b9f2b017 7aeab913d, MUTEX3 bc18644c4 4d869b641 e4847e460, MUTEX4 0b93bf6f5 a9414646c f51c44523 69c537e78 fbcf96487 525972437.

## Resolutions made so far (conflicts)
- src/pl-trace.jl (THR-A7 pick d416152f9, THR-A9 e71d92a50): main already has `set_max_len` (Ref{Cint} form, CLAPROC2), port masks, portPrompt, prolog_skip_level, PL_predicates_from_trace:
  main's kept, the lane's duplicates dropped; the help text (`_help_trace_text`) now calls a new helper `_grow_width` over main's `set_max_len`;
  manifest row `(LK.set_max_len, Tuple{Int,String})` replaced by `LK._grow_width`. THR-A9 mutants (tools/mutants/THR-A9.py) may have olds on the dropped set_max_len/skip_level text: re-fit owed.
- src/pl-read.jl (THR-A11 3ba3f14a8): main has PL_toupper/tolower/totitle: main's kept, PL_is_* from the lane added.
- test/static_analysis_manifest.jl: duplicate rows removed (portPrompt, CpuCount, PL_toupper/tolower/totitle, destroy_thread_message_queue!); ONE row for unify_thread_status still to drop.
- src/pl-incl.jl (THR-B1 T8, T9): the two thread data models: thra3's PL_thread_info (tid::Int = OS id, task::Task, return_value, in_exit_hooks, joining_by ...) KEPT; thrb1's `tid::Task` field is NOT added:
  its code uses `info.task` instead. Added fields: PL_thread_info.goal, .module_ (after c_stack_low; the 13-arg constructor passes `nothing, 0` at the end) and thread_state.main_messages (last field; constructor arg `nothing` last).
  thrb1's 11-argument constructor was dropped (callers use the 13-argument one).
- src/pl-thread.jl (T8): thrb1's duplicate `destroy_thread_message_queue!` dropped (thra3 A25's is identical in effect); T8 table entry thread_create/3 added to PL_predicates_from_thread together with thra3's thread_wait/update;
  `info.tid = Threads.@spawn` -> `info.task = ...`. T9: thrb1's duplicate `unify_thread_status` dropped (thra3 A3's kept, has unify_engine_status).
- T9 pick STILL TO DO before `git add -A && GIT_EDITOR=true git cherry-pick --continue` (then reword with cont.py): in src/pl-thread.jl replace the four Task uses of `info.tid`:
  `info.joining_by != 0 || info.tid === nothing` -> `.task`, `pthread_join_interruptible(ld, info.tid::Task)` -> `info.task::Task`, `if cas_failed && info.tid !== nothing` -> `info.task`, `wait(info.tid::Task)` -> `wait(info.task::Task)`;
  drop the duplicate manifest row for LK.unify_thread_status (mdup.py shows it); PL_thread_self marker duplicates in pl-thread.jl are main's own (two forms), leave.
  Then pick the rest of thrb1 from efb2c17c5 on (list in scratchpad lb2.txt after fc2b7e91e): T9 test, T10, T11, b1-b17 tests, mutants (THR-T8..T11.py), pl-global.jl DIVERGES note; expect more `.tid`-as-Task uses and manifest dups.

## Struct fields added so far (daemon restart at gating)
PL_thread_info: goal, module_ (thra3's A3-A18 fields come with thra3: tid::Int, return_value, in_exit_hooks, joined_by_creator, joining_by, symbol, statistics, task, access_* (5), c_stack_low);
thread_state: debug_classes, ld_free_list, gc_id, gc_starting, gc_initialized, gc_requests, gc_mutex, gc_cond, mutexes, handles, gced_threads, thread_gc_running, gced_lock, thread_max, engines_finished, main_messages;
thra3 also adds wait-area structs (thread_dcell, thread_wait_area, thread_wait_channel) in pl-incl/pl-global (A26) and Definition.last_modified (A29). Full list still to be made from `git diff origin/main -- src/pl-incl.jl src/pl-global.jl` at the end.

## Owed
- finish the picks (see above), then: marker checks (each `# PORT:` directly followed by its definition, none stacked, each added marker once in src/), mutant files in tools/mutants (<=256 rows, ids unique, new != old, each old exactly once, `python3 -I tools/mutate_ci.py plan <file>` exit 0; re-fit moved rows),
  term scan of every added line (git diff origin/main..HEAD: the banned-word list; the withheld absence phrases), messages already reworded by drv.py.
- generated files: take main's, regeneration owed (docs/port_inventory.md, code graph, test/pkgtest_costs.tsv, test/unit_costs.tsv): not yet checked whether thra3's picks touched them (they may carry thra3's rows; check `git diff --stat origin/main` and reset those hunks to main's).
- boot-image: `_BI_KERNEL_MISSING_FOREIGN` keep main's value, measure at gating; the atom `zipper` (mutex4) shifts later atom indices by 1: re-measure the boot-image constants (list them from test/db/test_boot_image_swipl.jl at that point).
- D-1447 (j) hazards: `lock_children` and `idg_set_*` now take `ld` first (git grep callers in src/ and test/), allocgap2's `outOfCore` stays, ONE `xos_access_state`: not yet checked.
- gate list (order): fmt; check incl. Pkg.test-way; each new/altered test file on all three term types; test_type_discipline; tools/pkgtest_way.sh one file at a time; push mutants/<LIST> at the WIP SHA; then gate/ + mutants/ at the same SHA; lk_gate_evidence.sh.
- names count of the branch vs STACKPLAN's 259: not yet counted.
- commit this handoff on the branch AFTER the cherry-pick in progress is finished (it is untracked now).
