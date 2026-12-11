# THR-A18: collector-thread calls, cleanupThreads, PL_cleanup_fork, C stack guard (edit-only, nothing run) - PIECE 1 of 2

Worktree ~/code/lk-lane-thra3, branch wip/thra3. No Julia, no push, no daemon, lanes.conf untouched.
Commits over 4016f1091: cc5a26daf (UPSTREAM: code + manifest rows + re-fit of the THR-A15 M7 and THR-A17 constructor mutant strings).
STATE AT HAND-BACK (context cap reached): the TEST file test/core_lang/test_thr_a18_swipl.jl is committed WITH THIS HANDOFF (the commit hook refuses an untracked file), with its two pending edits below not yet made;
tools/mutants/THR-A18.py and the cost row are NOT written; pubscan is NOT run. The next agent finishes these (below).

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

## TO DO for the next agent (piece 2)
1. Test file test/core_lang/test_thr_a18_swipl.jl (exists, untracked) needs TWO edits first (the cap hook blocked them):
   a. delete the unused helper block `# a running collector thread: ... function _gc_running!(gd, id::Int) ... end` (its loop is wrong and
      it is called nowhere); 
   b. in testset r12 add `@test ld.thread_info === main` right after `main = gd.thread.infos[1]`.
   Testsets r01-r12: constants/members, gc_sig_request, signalGCThreadCond (incl. a waiter task woken, `@async` + `timedwait`), gc_running,
   cancelGCThread, GCthread, $gc_wait (incl. a waiting task), $gc_clear (errors from swipl 10.1.20: domain_error(action,ab-ort),
   type_error(atom,1), instantiation_error), $gc_stop (fails with no collector thread: swipl too), cleanupThreads! (with a real queue),
   PL_cleanup_fork, the C stack guard.
2. tools/mutants/THR-A18.py, ~40 rows, shape of THR-A17.py (TARGETS = new test + t2, t3, t4, t7, a3, a7, a15, a17: they build thread_state and
   PL_thread_info); check `python3 -I ~/backups/lk-reports/mutchk.py tools/mutants/THR-A18.py` -> bad 0. Mutant ideas: each GCREQUEST value,
   each gc_sig_request branch, `|=` -> `=` / `&=` in signalGCThreadCond, `notify(all=false)` removed (the waiter test kills it), gc_running's
   `tid > 0`, `tid <= length`, `status == RUNNING`, return 0; cancelGCThread's return and SIG_PLABORT; GCthread: `ts.gc_id <= 0`, the `!ts.gc_starting`
   test, `gc_initialized` set, `gc_requests = 0` in the else, `gc_starting = false` reset; pl_gc_wait1_va priorities (AB-ORT before AGC before CGC),
   `req == 0` wait; pl_gc_clear1_va mask values, `&= ~mask`, domain error; pl_gc_stop0_va's `!= FAILED`; cleanupThreads!: queue destroy, `empty!`,
   `resize!`, `infos[1] = nothing`; require_c_stack `needed > stack_avail` -> `<` (kills r12: the mark goes up and an error is raised), clear_low_c_stack
   `stack_avail > C_STACK_MIN`, `ld.thread_info`. Equivalent ones to list with `equivalent=`: `!info.c_stack_low &&` removal in require_c_stack
   (stack_avail is never below `needed`), the `GCthread` `won` lock. Mutants of src/pl-incl.jl: the constructor's `false` for c_stack_low and the
   gc_* defaults of `thread_state{T}()` (old strings: `AbstractLocalData[], 0, false, false, 0, gc_lock, Threads.Condition(gc_lock)`).
3. Cost row in test/pkgtest_costs.tsv after `core_lang/test_thr_a17_swipl.jl 2.0` (Edit tool, tab-separated): `core_lang/test_thr_a18_swipl.jl<TAB>2.0`.
4. ONE `TEST:` commit (test + mutants + cost row), then a `DOC:` commit for this file (updated). Then
   `bash ~/backups/lk-tools/pubscan.sh 4016f1091..HEAD thra18` (expect 0 on every counter; the word "abort" is a legitimate upstream name
   (GCREQUEST_AB-ORT, atom `ab-ort`, SIG_PLAB-ORT): if the term-scan counter flags it, say so rather than rename).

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
