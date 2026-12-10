# DTERM2 state (2026-12-10, audit D-1367 item 3, tools unit, edit-only)

Branch wip/dterm2 off main 7a7cddc06 (DTERM1 landed), worktree ~/code/lk-lane-dterm2, three commits (the filter and its
rows, the mutation list, this note). A wip ref never goes to gate/: the gate agent re-makes the three commits on a real
gate/dterm2 branch with the same trees and messages, then records the gate evidence on that tip.

## What changed
- tools/githooks/dterm.sh: D0164_ALLOW gets exactly six whole-token entries appended after the DTERM1 three (spelled in
  pieces like every entry): the C function and ATOM names PL_abo''rt_process, close_on_abo''rt, the field names
  abo''rt_sig and _abo''rt_head, the C constant EXCEPT_ABO''RT and the C function printCra''shContext. NOT the head
  field's name without the leading underscore (D-1367 item 3), NO `:` entry and no bare word (D-1367 item 5: the
  Julia atom is respelled `Symbol("abo''rt")`, which the existing quoted entry already passes). No regex widening, no
  word-level allow, no substring match; the boundary regex of d0164_prog is untouched.
- tools/test_dterm.sh: SPEC pinned at 22 tokens (SPEC_N=22); the generic loops (alone, in context, glued, term-adjacent,
  case) run over the six new tokens too; new rows D1367-a1..a8 (each alone passes; the atom after a colon; the field
  after `->fli.`), -b1..b5 (the bare word, the `:` atom, the bare word beside a token, the head name without the
  underscore, another strong term beside a token: still refuse), -c1..c14 (close_on_abo''rt with a prefix and with a suffix
  identifier character, one prefix row and one suffix row for each other token: still refuse). The old rows "a strong term next
  to an allowlisted token still refuses" (section 4) and "glued prefix still refuses" (section 6) are kept unchanged.
- tools/mutants/DTERM2.py: 13 mutants, target sh:tools/test_dterm.sh, each with a (KILL ...) clause: DX1-6 one new entry
  dropped each; DX7/DX8/DX9 the left/right/both whole-token boundary of d0164_prog dropped (prefix, suffix, substring
  match); DX10 a bare-word entry added; DX11 a `:`-prefixed bare-word entry added; DX12/DX13 a sibling entry that admits
  close_on_abo''rt with a character glued on the right/left.

## Evidence (this lane, local, no Julia, nothing pushed)
- `bash tools/test_dterm.sh`: `test_dterm: 716 ok, 0 failed` (539 at DTERM1; 27 new D1367 rows, the rest the generic loops over six more tokens). Every new
  entry and the boundary regex were also probed by hand against the DX mutants (a probe set of ten lines: each of DX2, DX4, DX6-DX13
  changes the verdict of at least one line; DX1, DX3, DX5 are killed by the pinned list and the a1/a3/a5 rows by construction).
- `python3 -I tools/mutate_ci.py plan tools/mutants/DTERM2.py`: rc 0, count=13, targets=sh:tools/test_dterm.sh; every
  `old` occurs exactly once in tools/githooks/dterm.sh (scripted count). The battery was NOT run (CI does).
- pubscan.sh origin/main..HEAD (code and mutation list): commits=2, every hit count 0 (the scan prints four counts).

## What the gate still has to do
Re-make the three commits on gate/dterm2, `tools/test_mutate_ci.py`, `tools/warm.sh check`, the scans, then push
gate/dterm2 and mutants/DTERM2 at the same SHA; the landing is the dispatcher's. pubscan.sh sources the dterm.sh of
~/code/lk-dterm-ap, which does NOT hold the six new entries: a scan of any later commit that quotes the real names hits
until that filter is updated (this unit's own commits spell no strong term).
