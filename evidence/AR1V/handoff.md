# AR1-VERIFY handoff (Sonnet, 2026-12-15) — read-only verification, then git-only: no Julia process, no daemon, nothing pushed

Question (D-1484 (2a)): for every AR1 item, is it done on main, done on a branch, or open, with file:line from the code at origin/main 0e3188905
(not from notes). Pin = swipl-devel 18168e629eab (read with `git -C ~/code/swipl-devel-pin show 18168e629eab:src/<file>`).

## Scope of AR1 (D-0475 list, D-0520, D-0523, D-1424 (2))
succ/2; the 27 A_* VM instructions; compileArith/compileArithArgument; the 30th ar_funcdef (roundtoward/2); the decompile arms; the two limit-flag refusals owned by AR1
(docs/r2_owners.tsv rows 59-60 on main); the kill/equivalent rows (mutants AR1 / AR1B).

## Verdict per item

| item | verdict | evidence at origin/main 0e3188905 |
|---|---|---|
| succ/2 | DONE, on main | src/pl-arith.jl:3496 `# PORT: pl-arith.c succ as pl_succ2_va`, :3502 body, :4148 `PL_extension("succ", 2, ...)`; rows: test/core_lang/test_arith_preds_swipl.pl (28 `succ(` lines in .pl/.out), mutants AR1-S1.. in tools/mutants/AR1.py:25. Landed by 1c2ea3ec2 / 72642ea40 (2026-12-03). |
| the other 18 PRED_IMPLs of pl-arith.c | DONE, on main | pin PRED_IMPL list (19 incl. succ) vs `PL_extension` in src/pl-arith.jl:4148-4160; nth_integer_root_and_remainder/4 :3733-3737, current_arithmetic_function/1 :4069-4077 (registered :4155). |
| 30th ar_funcdef / roundtoward/2 | DONE, on main | src/pl-arith.jl:2995 `PORT ... set_roundtoward`, :3025 `PORT ... ar_roundtoward`; indexArithFunction :2854, functorArithFunction :2863, ar_func_n :2879. (ar1_handoff2: the 29 others landed as 46417bc0 / a1b5662e.) |
| A_* VM instructions (27 at the pin: 25 + A_ADD_FC + A_INTEGERW) | 26 DONE on main, 1 REFUSED BY NAME | every one of the 26 has a `const` in src/pl-vmi.jl (:642 A_ENTER .. :714 A_FIRSTVAR_IS; A_ADD_FC :399), an arm `@label` in src/pl-wam.jl (:6468 A_ENTER .. :6669 A_FIRSTVAR_IS; A_ADD_FC :6397) and a `# PORT: pl-vmi.c <NAME>` marker. A_INTEGERW: not declared, refused by name: docs/r2_owners.tsv:32 (owner REFUSED), src/pl-wam.jl:6441, pl-comp.jl:2538 (`CODES_PER_WORD` is 1). |
| compileArith / compileArithArgument | DONE, on main | src/pl-comp.jl:2464 `PORT compileArith` (compileArith! :2474), :2522 aa_frame, :2535 compileArithArgument (:2548), arithVarOffset :2399, hook under `optimise` :2770-2771 (O_COMPILE_ARITH); try_fast_condition! :3109 holds the A_ENTER / A_NE cases of the pin (pl-comp.c:2876-2899). Run-level rows: test/compile/test_body_code_swipl.jl (`_BC_ARITH_O`), mutants AR1-E47..E94 (tools/mutants/AR1B.py). |
| decompile arms (pl-comp.c:6452-6700) | DONE, on main | src/pl-comp.jl:5338-5377 (A_ENTER .. A_FIRSTVAR_IS, A_ADD_FC :5470), `_arith_goal_name` :5662-5670; pl-comp.c:5736-5744 A_VAR0..2 -> :5182-5186. A_INTEGERW: refused (above). |
| set_arith_flag limit flags: max_rational_size, max_rational_size_action, max_integer_size | OPEN on main (named refusal, two owned rows); WRITTEN on branch, UNRUN | main: src/pl-arith.jl:4016-4042 `NotPortedError` for any value but `infinite`/`error`; `check_mpq` :176-179 is the constant `true` ("unlimited"); r2_owners.tsv:59-60 (owner AR1). Branch: see "The remainder" below. |
| equivalents rows AR1-R10, RA3, R7, R29 | DONE, on main | evidence/equivalents.tsv, 4 AR1 rows, d_entry D-1406 (commits 642cf562a, 9c01a5edc, 8d41628f8, 6852d28f6). The old gate/ar1-n4, -n5, -n6 and wip/ar1eq carry the same four rows under older SHAs (patch-ids differ; content equal: superseded). |
| AR1 kill rows, N4 | DONE, on main | 82ced2907, 1d2f249bb (cost guard); tools/mutants/AR1.py has 107 mutant entries at main (137 after the restraint rows below). |
| mutants/AR1 and mutants/AR1B battery | NOT RUN to a verdict at an AR1 tip I can see | refs origin/mutants/AR1 (39c166d15, old base) and origin/mutants/AR1B exist; D-1424 (2b): push at the then-tip at the next AR1 edit: this branch IS that edit. |

Old AR1 branches (wip/ar1, wip/ar1m, wip/ar1land, wip/ar1-* ...): ahead of main by 47-54 commits each by `git cherry`, but their content is the line that landed
under squashed SHAs (b3ff9ad74, 72642ea40, 1c2ea3ec2, 322c97b9c on 2026-12-03). Nothing on them is outstanding except what wip/ar1eq adds (below). gate/ar1, gate/ar1-r7, gate/ar1-r8,
gate/wip-ar1-* are old gate refs of the same line.

## The remainder (the one OPEN item) and where it lives

Written earlier on `wip/ar1eq` (4341a5cea, lane ~/code/lk-lane-ar1eq, base cf1d5f8d8 = 309 commits behind main), not rebased, never run, never pushed:
* AR1-D restraints (evidence/AR1-C/handoff.md): `max_rational_size` and `max_rational_size_action` (error | float) become real: PL_local_data fields
  (src/pl-global.jl, a STRUCT edit: the warm daemon restarts by itself), `ERR_AR_TRIPWIRE` in src/pl-error.jl (pl-error.c:248-262), real `check_mpq(ld, r)` (pl-arith.c:861-885,
  limbs via `BigInt.size`), `ld` threaded through ar_rdiv_mpz / ar_u_minus / ar_copysign and callers (+ src/pl-read.jl), `PL_unify_uint64` (src/pl-fli.jl), set_arith_flag stores,
  get_arith_flag reads. `max_integer_size` stays a named refusal (the C check lives in GMP's allocator: pl-gmp.c:105-160; Julia BigInt cannot be hooked): DIVERGES, dispatcher decision (a).
  r2_owners.tsv keeps ONE AR1 row (max_integer_size). New file test/core_lang/test_arith_restraint_swipl.jl; 30 mutant rows AR1-RS1..RS30.
* AR1-D3 (evidence/AR1-D3/handoff.md): test/core_lang/test_arith_compile_swipl.{jl,pl,out}: 28 run-level rows of compiled arithmetic under `optimise`; the .out is the pin's swipl; joins TD3/TV2 targets.

## What I did in this step (git only)
`git worktree add ~/code/lk-lane-ar1v -b wip/ar1v origin/main` (base 0e3188905: it already holds all AR1 work above), then cherry-picked the six non-superseded commits of
wip/ar1eq in order (7d312455f, 60212b3a0, f3d547ebe, ca72387c7, 4a78f8880, 4341a5cea); the three equivalents commits of wip/ar1eq are NOT taken (main has them with D-1406).
`git merge-tree` of wip/ar1eq on main had exactly one conflict (evidence/equivalents.tsv, those three commits); the cherry-picks applied with none. Author and committer: the repo identity.
One text edit on top: the term-grep label in evidence/AR1-C/handoff.md (lines 45, 81) is reworded to "D-0164 term grep", because the D-0164 grep matches a word of the old label in the added lines.

## Checked here (read-only, no Julia)
* `python3 -I tools/mutate_ci.py plan tools/mutants/AR1.py` -> count=137 (137 entries in MUTANTS); AR1B.py -> count=154 (154 entries). The plan refuses a list whose target is outside TARGETS, and it passed.
* D-0164 grep over the added lines of the diff and over the six messages: no match (after the handoff rewording).
* New test files are found by glob: no list in the repo names test_arith_roundopt_swipl.jl, so no list needs a row for the two new files.

## UNRUN (all of it; the gate owner runs it on a free daemon)
fmt (Blue); `tools/warm.sh check` (a PL_local_data struct edit restarts the warm daemon; manifest rows were edited in test/static_analysis_manifest.jl: check_mpq, ar_u_minus,
ar_copysign, ar_rdiv_mpz, PL_unify_uint64); `test_arith_restraint_swipl.jl` and `test_arith_compile_swipl.jl` on all three term types (both NEW); then on all three: test_arith_swipl.jl,
test_arith_preds_swipl.jl, test_set_flag_swipl.jl, test_arith_round_swipl.jl (edited), test_prolog_flag_swipl.jl, test_arith_roundopt_swipl.jl, test_arith_vmi_swipl.jl (comment only),
test/compile/test_body_code_swipl.jl; test/test_type_discipline.jl; `tools/pkgtest_way.sh <file>` per edited or new test file, one at a time; the r2_status consistency (r2_owners.tsv key
`first(what, 60)` of the re-keyed max_integer_size row); push mutants/AR1 and mutants/AR1B at the WIP SHA once the TARGETS are checked; branch-gate; D-0164 grep; gate/ push at the same SHA.
Oracle probe owed BEFORE the gate (AR1-C handoff, "NOT verified"): the whole error term of a small max_rational_size at the pin (rows t_e1, t_e3, t_e4, t_e10 of the restraint test),
and swipl's limb count for 1r3 (premise of t_e1..t_e3). First-run snags listed in both handoffs ("Untested risks").

## Daemon
I used none. I do not read lanes.conf (dispatcher-only); I cannot say whether a daemon is free.
