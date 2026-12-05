# THREADS-SCOPE: upstream thread test files, the builtins they call, and the pl-thread.c functions behind them

Step THR-SCOPE (Sonnet, edit-only, nothing run). Worktree ~/code/lk-thrscope, branch wip/thr-scope, base origin/main 6ef672048.
Upstream pin 18168e62 (`git show 18168e62:src/pl-thread.c`, 8906 lines; pl-mutex.c 796 lines).
Kernel result on main today: 0 of N for all 15 files below (RESULT.md lines 81-118; test_thread_exit has no summary, "script passed").

## 0. Method and what the numbers mean (read first)

- Test calls: grep of each test file plus the library sources the tests load (library/thread.pl, thread_pool.pl, rwlocks.pl) and boot/syspred.pl (thread_create/2, thread_join/1, sig_block/1, sig_unblock/1 are Prolog there and call thread_create/3, thread_join/2).
- Function behind a builtin: PRED_IMPL / FRG entry at the pin; a text-level call graph of pl-thread.c (regex over function text, 269 functions, 44 PRED_IMPL) gives the helpers each builtin reaches. It sees calls inside pl-thread.c only: callers in pl-wam.c / pl-vmi.c (signal poll, `localiseDefinition` at first call of a thread-local predicate) are added by hand below. Macros are not followed.
- "Unmarked" = the 183 functions of PORT_QUEUE.md (section src/pl-thread.c, line 1888): no counted `# PORT:` marker on any of the 19 refs that list read. On main only 12 pl-thread.c entries are counted (pl_thread_self, thread_exit, unify_thread_id, ThreadCPUTime, enableThreads, _PL_mutexes, the predicate-access functions, BeginPredDefs, get_prop_def) plus pl_with_mutex in pl-mutex.c (the single-thread form).
- **Finding that changes the ordering: the queue is stale for the thread block.** Branches outside the queue's ref list carry the thread stack: `wip/threads-j1` (fd9efb4c0, 425 commits ahead of its merge base c832b31e with main, not landed) has counted markers for 160 pl-thread.c / pl-mutex.c entries, and `wip/thr-sig1`, `wip/thr-tl1`, `wip/thr-c1` carry the same names plus four (mprop_enum, mutex_alias_property, message_queue_alias_property, qprop_enum). 39 of the 183 "unmarked" functions have a counted marker there. The brief's "80 of 263 marked" counts `wip/d387` (75) and others, none of them main.
- Status letters used below (per function): **M** counted on main; **J** counted marker on wip/threads-j1 (or thr-sig1/tl1/c1/d387), not on main; **T** no counted marker anywhere, but the identifier appears in the j1 sources (comment or inline logic, for example `# create_thread_message` at pl-queue.jl:853, `timespec_*` folded into a Float64 `WallTime()` at pl-queue.jl:590-618, DIVERGES named); **N** no mention on j1. A name check by C function name: the queue lists predicates by Prolog name (`thread_signal`, `$sig_unblock`, `message_queue_property`), the markers use the C name (`sig_unblock`, `message_property`); with the C name `$sig_unblock`, `message_queue_property`, `$thread_local_clause_count` and `$gc_*` count as J, which the table rows below already apply.
- One name collision is excluded: the queue entry `$debug_thread_class` is the predicate (pl-thread.c:3102); `thread_create` reaches the helper function `debug_thread_class` (:2854, marked on wip/d387), not the predicate.

Test-file codes: TT library/test_thread, TP library/test_thread_pool, QG queue_gc, QS queue_select, QT queue_timeout, TD test_dynamic, TL test_libthread, RW test_rwlocks, SW test_signal_wait, TE test_thread_exit, PR test_thread_profile, TH test_threads, FC thread_wait/test_functor_cache, SG thread_wait/test_thread_signals, WT thread_wait/test_thread_wait.

## 1. Table A: test file, builtins, function behind them

"Tests" = swipl's count from RESULT.md (kernel 0 of the same N). Builtin marker on main: yes only for thread_self/1, with_mutex/2 (single-thread form), thread_exit/1; all others no.

| file | tests (swipl) | thread / mutex / queue builtins it calls (directly, or through the loaded library) | pl-thread.c function behind each (pin line) | marker on main | queue class / owner |
|---|---|---|---|---|---|
| library/test_thread.pl | 10 | concurrent/3, first_solution/3 (library(thread): thread_create/3, thread_join/2, thread_self/1, thread_send_message/2, thread_get_message/1,2, thread_signal/2, message_queue_create/1, message_queue_destroy/1, with_mutex/2) | pl_thread_create (2398), thread_join (2914), pl_thread_self (2770), thread_send_message (5413), thread_get_message (5432/6182), thread_signal (3645), message_queue_create (5754), message_queue_destroy (5797); with_mutex = pl-mutex.c pl_with_mutex | thread_self yes, with_mutex yes (single-thread form), rest no | pl_thread_create C; thread_signal C owner TH1; others counted on d387 / j1 |
| library/test_thread_pool.pl | 4 | thread_pool_create/3, thread_create_in_pool/4, thread_pool_property/2, thread_pool_destroy/1, current_thread_pool/1 (library(thread_pool): thread_create/3, thread_join/2, thread_self/1, thread_property/2, thread_send_message, thread_get_message/1,2,3, with_mutex/2, mutex_destroy/1) | as TT plus thread_property (3405); mutex_destroy = pl-mutex.c (:516) | no | C |
| thread/queue_gc.pl | 8 | message_queue_create/1, message_queue_destroy/1, message_queue_property/2 (enumerates all queues: `message_queue_property(Q, size(_))` with Q unbound), thread_send_message/2, thread_create/3, thread_join/2, garbage_collect_atoms/0 | message_queue_create (5754), message_queue_destroy (5797), message_queue_property (5965; C name message_property), thread_send_message (5413), pl_thread_create, thread_join; garbage_collect_atoms = pl-atom.c (exists on main, the atom collector itself is marked as a pending port in the header of pl-atom.jl; the test only prints a warning when queues are not reclaimed) | no | message_queue_property C owner TH1 (cfile key) |
| thread/queue_select.pl | 1 | message_queue_create/1, thread_send_message/2, thread_get_message/3 (timeout(0), pattern is a frozen variable), message_queue_destroy/1 | get_message (:4963, unify under queue mutex), thread_get_message (6190) | no | C |
| thread/queue_timeout.pl | 4 | message_queue_create/1, message_queue_destroy/1, thread_get_message/3 with timeout(T) and deadline(D) | thread_get_message (6190), process_deadline_options, timeout_options, wait_queue_message, dispatch_cond_wait, cv_timedwait (:4841), get_current_timespec, timespec_* | no | C (timespec_* N/T) |
| thread/test_dynamic.pl | 1 | thread_create/3, thread_join/1 (2 threads run retractall on one dynamic predicate, 10 rounds) | pl_thread_create, thread_join; outside pl-thread.c: the lock sites on clause/generation state (THR-LS1, THR-LS1c) | no | C |
| thread/test_libthread.pl | 5 | concurrent_and/2,3 (library(thread)), thread_property/2 with id(_) and alias(_) | as TT, thread_property (3405), thread_signal (the kill goal path) | no | C |
| thread/test_rwlocks.pl | 5 | with_rwlock/3,4 (library(rwlocks): with_mutex/2, call_cleanup, thread_wait/2 on contention), thread_create/3, thread_self/1, thread_send_message, thread_get_message, message_queue_create/destroy, `:- thread_local` (started/1, read_done/1, read_attempted/1) | as TT plus thread_wait (6447); thread-local: localiseDefinition (:8105), registerLocalDefinition; with_mutex on a named mutex = pl-mutex.c get_mutex / PL_mutex_lock | no | thread_wait C owner TH1 |
| thread/test_signal_wait.pl | 4 | thread_signal/2 to the calling thread, sig_atomic/1, thread_get_message/3 (timeout(0), 0.1), thread_wait/2 (timeout(0)), thread_create/2, thread_join/1, thread_send_message | thread_signal, thread_get_message, thread_wait; sig_atomic = pl-pro.c (on main); executeThreadSignals (:3944, called from the VM poll in pl-wam) | no | thread_wait / thread_signal C owner TH1 |
| thread/test_thread_exit.pl | 0 (script passed) | none itself: it starts a child swipl running http_server + halt/0; the guard `exists_source(library(http/thread_httpd))` and prolog_alert_signal/2 (pl-setup.c:1274) decide whether any test runs | exitPrologThreads (:~1980) in the child; not needed to move the file | n/a | n/a |
| thread/test_thread_profile.pl | 1 | thread_create/3, thread_self/1, thread_send_message/2, thread_get_message/1, thread_join/2, then reset_profiler/0, profiler/2, `$prof_statistics/8`, statistics(cputime) inside the thread | thread core; ThreadCPUTime (marked on main); outside pl-thread.c: the per-thread profiler in pl-prof.c (kernel: NotPortedError startProfiler) | ThreadCPUTime yes, rest no | C |
| thread/test_threads.pl | 25 | thread_create/3 (alias, detached), thread_join/2, thread_self/1, thread_property/2 (alias, detached, status, id, enumeration, error cases), thread_send_message/2, thread_get_message/1, mutex_create/1,2, mutex_lock/unlock/destroy, mutex_property/2, message_queue_create/2 (max_size), message_queue_property/2, current_blob(Id, thread), with_output_to(..., [capture([user_output])]) with 4 writer threads | thread core; thread_property (3405); symbol_thread_handle (blob); copy_local_data (std streams of the creator); mutexes = pl-mutex.c mutex_create1/2, mutex_lock, mutex_unlock, mutex_destroy, mutex_property (j1 only) | no | C |
| thread_wait/test_functor_cache.pl | 1 | thread_create/2 (cpu_count*2 threads), thread_join/1, thread_wait/2 with wait_preds([go/0]); `:- table p/3` called from those threads | thread_wait (6447), the wait-area functions (:6219-6700); outside: tabling inside threads, flag cpu_count | no | C owner TH1 (thread_wait) |
| thread_wait/test_thread_signals.pl | 17 | thread_signal/2 (to self and to a helper thread), sig_pending/1, sig_remove/2, sig_atomic/1, sig_block/1, sig_unblock/1 (boot, calls `$sig_unblock/0`), thread_create/3, thread_join/2, thread_send_message/2, thread_wait/2 (retry_every, wait_preds), prolog_current_frame/1 | thread_signal (3645), sig_pending (3766), sig_remove (3792), `$sig_unblock` (3898), append_signal, close_signals, unblock_signals, executeThreadSignals, signal_is_blocked, thread_wait | no | C owner TH1 (4 predicate entries) |
| thread_wait/test_thread_wait.pl | 10 (swipl passes 4) | thread_wait/2 (options retry_every, db, wait_preds, modified, module), thread_update/2, thread_create/3 (detached), call_with_time_limit/2 (library(time), foreign alarm), set_flag/get_flag, assert/retract wake-up (TWF_ASSERT, TWF_RETRACT: flags already on main in pl-incl.jl:1249,1252) | thread_wait (6447), thread_update (6669), updating, the wait-area functions | no | C owner TH1 |

Kernel today: threads flag is false, `thread_self/1` answers `main`, `with_mutex/2` is `once/1` (pl-mutex.jl:13-22). No thread_create/3, mutex_*, message queue or thread_signal entry is registered on main, which is why each file above ends with kernel result 0 of N.

## 2. Table A2: builtin to function, marker status

| builtin | pin function (line) | main | thread WIP refs | in the 183 queue? |
|---|---|---|---|---|
| thread_self/1 | pl_thread_self (2770) | yes | - | no |
| thread_create/3 (+/2 boot) | pl_thread_create (2398), alloc_thread, start_thread, copy_local_data | no | J (pl_thread_create, alloc_thread, start_thread, copy_local_data) | pl_thread_create, alloc_thread, start_thread: C |
| thread_join/2 (+/1 boot) | thread_join (2914), pthread_join_interruptible | no | J | pthread_join_interruptible: C |
| thread_detach/1, is_thread/1, thread_property/2, thread_exit/1 | :2990, :3515, :3405, :3029 | thread_exit yes, others no | J | no |
| thread_send_message/2,3; thread_get_message/1,2,3; thread_peek_message/1,2 | :5413/5420, 5432/6182/6190, 5455/6201 | no | J | queue_message, wait_queue_message, cv_timedwait, dispatch_cond_wait: C |
| message_queue_create/1,2; message_queue_destroy/1; message_queue_property/2; message_queue_set/2; is_message_queue/1 | :5754/5772, 5797, 5965, 6089, 5836 | no | J (C name message_property) | message_queue_property C owner TH1 |
| thread_signal/2; sig_pending/1; sig_remove/2; `$sig_unblock/0` | :3645, 3766, 3792, 3898 | no | J | all four C owner TH1 |
| thread_wait/2; thread_update/2 | :6447, :6669 | no | none (T: identifier in comments only) | C owner TH1 |
| mutex_create/1,2, mutex_lock, mutex_trylock, mutex_unlock, mutex_destroy, mutex_property (pl-mutex.c) | pl-mutex.c :257-622 | no (only pl_with_mutex) | J (26 entries) | pl-mutex.c has 12 unmarked C functions: destroy_mutex, initMutexRef, initMutexes, load_mutexref, mutex_alias_property, mutex_create, mutex_status_property, release_mutexref, save_mutexref, unalloc_mutex, unalloc_mutex_symbol, write_mutexref |
| thread_local predicates | localiseDefinition (8105), registerLocalDefinition, cleanupLocalDefinitions, `$thread_local_clause_count/3` (8190) | no | J | localiseDefinition, registerLocalDefinition, cleanupLocalDefinitions: C |

## 3. Table B: each unmarked function that a test file needs, by number of test files

Only functions reached from the builtins above (74 of the 183). Files column uses the codes in section 0. Status letter as defined there. Grouped where the file set is identical (sorted by files unlocked, high to low).

| group | files | functions (status) |
|---|---|---|
| B1 | 14 (all but TE) | free_thread_message (N), carry_timespec_nanos (T), get_current_timespec (T) |
| B2 | 13 (all but TD) | cv_timedwait (J), timespec_diff (N), timespec_msecs (N), timespec_sign (N), timespec_add (T), timespec_add_double (T), timespec_cmp (T), timespec_set_dbl (T) |
| B3 thread core | 12: TT TP QG TD TL RW SW PR TH FC SG WT | J: alloc_thread, cleanupLocalDefinitions, destroy_thread_message_queue, freeThreadSignals, free_thread_info, pl_thread_create, set_thread_completion, start_thread. T: free_prolog_thread, initialise_thread, maybe_free_local_data, set_os_thread_name, set_system_thread_id. N: ThError, clean_ld_free_list, free_local_data, init_predicate_references, ldata_in_use, resizeThreadMax, round_pages, set_affinity, get_cpuset, set_os_thread_name_from_charp. Windows-only branches inside the same group (no test needs them): close_windows_thread, get_windows_thread |
| B4 | 11: TT TP QG QS QT TL RW SW PR TH SG | dispatch_cond_wait (J), get_message_queue (J), get_message_queue_unlocked (J), release_message_queue (J) |
| B5 | 11: TT TP QG TD TL RW SW PR TH FC SG | pthread_join_interruptible (J), threadName (N), unify_engine_status (T) |
| B6 | 10: TT TP QG QS TL RW SW PR TH SG | queue_message (J), wait_queue_message (J), create_thread_message (T) |
| B7 | 7: TT QG QS QT TL RW TH | free_queue_symbol (N) |
| B8 wait areas | 5: RW SW FC SG WT | thread_wait (T), new_wait_area, free_wait_area, add_wait_for_module, add_wch, ensure_wait_area_module, ensure_waiting_for, register_waiting, unregister_waiting, thread_wait_preds, unify_modified, wait_filter_satisfied (all N) |
| B9 thread_signal | 4: TT TL SW SG | thread_signal, alertThread, is_alive, PL_thread_raise (all J) |
| B10 | 2: QG TH | message_queue_property (J by C name message_property) |
| singles | SG | append_signal, close_signals, sig_pending, sig_remove, unblock_signals, `$sig_unblock` (all J) |
| | RW | localiseDefinition, registerLocalDefinition (J) |
| | WT | thread_update (T), updating (T) |

Counts: 74 functions needed by at least one file: 27 J, 18 T, 29 N (before removing the Windows-only and affinity/naming entries, 12 of the N/T count). 109 of the 183 are needed by none of the 15 files: GC thread (GCthread, GCmain, signalGCThread, `$gc_wait`/`$gc_clear`/`$gc_stop`), engines (`$engine_create`, `PL_set_engine`, `_PL_switch_engine`, `PL_destroy_engine`), atom/functor/predicate "in use" statistics, queue blob save/load/write/mark (save_message_queue, load_message_queue, write_message_queue_ref, markAtoms*), cleanup/fork (cleanupThreads, reinit_threads_after_fork, PL_cleanup_fork), Windows/procps/Apple branches (DllMain, PL_w32thread_raise, W32initMutexes, attachConsole, *_procps_entry, pl_dispatch_sem_init), recursive mutex fallbacks, `$thread_sigwait`, thread_affinity, mutex_statistics, `$debug_thread_class`.

J functions with a VM-side caller that the call graph does not see (needed by SG, SW, TT, TL, listed under "not needed" by the script but required in fact): executeThreadSignals, signal_is_blocked, updatePendingThreadSignals, cleanThreadSignals, halt_grace_time (all J), and for thread-local predicates destroyLocalDefinitions, new_ldef_vector, free_ldef_vector, sizeof_local_definitions, unregisterLocalDefinition (J).

Things outside pl-thread.c, per file:
- pl-mutex.c real mutexes and with_mutex (main has the single-thread form): TH, TP, TT, RW.
- Lock sites on shared kernel state, THR-LS1 (wip/thr-ls1) and THR-LS1c (wip/thr-ls1c, generation lock): every file that starts a second thread; TD needs them most (concurrent retractall).
- pl-prof.c per-thread profiler: PR. library(time) alarm (foreign, own scheduler thread): WT. process_create, http, prolog_alert_signal: TE. Tabling inside threads: FC. Atom GC (queue blobs): QG, whose gc tests only warn. Per-thread stream capture for with_output_to: TH.

## 4. Greedy order (smallest added set first; "unmarked" = T and N, J = counted on a WIP ref, needs landing)

Cumulative tests use swipl's count (96 tests in the 14 files that have a summary).

| # | file | newly needed unmarked | newly needed J | cumulative upstream tests |
|---|---|---|---|---|
| 1 | queue_timeout (QT, 4) | 11: carry_timespec_nanos, free_queue_symbol, free_thread_message, get_current_timespec, timespec_add, timespec_add_double, timespec_cmp, timespec_diff, timespec_msecs, timespec_set_dbl, timespec_sign | 5: cv_timedwait, dispatch_cond_wait, get_message_queue, get_message_queue_unlocked, release_message_queue | 4 |
| 2 | queue_select (QS, 1) | 1: create_thread_message | 2: queue_message, wait_queue_message | 5 |
| 3 | test_thread_profile (PR, 1) | thread core: 13 (B3 N/T) + threadName, unify_engine_status | 9 (B3 J, pthread_join_interruptible) | 6 (also needs pl-prof.c) |
| 4 | test_dynamic (TD, 1) | 0 | 0 | 7 (also needs lock sites) |
| 5 | test_thread_pool (TP, 4) | 0 | 0 | 11 (needs pl-mutex.c) |
| 6 | test_libthread (TL, 5) | 0 | 4: B9 | 16 |
| 7 | library/test_thread (TT, 10) | 0 | 0 | 26 |
| 8 | queue_gc (QG, 8) | 0 (message_queue_property counts J) | 0 | 34 |
| 9 | test_threads (TH, 25) | 0 | 0 | 59 (needs pl-mutex.c) |
| 10 | test_functor_cache (FC, 1) | 12: B8 | 0 | 60 |
| 11 | test_signal_wait (SW, 4) | 0 | 0 | 64 |
| 12 | test_rwlocks (RW, 5) | 0 | 2: localiseDefinition, registerLocalDefinition | 69 |
| 13 | test_thread_signals (SG, 17) | 0 | 6: `$sig_unblock` and the five singles | 86 |
| 14 | test_thread_wait (WT, 10, swipl 4) | 2: thread_update, updating | 0 | 90 (also needs library(time)) |

Shape of the order: step 1-2 (queues, one OS thread, timeouts) need only the 12 unmarked queue/time helpers; step 3 is the single large block (thread core, 15 unmarked + 9 J) after which 7 files (TD TP TL TT QG TH, and PR) need nothing more from pl-thread.c except B9 and B10; B8 (12 N functions, thread_wait/thread_update) is the last real block and unlocks FC, SW, RW, SG, WT together.
The three most valuable first functions by files unlocked: free_thread_message / get_current_timespec / carry_timespec_nanos (14 files each, small), cv_timedwait with the other timespec helpers (13 files), and the thread-core group led by pl_thread_create with alloc_thread and start_thread (12 files).

## 5. Which design decision each function waits on (existing notes)

- Thread core (B3, B5), message queue wait functions (B2, B4, B6), signals (B9, singles): TH1/design.md section 2 (one dedicated OS thread per Prolog thread; mechanism to be fixed by probe TH1-0, marked [Q]; blocking waits through Threads.Condition with the 250 ms cv_timedwait slice) and section 6 steps C, D, F; locks first: section 6 step B (THR-LS1, THR-LS1c handoffs). The `timespec_*` family waits on a decision the notes name only as DIVERGES in pl-queue.jl:590 (Float64 seconds in place of `struct timespec`); whether those 9 helpers get counted markers or stay folded is not stated in TH1/design.md or the THR-Q1 handoff.
- Thread-local predicates (localiseDefinition and friends): TH1/design.md section 6 step E; THR-K1 notes Q1 (O_ENGINES on, setThreadLocalDefinition keeps the `#else` branch until THR-TL1).
- Mutex ownership by the calling thread (TH, TP, RW): THR-FLIP-1 state.md item (1) THR-M2 (sys_mutex, PL_mutex_lock with 250 ms slices).
- Registration of the thread predicates (PL_predicates_from_thread_create): THR-FLIP-1 state.md items (2)-(4) and THR-FLIP-1b (B).
- thread_wait / thread_update (B8): TH1/design.md section 6 step H lists them (pl-thread.c:6219-6700) with `$debug_thread_class`; no design decision recorded beyond the step name, so "none found" for the wait-area design itself.
- GC thread, `$gc_*`, engines, `$thread_sigwait`, affinity: not needed by these 15 files; TH1/design.md step I names a design note owed for the quiesce mechanism.
