# THR-A6 handoff (edit-only, NOTHING RUN)
Worktree ~/code/lk-lane-thra3, branch wip/thra3.
## Done
- Task 1: commit_msg.txt removed (47df00b74).
- Task 2: tests r16-r19 appended to test/core_lang/test_thr_a3_class_a_swipl.jl (swipl answers in the header comment of the block; queried this session incl. thread_setconcurrency(_,-1) = system_error 'Invalid argument', set_thread(main,_) = instantiation_error, '$debug_thread_class'(foo,1,_,_) = true,0,0).
  r16 thread_setconcurrency, r17 set_thread (safe: debug, class, debug_mode false, errors), r18 $debug_thread_class + debug_reset (debug false only), r19 debug TRUE path in its own testset (asserts state, not the rc of printing calls).
## Open
- Task 3 mutants, task 4 review: see the git log below / next section when written.
## Unverified (nothing run)
- `_call` on the same ref twice (w,w) for (W,W); `PL_type_error` of a variable gives instantiation_error for set_thread(main,_); alloc_thread's thread_data.thread_info === the record; printMessage in the bare db (r19).
