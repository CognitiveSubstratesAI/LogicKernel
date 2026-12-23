# WAMFIX1 handoff (worktree ~/code/lk-lane-rg1, wip/ar1-s13b, HEAD 107f91dcb)

Upstream reference: swipl-devel af9e2e7e (pin 18168e629eab), src/pl-wam.c.

## Result
| file | before | after (warm.sh file, three term types) |
|---|---|---|
| test/core_lang/test_wam2_swipl.jl | 51 passed, 24 errored | PASS 252 / 252 (fail 0, error 0), no SKIP/Warning lines |
| test/core_lang/test_wamgap1_swipl.jl | 597 passed, 3 failed | PASS 600 / 600 (fail 0, error 0), no SKIP/Warning lines |

Logs: ~/backups/lk-reports/wamfix1_wam2_a.log (first run: 189 pass, 9 error), _b.log (246 pass, 6 fail), _c.log (PASS 252), wamfix1_gap1_a.log (PASS 600); per-file .warm/summary_file_*.log.

## What was wrong, per side (every wrong side was the TEST; no src edit by this step)
1. wam2, `_w2_db` (test line 35): read `db.gd.procedures_exception_hook5`, a field PL_global_data does not have. src `exception_hook` (src/pl-wam.jl:4213) looks `prolog:prolog_exception_hook/5` up with `lookupProcedure(name, 5, lookupModule(gd, :prolog))` (upstream: pl-ext.c:383 registers the predicate in module prolog; `PROCEDURE_exception_hook5`). Test now does the same two calls (`lookupModule(db.gd, _rs("prolog"))`, `lookupProcedure(_rs("prolog_exception_hook"), 5, m)`).
2. wam2, 3 testsets errored on `@assert env == 0 || fli_context.base > frames[env].base` in PL_open_query (src/pl-wam.jl:3299). That is pl-wam.c:3039 and :3103 `assert(fli_context > environment_frame)`; PL_open_query publishes `environment_frame = fr` (pl-wam.c:3176), so a query nested in an open query needs a foreign frame opened after it. The tests opened q2/q3 with no new foreign frame. Fix: the tests open (and after the query close) a foreign frame around each nested `_w2_open` (testsets isCaughtInOuterQuery, suspendTrace, PL_set_query_data).
3. wam2, isCaughtInOuterQuery row `q3` (PL_Q_PASS_EXCEPTION opened inside the NORMAL query q1): the test expected -1 "no saved environment". By the C (pl-wam.c:2218-2245, 2222 `if ( !fr ) break;`) q3's saved_environment is q1's frame; the walk reaches q1's top frame, `qf = queryOfFrame(fr)` is q1 (NORMAL), so the result is 0, and the port returns 0. Test row now expects 0 (hand-written from the C; swipl cannot be asked) and a new row q4 (the outermost PL_Q_PASS_EXCEPTION query, saved environment 0, `break`, then -1) carries the "no saved environment" case.
4. wam2, row `@test_throws ErrorException PL_query_data(ld, q2, 0)` on a closed query: upstream `free(qid)` in PL_close_query (pl-wam.c:3299), so the read is undefined in C; the port gives BoundsError (QueryFromQid answers 0 for a handle with no open query, documented DIVERGES). The row had no C basis and is removed (comment left in its place). The rest of that testset (q3 == q2 reuse, data zeroed) is kept.
5. wamgap1 row 243 (`ld.gstack[g6] == ld.slots[n + 1]`, 0x1503 == 0x0): TEST bug. The local helper `ug(g, l, fv)` assigns `n = length(ld.trail)`; `n` is also the testset's own variable (`n = PL_new_term_ref(ld)` defined later in the same scope), so the closure wrote the trail length (0) into the outer `n`, and `ld.slots[n + 1]` read slot 1. The port is right: upstream unify_gl (pl-wam.c:1065) with `*l` a tagged small int takes the third branch `*g = *l`. Fix: the closure's variable is renamed `ntrail`.

## Files touched by THIS step (on top of the dispatcher's uncommitted type-discipline edits; both files already carried those)
- test/core_lang/test_wam2_swipl.jl: `_w2_db` (items 1), the nested foreign frames in 3 testsets (2), the isCaughtInOuterQuery rows q3/q4 (3), the removed closed-query row (4).
- test/core_lang/test_wamgap1_swipl.jl: `ug` closure variable `ntrail` (5), 3 lines.
- evidence/WAMFIX1/handoff.md (committed, DOC). Nothing else; src/, tools/mutants/, manifest untouched by this step.

## Mutant lists
Both lists re-checked with python3 -I: every `old` of tools/mutants/WAM2.py (62 rows) and WAMGAP1.py (108 rows) occurs exactly once in its file. Mutants were NOT run. Rows whose kill I could not re-verify (test rows they name were edited): WAM2-caught-no-pass-in-mask and WAM2-caught-c-answer-zero (the PASS row is now q4, the outermost PASS query; q3 now reads 0 in every variant), WAM2-caught-flag-test-inverted (NORMAL and CATCH rows unedited, should still kill); the PL_query_data rows of the DATA_T group that relied on the closed-query ErrorException row (WAM2-setdata-limit-open and similar use offset-2 rows, which are kept). The description text of WAM2-caught-no-pass-in-mask still says "the PASS row", which now means q4.

## Remaining
Nothing failing in these two files. Not run by this step: test/foreign/test_query.jl, test_type_discipline.jl, `warm.sh check`, fmt, pkgtest_way, mutants (dispatcher's). The new test lines in test_wam2_swipl.jl are long comments; fmt may rewrap them.
Daemon: this lane's warm daemon was used only for the four runs above; free as of the end of this step.
