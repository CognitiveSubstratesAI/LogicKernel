# THR-A24: interactor helpers as engines, resizeThreadMax, attachConsole (edit-only, nothing run) - CODE WRITTEN, COMMIT BLOCKED BY A HOOK

Worktree ~/code/lk-lane-thra3, branch wip/thra3, base cc1d1ebfc (THR-A23). No Julia, no push, no daemon used (none to report).
THE CODE IS IN THE WORKING TREE, UNCOMMITTED (3 files: src/pl-incl.jl, src/pl-thread.jl, test/static_analysis_manifest.jl); this DOC commit holds only this file.

## The hook block (quoted, brief rule: stop)
`git commit` of the code, hook `require-verified-absence-before-commit.sh` (via pre-bash.sh):
  "BLOCKED: this commit ASSERTS AN ABSENCE that was not recorded as verified."  Matched haystack lines 30 and 32.
Those lines are two phrases in the new DIVERGES block of src/pl-thread.jl (the words that say which upstream functions the block leaves out, and
that two of them are not compiled on Linux). The hook wants per-subject files workflows/absence_verified/{gcmain,pl_thread_info,alias,dummy_handler,
reinit_threads_after_fork,thread_handle} in the dispatcher's workspace repo, or `# allow-absence-claim:`. Neither done (outside the lane, and
the brief says do not work around). The claims are about upstream's C file and are verified by the census below; the dispatcher can record them
and commit the three files (`git add src/pl-incl.jl src/pl-thread.jl test/static_analysis_manifest.jl`), message drafted below.

## Census (by what the C does; pin 18168e62; one `git grep -E 'PORT: pl-thread.c (names)'` per ref over 88 thread/engine/measure wip refs + wip/thra3)
- The brief's `create_interactor` is no upstream function: the interactor code is get_interactor, destroy_interactor, done_interactor, copy_debug_mode,
  activate_interactor, suspend_interactor, interactor_post_answer(_nolock), `$engine_create`, engine_destroy, and PL_create_engine/PL_destroy_engine.
- On NO ref: resizeThreadMax, activate_interactor, suspend_interactor, PL_destroy_engine, attachConsole, GCmain (+ Windows, dummy_handler,
  reinit_threads_after_fork, procps cache, Sync*CPU, deleteMutexes).
- Marked on wip/thr-q1, wip/threads-j1 and the measure lines (their own thread_handle / engine core): get_interactor, destroy_interactor, done_interactor,
  copy_debug_mode, PL_create_engine, interactor_post_answer(_nolock), the engine PRED_IMPLs. THIS line has its own thread_handle (THR-A23) and its own
  task-local engine slot (THR-T3), so these are coded here over that representation: a NAME CLASH at merge (as A23's thread_handle), the dispatcher decides.
- LEFT OUT, with reason: `$engine_create`/engine_destroy/engine_next/engine_post/engine_yield/interactor_post_answer* (PRED_IMPLs, all on thr-q1 and
  need PL_open_query + the yield path and the predicate table); GCmain (runs Prolog `'$gc'/0` in a new thread); dummy_handler (needs !HAVE_SEM_TIMEDWAIT);
  reinit_threads_after_fork (O_ATFORK is "not yet default"); procps entries + SyncUserCPU/SyncSystemCPU (PTHREAD_CPUCLOCKS is set on Linux, cmake/Config.cmake:433);
  deleteMutexes, W32initMutexes, DllMain, win_thread_initialize, get/close_windows_thread, PL_w32thread_raise (Windows).
- The census yields 10 functions, not the 10-15 asked: the rest of the group is on other refs (above) or dead on a Linux build.

## What is written (uncommitted)
src/pl-incl.jl: `thread_state` gains `thread_max::Int` (ctor 4) and `engines_finished::Int` (ctor 0). A struct change: restarts the warm daemon when run.
src/pl-thread.jl: `initPrologThreads!` sets `ts.thread_max = 4`; `alloc_thread` calls `resizeThreadMax!(gd)` when `i == ts.thread_max` (before the peak update).
Section "THR-A24" before `PL_predicates_from_thread` (10 PORT functions + 4 ORIGINAL helpers):
- resizeThreadMax! (doubles the count only; `infos` stays a push!-grown Vector: tests assert `length(ts.infos)`)
- get_interactor(gd, ld, t, warn) -> handle|nothing (alias -> id via thread_table -> `_symbol_of_tid`: record's `info.symbol`, else a scan of `gd.thread.handles`
  by `engine_id` for an ended engine)
- activate_interactor(th) -> ld; suspend_interactor(me, th) -> me
- PL_create_engine(ldmain, attr=nothing) -> ld|nothing; PL_destroy_engine(e) -> Bool
- destroy_interactor!(gd, th, gc, unlock); done_interactor!(gd, th); copy_debug_mode!(to, from); attachConsole(gd, ld)
- ORIGINAL helpers: `_handle_engine`, `_symbol_of_tid`, `_unalias_handle!` (unalias_thread over the handle).
test/static_analysis_manifest.jl: 15 rows after the THR-A23 rows.
DIVERGES (2) of the block: this line's `free_thread_info` does not know the handle (no `th->info = NULL`), so done_interactor!/destroy_interactor!
copy `info.alias` to `th.alias` and clear `th.info` themselves. A later piece may move that into free_thread_info.

## Commit message drafted (needs the absence files or the dispatcher's route)
ADDED: THR-A24 - interactor helpers as engines, resizeThreadMax, attachConsole (pl-thread.c), 15 manifest rows
(5-10 lines: functions listed above; engine functions over the task-local slot, not the wip/thr-q1 core; struct change thread_max, engines_finished;
no Julia run) + `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`.

## NOT written (next piece)
test/core_lang/test_thra24_swipl.jl (header `# TERM TYPES PER CHUNK: REFERENCE ...`), tools/mutants/THRA24.py, cost rows (test/pkgtest_costs.tsv, test/unit_costs.tsv).
Test ideas (expected values from the C, no swipl row can read these):
- resizeThreadMax!: thread_max 4 after initPrologThreads!; alloc_thread of ids 2,3 leaves 4, id 4 doubles to 8; 7 more ids -> 16.
- PL_create_engine(ldmain): returns a new ld, status RUNNING, the calling task's slot is back to its old engine (or nothing), `has_tid` of the new one false;
  with `PL_thread_attr` alias; `gd.thread_enabled=false` -> nothing.
- PL_destroy_engine(e): e current -> same as PL_thread_destroy_engine (record freed, slot nothing); e not current -> task's engine restored; INUSE engine -> false.
- activate_interactor/suspend_interactor: slot is the engine / `me`, `has_tid` true / false.
- get_interactor: type_error(engine, 1) for a non-atom; existence_error for an unknown text atom; a handle with TH_IS_INTERACTOR and info -> returns it by blob and by
  alias; handle with DONE and info nothing -> returns it (alias path through the handles scan); handle without TH_IS_INTERACTOR -> type_error(engine, blob);
  warn=false raises nothing.
- destroy_interactor!/done_interactor!: engines_finished +1, th.info nothing, alias gone from thread_table, flags NOMORE|DONE cleared (destroy) / DONE set (done),
  mutex nothing, unlock=true unlocks a lock the test took.
- copy_debug_mode!: debugging/tracing equal after; attachConsole: needs user:attach_console/0 defined (a foreign predicate) or a database where the call raises: check how the unknown-procedure case answers before pinning.

## Risk spots (nothing was run)
(a) `PL_set_engine(nothing)` in PL_create_engine returns `(code, old)`; `old` may be the main thread's engine whose record has `thread_data === nothing` (the main record holds no local data): re-attach through `PL_set_engine(current)` is then `INUSE`-free only if `detach_engine!` cleared `has_tid`.
(b) `PL_destroy_engine(info.thread_data)` in destroy_interactor!: `thread_data` is `Union{Nothing,PL_local_data{T}}`; the static call-site is fine, the dynamic type of the param is a wide Union (static-analysis row has LD only).
(c) `_symbol_of_tid` scans `gd.thread.handles` (`h isa thread_handle{T}`); an engine id is never reused so the scan is unambiguous.
(d) `Base.unlock(mutex)` in destroy_interactor!: throws when the caller did not take the lock (upstream's `unlock` flag means the caller did).
(e) `lookupProcedure(mk_sym(T,:attach_console), 0, MODULE_user(gd))` and `PL_call_predicate(..., 0)` with h0 = 0 as in thr-q1's thread_init_goals!.
(f) merge: thr-q1/threads-j1 define get_interactor, copy_debug_mode, destroy_interactor!, done_interactor!, PL_create_engine as other methods/names; name clash decided by the dispatcher.

## Gate order owed
fmt; check (Pkg.test-way); test_thra24_swipl.jl x3 term types (+ test_thr_a18/a22/a23 files: struct change, alloc_thread edit, A18 asserts `length(ts.infos)`);
test_type_discipline.jl; pkgtest_way on the new file; mutants/THRA24 push at the WIP SHA; branch-gate; D-0164 term grep; gate + mutants at the same SHA.
Daemon: none used, none held.
