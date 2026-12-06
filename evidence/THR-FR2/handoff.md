# THR-FR2 handoff (first-run fixes of the thread chain's test files, branch wip/thr-t18; continues THR-FR1)

STATE: every file of ~/backups/lk-reports/t18_changed_tests.txt (23) except test_pr1_swipl.jl (750/750 per the brief, not rerun) was run with
`tools/warm.sh file` and passes on all three term types, no SKIP; the logs are ~/backups/lk-reports/fr2/*.log. Commit fbfd75bea holds all edits of
this step (the commit hook demands index == tree, so the src fix and the test fixes are ONE commit). No struct changed (no daemon restart).
`warm.sh fmt` said "no changed .jl file" (after the commit). `warm.sh check`: FIRST run FAIL (Blue format of t10 t5 t7 t9: JuliaFormatter on those four via `warm.sh send`; `warm.sh fmt` finds nothing once committed), SECOND run PASS (799 s; log ~/backups/lk-reports/fr2/check2.log). After the formatting t5 402, t7 525, t9 285, t10 318 rerun green on three types. pubscan origin/main..HEAD: 0/0/0. The first `warm.sh file` after a `check` took 21m41 (daemon recompile): plan for it.

## Per file (sum of the three term types; reference/alt/alt_interned each a third)

| file | result | what was fixed |
|---|---|---|
| t1 | 180/180 (THR-FR1) | none |
| t2 | 333/333 | TEST r07 (THR-FR1): references are built in the other thread's local data |
| t3 | 309/309 (was fails r01, r07, r09) | TEST r01 `TLD_set_LD(ld)` before the last assertion; r07 `PL_local_data(gd)` names the main record, so `PL_set_engine(bare)` answers INUSE, then `bare.GD = nothing` gives INVAL; r09 `_sym(Symbol("true"))` (`:true` is the Bool `true`). Run time 6m42 (3m45 for the reference type: compile after a daemon restart) |
| t4 | 297/297 (was r04 lines 163/164) | TEST: upstream get_message_queue_unlocked (pl-thread.c:5631-5694) gives thread 1 `&info->thread_data->thread.messages`; THR-T8 (27e7dcab6) keeps the main queue in `ts.main_messages` and `_thread_message_queue` (src/pl-thread.jl:1538-1563) answers it: the old "KNOWN DIFFERENCE" expectation (existence_error) was written before THR-T8. Now `=== ts.main_messages` |
| t5 | 402/402 (was r01 line 73, r06 line 193) | TEST: `_a(:true)`/`_a(:false)` are Bools, not atoms; `_a(Symbol("true"))`. Not code (get_optval OPT_DOUBLE branch and signals were never reached) |
| t6 | 504/504 (was r05 error) | TEST: the `_formal` helper read a blob culprit (the destroyed queue's handle) with sym_text; PL_extension field predicate_name (THR-FR1) |
| t7 | 525/525 | TEST: PL_extension predicate_name (THR-FR1); the same blob-safe helper line |
| t8 | 270/270 | TEST: the same blob-safe helper line (preventive; t8 passed) |
| t9 | 285/285 | TEST: predicate_name (THR-FR1); the blob-safe helper line |
| t10-t14 | pass (THR-FR1: 318, 81, 387, 312, 402) | see the THR-FR1 handoff |
| t16 | 489/489 | CODE src/pl-thread.jl `pl_thread_update2_va`: notify option compared by `sym_key` (pl-thread.c thread_update `notify != ATOM_broadcast && notify != ATOM_signal`, `if (notify == ATOM_broadcast) cond_broadcast`). Rerun 17.9 s (the 6m50 of THR-FR1 was daemon compile) |
| test/db/test_nth_clause_swipl.jl | 627/627 | none. The THR-T18 unpinned rows t01 t04 t05 t08 t11 t12 t13 t14 t16 run for the first time and PASS. 5m27 on the reference type (compile), 6 s for the others. The 6 `Warning` lines in the log are the swipl oracle's own "Redefined static procedure tlf/1" |
| test/db/test_reload_blocks_swipl.jl | 810/810 | none |
| test/db/test_source_file_swipl.jl | 531/531 | none |
| test/db/test_thread_local_off_swipl.jl | 375/375 | none. The unpinned rows tl01 tl05 tl08 tl09 tl10 tl12 tl21 run for the first time and PASS (S_VIRGIN branch needs no change) |
| test/files/test_load_swipl.jl | 309/309 | none |
| test/thread/test_message_queue_class_a_swipl.jl | 291/291 | none |
| test/thread/test_queue_timeout_class_a_swipl.jl | 201/201 | none |

## Nothing stays failing. Code-side items listed for the dispatcher: none (src/pl-wam.jl untouched).
First-run risks: t3 and nth_clause take 5-7 min on the reference type in a cold daemon (compile), a CI job-time item; all others < 1 min.
