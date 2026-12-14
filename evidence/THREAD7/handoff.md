# THREAD7 handoff (step done; edit-only: no Julia, no daemon, nothing pushed, lanes.conf and the channel untouched)

Worktree /home/shivaji1012/code/lk-lane-s02, branch wip/s02-thread. Start 203644368. Daemon free: not known to this agent.
Tools (python3 -I, in the repo): evidence/THREAD2/tools/mutcheck.py (rows, ids, old once), evidence/THREAD7/tools/endscan.py (block ends),
evidence/THREAD7/tools/portcheck.py (PORT marker followed by its definition, names added once). `python3 -I tools/mutate_ci.py plan <file>`.

## Commits (after 203644368)
- 81b032687 THR-T9 and THRA26 rows re-fit (T9-M8, T9-M10, A26-M150): plan exit 0, mutcheck OK.
- 6c9779827 TARGETS re-check (D-0238), 16 files: a block at the end of each file adds, per row group, the test files that call the mutated function.
- 54a6711c3 destroy_thread_message_queue! in src/pl-thread.jl was split by a 60-line block (the THR-T8 comment and set_thread_completion sat
  inside its while loop; its try/finally and tail came after them). The block moved behind the function's end; nothing else altered.
- b985da5d0 manifest row (LK.is_alive, Tuple{Int}) was added twice (A3 `true`, T10 `false`): the T10 copy removed. If `check` reports an
  allocation-flag complaint on is_alive, the flag is the one to look at.
- (this handoff and evidence/THREAD7/struct_fields_added.txt: the commit after b985da5d0)

## Step results
1. Three rows re-fit; plan exit 0 for THR-T9 and THRA26 (and for all 24 changed mutant files).
2. TARGETS: files extended: THR-A3 (31 rows), A17 (2), A18 (21), A19 (1), A20 (20), A22 (33), T8 (7), T9 (2), T11 (2), T15 (16), T18 (4), THRA23 (6),
   THRA24 (4), THRA26 (41), MUTEX1 (15), MUTEX4 (1). Extra test files named at the end of each (e.g. A3: rest1, t12, t13, t14, a15, a17-a19, t10,
   thra24, t9; A20/A22 read each other's file; T11/T18 add test/foreign/test_query.jl; THRA24 alloc_thread: 9 thread tests; MUTEX1: test_mutex3/4).
   Checked without change (no direct caller outside the list, or only a testset title or comment): A15, T10, THRA24 destroy_interactor, MUTEX3.
   Left on purpose (functions every test uses; the mutated branch is tested by the file's own tests): setupProlog (MUTEX3/4), compileClause and
   assert_term (T15), the PL_thread_info constructor (A15/A17/A18), PL_blob_t two-argument constructor calls (MUTEX1).
3. Source scan (endscan.py, 22 changed src files): found the destroy_thread_message_queue! split (fixed); after it no finding. The scanner also
   reports the older pl_thread_update2_va defect on the file of 203644368~1, so it detects that kind.
4. (a) MARKERS: 306 `# PORT:` lines added over origin/main (298 distinct (C file, name) pairs incl. 10 names carrying two markers, below).
   Against STACKPLAN S02 = 259 (pl-thread.c 182, pl-mutex.c 30, pl-trace.c 19, pl-srcfile.c 11, pl-read.c 9, pl-wam.c 6, pl-event.c 1, pl-zip.c 1;
   the plan holds counts, not names; the names are the GAPS7 WRITTEN-ON-BRANCH rows of those C files, lk-lane-prof1 evidence/GAPS7/real_gaps7.tsv):
   on this branch 237 of the GAPS7 names of those files (thread 169 of 182, mutex 27 of 30, trace 19 of 19, read 9 of 9, srcfile 7 of 11, wam 5 of 6,
   zip 1 of 1, event 0 of 1), 238 with `$sig_unblock` (marked here as `sig_unblock`). 21 names without a marker, taken from the lane diffs
   (wip/thra3, thrb1, lane-thrk1, th1-clean, mutex1/3/4 against their merge bases) and not on main either:
   - pl-event.c: register_event_function (th1-clean)
   - pl-mutex.c: unalloc_mutex_symbol (the MutexFreeHook method carries the text, no PORT line), free_mstate, mutex_create (the C names of the two
     mutex_create1/2 markers; name only in GAPS7)
   - pl-thread.c: PL_thread_at_exit, `$engine_create` (th1-clean marker `engine_create`), engine_destroy, engine_fetch, engine_next, engine_post,
     interactor_post_answer, interactor_post_answer_nolock, sizeof_thread, thread_size_property (all th1-clean: the six th1-clean names with no
     test, plus the engine group); GAPS7 also lists `_syscall0`, `dummy_handler`, `halt_grace_time`, `sizeof_local_definitions` for pl-thread.c
     (two of the 13 pl-thread.c shortfall may be among them: no lane diff names them)
   - pl-wam.c: PL_yielded (th1-clean)
   - pl-srcfile.c: 4 names, not identifiable from the S02 lanes (the 10 GAPS7 candidates: $clause_from_source, $flush_predicate,
     $flushed_predicate, $set_source_files, $unload_file, delAllModulesSourceFile__unlocked, delModuleSourceFile, flush_predicate,
     flush_procedure, unloadFile; this branch has 7 of the 17 GAPS7 rows of the file)
   Lane markers on neither branch nor main that are not GAPS7 names (header constants, not counted in 259): pl-incl.h CALL_PORT .. UNIFY_PORT,
   PORT_MASK (thra3), pl-thread.h TWF_DB/TWF_MODULE/TWF_PREDICATE (thrk1), pl-thread.c gc_clear/gc_stop/gc_wait (th1-clean).
   (b) every added marker is followed by a definition (after comments and docstring); the 10 the script lists are one-line definitions with a
   return type, a const or a renamed helper: free_qstate, new_wait_area, close_signals, getProcDefinition, system_thread_id, PL_is_id_start,
   PL_is_id_continue are plain; `is_pointer_like` is defined as `_thread_is_pointer_like`; `helpTrace` and `helpInterrupt` are the consts
   `_TRACE_COMMANDS` and `_HELP_INTERRUPT_TEXT` (a marker with no `as X`: left, a naming matter for the next gate reading).
   Names with two markers (different `as`, i.e. the internal function and the predicate wrapper): mutex_create1, mutex_create2, mutex_lock,
   mutex_trylock, mutex_unlock, mutex_unlock_all, mutex_destroy (pl-mutex.c), get_prop_def, mutex_statistics (pl-thread.c),
   prolog_choice_attribute (pl-trace.c). Not a double definition.
   (c) no function (identical typed signature, one-line and multi-line heads), struct, const, abstract type or macro defined twice in src/: 0.
   (d) manifest: 5092 rows, 307 added over main; one (function, Tuple) pair twice (is_alive): fixed in b985da5d0; none left.
   (e) term scan over 20 943 added lines (evidence/ excluded) and 155 commit messages of origin/main..HEAD, for the D-0164 terms and the brief's
   extra words and phrases (the list is in the THREAD7 brief; not repeated here). Added lines: the D-0164 terms other than the upstream-identifier
   one: 0 lines each; the extra words other than the h-a-n-g stem and two of the phrases: 0 each; the upstream-identifier word 62 lines, all identifiers
   (PL_ and `$` names, the builtin of the same name); the word starting with the h-a-n-g stem (word boundary) 11 lines, all comments (mutant-file notes in
   the lists, one test comment on the reference answer); the first phrase of the brief's list 8 lines (DIVERGES comments of src/pl-thread.jl and
   two test comments); the last phrase 1 line (src/pl-thread.jl); the zero-hit phrase 0 lines. Messages: the upstream-identifier word 1 (an older
   message quoting the removed word) and the zero-hit phrase once (54a6711c3, my own message of this step), the rest 0. History is not
   rewritten (brief); to find the lines: `git diff origin/main HEAD -U0 -- . ':!evidence'` and grep for each word.
   These lines are for the term pass before the gate push (reword the comments in an edit commit; the one message stays unless the dispatcher says).
   (f) evidence/THREAD7/struct_fields_added.txt (24 entries, derived by script).
5. No new tests or functions written. Functions written in this step (b): none. The six th1-clean names stay untested and owed:
   pl_is_engine1_va, make_engine_options / YIELD_ENGINE_YIELD, thread_symbol, PL_get_thread_id_ex, PL_can_yield, and `engine_create`/`$engine_create`
   (the test file test/core_lang/test_thr_th1_names.jl and a 6-12 row mutant file are owed, expected values only from swipl-devel).

## Mutant row totals (mutcheck OK and plan exit 0 for each of the 24 files; 1243 rows)
LB2c 80, MUTEX1 63, MUTEX3 7, MUTEX4 13, THR-A11 60, A15 47, A17 46, A18 80, A19 53, A20 61, A22 45, A3 90, A7 62, A9 122, THR-REST1 45,
THR-T10 11, T11 6, T15 24, T18 4, T8 18, T9 15, THRA23 63, THRA24 61, THRA26 167. Rows retired earlier with their reasons: see THREAD6.

## Failures still open
- Nothing run: no fmt, no check, no test file, no Pkg.test-way run. `warm.sh fmt` may rewrap lines that mutant rows quote (re-fit then).
- The 21 names above have no marker (the th1-clean group is the largest); the S02 stack stays below 259 until they are written or the plan is revised.
- The rows of THREAD7 step 2 name whole test files: the baseline of each mutant file now runs those files too (CI time).
- The mutant file for THR-T12/T13/T14 does not exist on the branch (THREAD6 note); no QTS file.

## Gate list owed (nothing run)
fmt (`warm.sh fmt`); `check` incl. the Pkg.test-way run; each new or changed test file on all three term types (test_thr_a7_class_a_swipl.jl,
test_thr_t12..t15, thr_rest1, test_mutex1/3/4, test_clause_ref_swipl.jl, plus the lists of THREAD2..THREAD5; test_thr_th1_names.jl when written);
test/test_type_discipline.jl; `tools/pkgtest_way.sh <file>` ONE at a time (~3 GB) for each changed test file; regenerate docs/port_inventory.md,
docs/r2_owners.tsv and test/*costs.tsv; measure `_BI_KERNEL_MISSING_FOREIGN` (test/db/test_boot_image_swipl.jl, 132 now; moves with the 9 names of
PL_predicates_from_thread); push `mutants/<STEP>` at the WIP SHA once the lists and TARGETS exist, branch-gate, the D-0164 term grep (the lines
named in (e)), then `gate/<step>` and `mutants/<STEP>` at the SAME SHA.
