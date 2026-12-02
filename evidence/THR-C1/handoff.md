# THR-C1 handoff

## THR-C1b (2026-12-02, Opus, edit-only; hand-back at ~110k context) — READ THIS FIRST
Commits on wip/thr-c1: 8417c6c0 piece 2 (as below), bbf1b4f8 FIXED locks, a1c9a89b manifest rows, 8ad9cd0b test file.
The seven checks (by reading):
a. OK: PL_unify_integer(ld, t, i::Int) -> Bool (src/pl-fli.jl:1641).
b. OK: ERR_TYPE/ERR_EXISTENCE -> pl-error.jl:404, ERR_PERMISSION -> :699, ERR_UNINSTANTIATION -> :451.
c. OK: every return of callProlog ends in PL_reset_term_refs (pl-fli.jl:116), which recomputes the frame size from lTop.
d. OK: '$thread_init'/0 is boot/toplevel.pl:281 at the pin; the engines' ti01-ti07 rows run it in system (test_engines_swipl.jl:607).
e. OK: equivalent to pl-thread.c:2463-2467.
f. FIXED bbf1b4f8: _create_engine takes its slot under L_THREAD.
g. Upstream does NOT lock the thread_property walk or get_thread's alias read (pl-thread.c:2603, 3470). It locks aliasThread
   (1404), thread_debug_mode_property (3259), thread_size_property (3330): taken in bbf1b4f8. create_thread_handle now pushes
   gd.thread.handles under L_THREAD (named DIVERGES), so aliasThread! makes the handle BEFORE it locks (the lock is NOT
   reentrant: countingMutexLock errors on a relock, pl-thread.jl:376). RISK: Julia Dict/Vector reads (alias table, infos)
   racing a write stay lock-free as at the pin: a THR-LS item.
Test rows (test/thread/test_thread_create.jl, tc01-tc11, oracle values in its header; raw probe outputs in
~/backups/lk-reports/thr_c1b/probes.out, d2.out, q1.out). tc01 (4 threads x 50 sends to main's queue) NEEDS piece 3's queue
lock: src/pl-queue.jl keeps no mutex (line 15-18), and the runners use 4 Julia threads.
NEXT (in order, a new agent each as context allows):
1. tools/mutants/THC1.py (format of tools/mutants/LS1.py; each `old` once; TARGETS test/thread/test_thread_create.jl,
   test/core_lang/test_engines_swipl.jl, test/thread/test_lock_sites.jl, test/thread/test_th1b_locks.jl); candidates: the
   status branches of set_thread_completion, the `info.detached` / `joining_by` / self tests of pl_thread_join, the alias
   check, the `rc` of start_thread's `$thread_init` call, free_thread_info's unalias, pl_is_thread's `!= 0`, the L_THREAD
   lines added in bbf1b4f8 (a dropped lock is visible only to a stress row: add one or record it as not killable here).
   `python3 -I tools/test_mutate_ci.py`.
2. Piece 3: the queue mutex and condition-variable waits in src/pl-queue.jl (queue_message / get_message with a deadline,
   pl-thread.c), replacing the NotPortedError refusals; `queue_max_size` of thread_create; rows; mutants.
3. The Julia gate: warm.sh check, the new file on all three term types, test_type_discipline.jl, pkgtest_way.sh on the file.
Unchanged by design: gd.ld_table stays (stream registry); gd.reload_generation -> LD is THR-TL1 or C1c with a bench.

## THR-C1a (2026-12-02; forced hand-back at the 150k cap)

Worktree ~/code/lk-thrc1, branch wip/thr-c1, base fafe85ad (wip/measure-10). Edit-only: nothing run, nothing pushed.

## Committed
- 1dcf2bc2 piece 1: PL_local_data gains thread_seq_id, thread_exit_requested, thread_creator, thread_creator_seq_id,
  thread_child_cputime, thread_child_inferences (appended last; _bare_local_data fills them). PL_thread_info gains goal,
  module_ (Int module index), joining_by, joined_by_creator, task (Union{Nothing,Task}, the pthread_t), appended last;
  the one positional site (_create_engine, src/pl-thread.jl:544) passes them. No other PL_thread_info{T}( or
  positional PL_local_data{T}( site exists in src/ or test/ (checked by grep).

## UNCOMMITTED in the working tree (piece 2, written, NOT committed: the cap hook blocked further Bash)
src/pl-thread.jl, appended at the end (section "THREADS: thread_create/3 ..."):
alloc_thread, free_thread_info, make_thread_options, set_thread_completion, start_thread, pl_thread_create,
pthread_join_interruptible, pl_thread_join, pl_thread_detach, pl_is_thread, pl_thread_setconcurrency,
PL_predicates_from_thread_create (NOT added to _PRED_TABLES: registration waits for THR-FLIP so single-thread
behaviour stays as it is; rows call the functions directly).
NEXT AGENT, first: `git -C ~/code/lk-thrc1 diff src/pl-thread.jl` and review, then commit it
(subject `UPSTREAM: pl-thread.c alloc_thread/start_thread/pl_thread_create/thread_join/thread_detach (swipl-devel 18168e62)`).
Open checks on that code (by reading, not yet done):
1. PL_unify_integer(ld, t, i) signature (src/pl-fli.jl:1638) as used in pl_thread_setconcurrency.
2. PL_error overload forms used: ERR_TYPE/ERR_EXISTENCE (ld,pred,arity,msg,id,a::T,term) pl-error.jl:406;
   ERR_PERMISSION (…,action::T,type::T,obj) :701; ERR_UNINSTANTIATION (…,argn::Int,term) :453.
3. callProlog's lTop assertion (src/pl-pro.jl:47) in start_thread: a foreign frame is opened first; confirm the
   second callProlog after the first leaves lTop at the frame top.
4. `$thread_init`/0 must exist in system (thread_init_goals! assumes it).
5. thread_create's id check: upstream `!(PL_get_atom(id,&idname) && idname == alias)`; mine also fails when alias is
   nothing (same result: idname == NULL_ATOM never holds for an atom).
6. Concurrency: engines' _create_engine pushes gd.thread.infos WITHOUT L_THREAD; alloc_thread pushes under it. A
   thread creating an engine while another creates a thread races on the Vector: put _create_engine's push under
   L_THREAD (small edit) before the stress rows.
7. thread_property/2 and the alias table are read without L_THREAD (pre-existing engines code).

## Left (in order)
- piece 2 commit (above) + manifest rows in test/static_analysis_manifest.jl for every new function (11 functions).
- rows test/thread/test_thread_create.jl (none written): N threads x K sends to one queue (each message once; needs piece 3
  for blocking get, or use timeout(0) polling), join statuses true/false/exception(E)/exited(T), alias uniqueness
  (permission_error(create,thread,A) "Alias name already taken"), thread_self in the child, detach then join ->
  permission_error(join,thread,Id) 'Cannot join detached thread', join self (main) -> 'Cannot join self'
  (probe values: evidence/DISPATCH/thr_probes.md rows g, h; query ~/.local/bin/swipl for each status term).
- mutants tools/mutants/THC1.py (TARGETS: test_thread_create.jl, test_engines_swipl.jl, test_lock_sites.jl, test_th1b_locks.jl).
- piece 3: real condition-variable waits in src/pl-queue.jl (queue_message / get_message_queue with timeout), replacing the
  single-thread NotPortedError refusals; queue_max_size option of thread_create (read and left out now).
- NOT DONE by design call (report to dispatcher): gd.ld_table is NOT a thread table: it is the wrapped-stream local-data
  registry (src/os/pl-stream.jl:237-273, pl-file.c wrappedIO); upstream's GD->thread.threads[] is gd.thread.infos already.
  Retiring ld_table means wrappedIO holding the LD directly: a stream step, not THR-C1. gd.reload_generation -> LD:
  ~20 read sites on the clause-visibility hot path (pl-index.jl, pl-inline.jl, pl-proc.jl, pl-supervisor.jl) under audit
  D-0416 item 3: own step (needs the bench), left for THR-C1b or THR-TL1.
- Divergences named in code: ids never reused (no free list, shared with engines); free_thread_info of a never-started
  thread skips the exit events; c_stack/affinity/queue_max_size read and left out; goal not meta-qualified (module is
  contextModule of the calling frame); inherit_from(main) from another thread uses the caller's LD; join of main from a
  child raises permission_error; thread_setconcurrency unifies 0; joined_by_creator adds no child statistics.
- The ~/backups/lk-reports/thr_c1a.md report holds only the start line (the cap hook blocks writes outside /evidence/).
