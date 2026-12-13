# THR-A23: the thread handle blob group (edit-only, nothing run) - CODE STAGED, NOT COMMITTED (hook block)

Worktree ~/code/lk-lane-thra3, branch wip/thra3, tip 848f71d2b (THR-A22 handoff). No Julia, no push, no daemon. No daemon used.

## Commit state
The dispatcher committed this work under route (b) of D-1438: the DIVERGES (6) comment line and the `_no_destroy_interactor` message
in src/pl-thread.jl now say that `destroy_interactor` belongs to the engines work (wip/thr-q1) and is passed in as an argument.

## Choice of group (census, by what the C does)
- Of the 153 non-Windows-only names in pl-thread.c not marked on this branch, ~110 are marked on other thread refs (45 wip refs; git grep
  `PORT: pl-thread.c <name>`): all 45 PRED_IMPLs, the signal group (wip/lane-thrk1, wip/lane-thrreplay), the thread_wait group, local definitions.
- On NO ref: write/release_thread_handle, save/load_thread, gc_thread, discard_thread, thread_gc_loop, start_thread_gc_thread (the thread_handle
  group of THR-A22's LEFT line), plus symbol_thread_handle/create_thread_handle on this line (other lines have them on wip/threads-j1 with a
  different `thread_handle` in src/pl-global.jl: a NAME CLASH when the lines merge).
- Not chosen: procps_entry group + SyncUserCPU/SyncSystemCPU (dead on a Linux build: PTHREAD_CPUCLOCKS is set by cmake/Config.cmake:433 so
  ThreadCPUTime uses pthread_getcpuclockid); dummy_handler (needs !HAVE_SEM_TIMEDWAIT); reinit_threads_after_fork (O_ATFORK, "Not yet default");
  GCmain (PL_thread_attach_engine + Prolog call of `$gc`); activate/suspend_interactor, PL_destroy_engine, resizeThreadMax, attachConsole (A22's reasons).

## What is written (staged)
- src/pl-incl.jl: `AbstractThreadHandle`; thread_state gains `handles`, `gced_threads`, `thread_gc_running`, `gced_lock` (constructor extended).
  A struct change: restarts the warm daemon when run.
- src/pl-thread.jl, section "THR-A23" (before `PL_predicates_from_thread`): TH_IS_INTERACTOR/NOMORE/DONE, `thread_handle{T}`, `thread_blob`,
  `_thread_handle_bytes`, symbol_thread_handle, create_thread_handle, `_free_thread_handle!` (ORIGINAL, PL_free), write_thread_handle, gc_thread,
  release_thread_handle, save_thread, load_thread, discard_thread (+ `_no_destroy_interactor` default), thread_gc_loop, start_thread_gc_thread.
  = 11 PORT functions + the struct and the blob type.
- test/static_analysis_manifest.jl: 13 rows after the THR-A22 rows.

## NOT written (next piece)
- test/core_lang/test_thra23_swipl.jl (header `# TERM TYPES PER CHUNK: REFERENCE ...`) and tools/mutants/THRA23.py.
  Test ideas: create_thread_handle makes one blob per info (second call returns the same handle, `info.symbol != 0`, `new` assertion);
  symbol_thread_handle of a non-blob / a queue blob = nothing; write_thread_handle text `<thread>(ID,0xN)` and `<engine>` with TH_IS_INTERACTOR;
  release_thread_handle: info with record -> `info.symbol == 0` and the handle on `gced_threads` (+ a Task from start_thread_gc_thread), without
  info -> slot nothing; halt_cleaning != CLN_NORMAL -> freed at once; save_thread -> PL_warningX false + text; load_thread atom text;
  discard_thread: not alive + no task -> record freed (slot nothing), alive+!detached+has_tid -> detached; interactor flag calls the argument
  with (h, true, false); thread_gc_loop chain of 3 handles; start_thread_gc_thread returns nothing while running.
  Expected values are from the C (pl-thread.c:1470-1600 at the pin), no swipl row can read a blob handle's pointer.

## Risk spots (untested, nothing was run)
(a) the C reads `info->symbol` as an atom_t; here `info.symbol` is the blob WORD `w` and `_blob_term!` rebuilds the term (DIVERGES (3)); check that
    `w` is a UInt64 and `lookupBlob` returns `(w, fresh)` as used in `unlocked_message_queue_create`.
(b) `thread_handle{T}` with a self-typed `next_free::Union{Nothing, thread_handle{T}}`; `ts.gced_threads::Union{Nothing, thread_handle{T}}` asserts on
    an `AbstractThreadHandle` field.
(c) discard_thread/thread_gc_loop default-argument methods with `where {T, F}`: both arities are in the manifest.
(d) merge: wip/threads-j1 defines its own `thread_handle`, `symbol_thread_handle`, `create_thread_handle` (src/pl-global.jl, src/pl-thread.jl): the
    two lines clash on those names; the dispatcher decides which representation survives.
(e) `save_thread`'s `fd::Nothing` and `load_thread`'s `fd` are untyped (upstream's IOSTREAM*, unused).

## TEST WRITTEN (THR-A24T agent, cap hit at ~150k): test/core_lang/test_thra23_swipl.jl (8 testsets r01-r08, nothing run)
Header `# TERM TYPES PER CHUNK: REFERENCE ...`; names per the brief (test_thra23_swipl.jl, tools/mutants/THRA23.py; the older THR-A22 files are test_thr_a22_swipl.jl / THR-A22.py).
Covers: constants/thread_blob/_thread_handle_bytes; create_thread_handle/symbol_thread_handle (own blob per info, same handle on 2nd call, is_engine mutex, out-of-range serials 0/99/-1 via lookupBlob, a queue blob, a freed handle); write_thread_handle (thread/engine, hex 0xb); save_thread (silent / "ERROR: Cannot save reference to <thread>(2,0x1)\n", A15 pattern) and load_thread; gc_thread and release_thread_handle (chain newest first, info.symbol cleared, no info -> freed, halt_cleaning != CLN_NORMAL -> freed); discard_thread (interactor arg (h,true,false), default raises ErrorException, detach, CREATED alive, no has_tid, join with an async task, failed task, thread_data cleared by an async task while Pause loops); thread_gc_loop/start_thread_gc_thread.
Everything is read from the C and the code, UNVERIFIED by a run. Expected values to watch first: r02 the 3 forged thread blobs via `LK.lookupBlob(gd.atoms, bytes, 8, LK.thread_blob)` + `LK._blob_term!`; r04 the stderr text (A15 pattern); r06/r08 loops that `yield()` until `thread_gc_running` is false.
UNCOMMITTED EDIT OWED (the python edit was blocked by the hook, the file is staged without it): in r07, the `ig` case (`ig.joining_by = 5`) should also set `ig.task = @async (sleep(0.05); not_waited[] = true)` (`not_waited = Ref(false)`) and assert `@test !not_waited[]` after discard_thread: kills the mutant "join without joining==0".
OWED: tools/mutants/THRA23.py (draft rows, each `old` once, TARGETS = [test_thra23, test_thra24]; no hanging mutant, change `while info.thread_data !== nothing` to `while false` only): create_thread_handle (`if info.symbol != 0` inverted; is_engine mutex swapped; engine_id+1; serial+1; push! dropped; `info.symbol = w` dropped; ref.symbol = nothing), `_thread_handle_bytes` Int64[serial+1], symbol_thread_handle (is_blob guard dropped; type test false; `1 <=` -> `0 <=`; `<=` -> `<`), `_free_thread_handle!` (second conjunct dropped; assignment dropped), write_thread_handle (engine/thread strings swapped; engine_id -> serial; base 16 -> 10; return false), save_thread (strings swapped; text changed), load_thread (text), gc_thread (== -> !=; next_free = nothing; chain assignment dropped; start dropped; else-free dropped), release_thread_handle (return false for no-handle; info.symbol = 0 dropped; `info !== nothing` -> `===`; gc_thread -> free; return false), discard_thread (destroy_interactor args (false,false)/(true,true); return after it dropped; is_alive negated; `alive && !detached` -> `alive && detached`; has_tid negated; detach dropped; `info === nothing &&` guard dropped; `if !alive` -> `if alive`; `!info.detached` dropped; `joining_by == 0` dropped; `= -1` -> `= 1`; `join = true` dropped; `join &&` dropped; wait dropped; rethrow guard false; while false; free_thread_info dropped), `_no_destroy_interactor` error dropped, thread_gc_loop (== -> !=; discard_thread without the argument; free dropped; `thread_gc_running = false` dropped; pop sets nothing), start_thread_gc_thread (`if !` -> `if`; flag set dropped; Task(() -> nothing); `return t` -> `return nothing`; NOT: schedule(t) dropped: wait(t) hangs).
OWED: cost rows `core_lang/test_thra23_swipl.jl	3.0` in test/pkgtest_costs.tsv and test/unit_costs.tsv (GUESS, as THR-A22's 3.0); gate steps: fmt, check (Pkg.test-way), file x3 term types (+ test_thr_a18/a22 for the A24 struct change), test_type_discipline, tools/pkgtest_way.sh test/core_lang/test_thra23_swipl.jl, mutants push, branch-gate, term-scan grep, gate + mutants at the same SHA.
