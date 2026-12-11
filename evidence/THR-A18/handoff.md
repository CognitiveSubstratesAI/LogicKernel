# THR-A18: collector-thread calls, cleanupThreads, PL_cleanup_fork, C stack guard (edit-only, nothing run) - PIECE 2 DONE

Worktree ~/code/lk-lane-thra3, branch wip/thra3. No Julia, no push, no daemon, lanes.conf untouched.
Commits over 4016f1091: cc5a26daf (UPSTREAM: code + manifest rows + re-fit of the THR-A15 M7 and THR-A17 constructor mutant strings),
2078f0a48 (TEST: r01-r12), bc18cbdc4 (TEST: THR-A18 mutants and cost row), then this DOC commit.
STATE: code, test file (r01-r12), tools/mutants/THR-A18.py (80 rows, mutchk bad 0, TARGETS = A18 test + t2 t3 t4 t7 a3 a7 a15 a17) and the
cost row are committed. NOTHING WAS RUN (edit-only). Next: the gate agent (below).
Piece 2 changes: the unused `_gc_running!` helper deleted; r12 asserts `ld.thread_info === main` (alloc: PL_local_data's constructor takes
`gd.thread.infos[1]`, pl-global.jl:1155) and `require_c_stack(ld, typemax(UInt)) === true` (kills `>=`); r03 got a two-waiter row (one signal wakes
ONE task: kills `all = true`); r08 comment: upstream `PL_get_atom_ex` is `PL_error(ERR_TYPE, ATOM_atom, t)` (pl-error.c:1075) and ERR_TYPE
answers instantiation_error for a variable (pl-error.c:176-177), the Julia `PL_error` does the same (pl-error.jl:396-397): r08's variable
case is right; r10 re-read: `destroyHTable` -> `clearHTable` runs the `QueueFreeHook`, which calls `destroy_message_queue!` (initialized = false)
and sets `queue_refs[i] = nothing`: right.
Mutants: 5 rows `equivalent=` (M53 the GCthread swap lock, single task; M93/M94/M95/M100 require_c_stack and clear_low_c_stack, dead
branch because `stack_avail` is `typemax(UInt)`). NOT LISTED, with reasons in the file header: PL_cleanup_fork (one statement); `req == 0` of
`$gc_wait` (the mutant spins or sleeps forever: TIMEOUT blocks a commit).
Risk spots for the first run: (a) r03's two-waiter row uses a comprehension of `@async begin ... end for _ in 1:2` and counts done tasks
right after `timedwait`; (b) r12 (mutant M99) needs `ld2.GD = gd` as written; (c) the mutants M18 (assert removed) assumes `@assert` is
compiled in (default); (d) M13 `Threads.Condition()` makes `wait` throw in the waiter tasks: killed by an unhandled task error, check the verdict reads KILL not NO VERDICT.
pubscan 4016f1091..HEAD thra18: see the hand-back report.

## Dedup
gapscan (defs.pkl of 11:27) and `git grep -nw` over wip/lane-thrk1 wip/threads-j1 wip/thr-sig1 wip/thr-t18 wip/thr-sup1b wip/stacka
backup/thr-t15-pre-squash HEAD: none of the ported names exists as code on any ref (reinit_threads_after_fork, PL_cleanup_fork,
cleanupThreads, discard_thread, dummy_handler, msg_statistics, GCmain, GCthread, gc_sig_request, signalGCThreadCond, gc_running,
cancelGCThread, signalGCThread, isSignalledGCThread, thread_gc_loop, start_thread_gc_thread, stack_avail, require_c_stack,
clear_low_c_stack). `gc_thread` is only a prolog flag name; `free_prolog_thread` is a call of `freePrologThread!` (wip/threads-j1) and
a comment here.
Skipped, with the reason:
- free_prolog_thread: a call of freePrologThread, defined as `freePrologThread!` on wip/threads-j1 / wip/thr-sig1 only.
- reinit_threads_after_fork: under `O_ATFORK`, which no build defines (pl-thread.c:529, 883). dummy_handler: under USE_TIMER_WAIT
  (the branch taken only when HAVE_SEM_TIMEDWAIT is unset, pl-thread.c:1127), so it is outside the Linux configuration, which
  uses the sem_timedwait branch at pl-thread.c:1306. msg_statistics: inside `#ifdef O_QUEUE_STATS` (pl-thread.c:4919); the
  macro is only tested, and no `#define` was found.
- discard_thread, gc_thread, thread_gc_loop, start_thread_gc_thread, write/release/save/load_thread: need `thread_handle`.
- resizeThreadMax: the kernel's `infos` grows by one (DIVERGES at pl-incl.jl thread_state).
- GCmain: attaches an engine and runs `$gc` (needs PL_thread_attach_engine with attributes). signalGCThread / isSignalledGCThread:
  need `raiseSignal`/`PL_pending` for every signal (the kernel has `raiseGcSignal!` for SIG_GC and SIG_TUNE_GC only).
- get_cpuset / set_affinity: need a list reader and CpuCount; left for a later piece. Windows code, procps and CPU-time helpers,
  markAtoms*MessageQueue* (no atom GC), recursiveMutex*/SimpleMutex wrappers (counting_mutex chain): as in THR-A17's left list.

## What was written (src/pl-thread.jl, section "THR-A18" just before `PL_predicates_from_thread`)
Constants GCREQUEST_AGC/CGC/AB-ORT (1,2,4 as Int), PL_THREAD_CANCEL_FAILED/JOINED/MUST_JOIN (0,1,2 as Int, no @enum), C_STACK_MIN.
Functions (13): gc_sig_request (@assert false for other signals), signalGCThreadCond(gd, tid, sig), gc_running(gd), cancelGCThread(gd, tid),
GCthread(gd) (DIVERGES: pthread_create is not made, upstream's `rc != 0` branch is taken), pl_gc_wait1_va, pl_gc_clear1_va, pl_gc_stop0_va
(the three `$gc_*` predicates, NOT in PL_predicates_from_thread, as the other `_va` ports there), cleanupThreads!(gd), PL_cleanup_fork()
(returns nothing: O_ATFORK/O_PROFILE undefined, no signal mask), stack_avail (= typemax(UInt): CStackSize refuses by name, this is the
`cinfo == NULL` case), require_c_stack(ld, needed), clear_low_c_stack(ld).
Fields (src/pl-incl.jl): PL_thread_info{T} gets `c_stack_low::Bool` (last member; the 13-argument constructor passes `false`, 25 arguments to the
default constructor); thread_state{T} gets gc_id, gc_starting, gc_initialized, gc_requests (Int), `const gc_mutex::ReentrantLock`, `const
gc_cond::Threads.Condition` (made over gc_mutex in the now multi-line `thread_state{T}()` constructor). No new struct, no PL_global_data field.
Manifest: 13 rows after pl_functor_table_in_use (THR-A18 comment).
Side fix (same commit): THR-A17.py CT/new strings and THR-A15.py M7 re-fitted to the longer constructor call (mutchk: A15 47/0 bad, A17 46/0 bad;
A15-M7 had been stale since THR-A17's constructor change).

## Static re-read (no Julia was run)
- where-binding: every `where {T}` function is multi-line (pl_gc_*_va, require_c_stack is one `function ... where {T}` header line, `thread_state{T}()`).
- Constructors: PL_thread_info default constructor now has 25 arguments (13 + 6 + 5 + 1); the outer 13-argument one passes 25; no other
  construction site (`git grep "PL_thread_info{[A-Za-z_]*}("`: pl-thread.jl:145 and :174, 13 arguments). thread_state{T}'s one construction site
  is the multi-line constructor (16 arguments: 10 + 6); pl-setup.jl:730 calls `thread_state{T}()`.
- Callees: SIG_ATOM_GC / SIG_CLAUSE_GC / SIG_PLABORT / SIG_GC (pl-setup.jl, Int), PL_THREAD_RUNNING (pl-incl.jl), _query_gd(ld) (pl-comp.jl:4548),
  PL_get_atom_ex / PL_domain_error / PL_resource_error(ld, ::String) / PL_unify_atom (pl-error.jl, pl-fli.jl), destroyHTable (os/pl-table.jl:383),
  FTRUE/FFALSE, control_t{T}, mk_sym, sym_key, `Threads.Condition(lock)` (GenericCondition{ReentrantLock}).
- Things that could be a test slip: `ld.thread_info === main` for a fresh `PL_local_data{T}(gd)` (r12 asserts it); r08's variable case expects
  `instantiation_error` (swipl's; PL_get_atom_ex here raises type_error through PL_error, which may or may not map an unbound culprit: if the run
  says type_error, pin that with swipl's answer in a comment); r10 relies on destroyHTable running the queue table's free_symbol hook
  (QueueFreeHook) so the queue is `!initialized` and `queue_refs[1] === nothing`; r03/r07 wake a task with `@async` + `yield()` + `timedwait`.
- `pl_gc_wait1_va` spins (as upstream) when the request word holds only bits other than the three: not tested.

## For the gate agent (after piece 2)
fmt, check, test_thr_a18 on three term types, test_type_discipline.jl, `tools/pkgtest_way.sh test/core_lang/test_thr_a18_swipl.jl`, and the
t2/t3/t4/t7/a3/a7/a15/a17 files (they build PL_thread_info and thread_state). Risk spots: the `Threads.Condition` field in thread_state (copying a
database: a lock in a field, as queueTable_mutex already is), JET on the `lock`/`try`/`finally` bodies, `local req::Int` assigned in a `try`.
Merge note: wip/threads-j1 and wip/thr-sig1 also change PL_thread_info and thread_state (conflicts in src/pl-incl.jl at the merge).
Daemon state: none used; lanes.conf not touched.
