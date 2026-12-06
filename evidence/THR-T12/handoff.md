# THR-T12 handoff (R4 (a), first half: the mutex core of pl-mutex.c; edit-only, nothing run)

Worktree ~/code/lk-thr-t12, branch wip/thr-t12 off wip/thr-t11. Piece 1 commit: b29b696ef (src only). This file is the second commit.
STATE: DONE (edit-only). Src rows 1-4 (b29b696ef); test file test/core_lang/test_thr_t12_class_a_swipl.jl (7 test sets), manifest rows after the THR-T11 block, pkgtest_costs line (8.0, a guess) and the docs/architecture.md `## THR-T12` section are written (THR-T12b). Nothing has been run. The thread-exit reading is confirmed by the dispatcher: a dead thread's mutex STAYS LOCKED at the 10.1.20 pin; r07 pins that and that `mutex_unlock_all` run with a thread's engine releases that thread's mutexes.

## Rows done (src/pl-mutex.jl; UPSTREAM header pl-thread.h added; src/pl-incl.jl; src/pl-thread.jl)
1. Structs: `sys_mutex` (flag + Threads.Condition; ORIGINAL), `pl_mutex{T} <: AbstractUserMutex` (pl-thread.h), `mutex_blob`, `MutexFreeHook` + `MutexTable` (pl-incl.jl), `thread_state` fields `mutex_table`, `mutex_refs`. STRUCT CHANGE: YES (daemon restarts by itself).
2. `mutexCreate`, `unlocked_pl_mutex_create`, `get_mutex`, `initMutexes(gd)` (called from `initPrologThreads!` in src/pl-thread.jl, upstream pl-thread.c:1050), `unify_mutex`, `unalloc_mutex`, `destroy_mutex`, the table free hook (`MutexFreeHook` method).
3. `PL_mutex_lock` (250 ms slices via `sys_mutex_timedlock`, `PL_handle_signals(ld) < 0` returns false), `PL_mutex_trylock`, `PL_mutex_unlock`, `mutex_unlock_all(ld)`, `try_really_destroy_mutex`, `mutex_destroy(ld, A1)`.
4. `pl_with_mutex` (create, lock, callProlog PASS_EXCEPTION, unlock; replaces the once/1 form; registration at pl-ext.jl unchanged).
Also written, as plain Julia functions named as the PRED_IMPLs (so THR-T13 only adds `_va` wrappers and PRED_DEFs): `mutex_create1(ld, A1)`, `mutex_create2(ld, A1, A2)`, `mutex_lock`, `mutex_trylock`, `mutex_unlock` (permission_error "not owner"/"not locked"), `mutex_unlock_all`, `mutex_destroy`.

## Already exists
Nothing on main. The j1 branches (wip/threads-j1, THR-M2 commits bab5de200, 6ccdd9a0d; pl_with_mutex also 34f3dbb31) carry the same rows under another table layout; they were the read-only differential, not copied.

## Blocked / left
- `mutex_property` C function (pl-mutex.c:622) and its helpers (`unify_mutex_owner`, `mutex_alias_property`, `mutex_status_property`, `mprop_list`, `advance_mstate`, `free_mstate`): NOT written. It needs a `foreign_state_pool{mutex_prop_enum{T}}` field in `PL_local_data` (a second struct change, pl-global.jl field + constructor) and a generic `get_prop_def` (main has only `_locale_get_prop_def`, src/os/pl-locale.jl; thread_property and message_queue_property need it too): suggest doing it with THR-T13 as one piece.
- Thread exit: the brief's "mutex_unlock_all called at thread end from freePrologThread!" contradicts the decision (a dead thread's mutex stays locked at the 10.1.20 pin; `mutex_unlock_all` has no caller at the pin). I did NOT call it; a comment in `freePrologThread!` says so. The test must therefore check that a mutex locked by an ended thread stays locked (trylock from main false), and `mutex_unlock_all` run INSIDE a thread releases that thread's mutexes.
- Atom GC (`release_mutexref`, register/unregister of the id atom): out; anonymous mutex blobs live until mutex_destroy.

## For the next agent (all of it)
1. Test file test/core_lang/test_thr_t12_class_a_swipl.jl (header `TERM TYPES PER CHUNK: ALL`, follow test_thr_t8 / t11: booted `_RDB()`, `_R` types from rules_common). Cases: create (named, anonymous var, `mutex_create2` alias; permission_error(create, mutex, m) on a taken name; type_error(mutex, 1)), lock/unlock re-entrant count (count 2 then 0, owner field), trylock from a second thread (T8 thread_create) while main holds it -> false, unlock by a non-owner -> permission_error(unlock, mutex, m) with message "not owner", unlock of an unlocked mutex -> "not locked", unlock of an unknown mutex -> existence_error(mutex, m), with_mutex/2 runs the goal once, unlocks on failure and on exception (check `m.owner == 0` after), destroy of a locked mutex sets `auto_destroy` and the last unlock destroys it (get_mutex then raises existence_error), a thread that ends holding a mutex leaves it locked (trylock from main false), `mutex_unlock_all` inside a thread releases it. Answers hand-written (swipl not asked) with a comment why. Nothing prints in a thread; wait with `timedwait` on the task as T8 does.
2. Manifest rows in test/static_analysis_manifest.jl (must_not_allocate=false): PL_mutex_lock, PL_mutex_trylock, PL_mutex_unlock, get_mutex, mutexCreate, with_mutex row, mutex_unlock_all, try_really_destroy_mutex; pkgtest_costs line (guess 8.0); docs/architecture.md THR-T12 section after THR-T11.
3. Gates are the next lane's: fmt, check, T8/T11/T12 files on all three term types, test_type_discipline, `tools/pkgtest_way.sh test/core_lang/test_thr_t12_class_a_swipl.jl`, then mutants. Mutant ideas: drop the `count += 1` of the owner branch; unlock without `owner == self` test; `auto_destroy` not honoured; with_mutex skipping the unlock; trylock ignoring `locked`. TARGETS: the T12 file plus T8, T6/T7 (thread_state constructor) and any test that boots a database.

## First-run risks
- `at.name[1:8]` of an anonymous mutex blob (copied from `queue_of_blob`), `_blob_term!` signature as in T4.
- `vals[1]::Union{Nothing, T}` of `PL_scan_options` for OPT_ATOM in `mutex_create2`.
- `timespec_diff(deadline, now)` argument order (used as `cv_timedwait` uses it); a `Timer` per 250 ms slice.
- `get_mutex` returns the record of a destroyed anonymous mutex (slot kept) and raises existence_error; a named destroyed one is gone from the table (existence_error through the lookup).
- `initMutexes(gd)` runs inside `initPrologThreads!` under L_THREAD; `newHTable` with the `MutexFreeHook` type; the 11-field `thread_state` constructor (only pl-incl.jl builds it).
- pubscan read 0/0/0 after piece 1.

## Struct change
YES (`thread_state`: `mutex_table`, `mutex_refs`).

## THR-T12b (test, manifest, docs) notes
- The mutex predicates are not registered (THR-T13), so the test calls `LK.mutex_create1`, `mutex_lock`, ... directly on term references of the main engine; `with_mutex/2` runs as a goal (`_run` + `callProlog`). Where a thread must lock, unlock or trylock, the test calls `LK.PL_mutex_lock(tld, m)` etc. from the test's task with that thread's engine (`LK._thread_ld(ld, info)`): these read only `ld.thread_info.pl_tid`, so the owner is the thread's id. The thread is kept alive by `thread_get_message(t12_go)`. Real contention (a thread blocked in `with_mutex/2` while main holds the mutex; main's trylock while a thread sits inside `with_mutex/2`) is in r04.
- The test never calls `PL_mutex_lock` on a mutex held by another thread from the test's task (it would wait forever on a dead owner).
- First-run risks: `_exc` reads the context message as child 3 of `context(_, Msg)` (message "not owner"/"not locked" as an atom); `with_mutex(Blob, Goal)` in r05 puts the blob term through `_rf`/`putSlotValue!`; `_formal(ld)[1:2]` for the destroyed anonymous mutex (culprit is a blob); `uninstantiation_error` formal of `mutex_create(foo, [alias(bar)])` is `["uninstantiation_error","foo"]` as T8; `LK.lookupHTable(...) == UInt64(m.serial)`; r04's first `_peek` can pass before the thread has started (the check after the unlock is the strong one); the manifest row `mutexCreate` with `Union{Nothing, T}`.
- Mutant ideas, TARGETS = the T12 file, T8, T6/T7, T11 and any test that boots a database: drop `m.count += 1`; unlock without the owner test; `auto_destroy` not honoured (r06); with_mutex without the unlock (r05); trylock ignoring `locked` (r03); `mutex_unlock_all` skipping the owner test (r07); `deleteHTable` dropped from `try_really_destroy_mutex` (r06).
