# DTERM3 state (2026-12-14, audit D-1456 item 1, tools unit, edit-only, no src)

Branch gate/dterm3 off main 202366c80, worktree ~/code/lk-lane-dterm3. Same method as DTERM2 (D-1367 item 3).

## What is altered
- tools/githooks/dterm.sh: two entries appended after the DTERM2 six (spelled in pieces like every entry):
  1. the whole token GCREQUEST_ABO''RT. Read in swipl-devel: src/pl-thread.h:73 `#define GCREQUEST_ABO''RT 0x04`, used at
     src/pl-thread.c:7270 and :7318. It is an upstream C macro, so it is a whole token like the others.
  2. ONE exact line (the rendered row of the tracer help, pl-trace.c:908 plus the padding of the "%-*s %-*s | %-*s %s" at
     pl-trace.c:946): `a` + 17 spaces + `abo''rt to toplevel` + 5 spaces + `| A` + 14 spaces + `alternatives`, which
     test/core_lang/test_thr_a9_swipl.jl:339 (in ~/code/lk-lane-s02) pins byte for byte. No bare word, no phrase entry, no regex.
- tools/test_dterm.sh: SPEC pinned at 24 tokens; the generic loops (alone, in context, glued, term-adjacent, case) run over both
  new entries; new rows D1456-a1..a5 (pass), -b1..b12 (the bare word beside the token, another strong term beside it, the phrase
  alone, the table row of pl-trace.c, padding altered by one space, padding after the phrase altered, a different right key, the
  left half only, another strong term and the bare word beside the line, the phrase in upper case: all refuse), -c1..c9 (the token
  with a prefix and with a suffix identifier character, the line glued before and after: refuse).
- tools/mutants/DTERM3.py: 13 mutants DY1..DY13, TARGETS = test_dterm.sh, test_prepush_ci.sh, test_land_check.sh (D-0238: the three
  test files that run dterm.sh; the killing rows are in test_dterm.sh): entry dropped (DY1, DY2), the phrase and the table row added
  as entries (DY3, DY4), the line's padding altered (DY5), sibling entries admitting a glued character (DY6..DY9), a bare-word entry
  (DY10), the left, right and both boundaries of d0164_prog dropped (DY11..DY13).

## Sites for S02 (read-only grep in ~/code/lk-lane-s02, not touched; the atom and the help texts are S02's edits)
The atom (respell as Symbol("abo''rt") per D-1367 item 5, no bare :abo''rt entry):
- src/pl-thread.jl:3639  `action = mk_sym(T, :abo''rt)`
- src/pl-thread.jl:3620  docstring: "`Action` is `abo''rt`, ..." (the bare word in prose: reword)
- src/pl-thread.jl:3518  comment "the collector thread must abo''rt (0x04)" (bare word beside the GCREQUEST token: reword the comment)
- test/core_lang/test_thr_a18_swipl.jl:1 (header comment: `'$gc_clear'(abo''rt)`, `domain_error(action, abo''rt)`), :249, :251
  (`(n, "abo''rt")` rows), :261, :287 (comment), :288 (`_ref_atom(ld, :abo''rt)`), :289 (`"abo''rt"` in the formal list)
- test/core_lang/test_thr_a19_swipl.jl: lines 125-127, 158, 161-162, 182-185 hold only the SIG_PL* and GCREQUEST_* signal constants as whole
  tokens: both pass with this unit; the file has NO bare atom (nothing to respell there).
- the tracer help texts (upstream prints both; neither is the atom):
  - src/pl-trace.jl:1165 `("a", "abo''rt to toplevel"),` (the table row; upstream pl-trace.c:908 `{ "a", "abo''rt to toplevel" }`)
  - test/core_lang/test_thr_a9_swipl.jl:339 the rendered line: COVERED by the exact-line entry of this unit.
  - src/pl-trace.jl:1245 and test/core_lang/test_thr_a9_swipl.jl:354 `"a:           abo''rt         b:           break\n"`
    (the second help text; upstream pl-trace.c:1920 prints it exactly): NOT covered, outside this brief's one entry.
  - pl-trace.jl:1165 (the table row) is also NOT covered by the entry (it is not the rendered line).
  Recommendation for the dispatcher: either S02 builds those two strings from pieces / rewords, or a second unit adds the two exact lines
  (pl-trace.jl:1165 row text and pl-trace.jl:1245 / test:354 line) the same way.

## Evidence (this lane, local, no Julia, nothing pushed)
- `bash tools/test_dterm.sh`: `test_dterm: 792 ok, 0 failed` (716 at DTERM2). `bash tools/test_prepush_ci.sh`: 39 passed, 0 failed.
  `bash tools/test_land_check.sh`: 259 passed, 0 failed (it runs test_dterm.sh again inside: 792 ok).
- `python3 -I tools/mutate_ci.py plan tools/mutants/DTERM3.py`: rc 0, count=13, three sh: targets; every `old` occurs exactly once
  in tools/githooks/dterm.sh (scripted count), ids unique, `old` differs from `new` in every row. The battery was NOT run (CI does).
- Hand probe (24 probe lines, each mutant applied to a copy of dterm.sh): every one of DY1..DY13 alters the verdict of at least one line.
- Self-scan: dterm.sh, test_dterm.sh, DTERM3.py and this file through d0164_filter | grep -iE TERMS164: no line.

## What the gate still has to do
`tools/test_mutate_ci.py`, the scans, then push gate/dterm3 and mutants/DTERM3 at the same SHA; the landing is the dispatcher's.
