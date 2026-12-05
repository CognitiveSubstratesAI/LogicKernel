# THR-DESIGN: thread-core rows that need an engine design call (for the audit, one batch)

Step THR-DESIGN (docs only, nothing run). Worktree ~/code/lk-thrscope, branch wip/thr-scope. Inputs: evidence/THREADS-SCOPE/map.md
(Table A codes below), `git show wip/thr-qts:evidence/THR-QTS/handoff.md` ("Blocked on the thread core"), the channel's
evidence/TH1/design.md and probes.md. Upstream = pin 18168e62 (`git show 18168e62:src/pl-thread.c`, pl-mutex.c; lines at the pin).
"main" = origin/main 6ef672048 plus this branch (src/pl-thread.jl 281 lines, src/pl-mutex.jl 28). "j1" = wip/threads-j1 fd9efb4c0,
read with `git show`, never merged. "qts" = wip/thr-qts 6b16210f2. Test codes: TT TP QG QS QT TD TL RW SW TE PR TH FC SG WT (map.md section 0).
Capability check on main was by what the code does (grep of `src/*.jl` for the signal poll, alert, critical, thread table, queue table;
`workflows/capability_search.sh` covers Core/Mork packages only and returned nothing for these terms in LogicKernel).

Facts common to all rows (main): there is no thread table, no per-thread LD beyond the main one, `thread_self/1` answers `main`
(pl-thread.jl:125), `gd.thread_enabled` and `statistics_threads_*` exist (pl-global.jl:264-267), the L_* table and `PL_LOCK`
exist (pl-thread.jl:177-249), the Prolog flag `threads` is false. `is_signalled(ld) = ld.gc.sig_pending != 0` (pl-inline.jl:1210);
`ld.alerted` carries signal/wakeup/undo/limit bits (pl-wam.jl:209).

## R1. The thread struct and its table (`PL_thread_info`, `thread_handle`, `GD->thread`, aliases)
- Upstream: `initPrologThreads` 990, `resizeThreadMax` 1675 (doubling array, lock-free readers), `alloc_thread` 1693 (free list, id under
  L_THREAD), `aliasThread` 1398, `get_thread` 2581, `free_thread_info` 2793, `unify_thread_id` 2662, `PL_unify_thread_id` 1758,
  `unify_thread_status` 2700; the handle is a blob (`thread_blob`), `threadTable` maps alias to the handle symbol.
- main: none of these; `unify_thread_id` is the stub that answers `main` (pl-thread.jl:117-127); `Table` with `free_symbol`/`copy_symbol`
  hooks exists (src/os/pl-table.jl:375 `newHTable`).
- j1: `PL_thread_info{T}` (pl-global.jl:223), `thread_handle{T}` (:249), `thread_state{T}` = vectors by `pl_tid` plus an alias `Dict`
  (:269-278); `alloc_thread` (pl-thread.jl:1638) counts ids up and never reuses a slot (named DIVERGES, no free list, no `resizeThreadMax`);
  the main thread has NO record (`ld.thread_info === nothing`, slot 1 `nothing`; pl-thread.jl:1192 answers 1; pl-queue.jl:168-229 and
  `PL_thread_raise` :2107 answers false for thread 1; signals to it from another thread are refused by name, :2124-2133).
- DESIGN QUESTION: does the main thread get a real `PL_thread_info` (id 1, status running, own queue and signal list) when threads are enabled?
  (a) j1: no record, every consumer special-cases id 1; (b) a record made at registration time, one code path for every thread;
  (c) upstream's layout (table plus free list, ids reused). RECOMMEND (b), with j1's never-reuse ids kept as a named DIVERGES (a Julia
  `Vector` swap replaces the lock-free resize; TH1 design 1b "no linger"). Reason: j1's own handoff names the main-thread refusal as the
  thing THR-FLIP has to lift (pl-thread.jl:2124-2133, the comment above `is_alive`).
- Unlocks (with R5): the 12 files of map B3 (TT TP QG TD TL RW SW PR TH FC SG WT); `thread_property/2` enumeration is TH.

## R2. PL_thread_self, the current engine, attach (`GET_LD`, `PL_set_engine`, `PL_thread_attach_engine`)
- Upstream: `PL_thread_self` 1745 (`LD->thread.info->pl_tid`, -1 without a Prolog thread), `PL_thread_attach_engine` 6927,
  `PL_thread_destroy_engine` 7010, `PL_set_engine` 7074, `_PL_switch_engine` 7158; `GLOBAL_LD` is `__thread` (:509).
- main: `ld` is an argument everywhere (TH1 design 1b); no `GLOBAL_LD`, no attach; `PL_thread_self` has no function (R1 stub).
- j1: `GLOBAL_LD`/`TLD_set_LD`/`GET_LD(gd)` over `current_task().storage` (pl-thread.jl:128-160), bound and restored by `PL_next_solution`
  (src/pl-wam.jl, comment pl-thread.jl:120-126); `PL_thread_self(ld)` (:1192) reads `ld.thread_info`; `thread_init_goals!` (:640) is attach's body.
  THR-TL1 handoff (wip/thr-tl1): every `PL_next_solution` call does one IdDict read and two writes, and `tools/bench_tl1.jl` is to decide; no result is recorded in what I read.
- DESIGN QUESTION: how does a C-API-shaped entry (no `ld` argument: `PL_thread_self()`, attach, `PL_set_engine`) find the engine?
  (a) argument only (main's convention, FLI wrappers take `ld`); (b) j1: task-local slot written by every `PL_next_solution`;
  (c) argument everywhere, task-local slot written only at attach, `PL_set_engine` and thread start. RECOMMEND (c): no store on the
  query hot path (bench rule), the slot exists for the FLI entries that need it.
- Unlocks: PL_thread_self is needed by R3 (owner ids), R4 (mutex owner), R6; no test file alone.

## R3. L_* lock ids: the lock sites and the lock model
- Upstream: `_PL_mutexes[]` 302-337; ~160 `PL_LOCK(L_*)` sites (L_THREAD 39, TH1 design section 1); `IF_MT` bypass except L_THREAD.
- main: the table, `PL_LOCK`/`PL_UNLOCK`/`holdsLock`, `enableThreads` (pl-thread.jl:177-281), a relock by the owning task is an error
  (:200-203). The call sites carry comments "no PL_LOCK (one thread)" (TH1 design 1b); the map's lock-site steps are THR-LS1 and THR-LS1c
  (wip/thr-ls1, wip/thr-ls1c, generation lock; not read here).
- j1: `PL_LOCK` as main, plus `LOCKMODULE`/`UNLOCKMODULE` (pl-thread.jl:478-486), and the sites of its own files (thread table, queue
  table, alert under L_ALERT: pl-queue.jl:229-262, pl-thread.jl:2073).
- DESIGN QUESTION: the Julia tables (`Dict`s of modules, procedures, files) are not safe to read while another thread inserts (probe 4:
  wrong answers and a hang), where upstream's tables are read lock-free. Policy for READS: (a) lock reads under the upstream lock too (probe 4:
  locked read 14.7x slower at 4 threads on one lock); (b) copy-on-write tables (a swap of the reference, reads lock-free);
  (c) as (a) but taken only when `gd.thread_enabled` (the `IF_MT` gate main's `PL_LOCK` already has). RECOMMEND (c) for the module/procedure
  tables (single-thread cost is one branch), (b) only if a thread test's bench names the lock as the cost; atoms and functors keep upstream's
  lock-free read layout with an `@atomic :release` publish (probe 5).
- Unlocks: every file that starts a second thread; TD (concurrent retractall) is the sharpest.

## R4. User mutexes and rwlocks (pl-mutex.c; library(rwlocks))
- Upstream: `mutexCreate` 193, `unlocked_pl_mutex_create` 225, `get_mutex` 298, `PL_mutex_lock` 347 (250 ms timed-lock slices, `PL_handle_signals`
  on timeout), `PL_mutex_trylock` 393, `PL_mutex_unlock` 423, `mutex_unlock_all` 472, `mutex_destroy` 516, `mutex_property` 622, `initMutexes` 746,
  `pl_with_mutex` (758-773). library/rwlocks.pl is Prolog over `with_mutex/2`, `thread_wait/2` and flag/3.
- main: `pl_with_mutex` = once/1, the mutex argument unexamined (pl-mutex.jl:13-22); no table, no `mutex_*`.
- j1: `sys_mutex` (a flag guarded by a `Threads.Condition`, pl-incl.jl:2937) because a pthread mutex has no owning task while a `ReentrantLock` does,
  and an engine may lock in one task and unlock in another; `pl_mutex{T}` (:2951); `PL_mutex_lock` (pl-mutex.jl:289) keeps the 250 ms slices
  through `sys_mutex_timedlock` (:225, a Timer notifies the condition); 26 entries counted. THR-C2 question 1 (mutex release at thread exit):
  pin 10.1.20 leaves a dead thread's mutex locked, 11.1.0 unlocks; j1 took the pin.
- DESIGN QUESTION: the system lock: (a) j1's flag-plus-condition `sys_mutex` (owner-free, one deadline path); (b) a `ReentrantLock` per mutex
  (task-owned, so unlock from another task and the "locked by a dead thread" status cannot be represented); (c) `Base.Semaphore`.
  RECOMMEND (a) (already written and counted); close the 11.1.0 exit-unlock only in the pin sync.
- Unlocks: TH, TP, TT, RW (with R5); RW also needs R12 and R13.

## R5. thread_create / join / detach / exit and the run mechanism
- Upstream: `copy_local_data` 2263, `start_thread` 2177, `pl_thread_create` 2397, `freePrologThread` 723, `pthread_join_interruptible` 2888,
  `thread_join` 2913, `thread_detach` 2989, `thread_exit` 3028, `set_thread_completion`, `exitPrologThreads` (~1980).
- main: `thread_exit/1` (pl-thread.jl:151, raises `unwind(thread_exit(T))` only under a query with the flag), nothing else; no `copy_local_data`.
- j1: a thread is a `Threads.@spawn` Task (pl-thread.jl:1626-1628 comment, `start_thread` :1733, `pl_thread_create` :1805, `freePrologThread!` :687,
  `copy_local_data!` :560 run in the creator, `pthread_join_interruptible` :1924, join/detach :2544-2606); `has_tid` stands for the system thread id;
  no `c_stack`, `affinity`, `set_os_thread_name`.
- DESIGN QUESTION: the mechanism that runs a Prolog thread. (a) j1: a Task from `Threads.@spawn`; it migrates between OS threads (probe 1: 89-104
  tid changes), so `ThreadCPUTime` of another thread, tid and affinity are DIVERGES; needs `-t >= 4` in daemons and CI. (b) TH1's probe
  recommendation: an adopted foreign pthread (never migrates, unlimited count; open: stack size, teardown, thread 1 must not block in a ccall).
  (c) `jl_set_task_tid` pinning (dedicated, at most one task per worker thread). RECOMMEND (a) for the 15 test files (j1 has the rows), with
  the migration DIVERGES named, and (b) as a later replacement behind `start_thread` only if a test needs a stable tid; one decision, no code change in R6/R8.
- Unlocks: TT TP QG TD TL RW SW PR TH FC SG WT (map B3, B5); the thread-profile file also needs pl-prof.c per-thread state (map section 3).

## R6. Signals and PL_handle_signals (`thread_signal/2`, `sig_pending`, `sig_remove`, `$sig_unblock`, `executeThreadSignals`)
- Upstream: `thread_signal` 3644, `sig_pending` 3765, `sig_remove` 3791, `$sig_unblock` ~3898, `executeThreadSignals` 3944, `alertThread` 1832,
  `PL_thread_raise` 1896; `PL_handle_signals` pl-setup.c:1193; `handleSignals` pl-setup.c:1225-1260.
- main: `PL_handle_signals` and `handleSignals` over the collector's virtual signals only (pl-setup.jl:259, 297; `ld.gc.sig_pending`); no thread signal queue.
- j1: `thread_sig` list in the LD (pl-global.jl:950; fields :1149), `pl_thread_signal` (pl-thread.jl:2171), `append_signal` :2273, `signal_is_blocked` :2399,
  `executeThreadSignals` :2466, `cleanThreadSignals` :2437; the polls call `GC.safepoint()` when `Threads.nthreads() > 1` at depart_alerted, I_FREDO and the
  clause retry (THR-SIG1 handoff piece 3; cadence undecided there); `alerted` is read `@atomic :monotonic`.
- DESIGN QUESTION: where does the signal poll sit and what is its cadence? (a) j1: the existing `alerted` poll plus `GC.safepoint()` on the call
  port when more than one Julia thread; (b) the same plus a counter-based `GC.safepoint()` every 2^14 inferences (probe 2: 0.04 s stop baseline,
  needed for non-allocating loops); (c) `alerted` poll only. RECOMMEND (b): probe 2 shows a non-allocating loop blocks every thread's allocation, and the
  inference counter `ld.statistics.inferences` already exists (TH1 design 1b); bench allocations must not rise. The `pthread_kill` branch of `alertThread` stays out (no OS signal reaches a Task).
- Unlocks: SG (17 tests, with R7 and R13), SW, TL and TT (`thread_signal` is the kill-goal path, map Table A); `sig_atomic/1` DIVERGES (pl-pro.jl:132) closes with R7.

## R7. LD->critical (`startCritical`/`endCritical`, `is_signalled_unblocked`)
- Upstream: `LD->critical` pl-global.h:522, init pl-setup.c:109, `handleSignals` skips while non-zero (:1239), `startCritical` 1315, `endCritical` 1321
  (returns false when it was the outermost, a signal is pending and an exception is set); `is_signalled_unblocked` = `is_signalled() && !LD->critical`
  (pl-inline.h:625-633), used at pl-thread.c:4614, 4826, 4876, 4883, 5081.
- main: no `critical` field (pl-setup.jl:255 and pl-pro.jl:132 say so); qts stubs `is_signalled_unblocked = is_signalled` (qts pl-thread.jl:564).
- j1: `critical::Int` in the LD (pl-global.jl:1148), `startCritical`/`endCritical` (pl-setup.jl:309-325), used at pl-thread.jl:2412-2418 and 2500-2503.
- DESIGN QUESTION: field type: (a) j1's plain `Int` (one owner thread writes it); (b) `@atomic`. RECOMMEND (a): only the owner writes `critical`;
  `alerted` (written by others) is the atomic field. Small row, no real decision beyond naming it in the struct change that R8 and R6 share.
- Unlocks (with R6): no file alone; `is_signalled_unblocked` is read by `cv_timedwait`, `queue_message!`, `get_message!` (qts), so their `CV_INTR` answer is right only with it; also closes `sig_atomic/1`'s DIVERGES.

## R8. LD->thread.alert and `alertThread`
- Upstream: `dispatch_cond_wait` 4896 sets `alert.type` (ALERT_QUEUE_RD/WR) and `alert.obj.queue`, clears both under L_ALERT; `alertThread` 1832 wakes it.
- main/qts: `_set_thread_alert!` and `_clear_thread_alert!` are no-ops (qts pl-thread.jl:568-573); no `alert` fields in the LD; main has no `alertThread`.
- j1: `thread_alert_type`/`thread_alert_queue` in the LD (pl-global.jl:1146-1147), `dispatch_cond_wait` (pl-queue.jl:655), `alertThread` (pl-thread.jl:2073),
  the broadcast made AFTER L_ALERT is released (Julia's `notify` needs the condition's lock, which the waiter holds when it takes L_ALERT: lock order).
- DESIGN QUESTION: the wake-up of a waiting thread. (a) j1: broadcast after L_ALERT with the waiter's condition lock held; spurious wakes accepted (waiters rescan);
  (b) the waiter stores its `Threads.Condition` in the alert field and the 250 ms `cv_timedwait` slice alone delivers signals (no wake-up call; latency up to 250 ms);
  (c) a per-thread wake channel. RECOMMEND (a) (written, lock order explained in j1); (b) stays as the fallback `cv_timedwait` already gives.
- Unlocks: signal delivery to a blocked `thread_get_message` (SW, SG, TT); with R6.

## R9. The queue table and get_message_queue* (`queueTable`, `release_message_queue`, `unify_queue`)
- Upstream: `queueTable` (TableWP, free_symbol hook; :528), `queueTable_mutex` (:505), `unlocked_message_queue_create` 5569, `get_message_queue_unlocked` 5631,
  `get_message_queue` 5698, `release_message_queue` 5738, `unify_queue`.
- main/qts: the struct (linked list, qts pl-thread.jl:518) and `free_queue_symbol` (qts :883) exist; nothing registers it; no table, no lookup.
- j1: `gd.message_queues` (a `Dict` by creation number) and `gd.thread_queues` (by tid, made at first use: pl-queue.jl:152), lookups under L_THREAD
  (:168, :229), a queue blob's payload is the creation number (:229 comment); the queue is a Vector of records, not qts' linked list.
- DESIGN QUESTION: the registry. (a) j1's `Dict`s on `gd`; (b) upstream's `Table` with the `free_symbol` hook (qts' `free_queue_symbol` registers there; atom GC of the blob
  frees the queue); (c) `Dict`, with `free_queue_symbol` called from the blob release. RECOMMEND (b): qts' list representation and its `free_queue_symbol` already follow
  upstream, `newHTable(len, nothing, free_symbol)` exists on main, and (a) fits only j1's Vector queue.
- Unlocks: QT QS QG TT TP TL RW SW PR TH SG (map B4, 11 files); QG enumerates all queues (`message_queue_property(Q, size(_))`).

## R10. thread_send_message / thread_get_message / peek wrappers (and `message_queue_*` predicates)
- Upstream: `thread_send_message` 5388, `PRED_IMPL` 5412/5419, `thread_get_message` 5431, 6135, 6181, 6189, `thread_peek_message` 5454, 6200, `message_queue_create` 5753/5771,
  `message_queue_destroy` 5796, `is_message_queue` 5835, `message_queue_property` 5964, `message_queue_set` 6088.
- main/qts: `queue_message!`, `wait_queue_message`, `get_message!`, `destroy_message_queue!`, `create_thread_message` over the linked list (qts); none of the wrappers.
- j1: the wrappers (pl-queue.jl:850-1087) over its Vector queue; `message_queue_property` enumeration (:373-529).
- DESIGN QUESTION: who owns the wrappers: (a) rewrite j1's wrappers over qts' list (j1 files are read-only, so port again from upstream, comparing with j1 rows);
  (b) take j1's whole queue file and drop qts' list; (c) take j1's wrappers unchanged and keep a Vector in the struct. RECOMMEND (a) (D-1268 (1) ruled upstream's list, qts exists);
  the j1 rows (test/thread, C1 handoff) are the differential.
- Unlocks: QS QT QG TT TP TL RW SW PR TH SG (B6 `queue_message`, `wait_queue_message`, `create_thread_message`); `thread_get_message/3` with `timeout(0)` (QS, SW).

## R11. Deadline options (`process_deadline_options`, `timeout_options`)
- Upstream: `timeout_options` 5238 (timeout, deadline as OPT_DOUBLE, signals), `process_deadline_options` 5280.
- main: `PL_scan_options` has no `OPT_DOUBLE` (an assertion, src/os/pl-option.jl:15); qts has the timespec helpers (Float64 fold) but not this function.
- j1: scans the list itself for the three names (pl-queue.jl:676-786), returns `(ok, deadline, retry)`, `Inf` for none; options not matching are ignored.
- DESIGN QUESTION: (a) j1: own scan loop; (b) implement `OPT_DOUBLE` in `PL_scan_options` (a port of pl-option.c's branch, then upstream's call shape); (c) both.
  RECOMMEND (b): upstream's call is `PL_scan_options` and `OPT_DOUBLE` is a gap in an existing port; keep j1's tuple return as the representation.
- Unlocks: QT (4 tests, timeout and deadline), QS (`timeout(0)`), SW (`timeout(0)`, 0.1); `signals(F)` needs R7.

## R12. thread_local predicates
- Upstream: `localiseDefinition` 7988 (copy of the definition, clears P_THREAD_LOCAL, sets P_LOCALISED), `registerLocalDefinition`, `cleanupLocalDefinitions` 8131,
  `destroyLocalDefinitions`; per-tid blocks in pl-wam.c (`getLocalProcDefinition`, CAS publication); pl-proc.c `setThreadLocalDefinition` under O_ENGINES.
- main: ONE shared clause list with a reading convention (pl-proc.jl:169-199, 1536-1545); `setThreadLocalDefinition` is the ENGINES-off branch (:1836-1852); known differences
  pinned in test/db/test_thread_local_off_swipl.jl.
- j1: `localiseDefinition(gd, ld, def)` (pl-thread.jl:2740), `registerLocalDefinition` (:2659), `cleanupLocalDefinitions` (:2770), `new_ldef_vector` (:2684), blocks of
  `local_definitions{D}` with a `ReentrantLock` (pl-incl.jl:1001); TL1 left `$local_definitions/2` for a later piece.
- DESIGN QUESTION: the switch from the shared list to per-thread definitions: (a) j1's flip (wip/thr-tl1): the ENGINES-on body always, `tl13-tl19` rows made exact,
  `tl20` kept (`$local_definitions/2` open); (b) keep both branches, selected by a flag. RECOMMEND (a): upstream has one branch (the pin builds with engines) and (b) keeps
  the known-difference rows alive for a path nobody runs; the open cost is j1's: a first call of a thread-local predicate allocates (a `cold` entry in the run-loop AllocCheck
  list, THR-TL1 handoff) and its bench decides.
- Unlocks: RW (3 thread_local predicates); TD-style predicates; `$thread_local_clause_count/3`.

## R13. thread_wait / thread_update (wait areas; not in the brief's list, included because map B8 records no design decision)
- Upstream: `thread_wait` 6446, `thread_update` 6668, the wait-area functions 6219-6700 (per-module wait areas, `TWF_*` flags, retry_every, wait_preds).
- main: `TWF_ASSERT`/`TWF_RETRACT` flags only (pl-incl.jl:1249, 1252); nothing else. j1: none (T: identifiers in comments).
- DESIGN QUESTION: the notify path from `assert`/`retract` into a wait area: (a) as upstream (hooks in clause add/erase call `wait_area` wake-ups under the module lock);
  (b) a global generation counter and every waiter polls on `retry_every` only. RECOMMEND (a) for fidelity; it touches pl-proc.jl clause add/erase, so it goes last and alone.
- Unlocks: FC (1), SW, RW, SG (thread_wait with `retry_every`/`wait_preds`), WT (10 tests, swipl passes 4; also needs library(time)).

## Dependency order
1. R3 policy (reads) and R7/R8 field additions (one struct change: `critical`, `thread.alert`, signal list; the warm daemon restarts by itself).
2. R1 thread table (with the main record), then R2 (current engine).
3. R9 queue table, R10 wrappers, R11 deadline options (qts' pieces plug in; QS, QT, QG, TL, TP unlock here with one OS thread plus R5 for the others).
4. R5 create/join/detach/exit (needs R1, R2; run mechanism chosen first).
5. R6 signals (needs R5, R7, R8).
6. R4 mutexes (needs R2 owner ids, R6 slice handler); R12 thread_local (needs R1); R13 last.
Greedy file order is map.md section 4; this order is the one the rows need.

## Open questions (one line each, for the audit batch)
R1 main thread record (recommend yes); R2 engine lookup (recommend argument plus slot at attach only); R3 read-lock policy for Dict tables (recommend `thread_enabled` gate, locked reads);
R4 system lock (recommend j1's `sys_mutex`); R5 run mechanism (recommend Task, migration named, adopted pthread later); R6 safepoint cadence (recommend counter-based);
R7 `critical` plain Int; R8 alert wake (recommend j1's broadcast after L_ALERT); R9 queue registry (recommend upstream `Table` with the hook);
R10 wrappers over qts' list (recommend port again); R11 implement `OPT_DOUBLE` in `PL_scan_options`; R12 per-thread definitions always on; R13 notify path as upstream.
