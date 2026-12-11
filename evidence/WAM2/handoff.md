# WAM2 handoff (lane clone ~/code/lk-lane-wam1, branch wip/wam1 on 4e79133cc / main 803b4dba6)

Written at the context cap. Edit-only: nothing was run (no Julia), nothing pushed, no daemon used. **STRUCT CHANGE: restarts the warm daemon**
(queryFrame, PL_global_data, PL_local_data each gained fields).

## Done
- 68e21b0fd `UPSTREAM: pl-wam.c exception_hook, isCaughtInOuterQuery, PL_set_query_data, PL_query_data (swipl-devel 18168e629eab)`:
  - `queryFrame.data::Vector{Any}` (last field; DIVERGES: upstream's `void *data[PL_MAX_QUERY_DATA]` lives in the malloc'ed `queryRef` = the qid, here the qid is a
    position); one constructor site src/pl-gc.jl `_grow_pool!` (`Any[nothing, nothing]`), reset in `pushQuery!` (`fill!(.., nothing)`), `PL_MAX_QUERY_DATA = 2` in src/SWI-Prolog.jl.
  - `PL_global_data.procedures_exception_hook5` (after `procedures_dmeta_call1`; ctor site src/pl-setup.jl, one; registered in `setBuiltinPredicateProperties!`
    src/pl-ext.jl as `prolog:prolog_exception_hook/5`, like tune_gc3).
  - `PL_local_data.exception_fr_rewritten::Int` (a frame index), `exception_in_hook::Bool` (after `fast_condition`; ctor site src/pl-global.jl, one: `0, false,`);
    `resumeAfterException(clear)` resets `fr_rewritten` (pl-wam.c:1960).
  - src/pl-wam.jl (before `PL_next_solution`): `isCaughtInOuterQuery(gd, ld, qid, ball)::Int` (frame index, 0, or -1 for `(term_t)-1`), `exception_hook(gd, ld, pqid, fr, catchfr_ref)::Bool`
    (+ helper `_exception_hook_done`, the `done:` label), `PL_set_query_data(ld, qid, offset, data)`, `PL_query_data(ld, qid, offset)` (errors, as `PL_api_error`, on a bad offset
    and on a qid that names no open query).
  - 5 manifest rows (test/static_analysis_manifest.jl, MOD2 block after WAM1's), all `false`.
- evidence/WAM2/hook_probe.pl + hook_probe.out (swipl 10.1.20: rewrite -> rewritten(foo(x)); fail/unbound/same/noclauses -> foo(x); throw -> other; args -> seen(int,int,false)).
- test/core_lang/test_wam2_swipl.jl WRITTEN (6 testsets), see the commit that follows this note.

## Skipped, with reason
- b_throw's rewrite loop (pl-vmi.c:4996-5042) is NOT wired to `exception_hook`: it is the VMI (`uncachableException`/`resourceException`, `debugstatus.suspendTrace`, `PL_rewind_foreign_frame`,
  clearing FR_CAUGHT, the `for rewritten` loop around findCatcher); the two comments in b_throw say so. A user hook therefore never rewrites a ball in a running program yet.
- `startCritical/endCritical` around the hook query: not ported (src/pl-pro.jl documents it); `endCritical() && rc` is `rc`.
- debug_yield, is_yieled_exception, put_vm_call, callBreakHook, DbgPrintInstruction: unchanged from WAM1's list.

## LEFT TO DO (a new agent)
1. `tools/mutants/WAM2.py` (~30 mutants, `python3 -I ~/backups/lk-reports/mutchk.py tools/mutants/WAM2.py` bad 0; format: copy tools/mutants/WAM1.py). TARGETS = test/core_lang/test_wam2_swipl.jl
   plus every test file that opens queries (pushQuery!/_grow_pool! are shared: test_wam1_swipl.jl, test/core_lang/test_query_*.jl whichever exist) (D-0238). Candidate mutants: exception_hook: `!ld.exception_in_hook` flipped,
   `first_clause !== nothing` flipped, `catchfr_ref == 0` -> `!= 0`, `-1` -> `0` for the `C` arm, `ld.exception_fr_rewritten = catchfr_ref` removed, the `== ld.exception_fr_rewritten` test dropped,
   `PL_put_frame(av + 2, fr)` -> `av + 1`, av+3/av+4 swapped, `debugging ? :true : :false` swapped, `PL_same_term` negation dropped, `WAKEUP_STATE_SKIP_EXCEPTION` dropped (the ball would be
   restored: row `rewrite` fails), `rc = true` -> false, `_exception_hook_done` without `in_hook = false`, `restoreWakeup` removed, `PL_cut_query` removed; isCaughtInOuterQuery: `-1` -> `0` (both),
   `PL_Q_PASS_EXCEPTION` mask dropped, `(flags & (CATCH|PASS)) != 0` -> `== 0`; resumeAfterException: the `fr_rewritten = 0` line removed; pushQuery!: the `fill!` removed (row "zeroed when reused");
   PL_set_query_data: `old` returns the new value, `offset + 1` -> `offset`, `< PL_MAX_QUERY_DATA` -> `<=`; PL_query_data: slot index off by one; `PL_MAX_QUERY_DATA = 2` -> 3.
   Equivalent candidates (record with file:line): `debug && (ld.debugstatus_debugging = debug)` and the `trace` line (a NODEBUG hook query leaves the status as it found it: check in the test whether the row can kill them);
   the unreached catch/3 arm of isCaughtInOuterQuery (NOT tested, do not mutate it).
2. cost rows `core_lang/test_wam2_swipl.jl` in test/pkgtest_costs.tsv and test/unit_costs.tsv (copy WAM1's row, 2.0 is a GUESS: nothing was run).
3. `bash ~/backups/lk-tools/pubscan.sh 4e79133cc..HEAD wam2` expecting 0/0/0; a DOC commit for this note update.
4. The gate agent (Julia): fmt, `tools/warm.sh check` (restarts the daemon: struct change), test_wam2_swipl.jl and test_wam1_swipl.jl on all three term types, test_type_discipline.jl,
   `tools/pkgtest_way.sh test/core_lang/test_wam2_swipl.jl`, then pushes.

## Risk spots for the gate agent (the test was written blind)
1. `_w2_db`: `LK.compileClause(gd, ld, head, body, pr, m)` with m = the `prolog` module (`LK.lookupModule(gd, sym)`); the body `throw(other)` must resolve from `prolog` (system import).
2. Rows with a never-run query (`_w2_open`): `PL_put_frame` asserts `0 <= base < ld.lTop` for `q.frame` and `q.top_frame`: if it fires, run the query's frame positions below lTop (open one more foreign frame) or read lTop first.
3. `resumeAfterException(ld, false/true, nothing)` on a fresh engine (`considerGarbageCollect`/`trimStacks!` run): if it errors, call it after one `PL_open_foreign_frame`.
4. `exception_hook` row `throw`: the hook query runs under `PL_Q_CATCH_EXCEPTION`; `PL_exception(ld, qid)` must hold `other` after the failed `PL_next_solution` (returns 0, not an exception status).
5. `_w2_open`'s `PL_new_term_refs(ld, 0)` for the arity-0 goal, as `_rcall` does for `n = 0`.
6. A GD field was added: test/db/test_gd_template.jl and any test pinning `fieldcount(PL_global_data)`/boot-image constants (measured 155) may need the new count; none found by grep over test/ for `procedures_dmeta_call1`.
