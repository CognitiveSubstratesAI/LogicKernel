# MREF-S02 handoff (edit-only re-fit of twelve mutant lists; branch wip/mref-s02 from wip/s02-r1 tip 3a6daf780)

Audit D-1481 item 2 (e). Nothing was compiled or run: no Julia, no warm.sh, no daemon, no push. Only `python3 -I`, git.

## The extractor (one for all counts)
`runpy.run_path("tools/mutants/<LIST>.py")["MUTANTS"]`, then for each row `open(m["file"]).read().count(m["old"])` (text mode, as
`tools/mutate_ci.py one` reads it, line 437), run from the repo root. A row is good when the count is 1. Also counted per list: `old`
non-empty, `new` non-empty, `old != new`.

## Before (S02 tip 3a6daf780): 27 bad row entries in 12 lists
| list | rows | bad rows (count, file) |
|---|---|---|
| HF1 | 74 | F1C-C4 (2, src/pl-trace.jl) |
| LB3C | 54 | LB3-F8 (0, src/pl-qlf.jl) |
| LEFTROWS15 | 47 | LEFTROWS15-C19 (0, src/pl-proc.jl) |
| LEFTROWS5 | 20 | LR5-P4 (0, src/pl-wam.jl) |
| MOD3a, MOD3a2 (identical files) | 18 each | MOD3a-P1, MOD3a-P2 (0, src/pl-comp.jl) |
| PR1c | 60 | PR1-F7 (0), PR1-F9 (0), PR1-F15 (2), PR1-F17 (0), all src/pl-proc.jl |
| STACK-LANES1 | 241 | LR5-P4 (0): runpy of LEFTROWS5 |
| STACK-LANES1D | 67 | LEFTROWS15-C19 (0): runpy of LEFTROWS15 |
| TB5 | 60 | TB5-O5 (0), TB5-U5 (0), src/pl-tabling.jl |
| TH1AA | 10 | M1-M10, all 0 (src/pl-proc.jl) |
| TH1B | 41 | TH1B-M31 (6, src/pl-thread.jl) |

Count of bad row lines in the table: STACK-LANES1 and 1D repeat a row of LEFTROWS5 / LEFTROWS15, MOD3a2 repeats MOD3a: 23 distinct
bad rows over 10 own files. TB5-O5 is NOT new: its count is 0 on main 0e318890 too (16 leading spaces in `old`, the line has 8): a row
that never matched. All other rows were exactly once on main.

## After (tip of wip/mref-s02): all rows count 1, `old` non-empty and `old != new` in every row
Rows with an empty `new` are the by-design deletion mutants (LB3C 2, PR1c 1, STACK-LANES1 1, TB5 3, TH1B 9; TH1B-M31 left that set).
`python3 -I tools/mutate_ci.py plan` count equals rows in every list (HF1 74, LB3C 54, LEFTROWS15 47, LEFTROWS5 20, MOD3a 18, MOD3a2 18,
PR1c 60, STACK-LANES1 241, STACK-LANES1D 67, TB5 60, TH1AA 4, TH1B 41). `python3 -I tools/test_mutate_ci.py`: 25 tests OK.

## Per list: rows, applied, re-fitted, void (rows before = applied + void)
| list | before | applied | re-fitted | void |
|---|---|---|---|---|
| HF1 | 74 | 74 | 1 (F1C-C4) | 0 |
| LB3C | 54 | 54 | 1 (LB3-F8) | 0 |
| LEFTROWS15 | 47 | 47 | 1 (C19) | 0 |
| LEFTROWS5 | 20 | 20 | 1 (LR5-P4) | 0 |
| MOD3a / MOD3a2 | 18 / 18 | 18 / 18 | 2 each (P1, P2) | 0 |
| PR1c | 60 | 60 | 4 (F7, F9, F15, F17) | 0 |
| STACK-LANES1 / 1D | 241 / 67 | 241 / 67 | 0 (via LEFTROWS5 / LEFTROWS15) | 0 |
| TB5 | 60 | 60 | 2 (U5, O5) | 0 |
| TH1AA | 10 | 4 | 4 (M1, M2, M3, M10) | 6 (M4-M9) |
| TH1B | 41 | 41 | 1 (M31) | 0 |

## What each re-fit did (anchor by behaviour, D-0238)
- F1C-C4: `old` starts at tracemode's `if doit  # make sure trace works inside skip` line (the 8-space `skiplevel = SKIP_VERY_DEEP` + `end` also ends clear_skip); same fault. `new` keeps the `if` line: compiles.
- LB3-F8: `startConsult(sf)` is `startConsult(gd, ld, sf)`; same fault, `nothing`.
- LEFTROWS15-C19: a new function (`pl_local_definitions2_va`) sits before `BeginPredDefs`; the `old` ends with `# PORT: pl-proc.c local_definitions as pl_local_definitions2_va`; `new` unchanged otherwise.
- LR5-P4: the comment after `pendingSignal` is now `# THR-T11 (design row R6 (b))`; same fault.
- MOD3a-P1/P2: the test reads `sdef` (the shared definition), `old` says `sdef.module_`; P2's `new` `(m.index != sdef.module_)` (`sdef` is in scope at that line, `def` also, but the fault must read the same variable); P1's `new` is unchanged.
- PR1-F7 and F17: `def = getProcDefinition(...)` now sits between the foreign guard and the next line: the rows anchor on `elseif k == ...:number_of_clauses / :last_modified_generation` plus the guard line; F7 `new` flips `!=` to `==`, F17 `new` drops the guard (the original fault). F9: `def.impl_clauses.number_of_clauses` over two lines. F15: the isCurrentProcedure fallback also exists in `pl_local_definitions2_va`; `old` runs on to `def = proc.definition`, blank, `key = PL_get_atom(ld, what)`; `new` returns FFALSE and keeps the same tail.
- TB5-U5: the test is now the expression-bodied helper `isTabled2Definition` (line `    def.arity == 2 && ...`, no `if`); the same fault, arity 1; it also reaches `delete_pending_clauses` (src/pl-srcfile.jl:899), the row's target (the AB file) still reaches `untable_definition_clauses`. TB5-O5: 16 -> 8 spaces.
- TH1B-M31: `PL_LOCK(gd, L_THREAD)` occurs six times; `old` takes in the next line (`if gd.statistics_threads_created - ...`), `new` is that line alone.
- TH1AA: see below.

## TH1AA and wip/thr-tl1-s02
On this tree `setThreadLocalDefinition!` is the O_ENGINES body (pl-proc.jl ~1948), so none of the ten `#else`-body anchors exists. Re-aimed:
M1 (P_DYNAMIC off the flags line), M2 (P_THREAD_LOCAL off), M3 (P_VOLATILE off), M10 (answers false after `freeCodesDefinition!`); all four anchor
on one line each, kept at a statement start. VOID (removed from MUTANTS, kept in the header with reasons): M4, M5 (false never clears a flag
now), M6 (no `setDynamicDefinition!(def, val)` call), M7, M9 (the refusal is the code), M8 (the early return is the code). The `new` texts
are flag expressions or `return false`: they compile by inspection (names `P_*` and `Bool` return are those of the line).
Relation to wip/thr-tl1-s02 (a07aac103): its TH1AA.py replaced the whole MUTANTS block with E1-E7. Counted on THIS tree: E1, E2, E3, E4, E6, E7 occur once; E5 (0)
needs that branch's `def.codes = def.code_data.thread_local`. The two TH1AA.py edits conflict textually when both land: take wip/thr-tl1-s02's file
and, if the four M rows here are wanted, add M1, M2, M10 back (M3 equals E4, the same fault). Decision left to the dispatcher.

## Risks
- No `new` text was compiled. The mutants that can fail to load are the ones whose `new` I wrote: PR1-F15 (`return FFALSE` then `end`), TB5-U5
  (an expression after `=` on its own line), TH1AA rows. A NO VERDICT (does not load) shows it at once in the CI table.
- MOD3a and MOD3a2 are the same text; both edited alike. TB5-U5 now mutates the shared helper: the mutant breaks `unloadFile`'s untable
  events too (more kills, not fewer; the TARGETS of TB5.py were not widened).
- Rows outside the twelve that do not match (all bad on main 0e318890 as well, NOT S02's, not touched): ARGINL-D3 (2), AV5-V3 (2), AV6-C1/C2/T4 (0), BLOB-M8, DICT-D1/D2,
  ENG3-3/5 (ENG3d), FW-A2..A5 (FRAMEWATCH), G1C-P1, LB2B-E4, LB7 (7 rows), P1-A9 (3), Q10-39/43/48 (Q10C), RDDICT-O1, S1-65, TE-M9 (THREAD-EXIT), CT4 (V9g). Full scan: 283 lists, 10046 rows.

## What the gate agent must do
Run the twelve lists in the CI battery (none run locally): HF1, LB3C, LEFTROWS15, LEFTROWS5, MOD3a, MOD3a2, PR1c, STACK-LANES1, STACK-LANES1D,
TB5, TH1AA, TH1B; read BADMATCH and NO VERDICT rows first (a re-fit that does not load or does not match). Pull this branch's commits onto the
S02 tree (they touch only tools/mutants/*.py and this file).
