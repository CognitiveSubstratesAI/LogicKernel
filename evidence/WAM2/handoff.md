# WAM2 handoff (lane clone ~/code/lk-lane-wam1, branch wip/wam1 on 4e79133cc / main 803b4dba6)

## WAM2E (2026-12-11, edit-only): the mutant list is done. Nothing run (no Julia), nothing pushed. NEXT = the gate agent.
Commit 0587becb8 (TEST): tools/mutants/WAM2.py = 63 mutants, `mutchk` bad 0, union == TARGETS. Header updated (exception_hook is called
from b_throw); WIDE dropped; the four pool/data mutants now target QRY = [test_wam2_swipl.jl, test/foreign/test_query.jl]; added 5
resourceException, 6 loop (suspend test, rewritten test, unwind test, resource test, `continue`->`break`, FR_CAUGHT clear), 4
suspendTrace/resetTracer (`+=`->`-=`, resetTracer's `= 0`, the two PL_open_query / restore_after_query calls). resetTracer's mutant also
names test_top1_pro.jl (it calls resetTracer). Cost rows unchanged (2.0, a guess, from WAM2B). pubscan result: see the hand-back.
GATE ORDER (edit-only agents wrote struct changes: `PL_local_data.debugstatus_suspendTrace`): 1. `tools/warm.sh fmt` (lines over the margin
are expected); 2. `tools/warm.sh check` (restarts the daemon: struct change; includes the Pkg.test-way run); 3. test_wam2_swipl.jl and
test_wam1_swipl.jl on all three term types (`warm.sh file <f>`); 4. test/test_type_discipline.jl; 5. `tools/pkgtest_way.sh
test/core_lang/test_wam2_swipl.jl` (one at a time); 6. push `mutants/WAM2` at the WIP SHA, branch-gate, the D-0164 term scan (pubscan), then
`gate/wam2` and `mutants/WAM2` at the SAME SHA. Watch the RISK SPOTS of WAM2D below (t7, hook clauses loaded by boot, suspendTrace
left raised after a Julia-level throw past an open NODEBUG query). The LEFT list of WAM2D is DONE (items 1-3).

## WAM2D (2026-12-11, edit-only, forced hand-back at the 150k cap). Dispatcher took OPTION 1 below. Nothing run (no Julia), nothing pushed.
Commits on wip/wam1 (from 64e102c1a): 9ba532ae2 UPSTREAM resourceException; 78966e6b6 TEST resourceException rows + hook_probe_b_throw;
59b2f3217 DOC WAM2C handoff; 5dabaec36 UPSTREAM suspendTrace + b_throw rewrite loop; 203e35218 TEST loop/suspendTrace rows; + this DOC.
- 5dabaec36: `PL_local_data.debugstatus_suspendTrace::Int` (after showContext, ctor 0, src/pl-global.jl: the ONLY ctor site; no test pins
  the LD field count). **STRUCT CHANGE: restarts the warm daemon.** `suspendTrace(ld, suspend)` in src/pl-trace.jl (+ manifest row);
  calls: PL_open_query / restore_after_query NODEBUG blocks (src/pl-wam.jl), getSingleChar (src/os/pl-file.jl); resetTracer zeroes it;
  pl_break1 saves/restores it. b_throw (`@label b_throw`, src/pl-wam.jl) wired as the ready block below + `QF = QueryFromQid(ld, QID)` after
  the loop. exception_hook/resourceException comments say "wired".
- 203e35218: test_wam2_swipl.jl testsets "b_throw's rewrite loop: the hook's ball reaches the catcher" (t1-t6 vs
  evidence/WAM2/hook_probe_rows.out, swipl 10.1.20 RUN, pinned + live `_rswipl` with `_W2_LOOP_HOOK_TEXT`), "unwind(_) is not offered"
  (flag/3 count w2_unwind, t8(0); t7's own answer not compared), "suspendTrace: counted per open PL_Q_NODEBUG query" (hand-written).
- RISK SPOTS (gate): (1) boot or a library loading library(prolog_stack)/prolog_debug adds hook clauses: then EVERY throw runs a hook query
  (faithful; watch wide suites). (2) A Julia-level throw past an open NODEBUG query leaves suspendTrace raised until resetTracer (as the
  depth limit). (3) t7 (unwind(x) through catch/3) end state unknown in the kernel. (4) Lines over the margin: run `warm.sh fmt` first.
LEFT (next agent, edit-only):
1. tools/mutants/WAM2.py: header (exception_hook is now CALLED from b_throw; hook-active mutants stay [W2]: no other test file defines
   hook clauses, `git grep prolog_exception_hook -- test` = wam2 + manifest only). Trim the four WIDE mutants (push-data-kept,
   push-data-zero, pool-one-slot, pool-three-slots) to QRY = [W2, "test/foreign/test_query.jl"]; drop the WIDE list; TARGETS = union.
   ADD (targets [W2] unless said): resourceException x5: `== FUNCTOR_error2`->`!=`; `ld.gstack[valPtr(w)] == FUNCTOR_resource_error1`->`true`;
   inner `_, w, _ = _deref_loc(...)` line dropped (returns the compound); first `k, w, _ = _deref_loc(ld, valPtr(w) + 1)` -> `+ 2`;
   `return word(0)` -> `word(1)` (anchor with `\nend\n\n# PORT: pl-wam.c exception_hook`). Loop: `ld.debugstatus_suspendTrace == 0 && `
   dropped (KILL NODEBUG row); `bt_rewritten == 0 &&` dropped (KILL t5: w(w(foo(x)))); `!PL_is_functor(ld, ld.exception_term, mk_sym(T,
   :unwind), 1) &&` dropped (KILL t8(0)); `resourceException(ld, ld.exception_term) == 0` -> `true` (KILL t3); `continue` -> `break` (KILL t6);
   FR_CAUGHT clear dropped (KILL t1: uncaught). suspendTrace: `+= 1` -> `-= 1` (src/pl-trace.jl); resetTracer's `= 0` line dropped;
   `suspendTrace(ld, true)                              # suspendTrace(true)` dropped and `suspendTrace(ld, false)                     #   suspendTrace(false)`
   dropped (targets QRY). None can loop forever (the loop is 0:1). NOT MUTATED (unreached, a gap): getSingleChar's and pl_break1's calls,
   PL_rewind_foreign_frame (no row observes it), the QF re-read (positions do not move). Then mutchk bad 0, union==TARGETS.
2. Cost rows unchanged (2.0 guess, cb4819273). 3. pubscan `bash ~/backups/lk-tools/pubscan.sh 64e102c1a..HEAD wam2` (0/0/0). 4. Gate agent.

## WAM2C (2026-12-11, edit-only, forced hand-back at the 150k context cap): committed by WAM2D (9ba532ae2, 78966e6b6, 59b2f3217)
Uncommitted on wip/wam1 (tip 64e102c1a), to be committed by the next agent after review:
- src/pl-wam.jl: `FUNCTOR_error2`, `FUNCTOR_resource_error1` (builtin_functor consts) and `resourceException(ld, t)::word` (port of
  pl-wam.c:2271-2287 at 18168e629eab, on the words like `_is_colon2_word`), placed before `exception_hook`; b_throw's and
  exception_hook's comments name the loop lines 4996-5043 (the pin's; the brief's ~5091-5190 and 2298 are another revision's).
  b_throw itself is NOT wired (see the STOP below).
- test/static_analysis_manifest.jl: row `(LK.resourceException, Tuple{LD, Int}, false)` in the WAM2 block.
- test/core_lang/test_wam2_swipl.jl: header bullet + testset "resourceException: ..." (7 rows, hand-written words).
- evidence/WAM2/hook_probe_b_throw.pl + .out (swipl 10.1.20, run): one hook call per throw (no w(w(..))); error(type_error(a,b),c)
  -> error(type_error(a,b),rewritten); error(resource_error(memory),c) NOT offered; error(resource_error(_),c) offered and rewritten;
  a ball raised+caught INSIDE the hook (mode inner) NOT offered and NO stderr warning; unwind(x) NOT offered.
  Note: a hook rewriting error(..) to a non-error ball is ignored by PL_raise_exception (pl-fli.c:5003-5015 classify_exception:
  EXCEPT_OTHER < EXCEPT_ERROR), so Prolog rows must rewrite error balls to error balls.
- NOT DONE: tools/mutants/WAM2.py (planned: 5 resourceException mutants, targets [W2]: `== FUNCTOR_error2`->`!=`; resource_error1
  test -> `true`; the inner `_deref_loc` dropped (returns the compound); first arg `valPtr(w) + 1` -> `+ 2`; `return word(0)` ->
  `word(1)`. Trim the four WIDE mutants (push-data-kept, push-data-zero, pool-one-slot, pool-three-slots) to targets [W2] plus
  test/foreign/test_query.jl: `queryFrame.data` has no reader in src/ but PL_(set_)query_data, which only test_wam2_swipl.jl calls;
  then TARGETS = union, mutchk bad 0. No endless-loop mutant exists in the list.) No pubscan, no commit.

### STOP — design question (numbered): b_throw's condition needs `debugstatus.suspendTrace`, which needs a NEW FIELD
Upstream pl-vmi.c:5021 tests `debugstatus.suspendTrace == false`; the counter is raised by every PL_Q_NODEBUG query
(pl-wam.c:3074 `suspendTrace(true)` in PL_open_query, :3157 `suspendTrace(false)` when it closes), saved/restored by pl_break1
(pl-pro.c:236/267), zeroed by resetTracer (pl-trace.c:1887), bumped by getSingleChar (os/pl-file.c:1954/1981); DBG1 reads it too
(pl-vmi.c:6884/6952, pl-trace.c:495). The hook's own query is PL_Q_NODEBUG, so in swipl a ball raised inside the hook is never
offered (probe row `inner`). Without the counter the nested b_throw calls exception_hook with in_hook set and prints
"Recursive exception in prolog:prolog_exception_hook/5" (warning -> print_message), and any user hook (library(prolog_stack)'s)
is offered balls raised inside print_message's and other NODEBUG queries: a BEHAVIOUR-changing divergence.
1. (RECOMMENDED) Add `PL_local_data.debugstatus_suspendTrace::Int` (beside debugstatus_skiplevel; one ctor site src/pl-global.jl),
   port `suspendTrace(ld, suspend)` (pl-trace.c:2123), call it at the two PL_open_query/close sites (src/pl-wam.jl, the PL_Q_NODEBUG
   blocks ~3131 and ~3203), zero it in resetTracer, save/restore in pl_break1; the condition reads `ld.debugstatus_suspendTrace == 0`.
   The branch already changes PL_local_data (WAM2), so no extra daemon restart. Needs the dispatcher's word (brief: no new field).
2. Derive it from the query chain (any open PL_Q_NODEBUG query): no field, but differs after resetTracer and in getSingleChar.
3. Treat the test as always true (the brief's wording): the `inner` row then differs from swipl (a warning on stderr).
READY WIRING (for option 1; replaces the findCatcher block between `bt_fid = ...` and `PL_close_foreign_frame(ld, bt_fid)`):

    bt_catchfr = 0                                  # catchfr_ref, declared at the function's level (a `for` body is a scope)
    for rewritten in 0:1                            # for(int rewritten=0; rewritten<=1; rewritten++)
        @SAVE_REGISTERS(QID)
        bt_catchfr = findCatcher(gd, ld, FR, ld.BFR, ld.exception_term)
        @LOAD_REGISTERS(QID)
        if ld.debugstatus_suspendTrace == 0 && rewritten == 0 &&
            !PL_is_functor(ld, ld.exception_term, mk_sym(T, :unwind), 1) &&   # !uncachableException(exception_term)
            resourceException(ld, ld.exception_term) == 0
            @SAVE_REGISTERS(QID)
            bt_rc = exception_hook(gd, ld, QID, FR, bt_catchfr)
            @LOAD_REGISTERS(QID)
            if bt_rc
                PL_rewind_foreign_frame(ld, bt_fid)
                bt_catchfr != 0 && (ld.frames[bt_catchfr].flags &= ~FR_CAUGHT)
                continue
            end
        end
        break
    end
    QF = QueryFromQid(ld, QID)                      # may be shifted: the hook ran a query

Then Prolog rows in test_wam2_swipl.jl from hook_probe_b_throw.out (user clause `w(B) :- catch(Goal, B, true)` via `_radd!`, hook
clauses via `_w2_db`, `_rcall`; live `_rswipl` with `extra` = the hook text when `_R_SWIPL`), plus wiring mutants (condition terms
dropped, `continue` -> `break`, FR_CAUGHT clear dropped, rewind dropped), and the WAM2/hook comments updated to "wired".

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
- `startCritical/endCritical` around the hook query: no code yet (src/pl-pro.jl documents it); `endCritical() && rc` is `rc`.
- debug_yield, is_yieled_exception, put_vm_call, callBreakHook, DbgPrintInstruction: unchanged from WAM1's list.

## DONE by WAM2B (edit-only, nothing run)
- cb4819273 `TEST: WAM2 mutants and cost rows (cost 2.0 is a guess)`: tools/mutants/WAM2.py (48 mutants; `mutchk.py` bad 0, union==TARGETS) and the cost rows
  `core_lang/test_wam2_swipl.jl 2.0` in test/pkgtest_costs.tsv and test/unit_costs.tsv. This supersedes items 1 and 2 of the list below.
  - TARGETS: exception_hook/isCaughtInOuterQuery/PL_(set_)query_data have NO caller in src/, so those mutants name test_wam2_swipl.jl only; the
    `fr_rewritten` reset names the files that call resumeAfterException (HOOK_RESUME); the pushQuery!/_grow_pool! mutants (data `fill!`, the pool's
    two slots) name WIDE = the 216 test_*.jl files that match `PL_open_query|pushQuery` plus wam1/wam2 (D-0238). The battery on WIDE is long: the
    dispatcher may trim those four mutants if CI time matters (only wam2 can kill them; the other files only widen the net).
  - ONE equivalent recorded: `WAM2-pool-three-slots` (the offset guards refuse offset >= 2, `data` has no other reader in src/).
  - NOT MUTATED because the test does not reach it (a gap of the test, not an equivalent): `in_hook = true`'s set, the recursive-hook warning, the debug/trace
    pass-through after the hook query, the catch/3 arm of isCaughtInOuterQuery, `PL_same_term`'s negation and `exception_term == 0 ||`, a negative offset and an
    invalid qid of PL_set_query_data.
- TEST FIX folded into that commit: the row `same` (a hook returning the ball itself) now expects `=== true`. Reason (pl-attvar.c:553, pl-wam.c:2428): saveWakeup
  sets exception_term = 0, so `!exception_term` holds, PL_same_term is not reached and the ball is raised again (the pending ball is still foo(x), as the probe
  shows). The old `=== false` would have failed at the gate. So `PL_same_term` is only reached when the hook query leaves an exception pending after
  PL_cut_query; a row for it needs that case.

## WHERE b_throw's rewrite loop would call exception_hook (for the VMI plan; read only, src not edited)
Upstream pl-vmi.c VMH(b_throw) :5091-5190 at the pin (not 4996-5042). Ours: `@label b_throw` in src/pl-wam.jl:7752 (the VM function lives in pl-wam.jl, not
src/pl-vmi.jl). Upstream:

    fid = open_foreign_frame();                                     // ours: bt_fid
    for(int rewritten=0; rewritten<=1; rewritten++)
    { catchfr_ref = findCatcher(FR, LD->choicepoints, exception_term);   // ours: bt_catchfr = findCatcher(gd, ld, FR, ld.BFR, ld.exception_term)
      if ( debugstatus.suspendTrace == false && !rewritten &&
           !uncachableException(exception_term) && !resourceException(exception_term) )
      { rc = exception_hook(QID, consTermRef(FR), catchfr_ref);
        if ( rc )
        { PL_rewind_foreign_frame(fid);
          if ( catchfr_ref ) clear(valTermRef(catchfr_ref), FR_CAUGHT);
          continue; } }
      break; }
    PL_close_foreign_frame(fid);

Wiring, in the block between `bt_fid = ...` and `PL_close_foreign_frame(ld, bt_fid)` (pl-wam.jl ~7769-7778):
1. a `for rewritten in 0:1` loop around the `findCatcher` call; the `@SAVE_REGISTERS/@LOAD_REGISTERS(QID)` pair goes around findCatcher AND around the hook call.
2. the condition `!rewritten`, the ball is not `unwind(_)` and not a resource error. Neither is a function: upstream `uncachableException` (pl-wam.c:2286,
   `hasFunctor(*p, FUNCTOR_unwind1)`) is inlined at pl-wam.jl:7842 as `PL_is_functor(ld, ld.exception_term, mk_sym(T, :unwind), 1)`; `resourceException`
   (pl-wam.c:2298) has no code yet (read it first). `debugstatus.suspendTrace` is not kept (src/pl-pro.jl:494, src/pl-trace.jl:680: DBG1), so that test is
   `true` until the debugger lands: say so in the DIVERGES.
3. the call `exception_hook(gd, ld, QID, FR, bt_catchfr)`: FR is a frame index, `bt_catchfr` 0 or an index (the port already takes indices; `-1` is made inside).
4. on true: `PL_rewind_foreign_frame(ld, bt_fid)` (src/pl-wam.jl:638), then `bt_catchfr != 0 && (ld.frames[bt_catchfr].flags &= ~FR_CAUGHT)` (findCatcher sets
   FR_CAUGHT at pl-wam.jl:753; the clear lets the second findCatcher find the catcher again), then the next iteration; the second iteration never calls the hook.
5. after wiring, add a row to test_wam2_swipl.jl: throw through catch/3 with a rewriting hook, compared at Prolog level with hook_probe.pl's `rewrite` row;
   `exception_in_hook` false afterwards.
6. the hook query is opened with PL_Q_NODEBUG|PL_Q_CATCH_EXCEPTION from inside the running VM (a nested PL_next_solution): re-read `QF = QueryFromQid(ld, QID)`
   after the call (as pl-wam.jl does after b_throw_resume), the local stack may have been shifted.

## LEFT TO DO (a new agent; items 1-3 done by WAM2B above: only 4 remains)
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
