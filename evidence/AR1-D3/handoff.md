# AR1-D3 handoff (Sonnet, 2026-12-15) — EDIT-ONLY: no Julia process, no daemon, nothing pushed

Lane ar1eq (~/code/lk-lane-ar1eq), branch wip/ar1eq, on 4a78f8880. No new branch: the lane tip already carries the A_* arms and compileArith.

## What the brief assumed vs what is at the tip (measured by reading)
ar1_handoff9's "Left: d3 compileArith + compile rows + the .pl/.out triple" is STALE for this branch: commit 72642ea40 (UPSTREAM: pl-comp.c compileArith ...) already holds
`compileArith!`, `aa_frame`, `compileArithArgument!` (src/pl-comp.jl ~2464-2700) and the compileSubClause! hook (O_COMPILE_ARITH under `optimise`, ~2770).
I read both against `git show 18168e629eab:src/pl-comp.c` (compileArith 3854-3901, compileArithArgument 3955-4119): same instruction choice, same right-to-left operand order,
same roundtoward arms (A_ROUNDTOWARDS_A / _V, domain/type errors), same frame emission (A_ADD, A_MUL, A_FUNC0/1/2, A_FUNC n). No behavioural difference found; the DIVERGES are
named in the code (resolved terms, `A_INTEGERW` not emitted, `ignore_error` never read with a failed operand). Compile rows for the emitted code exist in
test/compile/test_body_code_swipl.jl (`_BC_ARITH_O`, the error testset), the mutants AR1-E47..E94 in tools/mutants/AR1B.py (TARGETS TD3). So no C name was ported this step: 0 new C names.

## Written (the one piece that was missing: the run of compiled arithmetic against swipl, the "triple")
* test/core_lang/test_arith_compile_swipl.pl — 28 rows t0..t27 compiled under `:- set_prolog_flag(optimise, true)`: the six comparisons (int, float, mixed, bigint, rational, +-0.0),
  literal operands (A_INTEGER, A_MPZ, A_MPQ, A_DOUBLE), A_ADD/A_MUL, A_FUNC0/1/2, nesting order, variables past slot 2 (A_VAR), A_FIRSTVAR_IS chains, A_VAR slow path (compound bound at run time),
  character constants, A_IS with a bound left side (identity: 3 is not 3.0), backtracking after a failed compare/is, a loop and bigint recursion, nan/inf, and the run-time errors of the instructions.
* test/core_lang/test_arith_compile_swipl.out — swipl 10.1.20 (the pin's 18168e62), two byte-identical runs of the roundopt driver; 29 lines (`ok` + 28 rows), no row is `exception`.
* test/core_lang/test_arith_compile_swipl.jl — the roundopt test's harness (enc / kernel_lines / swipl_lines), `_AC_EMITS` (predicate -> instructions its first clause must hold), the kernel's lines == the .out, and swipl live == the .out when swipl is on PATH.
* tools/mutants/AR1.py and AR1B.py: the new file is added to `TD3` and `TV2` (D-0238: it exercises compileArith!, compileArithArgument! and the A_* arms).
* test/core_lang/test_arith_vmi_swipl.jl: the stale header line "compileArith is not written" corrected.

## Unrun gates (the d3 Gate line of ar1_handoff9; NOTHING was run)
fmt; `tools/warm.sh check`; test_arith_compile_swipl.jl on all three term types (this one is new); test_arith_vmi_swipl.jl x3; test/compile/test_body_code_swipl.jl x3 (it is a TD3 target, not edited);
test_type_discipline.jl; `tools/pkgtest_way.sh test/core_lang/test_arith_compile_swipl.jl` (one at a time); `tools/pkgtest_way.sh test/core_lang/test_arith_vmi_swipl.jl` (comment only);
mutants/AR1B at the WIP SHA (targets now include the new file); D-0164 term grep; gate/ push.

## Untested risks (look here first on the first run)
* `_AC_EMITS` asserts `op in cd` on the clause's raw code vector: an operand word equal to an opcode can only make a check pass wrongly, never fail it; a FAIL means the predicate did not compile as meant,
  most likely candidates: `ev/2` (A_VAR0 expected), `void_is` (checked for A_ENTER only: compileSimpleAddition may take `_ is 1+2`), `lit3/1`, `chain/2` (B is A+1 is A_ADD_FC; the A_FIRSTVAR_IS and A_VAR come from the later goals).
* The kernel's formals of the run-time errors in t22..t27 (type_error(evaluable, foo/0), instantiation_error, evaluation_error, type_error(character, "ab"), ...) are compared byte for byte with swipl's: a mismatch is a finding to read first, not a test error.
* t24 `ev("ab", _)` and `ev([1,2], _)`: the kernel's A_VAR slow path on a string and a list; t18 (bigint `**`, `<<`, gcd, mod, //) and t19 (rationals through the function arms) hit pl-arith.jl paths the other arith tests reach only through is/2 as a call.
* `1r3` / `2r3` read as rational literals in a consulted file (used elsewhere: test_arith_preds_swipl.pl, test_arith_random_swipl.pl).
* The .out holds values formatted by the harness `format("f~w")`; the kernel side uses `LK.format_float(.., 3, 'e')` as the roundopt test does (`2.220446049250313e-16` and `3.141592653589793` in t6 are the checks).
* No oracle probe owed: every expected value is the pin's own swipl 10.1.20 output; nothing needs af9e2e7e.

## Daemon
I used none and cannot say whether one is free (edit-only; lanes.conf not read for state).
