# DTERM1 state (2026-12-10, audit D-1362, tools unit, edit-only)

Branch gate/dterm1 off main 767bdadaa, worktree ~/code/lk-lane-dterm1, three commits (the code, the mutation list, this note).
The unit was first made as wip/dterm1 (tip dc8978e37), a local dry run that passed every check; a wip ref never goes to
gate/, so the three commits were re-made here with the same trees and messages. The gate evidence is on this branch's tip
(the commit that carries this note). gate/dterm1 and mutants/DTERM1 are pushed at that one SHA.

## What changed
- tools/githooks/dterm.sh: D0164_ALLOW gets exactly three whole-token entries appended after the filesex phrase
  (spelled in pieces like every entry): the public API names PL_abo''rt_hook and PL_abo''rt_unhook and the upstream C
  name cleanAbo''rtHooks. Dated comment 2026-12-10 / D-1362. There is NO D-1274 (1) entry in this tree (that
  one lives only in the lk-dterm-ap checkout that pubscan.sh sources), so the comment does not cite it.
- tools/test_dterm.sh: the pinned list SPEC is 16 tokens (SPEC_N=16); the generic loops (alone, in context, glued,
  term-adjacent, case) now run over the three new tokens too; new rows D1362-a1..a3 (each alone passes), -b1..b4
  (bare word, bare word next to a strong term, token next to a strong term: still refuse), -c1..c8 (glued fourth names
  refuse), -d1/-d2 (the real foreign-hook-list line passes, plus another strong term refuses).
- tools/mutants/DTERM1.py: 11 mutants (DT1-3 entry dropped, DT4-6 entry widened to the bare word, DT7-9 sibling entry
  admitting the token with an X glued on, DT10/DT11 left/right whole-token boundary of d0164_prog dropped), target
  sh:tools/test_dterm.sh, each with a (KILL ...) clause. The boundary is one global regex, so "drop the boundary for
  that token" is realised as the sibling-entry mutant (DT7-9) plus the two global ones.

## Evidence (this lane, local, no Julia)
- `bash tools/test_dterm.sh`: `test_dterm: 539 ok, 0 failed`.
- `python3 -I tools/test_mutate_ci.py`: `Ran 25 tests ... OK`.
- `python3 -I tools/mutate_ci.py plan tools/mutants/DTERM1.py`: rc 0, count=11, targets=sh:tools/test_dterm.sh; every `old` occurs exactly once in tools/githooks/dterm.sh (scripted assert).
- Mutants applied by hand to a copy of tools/ (LOGICKERNEL_DTERM_TOOLS seam), exit code and failing rows: DT1-DT3 exit 1
  (3 failing rows each: the pinned list plus the D1362-a row); DT4-DT6 exit 1 (43/43/42 rows); DT7-DT9 exit 1 (2 rows
  each: the pinned list plus D1362-c1/-c5/-c4; DT7 checked by name); DT10 exit 1 (37 rows, first 'glued before');
  DT11 exit 1 (59 rows). All 11 killed.
- pubscan (pieces-spelling holds): commit 019e9733b `commits=1`, every hit count 0 (the scan prints four counts);
  commit 1b9989456 the same three zeros. Run in the lane with pubscan.sh's filter from lk-dterm-ap.

## What the gate still has to do
The CI run of gate/dterm1 and the mutation battery of mutants/DTERM1 at the same SHA; the landing is the dispatcher's.
Local evidence on the tip: tools/test_dterm.sh, tools/test_mutate_ci.py, the pubscan on main..tip, lk_gate_evidence.sh.
pubscan.sh sources the dterm.sh of ~/code/lk-dterm-ap, which does NOT hold the three new entries: a scan of any later
commit that quotes the real names hits until that filter is updated (this unit's own commits spell no strong term).
