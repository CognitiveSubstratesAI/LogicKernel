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

## THR-A24T (cap hit at ~150k): NOTHING of test_thra24_swipl.jl / THRA24.py WRITTEN; the design below is read from the code (nothing run)
Next agent: write test/core_lang/test_thra24_swipl.jl (header `# TERM TYPES PER CHUNK: REFERENCE ...`, helpers `_gd_ld`, `_clean(f)` that sets `LK.TLD_set_LD(nothing)` before and after as test_thr_t3_class_a_swipl.jl does, `_formal(ld)` as test_thr_t4_class_a_swipl.jl:48 (uses `lk_answer`), A23's test file for the style) and tools/mutants/THRA24.py (TARGETS = [test_thra24 test]; for the `alloc_thread`/`initPrologThreads!` rows also test_thr_a17, a18, t3). Facts read (all from the source):
- thread_max: `_gd_ld()` -> 4; alloc ids 2,3 leave 4; id 4 doubles to 8; ids 5-7 leave 8; id 8 -> 16; id 16 -> 32; `resizeThreadMax!(gd)` returns nothing and doubles (4 -> 8 -> 16); `length(ts.infos) == id` stays.
- PL_create_engine(ld[, PL_thread_attr(alias="eng")]) inside `_clean`: slot nothing -> new ld e, `e.thread_info.pl_tid == 2`, status RUNNING, open_count 1, `has_tid` false, slot nothing after, `gd.thread.infos[2] === e.thread_info`; a second one is id 3; with `LK.TLD_set_LD(ld)` first: PL_set_engine(nothing) detaches ld (main record has_tid false), attach, then `PL_set_engine(ld)` restores: `GLOBAL_LD() === ld`, `infos[1].has_tid` true, e.has_tid false; alias: `info.alias` key == key(:eng) and `thread_table[key] == 2`; `gd.thread_enabled=false` -> nothing and `length(gd.thread.infos) == 1`; `gd.halt_cleaning = LK.CLN_PROLOG` -> nothing.
- PL_destroy_engine(e): e not current (slot nothing) -> true, `info.status == PL_THREAD_UNUSED`, `infos[2] === nothing`, slot nothing; with a current engine c the slot is back to c afterwards (`GLOBAL_LD() === c`); e current -> same as PL_thread_destroy_engine; `PL_destroy_engine(nothing)` -> false; `PL_destroy_engine(ld)` (main, has_tid true: INUSE) -> false, slot unchanged.
- An interactor engine for the rest: `e = PL_create_engine(ld, attr)`, `info = e.thread_info; info.is_engine = true` BEFORE `h = create_thread_handle(gd, info)` (then `h.interactor_mutex` is a ReentrantLock and free_thread_info does not unalias), `h.flags |= TH_IS_INTERACTOR`.
- activate_interactor(h) -> e, slot e, `info.has_tid` true, `info.tid == LK._os_gettid()`; suspend_interactor(me, h): `me = nothing` -> slot nothing, has_tid false, returns nothing; `me = ld` -> slot ld; `h.info = nothing` -> only the slot is set.
- get_interactor(gd, ld, t, warn) with `t = PL_new_term_ref(ld); PL_put_atom(ld, t, h.symbol)`: returns h; by alias (`_ref_atom` of the alias, handle exists -> `_symbol_of_tid` -> blob) returns h; alias of an engine without a handle, `main`: `type_error(engine, _)`; integer term: type_error (`_formal` -> ["type_error","engine","<other>"]); unknown atom: ["existence_error","engine","nosuch"]; blob of a handle without TH_IS_INTERACTOR: type_error (compare only the first two elements); interactor blob with `h.info = nothing` and no NOMORE/DONE: existence_error; with NOMORE or DONE: returns h (and by alias through the `gd.thread.handles` scan by engine_id once `infos[tid]` is nothing); warn=false: nothing and `PL_exception(ld,0) == 0` in every error case.
- done_interactor!(gd, h): needs `activate_interactor(h)` first (slot == info.thread_data, open_count 1): after it flags has DONE, `h.alias == info.alias` copied, `h.info === nothing`, `gd.thread.engines_finished == 1`, `infos[tid] === nothing`, slot nothing, status UNUSED.
- destroy_interactor!(gd, h, gc, unlock) (interactor_query 0 only; the query path stays owed): with an engine: engines_finished +1, `h.info === nothing`, alias removed from `thread_table` and `h.alias === nothing`, flags NOMORE|DONE cleared (the TH_IS_INTERACTOR bit stays), package nothing (set a `LK.record{_P}(1, 0, UInt8[], _P[])` first), `h.interactor_mutex === nothing`; `unlock=true` after `lock(mx)` leaves `!islocked(mx)`, `unlock=false` leaves it locked (unlock it by hand); after done_interactor! then destroy_interactor!: engines_finished stays 1, DONE cleared, alias unaliased.
- copy_debug_mode!(to, from) (redirect `LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, IOBuffer())` first: debugmode/tracemode print through printMessage on a bare database, UNVERIFIED that it does not throw): (F,F)<-(T,F) gives (T,F); <-(T,T) gives (T,T); (T,T)<-(F,F) gives (F,F); `from` untouched. Do NOT pin skiplevel or messages.
- attachConsole(gd, ld) on a database with no `user:attach_console/0`: pin only `=== false` and that `lookupProcedure` made the procedure; the defined-procedure case stays owed (needs a loaded predicate).
Mutant rows for the above: resizeThreadMax! (`* 2` -> `+ 2`; no assignment), alloc_thread (`i == ts.thread_max` -> `i != `; call dropped), initPrologThreads! (`thread_max = 4` -> 8), get_interactor (each branch string/flag test), activate/suspend (TLD_set_LD dropped; set_system_thread_id dropped; detach_engine! dropped), PL_create_engine (`>= 0` -> `> 0`; `PL_set_engine(current)` dropped), PL_destroy_engine (`PL_set_engine(current)` dropped; `rc` constant), destroy_interactor!/done_interactor! (engines_finished dropped; th.info = nothing dropped; alias copy dropped; flag clear dropped; unlock dropped; `_unalias_handle!` dropped), `_unalias_handle!`, `_symbol_of_tid` (scan dropped), copy_debug_mode! (each `!=` inverted), attachConsole (frame discard dropped: only if observable).
Cost rows owed: `core_lang/test_thra24_swipl.jl	3.0` in test/pkgtest_costs.tsv and test/unit_costs.tsv (GUESS).

## THR-A24T2 (edit-only, nothing run): test, mutants and cost rows WRITTEN
- test/core_lang/test_thra24_swipl.jl: 10 testsets r01-r10 (thread_max, PL_create_engine, PL_destroy_engine, activate/suspend, get_interactor, done_interactor!, destroy_interactor!, _unalias_handle!, copy_debug_mode!, attachConsole). Header `# TERM TYPES PER CHUNK: REFERENCE`.
- tools/mutants/THRA24.py: 61 rows (each `old` once, `mutate_ci.py plan` rc 0); TARGETS = A24, A17, A18, T3 and A23 tests; the rows of alloc_thread and initPrologThreads! run all five, every other row only the A24 file.
- tools/mutants/THRA23.py: 63 rows (commit 44a63bbd5); the r07 `ig` fix is in test_thra23_swipl.jl.
- Cost rows `core_lang/test_thra23_swipl.jl 3.0` and `core_lang/test_thra24_swipl.jl 3.0` added to test/pkgtest_costs.tsv and test/unit_costs.tsv (THR-A22 added its rows by hand: same guess).
- UNVERIFIED first things to look at when the test is run: r09 (`debugmode`/`tracemode` call printMessage on a bare database; if it throws, the rows need a message hook or the call is out), r10 (`attachConsole` on an unknown procedure: pinned `=== false`; the call may raise a Julia error instead), r03 (PL_destroy_engine with an engine that is destroyed or INUSE), r05 (the third element of `_formal` for type_error(engine, main): "main"; for the integer: "<other>"), r02 (`gd.halt_cleaning = LK.CLN_PROLOG` makes PL_thread_attach_engine answer -1).
- NOT COVERED, no mutant rows: `_handle_engine` and the `interactor_query != 0` branch of destroy_interactor! (owed with the query path); a defined `user:attach_console/0`.
- Equivalent mutants left out on purpose: `PL_create_engine >= 0 -> > 0`; `PL_destroy_engine`'s current-engine shortcut and `code == PL_ENGINE_SET` test (see the header of THRA24.py).
- Daemon: none used, none held.
