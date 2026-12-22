# S13T triage: wip/s13k (tip 73cf938ca) moved onto origin/main 1665bb13d (branch wip/s13rb)

Tools used for the file merges (3-way by block key, not by line): a testset/helper block key for Julia tests (title line), a mutant id for tools/mutants/*.py rows.
Rule: main's version is the base; blocks the S13 commit adds and main lacks are added; a block both carry in another form (Blue format only) keeps main's.

| old sha | subject | files | decision |
|---|---|---|---|
| a92da1df7 | TEST: test_qlfb.jl rows for nine class-B pl-qlf.c functions | test/core_lang/test_qlfb.jl (src/pl-qlf.jl auto) | kept-as-is main's file: this commit cut the S04 testsets (2073 lines out); the nine rows main already has by the same title, the qlfSaveFileName body is the same; the S13 side only re-formatted 3 blocks and dropped _R_PAYLOAD |
| 78f25a8b5 | TEST: test_qlfb.jl read-side rows | test/core_lang/test_qlfb.jl | kept-as-is main's file: every testset title already on main, contents the same up to Blue formatting (4 blocks) |
| 98e6b651a | ADDED: tools/mutants/QLFB.py 63 mutants | tools/mutants/QLFB.py | main's rows kept; 2 rows took the S13 edit (QLFB-W2 id wording, QLFB-T3 old/new anchor) where main had not edited them; no row added or dropped |
| 13d20d285 | ADDED: pl-fli.c PL_put_uint64 (wip/int-g2 hunk), manifest, a QLFB test, four mutant rows | test_qlfb.jl, QLFB.py | kept-as-is main's (all titles and ids present on main, 4 blocks Blue-format only) |
| 5b0f2b166 | TEST: path translation, source index, $qlf_sources rows | test_qlfb.jl | kept-as-is main's: main's two testsets are supersets (the nmsg message-count rows the S13 side lacks) |
| fe0fc10a3 | ADDED: QLFB.py rows for path translation and source index | QLFB.py | kept-as-is main's: QLFB-QI3, QI4, QS2 on main anchor on main's src (module_ || files, proceed =), S13's anchors are the older text |
| 726ba4aa8 | ADDED: tests for the XR reader second half and $qlf_module | test_qlfb.jl | kept-as-is main's: the 5 differing testsets are the older forms of main's test-fault fixes (Sopen_file, NaN bits, wide string, version 70 loadInclude, exports closed); no S13-only row |
| 27fc05e57 | ADDED: QLFB.py rows XR reader, second half (159 in all) | QLFB.py | main's rows kept (XR28, SL1, SL2, MI7, QM2 older anchors on S13 side); QLFB-LI2 NOT added: its `old` is the `if !skip throw NotPortedError` text, which neither main's src nor the S13 tip carries (S13 tip has no LI2 row either) |
| ce9f582b4 .. e506cab93 (7 commits: QLFB5 load-side tests, mutant rows, mpz/mpq, _PIN_VMI_NAMES, resolve_rlabel, QLFB6c/6d, S04 stack fit) | test_qlfb.jl, QLFB.py (+ others auto) | kept-as-is main's. Every S13 testset/helper/mutant id of these commits is on main under the same title/id; the differing blocks are the older forms of the test-fault fixes main carries (see "theirs-only rows" below), plus Blue formatting |
| 9f18139b5 (QLFB10 test_qlfb9_load.jl) | test_qlfb9_load.jl | kept-as-is main's: S13's blocks use `_rcall`/`qm9:` forms main replaced (`_q9_call`), drop the source-file module of `_q9_save_module` |
| acc655e82, 987b2ecf4, 39d89cbcd, 1c52f56f7, 2c4277397 (S13 repeats of test-fault fixes main has) | test_qlfb.jl, test_qlfb9_load.jl | kept-as-is main's (the fix is already on main in the same or a later form) |
| fd9a3d063 | FIXED: QLFB11 mutant rows (QLFB9 N1..N5, QLFB8 Z1/Z8, LEFTROWS13 E1; rows for write-side predicates, qlfCleanup) | tools/mutants/QLFB9.py | merged-rows: ADDED QLFB9-N6 .. N24 (19 rows main lacks); main's rows L1, L10, L11, Q5-Q7, N1-N5, C6 kept (S13's carry other `old` anchors: decided by the occurrence check at the end of the rebase, see section "mutant anchors") |
| 916e3e1bc (new 1d316954c) | TEST: TL18-M4 row, case tl36 | test/db/test_thread_local_off_swipl.jl | kept main's file; the audit below finds no S13 row missing |

All other commits (about 500) replayed without a conflict: git merged them by hunk, including docs/architecture.md (the final file differs from the S13 tip by one line, main's `pl_supervisor --> pl_thread`), the thr/mutex/mutate_ci files, src/pl-alloc.jl and the evidence files.

## Count

- old list 2185cd5d9..73cf938ca: 521 commits; rebased onto origin/main 1665bb13d: 509 commits (wip/s13rb tip f91059ace before this DOC commit).
- 12 commits became empty after the resolution (main already carries every row) and the rebase dropped them (git rebase --continue, default empty=drop):
  78f25a8b5 (read-side rows of test_qlfb.jl), 27fc05e57 (QLFB.py rows XR reader, 159 in all), ce9f582b4 (QLFB5 load-side tests), ab7d26c1a (QLFB5 mutant rows, 75),
  9f18139b5 (QLFB10 test_qlfb9_load.jl), 987b2ecf4, 39d89cbcd, 3d0b9a349, ec9fb78ff, 9fc6363be, 1c52f56f7, 2c4277397 (the test-fault fixes of test_qlfb9_load.jl and test_qlfb.jl; main carries the same fixes).
  The commit messages of the other 509 are the old ones, untouched.
- Conflicts resolved by hand-tooling (block merge by testset title or mutant id): about 35 commit applications, in test/core_lang/test_qlfb.jl, test_qlfb9_load.jl, tools/mutants/QLFB.py, QLFB9.py and test/db/test_thread_local_off_swipl.jl. No conflict in src/, so LB7 261e22aea vs LB15 35782ef9c in src/pl-alloc.jl did not stop the rebase (git took both hunks; the final src/pl-alloc.jl equals the S13 tip's).

## Rows merged and rows kept

- tools/mutants/QLFB9.py: ADDED QLFB9-N6 .. N24 (19 rows main lacks). Rows N1-N5 and Q5 take the S13 line's text (main's `old` strings occur 0 times (Q5: 2 times) in the final src/pl-qlf.jl; the S13 ones occur once). L1, L10, L11, Q6, Q7 and C6 stay as main has them (L10/L11/Q6/Q7 without the `equivalent` entry main removed, C6 EQUIVALENT-declared as main's commit 52f180b34 says; the S13 tip marks them differently, not taken).
- tools/mutants/QLFB.py: no id added or lost (235 = 235 = 235). Main's row text kept; QLFB-LI2 of 27fc05e57 not added (its `old` is the `if !skip throw NotPortedError` text; main's src implements the skip case, and the S13 tip has no LI2 either).
- test/core_lang/test_qlfb.jl, test_qlfb9_load.jl: main's testsets and helpers kept; S13 blocks differ only as older forms of test-fault fixes main made (`Sopen_file` stream, NaN bits, wide string, `_q9_call`, `:/2` removal, `P_AUTOLOAD` mask, `_q5_same`) or as Blue formatting.
- test/core_lang/test_thr_a9_swipl.jl: git merged it without conflict; main wrote the 7 `PL_step_context` rows as `r1 = ...; @test r1` (the audit script lists them as "missing" by text; each is carried by its r1..r5/s1/s2 form).

## Audits run (python only; no Julia)

- Row audit (statement level, `@test` rows of the S13 tip file against the final file): 17 test files, 0 rows missing except the 7 `PL_step_context` rows above.
- Id audit of the 18 mutant files this rebase touches: no id of the S13 tip missing in the final file.
- Anchor audit: every `old` of those 18 files occurs exactly once in its `file` (1149 rows, 0 bad) after the QLFB9 fix committed here. Other mutant files with BAD rows (Q10C, TH1B, TH1AA, TB5 and more, 81 over 12979 rows) are not touched by this rebase.
- Tree check: `git diff 73cf938ca HEAD` names exactly 51 files, all in main's list; every other file equals the S13 tip's.
- All edited .py files parse; the opener/`end` count of the 17 test files balances. Not run: Julia, warm.sh, any test.
