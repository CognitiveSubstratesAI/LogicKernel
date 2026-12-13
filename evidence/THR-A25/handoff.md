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

