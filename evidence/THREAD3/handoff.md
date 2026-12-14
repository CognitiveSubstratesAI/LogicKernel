# THREAD3 handoff (PARTIAL: stopped at the context cap after step 1 of the brief)

Worktree /home/shivaji1012/code/lk-lane-s02, branch wip/s02-thread. Start c2cbcb8c8 (94 over main 202366c80). Scratch scripts: the THREAD2 tools
(evidence/THREAD2/tools; drv.py/cont.py import from the scratch copy keep/THREAD2/tools, res.py resolves hunks `FILE h|t|b ...`).

## Step 1, lane-thrk1: DONE as far as picks (new SHAs in order)
- T12 taken: 1e19a5f31 -> d1e2c119b (conflict src/pl-incl.jl: HEAD's thread_state kept, the mutex fields added after main_messages; MutexFreeHook and
  MutexTable made parametrised {T} as main's QueueFreeHook/QueueTable are; src/pl-mutex.jl callers adapted: initMutexes(gd::PL_global_data{T}),
  MutexFreeHook{T}(..), ::MutexTable{T}, try_really_destroy_mutex with {T}), 52ba14858, d0d5d5849, a961d74df (conflict test/pkgtest_costs.tsv: both rows).
- T13 taken: f9c9a6da2 (conflict src/pl-thread.jl: the registration table keeps HEAD plus the mutex_statistics row; the lane's duplicate
  pl_mutex_statistics0_va DROPPED, thra3's definition kept), 0c1ba37fc 52ddab255 3a837947d 2a522161e d2aa8ee60; fix 1b279d587 (manifest row listed twice).
- T14 taken (5): first commit conflicts in pl-global.jl (ld fields thread_waiting_for then thread_local_definitions), pl-incl.jl (definition fields
  last_modified then local_; constructor `gen_t(0), nothing`), pl-proc.jl (both function groups).
- T15 taken (4), clean. T17 taken: 7b4b251a5 (PORT-D1: endReconsult etc., 9 new names, clean). T18 taken: e3d3c511a (no new name: the P_THREAD_LOCAL
  arm of S_VIRGIN in src/pl-wam.jl, 6 lines, needs T14's getLocalProcDefinition; taken because the lane's tests narrow _TLO_VM_PENDING; dispatcher may drop).
- REST1: taken by hand ONLY thread_statistics/3 (the one name thra3 lacks) + pl_statistics_ld(ld, sld, k, v) + helper _main_ld_refused (it throws a
  NotPortedError, an identifier; report) + registration row + manifest rows + a reduced test file test_thr_rest1_class_a_swipl.jl (r01, r03) = 739d41048.
  NOT taken (names defined by thra3, left UNREGISTERED there): is_thread, set_thread, $debug_thread_class, debug_reset_from_class, thread_setconcurrency,
  thread_affinity, $thread_sigwait, and thra3's `$thread_local_clause_count/size` are NotPortedError stubs that the lane's real versions (b917 piece 1,
  need T14: getProcDefinitionForThread now exists) would replace. DECISION OWED: register those nine in PL_predicates_from_thread and swap in the lane's
  two real $thread_local_* bodies (as THREAD2 did for $sig_unblock); the lane's full test file is b917ae6a3 (469 lines, r01-r09), mutants e9488b8fc.
- SUP1 NOT taken (80c2f7c84 323514f21): no new names; it replaces def.codes/crefs by one `sv` record in main's definition and closure structs (conflicts: pl-incl.jl,
  pl-wrap.jl, docs/architecture.md, 1 hunk each; 11 files). 323514f21 fixes an end in lane code. Design decision owed.
- Fix 93c8a4394: T12/T13/T14 tests read info.task::Task (was info.tid::Task).
- Dropped as the handoff says: T1-T7, QTS, T8-T11 + their first-run fixes, T16 (and ed95cff87 whose test file test_thr_t16 is not on the branch), DOC commits.
- NOT yet applied (owed, new agent): the format/fix commits of the lane whose files exist: 8f8338626 1c03605d8 (T14DIAG edits of test_thr_t14), c1e1d2d40 (owned_methods sort key),
  b2d53f601 (Blue format of THR-T17 manifest rows: check the rows), a91053a4a, b4c6aa68b, 5d2ef1d0b d8534a4a7 48371de4b d08f3b83c ddc6178c9 346b206b2 718029547 6b1d91bf7 f4fe5cd88
  (most belong to dropped T16/T8-T11: apply only where the touched lines exist). 1cefc24de/8f011a534 are regenerations: take main's, regenerate at gating, and drop the stale
  reconsult owner row in docs/r2_owners.tsv by hand (THR-T17 removed the refusal).

## Steps 2-6 NOT DONE (owed to the next agent)
2. mutex lanes (mutex4: MUTEX1 1fb6ec62e f64bfec61 7279d4e7e 6b9f2b017 7aeab913d, MUTEX3 bc18644c4 4d869b641 e4847e460, MUTEX4 0b93bf6f5 a9414646c f51c44523 69c537e78 fbcf96487 525972437),
   C-order ranks, the zipper atom shift in test/db/test_boot_image_swipl.jl (list the atom-count constants, do not guess).
3. th1-clean names (git show 74f44b05d, `# PORT:` lines): not listed yet.
4. Mutant re-fit (mutcheck_wip.txt 45 rows; new files THR-T12..T15, T17? none, T18 (4 rows), THR-REST1 not taken as a file): not done; THR-T12..T15 mutant files came in with
   the picks and have NOT been checked with `python3 -I tools/mutate_ci.py plan`. Some rows of them may target the dropped pl_mutex_statistics0_va copy of T13 (old x0): delete with reason.
5. Checks (markers vs 259, term scan, D-1447 (j), xos_access_state): not done. Known: dupall scan shows only pre-existing duplicate markers; mdup shows none.
6. Struct fields added this step: thread_state.mutex_table, mutex_refs (+ types AbstractUserMutex, MutexFreeHook{T}, MutexTable{T}); Definition.local_; PL_local_data.thread_local_definitions;
   new structs of T14 (local_definitions, definition_chain, ...): compare struct_fields_added.txt. Daemon restart at gating.
