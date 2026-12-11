# THR-A7 handoff (edit-only, NOTHING RUN)
Worktree ~/code/lk-lane-thra3, branch wip/thra3, base 490cd6372.
## Findings so far
- The skipped list of THR-A5/A6 is NOT portable-now here: thread_affinity/3 (+ get_cpuset), thread_statistics/3, mutex_statistics/0, thread_setconcurrency, thread_detach, thread_join, thread_signal, sig_pending/sig_remove/sig_unblock, thread_wait/update, $thread_local_*  already exist on wip/lane-thrrest1, wip/lane-thrk1 (git log -S: ccf613ff7, 5203a4b04, f9c9a6da2, 7be600633). Not duplicated here.
