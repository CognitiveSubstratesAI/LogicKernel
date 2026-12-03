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

## THR-M1b (second agent): DONE, all committed (tip below)
4. cea9a8af ADDED: MUTEX.py (53 mutants) + this handoff.
5. c96550cc ADDED: with_mutex mutants W1-W6 (59 in all, each `old` once in src/pl-mutex.jl), TARGETS = test_mutex_swipl, test_bootpred_swipl,
   test_event_threads_off_swipl (+ test_blob/test_compare_swipl/test_builtins_swipl for the blob/registration mutants); BOOTPRED3.py M1-M3 and its
   TARGETS gain the mutex and thread-off files. `python3 -I tools/test_mutate_ci.py`: OK (25 tests).
6. ad0d6ffa DOC: architecture.md file-table row, BOOTPRED with_mutex text, the MUTEX section (ff046c50 fixed for gd.user_mutexes and O_PLMT).
`pubscan.sh 90f3006a..HEAD`: 6 commits, 0/0/0. `git diff --check` clean. docs/r2_upstream.tsv `pred with_mutex/2 src/pl-ext.c` row left as is (registration file).

## LEFT (Julia steps, none run yet; a new agent with a daemon)
tools/warm.sh fmt + check (the `old` strings of MUTEX.py may need re-fitting if fmt rewraps src/pl-mutex.jl); per-file runs x3 term types of
test_mutex_swipl.jl, test_bootpred_swipl.jl, test_event_threads_off_swipl.jl (+ test_type_discipline.jl); tools/pkgtest_way.sh on each changed test
file, one at a time; push mutants/MUTEX then gate/ at the same SHA after the D-0164 word scan; the mutants battery on GitHub.

## 11.1.0 vs the pin (10.1.20, what the kernel mirrors)
11.1.0 (af9e2e7e) adds `users` counting (`get_mutex` takes `m->users++`, every success paired with `put_mutex`; try_really_destroy_mutex
refuses while users > 0, auto_destroy completes in the last put_mutex) and `unlock_mutexes_of_thread` (called from freePrologThread; was
the body of mutex_unlock_all). Neither is visible with one thread; NOT ported (follow the pin). Named in the pl_with_mutex comment of
src/pl-mutex.jl and in the header of test_mutex_swipl.jl. Rows come with the thread-exit step (test mutex_destroy_race.pl upstream).

## Predicted upstream test files that move (PREDICTIONS, nothing run)
test_rwlocks (partly: mutex_* predicates exist; its other blocker is message_queue_create/1), library/test_thread_pool (partial: needs
thread_create too), and the with_mutex known difference closes. No file expected to go fully green from this step alone.
