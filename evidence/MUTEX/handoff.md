# MUTEX / THR-M1 handoff (pl-mutex.c, one OS thread) -- state at the first agent's 150k cap

Worktree ~/code/lk-thrm1, branch wip/thr-m1, base 90f3006a (the brief's path lk-thrclean2 is lk-thrkclean2 on disk).
Source branch wip/mutex-replay (4a931591); only its mutex commits are replayed. Its thread-operations commits (9c1dd202, 7e18ec1d,
6482ab94, 61a6bcd0, e685dab2, 4a931591: is_thread, thread_join, thread_detach, set_thread ...) are another step, NOT replayed.

## Committed (3 commits above 90f3006a; the evidence/MUTEX/handoff.md of the first two is replaced by this file)
1. bb9cd706 MODIFIED: WIP mutex struct/table (cherry-pick of 410e2888, one conflict in src/pl-setup.jl resolved). RENAME: the user mutex
   table is `gd.user_mutexes` (the engines chain's `gd.mutexes` is the L_* lock table `Vector{counting_mutex}`).
2. 6ccdd9a0 UPSTREAM: pl-mutex.c eight predicates + a real pl_with_mutex (e9904302 squashed with the rename and with_mutex). with_mutex is
   the O_PLMT branch: get_mutex(create), PL_mutex_lock, callProlog, PL_mutex_unlock. test_bootpred_swipl.jl: the old KNOWN-DIFFERENCE
   testset is now `_BP_WM_*` rows t_d1-t_d8 with swipl 10.1.20's answers (with_mutex(_, true) raises instantiation_error etc.).
3. TEST: test/core_lang/test_mutex_swipl.{pl,out,jl} (the triple, modeled on test_bisim_swipl): rows t_m01-t_m56 (m rows equal the earlier
   pins of wip/mutex-replay line by line, 0 mismatches) and t_w01-t_w16 for with_mutex/2; .out printed by swipl 10.1.20, two runs identical.

## UNCOMMITTED in the worktree
tools/mutants/MUTEX.py (from ccd07107, `gd.mutexes` -> `gd.user_mutexes`; all 53 `old` strings occur exactly once in src/pl-mutex.jl).
STILL TO DO to it (the python edit was blocked by the cap; redo): (a) add six with_mutex mutants W1-W6 before `# ── registration ──`
(W1 get_mutex(..., true)->false; W2 drop `    PL_mutex_lock(m) || return FFALSE\n`; W3 drop `    PL_mutex_unlock(m)\n\n    return rval` (use the
context: `PL_mutex_unlock(m)` also occurs indented in try_really_destroy_mutex); W4 unlock only `rval &&`; W5 `m.count = 0; m.owner = 0`
in place of the unlock; W6 lock twice); (b) TM = [test_mutex_swipl.jl, test_bootpred_swipl.jl, test_event_threads_off_swipl.jl] (D-0238:
with_mutex's get_mutex/lock/unlock run in those files too); the header says rows `t_m01-t_m56` and `t_w01-t_w16`;
(c) tools/mutants/BOOTPRED3.py M1-M3 (with_mutex mutants) TARGETS: add test/core_lang/test_mutex_swipl.jl and
test_event_threads_off_swipl.jl; (d) re-count that every `old` occurs exactly once (python3 -I).

## Still to do after the mutants
* DOC commit: docs/architecture.md line ~823 (file table: pl-mutex.jl row says "no threads form, mutex argument not examined") and the
  MUTEX architecture section (ff046c50 on wip/mutex-replay: cherry-pick it and fix: `gd.user_mutexes`, with_mutex now O_PLMT) and the
  BOOTPRED section ~6833 (KNOWN DIFFERENCE with_mutex examines the mutex: closed). docs/r2_upstream.tsv row `pred with_mutex/2` check.
* Manifest: all new functions already have rows (test/static_analysis_manifest.jl, MUTEX block, from e9904302); `pl_with_mutex` row
  `Tuple{LD, Int, Int}` existed. Nothing new needs a row since with_mutex kept its signature.
* Final gates (the brief): `bash ~/backups/lk-tools/pubscan.sh 90f3006a..HEAD` must read 0/0/0; `python3 -I tools/test_mutate_ci.py`.
  NOT RUN yet (no Julia, no scans: the agent hit the cap first).
* tools/test_warm_shards.tsv does not list test files (discovered by glob); test/pkgtest_costs.tsv is never hand-edited.
* This handoff file itself is uncommitted (the cap hook blocks git commit): commit it with the mutants.

## 11.1.0 vs the pin (10.1.20, what the kernel mirrors)
11.1.0 (af9e2e7e) adds `users` counting (`get_mutex` takes `m->users++`, every success paired with `put_mutex`; try_really_destroy_mutex
refuses while users > 0, auto_destroy completes in the last put_mutex) and `unlock_mutexes_of_thread` (called from freePrologThread; was
the body of mutex_unlock_all). Neither is visible with one thread; NOT ported (follow the pin). Named in the pl_with_mutex comment of
src/pl-mutex.jl and in the header of test_mutex_swipl.jl. Rows come with the thread-exit step (test mutex_destroy_race.pl upstream).

## Predicted upstream test files that move (PREDICTIONS, nothing run)
test_rwlocks (partly: mutex_* predicates exist; its other blocker is message_queue_create/1), library/test_thread_pool (partial: needs
thread_create too), and the with_mutex known difference closes. No file expected to go fully green from this step alone.
