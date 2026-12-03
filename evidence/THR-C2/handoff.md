# THR-C2 handoff

## THR-C2a (2026-12-03, Opus, edit-only; FORCED hand-back by the 150k cap hook during reading: NO CODE WRITTEN)
Branch wip/thr-c1 tip 6215458e unchanged (no src/test/tools edit). This file is the only output. ~/backups/lk-reports/thr_c2a.md was
created at the start (cap hook now blocks writes outside /evidence/: the dispatcher copies this block there).

### Facts read at the pin 18168e62 (C line numbers are the pin's; `git show 18168e62:src/pl-thread.c`)
- freePrologThread (pl-thread.c:722-868): L_THREAD { RUNNING -> EXITED; acknowledge = exit_requested == EXIT_REQ_PROCESS }; exit hooks
  (PLEV_THIS_THREAD_EXIT if LD == ld, PLEV_THREAD_EXIT); cleanupLocalDefinitions, releaseReservedAtoms, freeStacks, freeThreadSignals;
  statistics cputime/inferences; joined_by_creator (creator alive and seq ids equal); L_THREAD { threads_finished++, thread_cputime; 
  destroy_thread_message_queue; thread_data = NULL; has_tid = false }; acknowledge -> pthread_detach; `detached || acknowledge` ->
  free_thread_info; ld->thread.info = NULL; acknowledge -> sem_post(sem_canceled).
- NO unlock_mutexes_of_thread AT THE PIN. It is 11.1.0 only (af9e2e7e pl-mutex.c:493-520, called from af9e2e7e pl-thread.c:782-786
  `if (!info->is_engine && info->has_tid && pthread_equal(...)) unlock_mutexes_of_thread()`). At the pin the same loop is inline in
  mutex_unlock_all (pl-mutex.c:472-489). ORACLE (probe below): 10.1.20 keeps a dead thread's mutex LOCKED; 11.1.0 unlocks it.
- exitPrologThreads (pl-thread.c:1161-1390): sem_init(0); for i in 1..highest_id, info && thread_data && i != me: FAILED/EXITED/EXCEPTION ->
  CAS joining_by 0->me and pthread_join; RUNNING && !is_engine -> exit_requested = EXIT_REQ_PROCESS; info->cancel hook (none in K);
  PL_thread_raise(i, SIG_PLHALT) -> canceled++. Linux build = HAVE_SEM_TIMEDWAIT branch (1297-1314): sem_timedwait until
  now + halt_grace_time() (flag halt_grace_time, default 1.0; halt_grace_time() at 1142-1159). If canceled left: list the RUNNING
  non-me threads, print_message(informational, threads_not_died(List)); rc = !canceled. threads_ready = false.
- PL_cleanup (pl-init.c ~1985-1997): after CLN_FOREIGN and emptyStacks: `if (!exitPrologThreads()) { if (reclaim_memory) Sdprintf(WARNING ...) }`
  then CLN_IO. K's PL_cleanup (src/pl-init.jl:43-74) has a DIVERGES line naming exitPrologThreads left out (line 29): insert the call between
  CLN_FOREIGN (line 61) and CLN_IO (line 63); haltProlog passes PL_CLEANUP_NO_RECLAIM_MEMORY so the warning branch is dead.
- PL_thread_raise (pl-thread.c:1907-1937): tid in range, status not UNUSED/RESERVED, ld = thread_data, rc = ld && magic &&
  raiseSignal(ld, sig) && alertThread(info) != false.
- alertThread (pl-thread.c:1832-1890): if ld->thread.alert.type: under L_ALERT, ALERT_QUEUE_RD -> cv_broadcast(queue->cond_var),
  ALERT_QUEUE_WR -> cv_broadcast(queue->drain_var), done -> true; (ALERT_LOCK_CV only with STDC_CV_ALERT: leave out); else
  pthread_kill(SIG_ALERT) (no Julia equivalent: return -1, "alerting disabled", which `!= false` still counts as success).
- dispatch_cond_wait (pl-thread.c:4895-4916): sets LD->thread.alert.obj.queue/type (RD or WR) before cv_timedwait, clears both under L_ALERT after.
- halt_handler (pl-setup.c:858-867): `if (!raise_halt_exception(GD->halt.status, true)) { Sdprintf("Failed to raise unwind(halt(%d))\n", ...); <the unwind-to-top raise, K src/pl-pro.jl:155>(); }`;
  the unwind-to-top handler (852-856) calls that raise. Both registered PL_SIGSYNC at pl-setup.c:934-935 (name withheld in prose: the D-0164 term grep; see question 2).
- Constants: pl-thread.h:75-76 EXIT_REQ_PROCESS 1, EXIT_REQ_THREAD 2; :212-213 ALERT_QUEUE_RD 1, ALERT_QUEUE_WR 2; :270 L_ALERT 28 (K has
  L_ALERT in src/pl-incl.jl:3975); pl-incl.h:1041 ALERT_EXITREQ 0x008. updateAlerted (pl-wam.c:226): `if (ld->thread.exit_requested) mask |= ALERT_EXITREQ`.
- At the pin NOTHING reads ALERT_EXITREQ (git grep: only the define and the set); exit_requested readers: freePrologThread 752, start_thread 2230,
  pl-pro.c:205-213 (REPL loop), pl-trace.c:302-304 (sets EXIT_REQ_THREAD), :1945. Cancellation is SIG_PLHALT + the alert wake, cooperative.
- The mutex lock wait (pl-mutex.c:347-380) is pthread_mutex_timedlock in 250 ms slices calling PL_handle_signals: THAT is the mutex-wait wake;
  K's src/pl-mutex.jl is still the single-thread form (PL_mutex_lock:185): owned by lane THR-M1 (wip/thr-m1): do NOT edit it here.
- The join wake: K's pthread_join_interruptible (src/pl-thread.jl:1797) already slices 250 ms (timedwait pollint 0.01 on istaskdone) and calls
  PL_handle_signals: a joinee's exit ends the wait within 10 ms; an exit request to the JOINER is seen at the next slice. Nothing to add but rows.

### Kernel sites read (wip/thr-c1 6215458e)
- src/pl-thread.jl: pl_thread_exit1_va 317-349 (thread_exit/1 DONE: raises unwind(thread_exit(T)); start_thread opens the goal with
  PL_Q_EXCEPT_THREAD_EXIT 1642-1643; set_thread_completion 1585-1611 maps it to EXITED); freePrologThread! 593-624 (engine form only);
  _destroy_engine! 631-640; free_thread_info 1550-1566; start_thread 1621-1682 (its `finally` 1673-1680 does threads_finished++ and
  free_thread_info if detached: these MOVE into freePrologThread!); pthread_join_interruptible 1797; pl_thread_join 1814.
- Engines: _create_engine 545-562 does NOT count threads_created and makes engines detached=true (3rd positional arg): so in the
  completed freePrologThread! keep `threads_finished++` and the free_thread_info/`ld.thread_info = nothing` tail for `!info.is_engine`
  only, as a named DIVERGES "THE ENGINE TAIL (DIVERGES)" (path: count engines in _create_engine and let freePrologThread! free them; row:
  statistics after engine_destroy). This keeps the engine suite's path unchanged (unrun branch: minimise risk).
- src/pl-queue.jl: CV_* 567-575; cv_timedwait 591-636 (Timer + wait(cond); is_signalled -> CV_INTR); dispatch_cond_wait 641-647 (add the
  alert fields here); queue_message! 759 and get_message! ~915 handle CV_INTR -> MSG_WAIT_INTR (callers then PL_handle_signals).
- src/pl-setup.jl: handleSignals 259-280 dispatches via _dispatch_gc_signal (~228-248) which THROWS NotPortedError for any sig other than
  SIG_GC/SIG_TUNE_GC: ADD SIG_PLHALT -> halt_handler and the unwind-to-top signal -> its handler (ports of pl-setup.c 852-867; SIGH_* tokens
  exist 391-393; SIG_PLHALT 341). raise_halt_exception(ld, status, force) (src/pl-pro.jl:189) and the unwind-to-top raise (src/pl-pro.jl:155) exist.
- src/pl-gc.jl:1306 raiseGcSignal!(ld, sig) IS raiseSignal (sets the sig_pending bit + ALERT_SIGNAL, any sig): use it in PL_thread_raise.
- src/pl-wam.jl:211 updateAlerted: add `ld.thread_exit_requested != 0 && (mask |= ALERT_EXITREQ)` and drop "exit requests" from its list of masks left out;
  src/pl-incl.jl:2011 names ALERT_EXITREQ left out: add `const ALERT_EXITREQ = Int32(0x008)` with `# PORT: pl-incl.h ALERT_EXITREQ`.
- Struct changes (one constructor site each): PL_local_data (src/pl-global.jl:952, fields end 1125, the one positional constructor
  `_bare_local_data` 1138-1270): append `thread_alert_type::Int` (0) and `thread_alert_queue::Union{Nothing, message_queue{T}}` (nothing;
  message_queue is in src/pl-incl.jl:2941, included before pl-global.jl: no forward reference). thread_state (src/pl-global.jl:268-279,
  constructor thread_state{T}() 276): append `const sem_canceled::Channel{Int}` (Channel{Int}(typemax(Int))) for upstream's static
  sem_canceled (sem_post = put!, sem_timedwait = timedwait(() -> isready(ch), remaining) + take!, sem_init(0) = drain). A changed struct
  restarts the daemon (25-min precompile): batch both struct edits in one commit.
- PL_cleanup halt path: src/pl-init.jl:61-63. PL_halt's O_PLMT forward of a halt from a non-main thread (src/pl-fli.jl:1898-1904 DIVERGES (b))
  stays for SIG1 (needs PL_thread_raise to thread 1).
- Helpers: PL_get_prolog_flag(gd, ld, name::T, value) src/os/pl-prologflag.jl:713; PL_get_float(ld, t) src/pl-fli.jl:1699; PL_unify_list 190,
  PL_unify_nil 210, PL_copy_term_ref 131; printMessage(ld, severity::Symbol, msg) src/pl-error.jl:1117; Pause src/os/pl-os.jl:130;
  `_message_term(ld, name, args...)` builds a compound (used by start_thread).

### ORACLE PROBES (swipl 10.1.20 ~/.local/bin/swipl unless named; 2026-12-03)
- m1 (10.1.20): `mutex_create(M), thread_create(mutex_lock(M), T), thread_join(T,S)` -> S = true, mutex_property(M, status(X)) X = locked(<thread>(2,..),1), mutex_trylock(M) fails.
- m1 (11.1.0 ~/.local/swipl-pin2-af9e2e7e/bin/swipl): true, unlocked, trylock succeeds.
- p1 thread_create(thread_exit(foo),T), join -> exited(foo). p6 an at_exit hook reading thread_property(status) sees exited(foo) (completion is set before the hooks).
- p2 `thread_create((thread_at_exit(write(b)), thread_at_exit(write(c))), T, [at_exit(write(a))])`, join -> output `cba`, status true (later hooks first).
- p3 a thread in thread_get_message(_) under catch/3 at halt(3): caught(unwind(halt(3))), process exit 3. p4 a busy (repeat,fail) thread at halt(0):
  caught(unwind(halt(0))), exit 0 (C polls the alert in the VM: K needs SIG1's polls for this one). p5 a busy thread plus a thread joining it, halt: exit 0, no message.
- p7 throw(bar) -> exception(bar); fail -> false; true -> true.

### DESIGN QUESTION (numbered; recommendation first)
1. Mutex release at thread exit. The brief asks for unlock_mutexes_of_thread "following the 10.1.20 pin", but the pin has no such call: 10.1.20 leaves
   the dead thread's mutex locked (m1), 11.1.0 unlocks. Options: (a) RECOMMENDED follow the pin: no unlock in freePrologThread!; a row pins the 10.1.20
   answer (status locked(<thread>,1), trylock fails) with the 11.1.0 answer in a comment, and a comment at freePrologThread! naming af9e2e7e
   pl-thread.c:782-786 as the 11.1.0 addition for the af9e2e7e sync (it needs THR-M1's real mutexes anyway); (b) port the 11.1.0 call now (pin skew,
   and it touches src/pl-mutex.jl which THR-M1 owns). Taking (a) unless the dispatcher says otherwise.
2. The unwind-to-top handler of pl-setup.c:852 and its signal carry upstream identifiers that contain a D-0164 scan term (the kernel already
   has them in src/pl-pro.jl and src/pl-setup.jl). Options: (a) RECOMMENDED port it with the upstream name, listed as a tolerated identifier
   like EXCEPT_ABORT; (b) port only halt_handler in THR-C2 and leave the other arm to SIG1. Needs the dispatcher's word before piece 3.

### PLAN FOR THE NEXT AGENT (THR-C2b, Opus, edit-only), one commit per piece, subjects end `(swipl-devel 18168e62)`
1. Constants + state (one commit, struct change): ALERT_EXITREQ (pl-incl.jl), EXIT_REQ_PROCESS/EXIT_REQ_THREAD and ALERT_QUEUE_RD/ALERT_QUEUE_WR
   (pl-thread.h: put in src/pl-thread.jl or pl-queue.jl, PORT markers `# PORT: pl-thread.h EXIT_REQ_PROCESS` one name per marker), the two
   PL_local_data fields + constructor values, thread_state.sem_canceled + constructor, updateAlerted's ALERT_EXITREQ line.
2. dispatch_cond_wait alert fields (pl-queue.jl 641) + alertThread + PL_thread_raise (src/pl-thread.jl, PORT markers). alertThread DIVERGES: the
   broadcast is made AFTER L_ALERT is released, holding the condition's lock (Julia's notify needs it; the waiter holds the queue lock while it
   takes L_ALERT in dispatch_cond_wait's tail: taking the queue lock under L_ALERT would block forever by lock order); a broadcast to a waiter
   that has left is a spurious wake (each rescans), as the C's LOCK_CV comment accepts; no pthread_kill: return -1.
3. halt_handler + the unwind-to-top handler (pl-setup.jl, PORT markers, UPSTREAM header already names pl-setup.c) and the two arms in _dispatch_gc_signal
   (update its DIVERGES line). halt_handler's Sdprintf goes to `_qlf_Sdprintf!(ld, ...)` as freePrologThread! does.
4. freePrologThread! completed (acknowledge, threads_finished++ and free_thread_info moved from start_thread's finally, ld.thread_info = nothing,
   sem_post; engine tail DIVERGES as above; the pin/11.1.0 mutex comment). start_thread's finally keeps only `freePrologThread!(gd, ld, info)`.
5. halt_grace_time + exitPrologThreads (pl-thread.c) + the call in PL_cleanup (pl-init.jl: the UPSTREAM header of pl-init.jl needs no new C file;
   the DIVERGES line 29 loses "exitPrologThreads (one thread)"). threads_ready has no field (name it). info->cancel has no field (no foreign cancel hook).
6. Rows in test/thread/test_thread_create.jl (tc13...): exit statuses (p1/p6/p7 extend tc02: at_exit sees exited(foo)); at_exit order via the
   `at_exit` option + PL_thread_at_exit is not Prolog-callable: use the option plus a goal that registers `thread_at_exit/1` ONLY if it is
   registered in K (check `"thread_at_exit"` per-file in src/pl-event.jl; else pin one hook); PL_thread_raise(gd, tid, SIG_PLHALT) with
   gd.halt_status = 3 on a thread blocked in thread_get_message under catch -> join gives exception(unwind(halt(3))) (p3 analogue); exitPrologThreads
   with one blocked thread returns true and the thread record is freed (acknowledge); the mutex row per question 1 (m1); a joiner blocked on a
   blocked thread: raise SIG_PLHALT on both. Expected values from the probes above.
7. tools/mutants/THC2.py (format of THC1.py; each `old` exactly once, python3 -I count; TARGETS test_thread_create.jl, test_queues_swipl.jl,
   test_engines_swipl.jl, test_thread_exit_swipl.jl (D-0238)); `python3 -I tools/test_mutate_ci.py`; manifest rows (test/static_analysis_manifest.jl)
   for alertThread, PL_thread_raise, halt_handler, the unwind-to-top handler, halt_grace_time, exitPrologThreads; tools/port_check.jl SPLIT_PORTS if a
   pl-thread.c port lands outside src/pl-thread.jl/pl-queue.jl; docs/architecture.md QUEUES WAKE-LATER: the exit/cancel half closed.
8. End checks: git diff --check; bash ~/backups/lk-tools/pubscan.sh fafe85ad..HEAD; forward-type and one-line-`where` scans.

LEFT after THR-C2: SIG1 (VM polls so a busy thread sees SIG_PLHALT: p4; thread_signal/2; PL_halt from a non-main thread), TL1 (reload_generation
move + bench), FLIP, WAIT1, GC1, the Julia gate. No daemon was used by this agent.

## THR-C2b (2026-12-03, Opus, edit-only) progress
Pieces done, one commit each on wip/thr-c1: 1 4ed51c1f (constants, alert fields, sem_canceled), 2 e47e21f4 (alertThread, PL_thread_raise,
dispatch_cond_wait), 3 d6aa530a (halt_handler + SIG_PLHALT arm), 4 6b8128ae (freePrologThread! completed), 5 158b7610 (halt_grace_time,
exitPrologThreads, PL_cleanup call). FORCED HAND-BACK by the 150k cap hook at the start of piece 6. Report: ~/backups/lk-reports/thr_c2b.md
(pieces 1-5 listed there; the cap hook blocks writes outside /evidence/: the dispatcher copies this block there).

### Sites (file, C name)
- src/pl-incl.jl ALERT_EXITREQ (after ALERT_INFERENCELIMIT); src/pl-wam.jl updateAlerted (+ ALERT_EXITREQ line).
- src/pl-thread.jl: EXIT_REQ_PROCESS, EXIT_REQ_THREAD, ALERT_QUEUE_RD, ALERT_QUEUE_WR (after holdsLock); freePrologThread! (completed);
  start_thread's finally = the call only; halt_grace_time, exitPrologThreads, alertThread, PL_thread_raise (in that order, just before
  `# PORT: pl-thread.c thread_join as pl_thread_join`).
- src/pl-global.jl: PL_local_data.thread_alert_type / thread_alert_queue (+ _bare_local_data; 171 = 171 by measure14_fieldcount.py);
  thread_state.sem_canceled::Channel{Int} (+ thread_state{T}()).
- src/pl-queue.jl dispatch_cond_wait (alert fields; gd = _query_gd(ld) taken before the wait).
- src/pl-setup.jl halt_handler (before _dispatch_gc_signal) + the SIG_PLHALT arm; the other signal's handler NOT written (decision 2).
- src/pl-init.jl PL_cleanup: exitPrologThreads(gd, ld) after CLN_FOREIGN; DIVERGES (2) no longer lists it.

### LEFT for the next agent (THR-C2c, edit-only)
6. Rows in test/thread/test_thread_create.jl (tc13...). Helpers there: _tc_kernel, _create(ld, goal, opts...), _join, _ref, _c, _s, _i,
   _wait_done, _tc_blocked_by; TCGD/TCLD. tc02 already has true/fail/throw(foo)/thread_exit(bar). TO CHECK FIRST (one grep): whether
   thread_property/2 and thread_at_exit/1 are registered predicates (PL_predicates_from_thread* in src/pl-thread.jl, src/pl-event.jl);
   if not, the at_exit rows use only the `at_exit(G)` option of thread_create (p2's order row then needs two hooks: the option plus
   LK.PL_thread_at_exit from Julia is NOT Prolog: pin one hook). Rows planned: (a) at_exit option sees status exited(foo) (p6) via
   thread_send_message(main, ...) in the hook; (b) PL_thread_raise(gd, tid, LK.SIG_PLHALT) with gd.halt_status = 3 on a thread blocked
   in thread_get_message(tc_q, _) under catch(..., E, true) that sends E to main: E = unwind(halt(3)) (p3); (c) exitPrologThreads(TCGD,
   TCLD) with one blocked thread: returns true, the thread's record freed (gd.thread.infos[tid] === nothing: acknowledge), its
   thread_exit_requested was EXIT_REQ_PROCESS, gd.thread.sem_canceled drained; (d) the mutex row (m1, decision 1): mutex_lock in a thread,
   join true, mutex still locked by it, trylock from main fails; 11.1.0 answer (unlocked, trylock succeeds) in a comment; (e) a joiner
   blocked on a blocked thread: raise SIG_PLHALT on both. Reset gd.halt_status = 0 after rows (b)/(c). Header line: add tc13.. to the row list.
7. tools/mutants/THC2.py (format of tools/mutants/THC1.py; each `old` EXACTLY ONCE, python3 -I count; TARGETS test/thread/test_thread_create.jl,
   test/core_lang/test_queues_swipl.jl, test/core_lang/test_engines_swipl.jl, test_thread_exit_swipl.jl (find its path)); candidate
   mutants: updateAlerted ALERT_EXITREQ line; dispatch_cond_wait clear; alertThread RD/WR swap and `done && return 1`; PL_thread_raise
   `!= 0`; halt_handler arm; freePrologThread! `acknowledge` test, `!info.is_engine` count, `put!`; exitPrologThreads `canceled += 1`,
   EXIT_REQ_PROCESS set, the drain loop. Manifest rows (test/static_analysis_manifest.jl) for alertThread, PL_thread_raise, halt_handler,
   halt_grace_time, exitPrologThreads. `python3 -I tools/test_mutate_ci.py`. docs/architecture.md QUEUES WAKE-LATER: the exit/cancel half closed.
8. End scans: git diff --check; bash ~/backups/lk-tools/pubscan.sh fafe85ad..HEAD; forward-type and one-line-`where` scans over
   src/pl-thread.jl, pl-queue.jl, pl-setup.jl, pl-init.jl, pl-global.jl, pl-incl.jl, pl-wam.jl.

### Risks by reading (unrun)
- exitPrologThreads leaves its foreign frame open when a thread did not end (as upstream; the process ends there): with the halt seam
  off (tests) the frame stays open on the caller's local data. Only on the timeout path.
- exitPrologThreads's join case sets joining_by = me on an ended-but-unfreed thread (CAS as upstream): a later thread_join from a test that
  halted through the seam would see "Already being joined". Race window only.
- alertThread's broadcast after L_ALERT: a spurious wake of a later waiter is possible (rescans); the waiter set alert fields before the
  wait while holding the queue mutex, so a raise between set and wait reaches it once the mutex is released in wait().
- halt_handler and dispatch_cond_wait use _query_gd(ld): an error if ld.GD is nothing (a wait outside a query).
- The engine path of freePrologThread! now takes L_THREAD for the status change and reads thread_creator (nothing for engines).

## THR-C2c (2026-12-03, Sonnet, edit-only) progress: pieces 6-8 done, nothing run
Commits on wip/thr-c1: 709f291e rows tc13-tc19 (test/thread/test_thread_create.jl), b192b1c1 rows strengthened for the mutants (alertThread 1 / -1,
a RESERVED record raised, a stale sem_canceled token, elapsed < 0.9 s, halt_grace_time 1.0 / 2.5, an engine left alone), a9ae6b49 tools/mutants/THC2.py
(28 mutants, 3 declared equivalent: FP1 the status lock, FP6 joined_by_creator, WA1 ALERT_EXITREQ), manifest rows (alertThread, PL_thread_raise,
halt_grace_time, exitPrologThreads in _manifest_index; halt_handler in _manifest_g1c), the QUEUES-WAKE-LATER note, updateAlerted's comment.
Probes: evidence/THR-C2/probes/c2c_probes.pl and c2c_halt.pl (swipl 10.1.20: p6, p2 c,b,a, p7, m1 locked(1) trylock false, p3 caught(unwind(halt(3))), exit 3).
Facts: thread_at_exit/1 is NOT a registered predicate (tc14 uses PL_thread_at_exit on the blocked thread's local data); thread_property/2 is.
Both test files' term-scope headers now read `ALL — ... src/x.jl`.
RISKS BY READING (the gate decides): tc17's joiner may finish its join normally when tc_h4 frees its record first (the same race as upstream);
tc18 assumes mutex_property status(locked(_, 1)) and a failing mutex_trylock from main (src/pl-mutex.jl is THR-M1's single-thread form);
tc16's engine row needs engines enabled in the booted kernel; ALERT_EXITREQ is not asserted (handleSignals returns before updateAlerted when the unwind is raised).
LEFT: THR-SIG1, TL1 (reload_generation move + bench), FLIP, WAIT1, GC1, the Julia gate (fmt, check, per-file x3, pkgtest_way, type discipline, inventory regen).
