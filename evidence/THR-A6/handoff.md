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

## Update (end of THR-A6)
- Commits on wip/thra3: 47df00b74 (task 1), 5d0c7ef23 (tests r16-r19 + this handoff), 6a3d1ac08 (mutants A3-M57..M90 in THR-A3.py, now 90 total; r17 gains the thread_data=nothing row), then the review commit (task 4).
- Task 4 review against pl-thread.c (2850-2887, 3050-3143, 3523-3544): logic matches line by line. Only change: `debug_thread_class` and `update_debug_mode_from_class` now take `ld::PL_local_data{T} ... where {T}` (`_query_gd` needs it; manifest rows use the concrete LD, unchanged).
- Known divergences kept: no L_THREAD lock in `$debug_thread_class` (upstream locks per thread via acquire_ldata), `info->in_exit_hooks` not kept, `PL_get_atom_ex` of a blob class is taken as a Symbol of its text, the alias SUCCESS path of set_thread has no row (listed in THR-A3.py as a gap).
- Gate commands (nothing run): `tools/warm.sh fmt`, `tools/warm.sh check`, `warm.sh file test/core_lang/test_thr_a3_class_a_swipl.jl` on all three term types, `test/test_type_discipline.jl` (ccall row `pl-thread.jl ccall` 1 -> 3 unverified), `tools/pkgtest_way.sh test/core_lang/test_thr_a3_class_a_swipl.jl`, then push mutants/THR-A3-style per the brief.
- Risks when first run: r19 (printMessage in the bare db), (W,W) on one ref, instantiation_error of PL_type_error on the variable second argument.
