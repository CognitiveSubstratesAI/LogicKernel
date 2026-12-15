# MREF-S02-PREP handoff (edit-only; branch wip/mref-s02m, worktree ~/code/lk-lane-mrefs02m)

Audit D-1483 (3), D-1487 (3) item 1. Nothing was compiled or run: no Julia, no warm.sh, no daemon, no push. Only `python3 -I`, git.

## What the branch is
wip/mref-s02m = wip/mref-s02 (156071da9) + wip/mref-main (ae9b4b561) + wip/thr-tl1-s02 (a07aac103), merged in that order, then three rename
commits. The new branch name is new: wip/mref-s02, wip/mref-main and wip/thr-tl1-s02 are untouched.
- Merge of wip/mref-main: one textual overlap, LB2c LB2-22 (both branches re-fitted it); kept mref-main's whole-line anchor
  (`highSourceFileIndex(gd::PL_global_data)::Int = ...`, once in src/pl-srcfile.jl of this tree).
- Merge of wip/thr-tl1-s02: the only textual overlap is tools/mutants/TH1AA.py. Resolution as ruled: thr-tl1's file (retirement header, E1-E7)
  plus M1 and M2 as mref-s02 had them (P_DYNAMIC dropped, P_THREAD_LOCAL dropped) and M10 re-aimed (thr-tl1's body has no `freeCodesDefinition!`
  line: the row now anchors on `def.codes = def.code_data.thread_local ...` + `return true` -> `return false`). M3 is E4 (P_VOLATILE dropped) and
  stays out; M4-M9 are VOID (header of the file). TH1AA: 10 rows (E1-E7, M1, M2, M10), each `old` once in src/pl-proc.jl.
  The merged tree therefore carries the thr-tl1 source (pl-vmi, pl-wam, pl-proc, pl-supervisor, ...): mutants pushed from this SHA run on
  S02 + THR-TL1; it is NOT the S02 gate tree.

## Renames (remote names that a push would have to force)
| list file at mref-s02 | new file | remote ref and SHA | reason |
|---|---|---|---|
| PR1c.py | PR1c2.py | mutants/PR1c dbcb05b43 | not an ancestor of the tip |
| STACK-LANES1.py | STACK-LANES2.py | mutants/STACK-LANES1 da767cb7f | not an ancestor |
| STACK-LANES1D.py | STACK-LANES2D.py | mutants/STACK-LANES1D da767cb7f | not an ancestor |
| ARGINL.py | ARGINL2.py | mutants/ARGINL 5faadc068 | not an ancestor (found here, a MREF-MAIN list) |
| FRAMEWATCH.py | FRAMEWATCH2.py | mutants/FRAMEWATCH c9671654e | not an ancestor (found here, a MREF-MAIN list) |
The new names do not exist remotely (`git ls-remote origin 'refs/heads/mutants/*'`, 173 refs, read once). STACK-LANES1B and 1C (remote da767cb7f,
not an ancestor) keep their names and their rows (only the family sentence of the header names the new lists): do NOT push those two.
Nothing else names these lists (tools/, .github/ and the TARGETS unions were searched; the lists that run groups by runpy name the original
LEFTROWS/CLAB2/CLAPROC2 files, not each other). Historical evidence files keep the old names.

## Counts (one extractor: `runpy.run_path` of every tools/mutants/*.py, `open(file).read().count(old)`, good at 1)
Scan of the tip: 284 lists, 10077 rows, 0 bad (TB5-O5 is good here: S02's re-fit). `tools/test_mutate_ci.py`: 25 tests OK.
`python3 -I tools/mutate_ci.py plan tools/mutants/<list>.py` count = the rows of the list for every list this branch edits (59 files).
S02's twelve (710 rows; 704 at mref-s02, TH1AA 4 -> 10): HF1 74, LB3C 54, LEFTROWS15 47, LEFTROWS5 20, MOD3a 18, MOD3a2 18, PR1c2 60,
STACK-LANES2 241, STACK-LANES2D 67, TB5 60, TH1AA 10, TH1B 41.
MREF-MAIN's seventeen (679 rows; LB2c 80, not 81: S02 retired LB2-85): ARGINL2 27, AV5 12, AV6 38, BLOB 14, DICT 25, ENG3d 11, FRAMEWATCH2 27,
G1C 24, LB2B 47, LB2c 80, LB7 105, P1 39, Q10C 48, RDDICT 53, S1 62, THREAD-EXIT 11, V9g 56. Also in the tree: TL1 25 (thr-tl1's list).

## Push-ready as mutants/<LIST> at the tip (no remote ref, or the remote SHA is an ancestor: a fast-forward)
All 29 lists above. Remote already present at an ancestor (fast-forward): AV5, BLOB, ENG3d, THREAD-EXIT (ae9b4b561), P1 (f11a007ac),
LB2c, TB5 (a442a9c61). All others: no remote ref.

## Not resolved
- tools/mutants/THR-T18.py lists TARGETS test/core_lang/test_thr_t16_class_a_swipl.jl, which does not exist in the tree (also not at S02 3a6daf780);
  not a list of this step; do not push THR-T18 until its TARGETS are fixed.
- Remote name clashes of lists this branch edits and does not rename: AR1 (thr-tl1's 4-line edit; remote 39c166d15 not an ancestor),
  STACK-LANES1B, STACK-LANES1C. They need a new name before any push.
- pubscan 156071da9..tip: wording line 1 in evidence/THREAD9/handoff.md, shown only through the -m diff of the merge commit; it comes from commit
  492aa5d59 of the S02 stack, not from this branch. The three rename commits, and the ranges of wip/thr-tl1-s02, wip/mref-main, wip/mref-s02
  each, read private-id 0, term-filter 0, wording 0.
- The gate for S02 itself (its own tree, without the thr-tl1 source) is not this branch: a mutants/<LIST> push of these lists runs on the merged tree.
