# THR-K1c (engines replay onto wip/integ-4 5323c781, continued) -- CHAIN COMPLETE, 47 of 47 picks

## OPENING
- TIP = (see the last line of this section; the file is committed as evidence/THR-K1/thr_k1_c.md in ~/code/lk-thrk1, branch wip/thr-k1). Nothing run in Julia, nothing pushed, no daemon held.
- Picks done: 47 of 47 (34 before this step + the 13 here). Not stopped. Conflicts: 2f84658e (resolved by the decided policy) and bfce01e3 (tools/mutants/BOOTPRED3.py, the pick's side).
- Owed extras done: (a) the test row + mutants NT1-NT3; (c) `python3 -I tools/test_mutate_ci.py` passes (25 tests OK); (b) pubscan below.
- Julia steps owed (all unrun): warm.sh fmt; warm.sh check (a struct change restarts the warm daemon by itself); per-file x3 of
  test_event_threads_off_swipl.jl, test_bootpred3_swipl.jl, test_engines_swipl.jl (incl. the new testset "engine_create/3 with the thread system off"), test_engine_yield_swipl.jl,
  test_thread_local_off_swipl.jl, test_qlf_swipl.jl, test_r2_status.jl, test_boot_image_swipl.jl, test_gd_template.jl; test/test_type_discipline.jl; test_engines.pl through the
  upstream harness; static analysis/AllocCheck on the engine paths; mutants TH1E (now incl. NT1-NT3), TH1V, GCSTUB1, TH1A, BOOTPRED3, LB4B2 with TARGETS every file above; regenerate docs
  (warm.sh inventory: port_inventory.md, architecture.md; f929e58f's replay is an EMPTY commit, integ-4's side whole); a Pkg.test-way run of each changed test file.
- DERIVED, unmeasured (MEASURE at the first run): `_BI_KERNEL_MISSING_FOREIGN` = 143 (155 - 12; test/db/test_boot_image_swipl.jl), r2 floor = 110 (118 - 8 - 1 + 1; test/test_r2_status.jl).
  `_create_engine` now returns Union{Nothing, PL_local_data{T}}: the check (JET/manifest row `LK._create_engine`) may want the return type of the row adjusted.
- Daemons: none held by this step; "a daemon is free" is not claimed (lanes.conf is the dispatcher's).

## PICKS OF THIS STEP (new <- old)
a8b25b94<-2f84658e (conflicts, below); c0fae7d1<-951acbd0; e2362108<-e8bc4bb8; e25d6496<-83a12509; 849035ee<-f929e58f (EMPTY: generated docs, integ-4's side whole);
0ba1c3b5<-ee715193; ac7176a2<-bfce01e3 (conflict: tools/mutants/BOOTPRED3.py, the thread_self/1 anchors: the pick's side, it names
`unify_thread_id(_query_gd(ld), ld, self, ld.thread_info)` as src/pl-thread.jl:305 has it; LB4B2.py and TH1E.py merged clean); 6a4f4a13<-3cf18a05; 19c178c4<-8228d39c;
1928bb5b<-032d1515; 51fee7b2<-0bf078b1; 414b89d6<-f2799131; 34083b6b<-607b88db. Then 06fe2992: TEST engine_create/3 with the thread system off + TH1E NT1-NT3.
The evidence commit of the previous step, 75ea0413, was committed first.

## 2f84658e (the stop of THR-K1b), resolved
src/gd_template.jl: `GD_COPY_RESET = (paths_CWDdir="", statistics_errors=0, statistics_warnings=0)` (no `thread` entry: `thread=:main_thread`, `_copy_main_thread`, the pick's code), both comment
paragraphs kept (the generator's `:reset` arm reads literals of GD_COPY_RESET; the `:main_thread` arm calls `_copy_main_thread`). test/test_r2_status.jl: floor 118 -> 110, DERIVED comment block.
test/db/test_boot_image_swipl.jl: integ-4's history kept, the pick's paragraph added (DERIVED), constant 143. The permission layer did not refuse the edit this time.

## THE OWED ROW AND MUTANTS
test/core_lang/test_engines_swipl.jl: const `_EN_NOTHR_PRELUDE` and the testset "engine_create/3 with the thread system off (white-box, read from the C)": two rounds (gd.thread_enabled = false;
gd.halt_cleaning = CLN_PROLOG): `ck_nothr` catches error(resource_error(memory), _); no engine made (engines_created == 0, one handle, no exception left). The loaded GD's start state
(thread_enabled true, CLN_NORMAL) is asserted first. Hand-written expectation (the oracle's threads are on; comment says why).
tools/mutants/TH1E.py: NT1 (gd.thread_enabled test dropped), NT2 (halt_cleaning test dropped), NT3 (no raise: `return FFALSE`); each `old` occurs once. TARGETS of the list now = engines test +
test/db/test_gd_template.jl (the pick's TM6 named the template test, test_mutate_ci refused the list at the tip: a fault of the replayed source too); the other rows use `ENG` (engines test alone).
NOTE for the dispatcher (D-0238): test/core_lang/test_engine_yield_swipl.jl also creates engines; the list's header claims the engines test is the only caller, I left NT1-NT3 on the engines test
(they mutate the refusal arm only the new testset reaches), but a stricter reading adds the yield file to NT rows.

## PUBSCAN 5323c781..tip (every commit, added lines + messages)
- withheld ids: 0.
- D-0164 term filter over the WHOLE HISTORY of wip/thr-k1: 8 hits. 4 are benign atoms (the action atom of the gs04 row in 71373538 and of its mutant GCSTUB1-C2, which fd43ec20
  later changed to a neutral atom; an event name in a list of 6d6cfea9); the other 4 were lines of the two evidence files that describe this very scan.
- upstream-failure wording: 8 lines in wip/thr-k1 (4d072536 x2, 54d63e04 x2, a64c6ade, d0e0e58d x2, and one evidence line): the two of 4d072536 describe the end of the pin build
  on two engine shapes, the others the wait on the engine's mutex when a running engine is resumed.
- THR-K1-CLEAN: wip/thr-k1 is NOT rewritten. The copy wip/thr-k1-clean (a new branch name) rewords each of these lines at its source commit (the end of the pin build is
  "ends with an invalid memory access", the mutex wait is "blocks"), rewords the evidence lines, and keeps every other commit message.

## STATE
All 47 picks, tree clean, no marker files touched, hooks never bypassed (two hook blocks met: edit-and-commit in one call, a truncated file list; both fixed by splitting/not truncating).
Manifest duplicates: tools script over test/static_analysis_manifest.jl = 4246 rows, 0 duplicates. No conflict markers left (git grep over src, test, tools, docs).
