# THR-A25: pl-thread.c functions with no marker (edit-only, nothing run, no daemon used or held)

Worktree ~/code/lk-lane-thra3, branch wip/thra3, base 2d55dce4f. Pin 18168e629eab (swipl-devel clone ~/dev-zone/swipl-devel).

## (1) The candidate list (derived by running lk_progress.py's own C-name extractor, `upstream_names`, over the pin's pl-thread.c)
263 upstream names; markers `pl-thread.c <name>` on HEAD (src/pl-thread.jl + src/os/pl-locale.jl): 186; no marker: 94.
Markers added by the four refs (one `git show <ref>:src/pl-thread.jl` each, same extractor on the markers): thr-q1 -14, threads-j1 -42, d387 -15, th1-clean -14
(union with HEAD: 238 marked). REMAINING: 51 names. Note: the extractor names a PRED_IMPL by its QUOTED predicate name, so a marker written with the C name
(`# PORT: pl-thread.c gc_wait as pl_gc_wait1_va`) does NOT count for `$gc_wait` (the convention in pl-qlf.c is `# PORT: pl-qlf.c $qlf_dependency as pl_qlf_dependency1_va`).

### Dropped (C line = reason; nothing to port on a Linux build)
- _syscall0 (132): only `#ifdef HAVE_GETTID_MACRO` (glibc without gettid(2)); the kernel's `_os_gettid` is gettid.
- pl_dispatch_sem_init (205): `#ifdef USE_DISPATCH_SEM` (macOS GCD semaphores).
- get_windows_thread (236), close_windows_thread (252), win_thread_initialize (452, PTW32_STATIC_LIB), PL_w32thread_raise (1795 and the 8307 stub): `__WINDOWS__`.
- W32initMutexes (355), deleteMutexes (370), DllMain (383): `USE_CRITICAL_SECTIONS` (Windows).
- dummy_handler (1134): `#if !defined(HAVE_SEM_TIMEDWAIT) && defined(HAVE_SETITIMER)`: Linux has sem_timedwait.
### Written as a NAMED REFUSAL (a kernel piece does not exist; DIVERGES says which)
- reinit_threads_after_fork (910): `O_ATFORK`, "not yet default"; needs fork handling (also: no kernel fork).
- GCmain (7187): the thread body of the GC thread (attaches an engine and runs `'$gc'/0`; the kernel has no collector thread, see THR-A22).
- close_procps_entry (7600), reclaim_procps_entry (7609), open_procps_entry (7633), get_procps_entry (7663), SyncUserCPU (7746, 7773), SyncSystemCPU (7765, 7784):
  the /proc cache and the CPU-time signals of the build WITHOUT PTHREAD_CPUCLOCKS (Linux sets it: cmake/Config.cmake:433); `ThreadCPUTime` here reads the CPU clock.
### To port (rows in test/static_analysis_manifest.jl)
mutex_statistics (413), free_prolog_thread (872), thread_wait_signal (1944), $thread_sigwait (2005), $debug_thread_class (3102: marker rename only, the
function exists), thread_affinity (3548), $sig_unblock (3897), $engine_create (4098), destroy_thread_message_queue (5180), free_qstate (5955), the wait-area group
new_wait_area ... thread_update (6225-6668), $gc_wait/$gc_clear/$gc_stop (7299-7359: marker rename only), $thread_local_clause_count (8189),
$thread_local_predicate_size (8229), is_pointer_like (8762: forwards to pl-gc.jl's, which carries the pl-gc.c marker).
(Where a function turned out not portable or only partly, the "STATE" block below says so.)

## STATE (edit-only, nothing run; no fmt/check/tests as briefed; no daemon used or held; nothing pushed)
Commits on wip/thra3: a2af3d873 (this list), 9f1a3a788 (batch 1), the third (batch 2 + this block). Code in src/pl-thread.jl, section "THR-A25"
before `PL_predicates_from_thread`; rows in test/static_analysis_manifest.jl after the THR-A24 rows (each function has `# PORT:` marker, C line range, DIVERGES).
WRITTEN (24): `_thread_is_pointer_like` (forwards to pl-gc.jl), mutex_statistics + pl_mutex_statistics0_va, pl_thread_affinity3_va (ccall sched_getaffinity),
thread_wait_signal + pl_thread_sigwait1_va (scan of `ld.gc.sig_pending`; the BLOCKING arm is a named refusal), destroy_thread_message_queue!, free_qstate (no-op),
pl_thread_local_clause_count3_va / pl_thread_local_predicate_size3_va (upstream's code up to `getProcDefinitionForThread`, which is a named refusal: ENGINES=OFF form of
pl-proc.c has no per-thread copy). NAMED REFUSALS (NotPortedError, culprit `thread`): free_prolog_thread (needs freePrologThread of the thread-creation lines),
reinit_threads_after_fork (O_ATFORK, fork handling), GCmain, close/reclaim/open/get_procps_entry, SyncUserCPU, SyncSystemCPU, pl_sig_unblock0_va (needs the thread_sig queue).
MARKER RENAMES (existing functions, name only): `$gc_wait`, `$gc_clear`, `$gc_stop`, `$debug_thread_class` (the extractor reads a PRED_IMPL by its predicate name). If
docs/port_inventory.md or a test greps the old marker names (`gc_wait as ...`), re-read it.
LEFT, with reason:
- `$engine_create` (4098): needs PL_open_query + the yield path and the predicate table (A24: on wip/thr-q1); the next piece may write it as a refusal over A24's engine core.
- THE WAIT-AREA GROUP (13 functions + 3 preds, 6225-6668): new_wait_area, free_wait_area, free_thread_wait, ensure_wait_area_module, ensure_waiting_for, register_waiting,
  unregister_waiting, add_wch, add_wait_for_module, thread_wait_preds, unify_modified, thread_wait (PRED), wait_filter_satisfied, signal_waiting_thread, updating,
  signal_waiting_threads, thread_update (PRED). Needs new fields (`ld.thread.waiting_for`, `module.wait`, `alert_cv`/ALERT_LOCK_CV, `LD->thread.wait`) in pl-incl.jl: a struct change, one
  coherent piece; the C is read nowhere yet. Not started for the cap, not for difficulty.
- Windows/macOS/!HAVE_SEM_TIMEDWAIT: dropped above.
RISK SPOTS to look at first when this is run: (a) `pl_thread_affinity3_va`: `return FFALSE` inside `try ... finally` (unlock runs), the buffer is a `Vector{UInt8}` passed as `Ptr{UInt8}`;
(b) `mutex_statistics`: `gd.mutexes[L_MUTEX + 1]` and `gd.thread.mutexes` hold the same counting_mutex objects (link_mutexes), else `lc` is wrong; (c) the `$thread_local_*` bodies end in `throw`: the
return type `foreign_t` is never reached, JET may note it; (d) `_thread_is_pointer_like` relies on `is_pointer_like(::Union{Nothing,Definition})` of pl-gc.jl:35;
(e) the `$` in the marker lines and in docstrings (`'\$gc'`) in strings; (f) `destroy_thread_message_queue!` locks `q.mutex`, which is the lock of `q.cond_var` (message_queue ctor), so `notify` is legal.
GATE ORDER OWED (next steps): fmt; check (Pkg.test-way); a test file for A25 on three term types + test_type_discipline.jl; mutants; test ideas: mutex_statistics output header and a locked mutex
row; thread_affinity read of the current thread's mask equals `Sys.CPU_THREADS` bits set / unify list; refusals raise NotPortedError with the named `what`; thread_wait_signal with sig_pending bit set returns that signal and clears it.
