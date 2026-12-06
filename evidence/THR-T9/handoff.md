# THR-T9 handoff (R5 (a) second half; edit-only, nothing run)

Worktree ~/code/lk-thr-t9, branch wip/thr-t9 (off wip/thr-t8 27e7dcab6). Commits: e0192aec6 (src rows), c2d7cc993 (test), then the commit that carries this file, the manifest rows, the cost line and the architecture section.

## Rows done (src/pl-thread.jl, section before `PL_predicates_from_thread`; src/pl-incl.jl one member)
1. `thread_join/2`: `pl_thread_join2_va` (+ `pthread_join_interruptible`, `unify_thread_status`). thread_join/1 is Prolog (boot/init.pl), not part of this step.
2. `thread_detach/1`: `pl_thread_detach1_va`. The detached branch of `set_thread_completion` (T8) is as upstream's; `freePrologThread!` frees a detached record. Nothing left there.
3. `thread_exit/1`: already exists: src/pl-thread.jl `pl_thread_exit1_va` (T-series); T8's `start_thread` opens the goal with `PL_Q_EXCEPT_THREAD_EXIT`, `set_thread_completion` records `exited(Term)`; the join answer is tested (r01). Its stale header sentence was updated.
4. `exitPrologThreads!(gd, ld)`: the first loop's finished-thread arm only (see blocked).
5. `PL_thread_info.joining_by` (struct change: yes, daemon restarts by itself); `free_thread_info` erases `goal` and `return_value` (upstream does).
Manifest rows (5), cost line (6.0, a guess), docs/architecture.md THR-T9 section, test/core_lang/test_thr_t9_class_a_swipl.jl (6 test sets), T8 r06's predicate count made `>= 15`.

## Already exists elsewhere (not merged, other lineage)
An earlier design (THR-C1 line, `489adc704`, `66bb5d3a8`, `eca954914` on wip/diag-23 and wip/measure-*; `7e18ec1df`, `817607ea3` on wip/thread-prop) holds thread_join/thread_detach/unify_thread_status/exitPrologThreads on a different thread-record base. The brief's decision R5 (a) orders them on this lineage: ported afresh here (thread_join and unify_thread_status follow the old text with this lineage's names); nothing was merged or rebased. The dispatcher should drop the old rows when this lands.

## Blocked on
- R6 (signals): a RUNNING thread cannot be asked to end (`exit_requested`, `info->cancel`, `PL_thread_raise(i, SIG_PLHALT)`), so `exitPrologThreads!` has no `canceled` count: the wait for acknowledgements (`sem_canceled`, `halt_grace_time`; the kernel has no flag reader from Julia either) and the `threads_not_died` report are not written; `PL_cleanup` does not call `exitPrologThreads!`. Unlocks: the wait/report arms.
- The creator link (`creator`, `creator_seq_id`, `joined_by_creator`) and thread statistics: the join adds nothing to `child_cputime`/`child_inferences`.
- `thread_property/2`, `is_thread/1` (not needed by the join tests; not in this lineage): the next step.

## First-run risks
1. Answers in the test are hand-written (swipl not asked, edit-only): compare with swipl 10.1.20 first (r01 statuses, r02 messages' formals, `permission_error(join, thread, main)` for a self join).
2. `PL_error(ld, "thread_join", 2, msg, ERR_PERMISSION, ...)` with a name and arity argument (T8 used `""`, 0): if the 8-argument form with a predicate name is not defined, use `""`, 0.
3. `Libc.EINTR` exists? (`pthread_join_interruptible`); `timedwait(...; pollint=)` keyword.
4. r01's last row relies on `thread_get_message(main, never, [timeout(0.3)])` failing after the timeout, and on elapsed time >= 0.2 s.
5. r05 spawns a task that fails with a Julia error: Julia may print an "Unhandled Task ERROR" line on stderr.
6. `_formal` of a join error holds L_THREAD no longer (the lock is released before PL_error): r01 checks `!holdsLock`.
7. src/pl-thread.jl lines may need `warm.sh fmt`.

## Gates (the next lane's)
fmt, check, T6/T7/T8/T9 files on all three term types, test_type_discipline, `tools/pkgtest_way.sh test/core_lang/test_thr_t9_class_a_swipl.jl`, then tools/mutants/THR-T9.py (targets: T9, T8, T6 files for free_thread_info/start_thread). Daemon: none touched.
