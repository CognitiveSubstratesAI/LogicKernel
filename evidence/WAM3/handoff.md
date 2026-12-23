# WAM3 handoff (lane clone ~/code/lk-lane-wam1, branch wip/wam1 on 472938257)

## WAM3A (2026-12-11, edit-only, forced hand-back at the 150k context cap). Nothing run (no Julia), nothing pushed, NOTHING COMMITTED.
The cap hook blocked the first `git commit`. State in the worktree:
- STAGED (ready for the UPSTREAM commit): src/pl-wam.jl (+5 functions), test/static_analysis_manifest.jl (+5 rows, WAM3 block after
  `PL_query_data`). Read-back done; the absence-claim hook passed after the rewording (positive phrasing).
- UNTRACKED: evidence/WAM3/plan.md (the classification; DOC commit) and this file.
- The commit hook refuses a commit while any other file is unstaged or untracked: commit order = move plan.md + handoff.md aside (to the
  scratchpad), commit UPSTREAM (message below), move them back, `git add evidence/WAM3`, commit DOC.

UPSTREAM message (prepared, pubscan-clean words):
  UPSTREAM: pl-wam.c do_undo, PL_open_signal_foreign_frame, findStartChoice, dbg_except_unwind_ltop, PL_query_arguments (swipl-devel 18168e629eab)
  + body: one line per function (see plan.md), "Their upstream callers (the debugger arms, dispatch_signal) come with later steps.",
  "Five manifest rows (WAM3 block). Edit-only: nothing was run.", trailer Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>.

## The five ports (src/pl-wam.jl, each `# PORT: pl-wam.c <name>` + pin lines + DIVERGES)
- `do_undo(ld, m::mark)::Nothing` after `reclaim_attvars`: calls `Undo!`.
- `PL_open_signal_foreign_frame(ld, sync::Bool)::Int` after `PL_open_foreign_frame`: minspace = SIZEOF_LOCALFRAME + MINFOREIGNSIZE,
  margin = sync ? 0 : MAXARITY; `!hasLocalSpace(minspace+margin)` -> sync: `growLocalSpace(ld, minspace, ALLOW_SHIFT) != BOOLEX_TRUE` -> 0;
  async -> 0. Then `pushFliFrame!(ld, ld.lTop + margin)`, size 0, `Mark`, parent, lTop = base + SIZEOF_FLIFRAME, fli_context; returns base.
- `findStartChoice(ld, fr, ch)::Int` before `findCatchExit`: `while ch != 0 && choices[ch].base > frames[fr].base`; frame match: CHP_JUMP of a
  non-P_FOREIGN predicate continues (ch = parent), anything else returns ch; returns 0.
- `dbg_except_unwind_ltop(ld)::Nothing` after `dbg_discardChoicesAfter`: e_top = argFrameP(env base, arity), c_top = choices[BFR].base +
  SIZEOF_CHOICE, clause = nothing, e_top = max, `setLTop!`, walk fli_context while base > lTop (0 ends it).
- `PL_query_arguments(ld, qid)::Int` before `PL_set_query_data`: QueryFromQid != 0 and magic == QID_MAGIC -> argFrameP(frames[q.frame].base, 0);
  else `error("PL_query_arguments(): invalid qid")`.

## LEFT (next agent, edit-only), in order
1. The UPSTREAM commit, then the DOC commit (plan.md + this file), as above.
2. test/core_lang/test_wam3_swipl.jl (header as test_wam2_swipl.jl: ORIGINAL:, hand-written values with C line refs, TERM TYPES line; uses
   rules_common.jl `_RDB`, `_rproc`, `_radd!`, `_rf/_rs/_rv`, `lk_answer`, `_rcanonical`). Planned rows:
   - do_undo: fid = PL_open_foreign_frame; t = PL_new_term_ref; PL_put_variable; m = Mark(ld); t2 gets foo(x) (putSlotValue!); PL_unify(t, t2);
     do_undo(ld, m) -> PL_is_variable(t), ld.gTop == m.globaltop (guard frozen_bar <= m.globaltop).
   - PL_query_arguments: av = PL_new_term_refs(ld, 2) holding a and foo(x); PL_open_query on =/2 -> result == argFrameP(frames[q.frame].base, 0),
     lk_answer of result and result+1 are a and foo(x); a nested query: the outer qid still gives its own frame; after PL_close_query
     @test_throws ErrorException.
   - findStartChoice: q1 on a user p/1 (`_radd!`; guard P_FOREIGN clear): BFR (CHP_TOP, below the frame) -> 0; c1 = newChoice(CHP_JUMP, fr1) -> 0
     (skipped); c2 = newChoice(CHP_CLAUSE, fr1) -> c2, from c1 -> 0; c3 = newChoice(CHP_DEBUG, top1) -> from c3 gives c2. Then a foreign
     frame, q2 on atom_length/2 (guard P_FOREIGN set), c4 = newChoice(CHP_JUMP, fr2) -> c4; findStartChoice(fr1, c4) -> 0 (q2's choice has
     parent 0). Close q2, q1.
   - PL_open_signal_foreign_frame: l0 = lTop; async -> fid == l0 + MAXARITY, lTop == fid + SIZEOF_FLIFRAME, record parent/size/mark; discard
     -> lTop == fid, fli_context back; `lowerLTop!(ld, l0)` (dispatch_signal's restore); sync -> fid == l0; async with lTop = lMax - 10
     (set and restored by the test) -> 0, lTop unchanged. The sync grow path is a gap (growStacks! with a forged lTop: not tested).
   - dbg_except_unwind_ltop: open query on =/2 (env = q.frame, BFR = q.choice); set frames[fr].clause = gd.clauses_top_cref; open a foreign
     frame above -> call -> lTop == argFrameP(fr base, 2), fli_context == the one before, clause === nothing. Second row: newChoice(CHP_JUMP,
     fr) above the arguments, a foreign frame above it -> lTop == choice base + SIZEOF_CHOICE. Close the query.
3. tools/mutants/WAM3.py (~25; copy tools/mutants/WAM2.py's format; TARGETS = test_wam3_swipl.jl plus every test file calling Undo!/do_undo
   for the do_undo mutant (D-0238: `git grep -l 'Undo!\|PL_rewind_foreign_frame\|PL_discard_foreign_frame' -- test`). NO ENDLESS LOOP: never drop
   `ch = c.parent` in findStartChoice or the fli_context step. `python3 -I ~/backups/lk-reports/mutchk.py tools/mutants/WAM3.py` bad 0.
4. Cost rows `core_lang/test_wam3_swipl.jl 3.0` in test/pkgtest_costs.tsv and test/unit_costs.tsv (a guess; flag it in the commit message).
5. `bash ~/backups/lk-tools/pubscan.sh 472938257..HEAD wam3` expecting 0/0/0.

## GATE ORDER (the gate agent, Julia)
1. `tools/warm.sh fmt`; 2. `tools/warm.sh check` (includes the Pkg.test-way run; struct changes of WAM2 restart the daemon);
3. test_wam3_swipl.jl (and test_wam2/test_wam1) on all three term types (`warm.sh file <f>`); 4. test/test_type_discipline.jl;
5. `tools/pkgtest_way.sh test/core_lang/test_wam3_swipl.jl` (one at a time); 6. push `mutants/WAM3` at the WIP SHA, branch-gate, the D-0164
term scan (pubscan), then `gate/wam3` and `mutants/WAM3` at the SAME SHA.
RISK SPOTS: `PL_open_signal_foreign_frame` leaves lTop raised by the margin after a discard (faithful: dispatch_signal restores it);
`dbg_except_unwind_ltop` may lower lTop onto a foreign frame at exactly e_top (kept as context, as upstream's strict `>`).

## WAM4 (2026-12-11, edit-only, nothing run): the test, the mutants, the cost rows. Commit 81bbad539 on wip/wam1 (over f0b21a7da, 709f2d56a)
Done: LEFT items 2-5 above.
- test/core_lang/test_wam3_swipl.jl: five testsets (do_undo; PL_query_arguments; findStartChoice; dbg_except_unwind_ltop;
  PL_open_signal_foreign_frame). Expected values hand-written from the C (line refs in its header). Helpers: `_w3_open` (a query on
  terms, never run), `_w3_rec` (query index, frame, top frame, embedded choice), `_w3_pop_choice!`. Queries are closed after the forged
  choice points are popped (a close with forged `CHP_CLAUSE`/`CHP_DEBUG` choices above the frame would walk them in discardChoicesAfter).
- tools/mutants/WAM3.py: 37 mutants, 2 declared equivalent (`qargs-magic-test-dropped`, `fsc-bound-inclusive`); mutchk: bad 0,
  union==TARGETS (TARGETS = the new file only: the five functions have no caller in src/ or in another test file; the files that call
  `Undo!` do not reach `do_undo`'s mutated statement). Loop-free by construction (see its header).
- Cost rows `core_lang/test_wam3_swipl.jl 3.0` in test/pkgtest_costs.tsv and test/unit_costs.tsv: a GUESS, re-measure at the gate.
- pubscan f0b21a7da..HEAD: 0 / 0 / 0.

GAPS (named in the file headers): the sync arm of PL_open_signal_foreign_frame that grows the stack and its refusal; a foreign frame at
exactly `lTop` in dbg_except_unwind_ltop (strict `>`); the `QID_MAGIC` test of PL_query_arguments.

RISK SPOTS for the first Julia run (the test was NOT run; each is an assumption read from the source):
1. `_w3_open` on `atom_length/2`: the guard `predicate.flags & P_FOREIGN != 0` assumes the user-module procedure resolves to the system's
   foreign definition in `getProcDefinedDefinition`; if it does not, the foreign row fails at that guard (not at findStartChoice).
2. `lk_answer(ld, PL_query_arguments(...))` reads the frame's argument slots (links to the caller's term references): if
   `export_cells` does not follow `_slot_link!` slots, compare the slot words instead.
3. do_undo row binds with `LK._bind_const!` on the cell of a term reference made before the mark; `length(ld.trail) > m.trailtop` assumes it
   is trailed (the cell lies at or below `mark_bar`).
4. dbg_except_unwind_ltop rows raise `ld.lTop += 3` raw so a foreign frame lies strictly above `e_top`/`c_top`; `PL_open_foreign_frame` then
   asserts nothing about the gap. After row (1) `fliframes[fb]` stays readable (records are not cleared on a drop).
5. PL_open_signal_foreign_frame room rows set `ld.lTop` near `lMax` by hand and reset it to `l0`; they never call `growLocalSpace`.

GATE ORDER for WAM3+WAM4 (the gate agent, Julia): as above (fmt, check, test_wam3_swipl.jl on all three term types, test_wam2/test_wam1,
test_type_discipline, `tools/pkgtest_way.sh test/core_lang/test_wam3_swipl.jl`, push `mutants/WAM3` at the WIP SHA, pubscan, then
`gate/wam3` + `mutants/WAM3` at the same SHA). A failing row of risk spots 1-3 is a test assumption: fix the row, not the port, unless
the C says otherwise.
