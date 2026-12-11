# THR-A20: counted-mutex chain, recursive mutex, message-queue atom marking (edit-only, nothing run) - ALL PIECES WRITTEN; GATE LEFT

Worktree ~/code/lk-lane-thra3, branch wip/thra3. No Julia, no push, no daemon, lanes.conf untouched. No daemon was used: none to report.
Commits over e6463d35f: 0d5c47520 (UPSTREAM: code + manifest rows), 37f04b9ea (TEST: test file, THR-A20.py, cost rows), then this DOC commit.
(The earlier unpushed handoff and test commits (5378e0b99, 9ecf03fd4) carried three phrases the pubscan filters flag; they were redone with
`git reset --mixed 0d5c47520`, so those SHAs no longer exist. pubscan e6463d35f..HEAD is run on the final HEAD, see below.)

## What exists
- src/pl-thread.jl section "THR-A20" (13 functions) and src/pl-incl.jl `thread_state.mutexes` (0d5c47520): see the commit message.
- test/core_lang/test_thr_a20_swipl.jl, 10 testsets, term type from `lk_term_type` (header `TERM TYPES PER CHUNK: ALL`):
  r01 markAtomsMessageQueue (empty, one, three messages head first, no gc_mutex taken, default mark, a freed message record = `nothing` handed over),
  r02 markAtomsThreadMessageQueue (no own queue -> no call; gc_mutex held in the callback, queue mutex not; released after, also after a raising callback),
  r03 markAtomsMessageQueues (no table; 3 queues incl. an anonymous one: each message once, one gc_mutex held and queueTable_mutex free in each callback,
      locks free and `qt.kvs.accesses` back to its start value after (freeTableEnum), a freed `queue_refs` slot skipped, a raising callback, an empty queue, two databases),
  r04 allocSimpleMutex/deleteSimpleMutex/freeSimpleMutex (chain newest first, middle/head/tail, a mutex not on the chain, L_MUTEX count +1 per call and released),
  r05 initSimpleMutex (every counter and the owner reset one by one; a double init puts the mutex on the chain twice, one delete takes one),
  r06 PL_LOCK(L_MUTEX) with `thread_enabled = false` (chain kept, no lock counted),
  r07 recursive_attr (0, 1), EBUSY 16, EPERM 1, recursiveMutexInit (new lock, also while held),
  r08 Lock/Unlock/Delete (recursion, EBUSY while held, EPERM for a third Unlock, for a never-locked mutex and for another task),
  r09 TryLock (0 for a free mutex and for the owner, EBUSY from another task), r10 `gd.thread.mutexes` type, empty, one per database.
  Hand values carry a C-line comment; no row blocks on a lock another task holds (another task only runs TryLock, a failing Unlock, or a Lock of a mutex checked free first).
- tools/mutants/THR-A20.py: 61 rows (A20-M1..M61), 3 `equivalent=` rows (M41 `==` for `===`, M48 the dead `rc != 0` return, M61 `true || rethrow()`).
  `python3 -I ~/backups/lk-reports/mutchk.py tools/mutants/THR-A20.py` -> bad 0, union==TARGETS True. THR-A18.py rechecked after the `thread_state` edit: bad 0.
  TARGETS = the A20 test only (the functions have no other caller; the `mutexes` constructor line is not mutated, see the file header).
- Cost rows: `core_lang/test_thr_a20_swipl.jl 3.0` in test/pkgtest_costs.tsv and test/unit_costs.tsv (3.0 is a GUESS, no run was made).

## What the gate must run (in this order)
1. `tools/warm.sh fmt`, then mutchk for THR-A18.py and THR-A20.py again (fmt may rewrap the markAtoms signatures or the `thread_state` constructor line: re-fit any `old` that no longer occurs once).
2. `tools/warm.sh check`.
3. test/core_lang/test_thr_a20_swipl.jl on all three term types; test/test_type_discipline.jl.
4. `tools/pkgtest_way.sh test/core_lang/test_thr_a20_swipl.jl`, ONE at a time (the Pkg.test-way stdio).
5. The thread_state builders for the new field: test_thr_t2/t3/t4/t7/a3/a7/a15/a17/a18 (a constructor argument was added).
6. Push `mutants/THR-A20` at the WIP SHA once the list exists, branch-gate, the D-0164 term grep over diff and message, then `gate/thr-a20` and `mutants/THR-A20` at the SAME SHA. Correct the cost rows to the measured seconds.

## Risk spots (untested: nothing was run)
(a) `unlock` of a ReentrantLock held by another task / not held: the code expects an `ErrorException` (Julia 1.13.4). Another exception type makes r08/r09 fail on the original code
    (the rethrow): fix `recursiveMutexUnlock` to the type that Julia raises and change M60/M61 text.
(b) `markAtomsMessageQueue(queue::message_queue, mark::F = ...) where {F}` default-argument method with a multi-line signature: first load is the check.
(c) `ld.thread_messages` is `Union{Nothing, AbstractMessageQueue}`: the `q::message_queue{T}` assertions; r02 stores a queue made by `init_message_queue!` there.
(d) `m.count = 0` / `setfield!(x, :count, 7)` convert an Int to UInt64/UInt32 (setfield! converts); r05 relies on it.
(e) r03 reads `qt.kvs.accesses` (pl-table `newTableEnum` adds one, `freeTableEnum` takes it back) and sets `ts.queue_refs[2] = nothing` to model a freed queue: both are fields of the kernel's own structs.
(f) `@async` tasks (r08, r09) run on the test's thread; `fetch` of a task that raises would throw `TaskFailedException`, which no row expects.
(g) r04/r06 set `gd.thread_enabled` explicitly; r04 expects a new database to have an EMPTY chain (nothing else calls `initSimpleMutex`).
(h) JET on the `try/catch ... rethrow()` in `recursiveMutexUnlock`; the `EBUSY` const may also be defined on another ref (same value 16: harmless at a merge).
Merge note: wip/threads-j1 and wip/thr-sig1 also change `thread_state` (conflicts at src/pl-incl.jl, as THR-A18's fields).

## The pool
pl-thread.c at 18168e62 is nearly exhausted after this piece. Left on no ref: the thread_handle group (write/release/save/load_thread, gc_thread, thread_gc_loop,
start_thread_gc_thread, discard_thread, free_prolog_thread; they need `thread_handle`, which wip/threads-j1 defines in src/pl-global.jl), resizeThreadMax, GCmain,
PL_destroy_engine, activate/suspend_interactor; and what no Linux build compiles (the procps cache and Sync*CPU under LINUX_PROCFS, dummy_handler, reinit_threads_after_fork,
msg_statistics, sem_open, pl_dispatch_sem_init, the Windows functions). Recommendation: pick the `thread_handle` struct after wip/threads-j1 merges.
