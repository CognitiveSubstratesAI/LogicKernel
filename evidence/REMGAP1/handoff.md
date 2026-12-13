# REMGAP1 — leftover REAL-GAP names of pl-arith.c (9) and pl-comp.c (7) (edit-only; nothing was run, nothing pushed)

Branch wip/remgap1 on main 202366c80, worktree ~/code/lk-lane-remgap1. Pin 18168e629eab (read with `git show`). List:
~/code/lk-lane-prof1/evidence/GAPS2/real_gaps2.tsv. Lanes read: ARITHGAP1 (wip/arithgap1), COMPGAP1 (wip/compgap1, COMPGAP3).

## Commits
- ac8985473 ADDED: getVarDef, put_functor as functions; DIVERGES lines for the three pl-arith.c function macros (src/pl-comp.jl, src/pl-arith.jl, test/static_analysis_manifest.jl)
- 7fd2f20b1 ADDED: test/core_lang/test_remgap1.jl (+ .pl rows, .out oracle), evidence/REMGAP1/probe_remgap1.pl, probe_remgap1.out, probe_driver.pl
- (this handoff: next commit)
- tools/mutants/REMGAP1.py: NOT WRITTEN (context cap). The next agent writes it (plan below).

## The 16 names, sorted

### pl-arith.c (9)
| name | group | Julia construct (file:line on wip/remgap1) | test showing the same behaviour |
|---|---|---|---|
| `<` `>` `=<` `>=` `=\=` `=:=` (PRED_IMPL lt, gt, leq, geq, neq, eq) | (a) | `# PORT: pl-arith.c lt as pl_lt2_va` etc., src/pl-arith.jl:3317-3375 (`pl_lt2_va` ... `pl_eq2_va`) over `compareNumbers` :3302; registered in the PL_extension rows ~:4142. `coverage_credits` (tools/port_check.jl:849) credits a predicate through the C-function marker (`lt`), the gap tool matches the atom `<`: a tool difference, no code to write. A second marker over the same function is not possible (the first would be MARKER-ORPHAN). | test_remgap1.jl rows t0-t119 (6 operators x 20 operand pairs: int, bigint, float, rational, nan, inf, expressions) and t120-t149 (errors, left operand first); oracle test_remgap1.out |
| UNAIRY_FLOAT_FUNCTION (macro) | (c) | the 13 members, each a written-out expansion with `# PORT: pl-arith.c ar_<name>`: ar_sin :1363, ar_cos, ar_tan, ar_atan, ar_exp (~1372-1413), ar_sinh ... ar_erfc (~2237-2305). DIVERGES line naming the macro added at ar_sin (ac8985473) | rows t150-t232: value of each member at 0/1/0.5/1r2/-2/big and its errors (float_overflow, undefined, type_error, instantiation) |
| BINAIRY_FLOAT_FUNCTION (macro) | (c) | one member, ar_atan2 src/pl-arith.jl:~1416; DIVERGES line added | rows t233-t257 (atan2 and atan/2) |
| BINAIRY_INT_FUNCTION (macro) | (c) | three members ar_disjunct :920, ar_conjunct, ar_xor; DIVERGES line added at ar_disjunct | rows t258-t302 (3 operators x 15 pairs: bigint, negative, float and rational type_error) |
A macro is no function: no marker possible; the DIVERGES line is the ledger evidence (COMPGAP3's rule: a DIVERGES line naming the C name).
Checked by logic, not by name: the six PRED_IMPLs and all 17 macro members already had code (ARITHGAP1 read the same). Nothing in pl-arith.c needed new code.

### pl-comp.c (7)
| name | group | Julia construct | test |
|---|---|---|---|
| getVarDef (569) | (b) WRITTEN | new `getVarDef(index)::VarDef`, `# PORT: pl-comp.c getVarDef` + DIVERGES, src/pl-comp.jl before `pushBranchVar!` (~:448); `analyseVariables2!` now calls it (was `VarDef(index, -1, 1, UInt32(0), 0, nothing)` inline; same value). Manifest row `(LK.getVarDef, Tuple{Int}, false)` | white-box testset "getVarDef makes a fresh record" (fields, distinct objects, slot 40 past upstream's 32); rows t303-t314, t323-t324 (clauses with 40 and 70 variables, void variables, sharing) |
| put_functor (7095) | (b) WRITTEN | new `put_functor(ld, f)::Int` (position of the compound; DIVERGES: returns t where C stores consCompound(t) through p; no GLOBAL_OVERFLOW, the stack grows), src/pl-comp.jl just before `_dput_functor!`, which now calls it. Manifest row | white-box testset "put_functor lays the compound out" (functor word at p, arity zero cells, gTop += 1+arity, next compound at p+arity+1); decompile rows t303-t314 (compounds, lists, 40/70 args) |
| resetVarDefs (608) | (a) | COMPGAP3 marker `# PORT: pl-comp.c resetVarDefs as compileInfo` on wip/compgap1 (NOT on this branch; not duplicated here) | rows t318-t322 (clauses compiled one after another, a larger then a smaller arity: no stale record) |
| freeVarDefs (631) | (c) | COMPGAP3 DIVERGES on wip/compgap1 src/pl-comp.jl:292 (a Julia Dict is collected with its compileInfo); none here | rows t320-t321 compile the same and different clauses repeatedly with identical answers; no leak is observable by value ("no test yet" for memory) |
| resetVars (1678) | (c) | COMPGAP3 DIVERGES wip/compgap1 pl-comp.jl:180 (VarDef has no address/saved; the analysis writes nothing into the term) | rows t315-t319: the term and its variables after assertz are unchanged, also after an error (type_error callable / module) |
| make_atom_reachable (2317), make_atoms_reachable (2332) | platform (#if SIZEOF_CODE < SIZEOF_WORD false on LP64) | COMPGAP3 DIVERGES wip/compgap1 pl-comp.jl:6048 | white-box testset "a VM code is as wide as a word" (`sizeof(LK.code) == sizeof(LK.word) == 8`) |
Both (b) functions do not conflict textually with COMPGAP1's edits as far as read (their DIVERGES lines for getVarDef at ~:937 and put_functor at src/pl-inline.jl:471 are comment-only; when the branches merge DROP those two lines: the PORT marker now carries the DIVERGES). The (c) decisions are COMPGAP3's: this lane wrote no code for freeVarDefs, resetVars, make_atom(s)_reachable, resetVarDefs; the Julia constructs above are theirs (file:line on wip/compgap1) and the test rows are mine, on the audit rule D-1443.

Counts: (a) 7 (6 comparison predicates by C-function marker; resetVarDefs on wip/compgap1), (b) 2 written, (c) 6 (3 macros, freeVarDefs, resetVars; make_atom(s)_reachable are 2 platform names), platform 2.

## Test file (written blind, never loaded)
test/core_lang/test_remgap1.jl: 325 rows (test_remgap1.pl/.out; .out generated by swipl 10.1.20 with the driver evidence/REMGAP1/probe_driver.pl; the .pl is identical to evidence/REMGAP1/probe_remgap1.pl, generator in the scratchpad, python), plus 3 white-box testsets. Header `TERM TYPES PER CHUNK: REFERENCE` like test_arith_preds_swipl.jl (copied harness; floors measured on the .out: inst 20, type 36, float_overflow 4, true >= 50, false >= 60). First look if it fails: `LK.lookupFunctorDef(ld.functors, nw, arity)` and `LK._atom_word!(ld, sym)` in the put_functor testset (copied from build_term!), `ld.gstack`/`ld.gTop`, `LK.code`/`LK.word` widths; `LK.format_float` in enc (curfn's). Rows with `nan`/`inf` operands (cmpr) rely on `X is nan` evaluating.

## Mutants owed: tools/mutants/REMGAP1.py (plan)
TARGETS = [test/core_lang/test_remgap1.jl] plus the OLDER tests that reach the code (D-0238): arith: test_arith_swipl.jl, test_arith_vmi_swipl.jl (ar_* and the compare predicates); compile/decompile: the clause/decompile tests of test/ (find with `bash workflows/capability_search.sh decompile clause body_code`; test_body_code_swipl.jl is the compile test the COMPGAP1 test copies). Rows (`old` once in the file; check with python3 -I):
- pl-arith.jl pl_lt2_va..pl_eq2_va: `LT`->`LE`, `GT`->`GE`, `LE`->`LT`, `GE`->`GT`, `NE`->`EQ`, `EQ`->`NE` (one per predicate, 6; the `old` lines `compareNumbers(ld, A1, A2, LT)` are each unique).
- ar_atan2: swap n1.f and n2.f in `_libm_atan2(n1.f, n2.f)`; ar_disjunct/ar_conjunct/ar_xor: `|`->`&`, etc. (read the O_BIGNUM arm first); one operator-swap row per ar_sin..ar_erfc libm call (`_libm_sin`->`_libm_cos` etc.; equivalent only where the oracle values coincide: none expected).
- getVarDef: `times` 1 -> 0 (killed by the rows that read singletons/void variables: t304, t307), `index` -> `index + 1` (slot numbers show in decompile? NOT directly: the decompiler rebuilds by slot, so test via the compile rows t303-t314; if no row kills it declare it equivalent with the code reason, and do not guess), offset -1 -> 0.
- put_functor: `arityFunctor(ld.functors, f)` -> `+ 1`/`- 1` (killed by the layout testset and the decompile rows).
- never mutate a loop condition (none in these functions).

## Owed at the Julia step (all unrun)
`tools/warm.sh fmt` (the new docstring lines are long; Blue does not wrap strings), `check` (includes the Pkg.test-way run), test_remgap1.jl on all three term types, `tools/pkgtest_way.sh test/core_lang/test_remgap1.jl`, test/test_type_discipline.jl, JET on the 2 manifest rows (getVarDef, put_functor), port inventory regeneration (new names getVarDef, put_functor; 3 more DIVERGES markers), push `mutants/REMGAP1` at the WIP SHA, branch-gate, term-scan grep (diff + messages: done by eye on ac8985473 and 7fd2f20b1, no term; run the grep before the last commit), push `gate/remgap1` and `mutants/REMGAP1` at the SAME SHA.
Cost rows owed (never hand-edited): test/pkgtest_costs.tsv `core_lang/test_remgap1.jl` (suggest 1.6, like test_arith_preds_swipl.jl; not measured) and test/unit_costs.tsv (same file, estimate 8; not measured).

## Decisions for the audit
1. The six comparison predicates and the three macros: nothing to write; the gap tool should class the six as RENAME-ONLY-by-PRED_IMPL (credited by `coverage_credits` through the C-function marker) and the three macros MACRO-EXPANDED. Recommendation: regenerate real_gaps2.tsv with that rule.
2. getVarDef/put_functor are written as small functions (COMPGAP3's option A) instead of only a DIVERGES line: the behaviour is unchanged, they have callers, and they count DONE by marker. If the audit prefers option B, revert ac8985473's pl-comp.jl hunks (keep the macro DIVERGES lines).
3. Daemon: none used (edit-only); lanes.conf is the dispatcher's.

## DONE (MUT1 piece B, edit-only; nothing run)
- tools/mutants/REMGAP1.py written: 46 rows. RG1-LT..EQ and CMP7-CMP9 (nine comparison-predicate rows, `compareNumbers(ld, A1, A2, X)` in
  pl_lt2_va ... pl_eq2_va), F1-F13 (the 13 libm calls of UNAIRY_FLOAT_FUNCTION), F14-F15 (ar_atan2), I1-I9 (ar_disjunct, ar_conjunct, ar_xor:
  operator and the operand named in the type error), V1-V8 (getVarDef fields and its call), P1-P5 (put_functor size and position, its caller
  `_dput_functor!`). Each `old` once in its file (python3 -I); ids unique; `python3 -I tools/mutate_ci.py plan tools/mutants/REMGAP1.py` exits 0.
- NO row is declared equivalent: V2 (offset 0) and V6/V7 are killed only by the white-box getVarDef testset (every non-void variable's offset is
  overwritten at src/pl-comp.jl:1316), so a survivor there is a test fault, not an equivalence. If the comparison rows RG1-LT..CMP9 survive, first
  check whether the VM compiles `<` inline for the rows (then pl_*2_va runs only through call/N): the rows need a `call(<, X, Y)` variant.
- TARGETS = test_remgap1.jl + test_arith_swipl.jl, test_arith_vmi_swipl.jl, test_arith_preds_swipl.jl, test_arith_curfn_swipl.jl +
  test/compile/test_{analyse_variables,head_code,body_code}_swipl.jl, test_decompile.jl, test/db/test_clause_variables.jl, test_clause_swipl.jl;
  per-row `targets` list only the files that reach that row's code (the comparison rows run the arith files, the compiler rows the compile files).
- Still owed at the Julia step: everything of "Owed at the Julia step" above; plus the term-scan grep (diff + messages) before the last commit.
- No upstream finding noted. No daemon held by this lane.
