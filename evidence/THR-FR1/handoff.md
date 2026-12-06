# THR-FR1 handoff (first-run fixes of the thread chain's test files, branch wip/thr-t18)

STATE: agent 1 stopped at the 150k cap in the middle of t3. Committed: t10, t11, t12, t14 (3 commits + the t10 one = 4 test commits).
UNCOMMITTED in the worktree (the commit hook refuses a partial index: stage ALL, run the touched files, then commit per file with `git add <file>` after
the others are committed or stashed by a WIP commit):
- src/pl-thread.jl (STAGED): `pl_thread_update2_va` compares the notify option by `sym_key` (`isbcast`); test_thr_t16 489/489 on three types with it.
  Commit message ready: "FIXED: thread_update/2 compares its notify option by symbol key (THR-T16 r09, r11)", upstream lines: pl-thread.c thread_update
  (`notify != ATOM_broadcast && notify != ATOM_signal`, `if (notify == ATOM_broadcast) cond_broadcast else cond_signal`).
- test_thr_t2_class_a_swipl.jl (edited, RUN: 333/333): r07 builds the term references in the OTHER thread's local data (`ld2 = i2.thread_data`), a reference
  names a cell of its own engine's stacks (it errored "slot word 0x0 ... before it was written").
- test_thr_t6, t7, t9 (edited, NOT RUN): PL_extension's field is `predicate_name`, not `name` (t6:471,484; t7:482,496,508; t9:330), same typo as t10 r07.
- test_thr_t3_class_a_swipl.jl: the edit below was NOT applied (the hook cut the call). Apply it, then run t3:
  1. r01 (line ~52): the last line `@test LK.GLOBAL_LD() === ld` follows `TLD_set_LD(nothing)`: insert `LK.TLD_set_LD(ld)` before it.
  2. r07 (line ~232): `bare = LK.PL_local_data{_P}(gd)` is NOT without a database: the constructor sets `GD` and names the main record (has_tid true), so
     `PL_set_engine(bare)` answers `(PL_ENGINE_INUSE, nothing)` (= 3; probed: GD set, info = (1, status 3, has_tid true)). Change to: test INUSE for `bare`,
     then `bare.GD = nothing` and the existing `== (PL_ENGINE_INVAL, nothing)` line.
  3. r09 (lines 261, 266, 268): `_sym(:true)` is `_sym(true)` (a Bool: `:true === true` in Julia): use `_sym(Symbol("true"))`.
  Not yet seen after those: whether r09's `LK.query_answers(ld, ...)` passes.

## Per file (pass counts are the sum of the three term types)

| file | result | what was fixed |
|---|---|---|
| test_pr1_swipl.jl | not rerun (750/750 per the brief) | |
| t1 | 180/180 | none (the first run in a fresh daemon took 2m09 for the reference type: compile) |
| t2 | 333/333 with the uncommitted edit | TEST r07 (above) |
| t3 | FAILS: r01 (1 fail), r07 (1 fail), r09 (3 errors), same on all three types | the three edits above, not applied |
| t4 | FAILS: r04 lines 163, 164 (2 per type), NOT yet read | read `~/backups/lk-reports/fr_test_thr_t4_class_a_swipl.log` |
| t5 | FAILS: r01 line 73 (OPT_DOUBLE branch of get_optval) and r06 line 193 (signals), both "Error During Test", NOT yet read | log `fr_test_thr_t5_class_a_swipl.log` |
| t6, t7, t8, t9 | not run (t6/t7/t9 have the `.name` edit) | |
| t10 | 318/318 (was 297 pass, 3 fail, 15 error) | TEST r03 ended thread has `thread_data === nothing` (free_prolog_thread); r07 alloc_thread leaves RESERVED, which PL_thread_raise refuses as upstream (pl-thread.c:1911-1913); the field is `predicate_name`. Commit 0726e2c05 |
| t11 | 81/81 (72 pass, 6 fail before) | TEST r02 thread sends t11_ready inside catch/3 and the test waits for it (a signal served at the call of catch/3 is outside the catch: pl-vmi.c:1958-1984); r03/r04 `_run_lost` clears `alerted` after PL_open_query (ends in updateAlerted, pl-wam.c:3115) |
| t12 | 387/387 | TEST r06: the error helper read a blob culprit with sym_text |
| t13 | 312/312 | none |
| t14 | 402/402 | TEST r03 chain holds pm's instance; r05 after joining, main's own 2 clauses stay (swipl, asked: `[main-2]`); r08 flag P_THREAD_LOCAL goes with the vector (THR-T15 tests the flag alone), then `$local_definitions` fails as r05's t14g |
| t16 | 489/489 with the src fix (451 pass, 18 fail, 20 error before) | CODE: src/pl-thread.jl `pl_thread_update2_va` used `!=`/`==` on terms (errors on the alternative term type) -> `sym_key` compare (staged) |
| t16 runtime | 6m50 total (2m05 to 2m24 per type): r11 waits (60 s `timedwait`, thread timeouts); a risk for the CI job time | |
| the rest of the list | NOT RUN: test/db/test_nth_clause_swipl.jl, test_reload_blocks_swipl.jl, test_source_file_swipl.jl, test_thread_local_off_swipl.jl, test/files/test_load_swipl.jl, test/thread/test_message_queue_class_a_swipl.jl, test_queue_timeout_class_a_swipl.jl | |

THR-T10's three KNOWN items were all test-side (r03 thread_data nothing; r07 the RESERVED status refusal, not a code bug; PL_extension field).
No struct changed (no daemon restart). Last `warm.sh check`: NOT RUN (after the last file).
No SKIP/Warning in the runs t10, t11, t12, t14 (grepped).

## For the next agent
Run order: apply the t3 edits, run t3; read the t4/t5 logs, fix, run; run t6..t9; commit (the per-file commits: the hook demands a clean index equals tree, so
finish a batch of files, then commit each with `git add <file>` only after the others are committed; or commit them together with all names in the message);
then the db/files/thread files in the list order; at the end `tools/warm.sh fmt`, `tools/warm.sh check` once, pubscan, the wording grep.
