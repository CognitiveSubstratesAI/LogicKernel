# COMP3 handoff (state 2026-12-13 ~12:00Z)

Worktree ~/code/lk-lane-comp3, branch wip/comp3 (base main 6852d28f6). STATE: the first push (gate/comp3 + mutants/COMP3, d9375c055)
failed CI/battery for three reasons (survivor COMP3-M9, boot-image pin 132, gate-split header); the fix commit 7846ee541 also adds
PL_assert (pl-comp.c:9225; testset c10, 111/111 per type; mutants P1-P4). The mutants ref must match tools/mutants/<NAME>.py, so the list
is renamed COMP3B.py in the next commit; the second push goes to NEW names gate/comp3b + mutants/COMP3B (no force-push). gate/comp3 and
mutants/COMP3 stay as the record of the failed run; deletion is asked for only after COMP3B is green.
Read by name after the push: CI, Evidence (static-analysis shards for the manifest rows, boot-image, gate-split), the COMP3B battery
(M9 must be caught; P1-P4 verdicts).
Blocked functions still to port: getVarDef..., put_functor, the D_BREAK family, fill_ca1_info, not_breakable, vm_compile,
vm_compile_instruction, $vm_assert, $xr_member.

## Next agent, in order
1. Read the appended section; run `awk` for code lines > 92 cols (vm_list's signature line, the
   wouldBindToDefinition body test, the PL_unify_predicate signature are known long): wrap in Blue
   style (tools/warm.sh fmt does it; the agent could not run it).
2. COMMIT the src edit first (`ADDED: ...` subject, 5-10 lines, Co-Authored-By line).
3. Manifest rows in test/static_analysis_manifest.jl (one per new method; see the rows near
   `(LK.initVMIMerge, Tuple{UInt64}, true)` for 1-arg ones and `push_compiler_warnings` at ~line 518
   for LD/CInfo ones): free_compiler_warnings!(CInfo), clearVarTable!(CInfo), checkCodeTable(),
   initWamTable(), cleanupWamTable(), separate_vmi(Int), mergeCount(Vector{vmi_merge}),
   addMerge!(MergeTable,UInt64,vmi_merge), mergeSeq!(MergeTable,UInt64,UInt64,UInt64,Int,UInt64),
   mergeStep!(...), cleanupMerge!(MergeTable), new_merge_table(), _merge_end(),
   vm_list(IO,Code{T},Union{Nothing,Code{T}}) per term type, stepDynPC(Code{T},code_info),
   clauseBodyContext(GD,Clause{T}), wouldBindToDefinition(GD,Definition{T},Definition{T}),
   PL_unify_predicate(GD,LD,Int,Procedure{T},Int), output_indirect!(CInfo,UInt64,T),
   pl_redefine_system_predicate1_va(LD,Int,Int,control_t{T}). Check `MergeTable`/`I_HIGHEST` are
   not flagged as globals by tools/lint_globals.jl (I_HIGHEST is an immutable const; MergeTable a
   type alias).
4. Test file test/core_lang/test_comp3_swipl.jl (`# ORIGINAL:` and `# TERM TYPES PER CHUNK: ALL`,
   pattern of test/core_lang/test_thr_t5_class_a_swipl.jl; ld via `PL_local_data{_P}(PL_global_data{_P}())`).
   Cases: checkCodeTable() runs (and initWamTable returns the same blocks as initSupervisors);
   build a MergeTable with the C `initVMIMerge` body (mergeStep!(H_VOID_N,H_VOID); the mergeSeq!
   rows of pl-comp.c:1876-1888) and compare each H_VOID/H_VOID_N list (minus the end entry) with
   `LK.initVMIMerge(c1)`; mergeCount/addMerge! keep the I_HIGHEST end; cleanupMerge! empties;
   vm_list on a compiled fact into an IOBuffer ("0   H_ATOM" style: `%-3zd %s`), stop at the
   first exit when end_ is nothing; stepDynPC; clauseBodyContext with a `qm:h :- b` clause (CL_BODY_CONTEXT)
   and a plain one; wouldBindToDefinition with user/system definitions (user.supers is the chain);
   PL_unify_predicate; output_indirect! (literal operand); redefine_system_predicate on an
   existing predicate (swipl 10.1.20 is on PATH: `redefine_system_predicate(foo(_))` succeeds and
   a later `predicate_property(foo(_), redefined)` holds; type_error(callable, 1) for `1`).
5. tools/mutants/COMP3B.py (format of tools/mutants/MOD3a.py); TARGETS must name
   test/core_lang/test_comp3_swipl.jl plus every file that compiles clauses (the merge table is not
   read by the compiler: initVMIMerge is the constant function, so the new merge functions are
   exercised by the COMP3 test only), test/core_lang/test_colon_body_swipl.jl for clauseBodyContext
   callers (none yet: its only reader is the test), test/db/test_nth_clause_swipl.jl for the
   registration table.
6. Gate steps owed: fmt, check, per-file x3 term types, test_type_discipline, pkgtest_way,
   the withheld-term scan, mutants push.

## Left (functions of pl-comp.c still without a marker) and the blocker
- getVarDef, resetVarDefs, freeVarDefs, resetVars: the kernel keeps `compileInfo.vardefs` as a Dict
  (no LD->comp.vardefs array), so there is nothing to size or reset.
- make_atom_reachable, make_atoms_reachable, forAtomsInCodes, forAtomsInClause: atom GC absent;
  also B_EQ_VC / B_UNIFY_FC / B_UNIFY_VC carry a literal INDEX, not an atom word.
- put_functor: builds a compound on the global stack from a word; the term layer is immutable.
- D_BREAK family (matching_unify_break, free_break_symbol, cleanupBreakPoints, setBreak, clearBreak,
  clearBreakPointsClause, replacedBreakUnlocked, replacedBreak, $break_at, $current_break): the
  kernel declares no D_BREAK instruction; they need the break table and the I_* word replacement.
- OVERLAP with wip/measure-23 (already coded there, so not taken here): add_1_if_not_at_end, add_node,
  break_pc, ca1_name, clause_term_position, fetch_vm, find_code1, find_if_then_end, lookup_vmi,
  unify_vmi, vmi_property. Not yet coded anywhere: fill_ca1_info, not_breakable, vm_compile,
  vm_compile_instruction, $vm_assert, $xr_member.
- PL_assert (pl-comp.c:9235): wants a marker; its caller side is src/SWI-Prolog.jl (flag consts only);
  needs assert_term! with term_t/module args (exists: src/pl-comp.jl `assert_term!`), a good next
  piece with the flags PL_ASSERTA, PL_CREATE_THREAD_LOCAL, PL_CREATE_INCREMENTAL.

## Risks
- Nothing was run: checkCodeTable assumes every `_CODE_TABLE` name is a module-level constant of the
  same value as its slot (`getglobal(@__MODULE__, info.name)`); if one name is not, the test names it.
- `vmi_merge(code(I_HIGHEST), ...)` and `MergeTable(nothing, I_HIGHEST)` untested constructors.
- The registration of redefine_system_predicate/1 changes the table (test_nth_clause or an arity
  count test could read its length: none found by grep of PL_predicates_from_comp in test/).

# COMP3C (agent, 2026-12-13, edit-only, nothing run) — STATE

Base 90454472c (= gate/comp3b, in CI). Commit 72d6b1cfd on wip/comp3: `$xr_member/2` (pl_xr_member2_va + helper `_xr_data_literal`,
placed BEFORE the registration table in src/pl-comp.jl ~4800-4965 because the table names the function at load time; the table gets
the entry after nth_clause/3, flags NONDETERMINISTIC|VARARGS) and `not_breakable(gd, ld, op, clause, offset)` (end of the file).
The census: every pl-comp.c function that is not in the blocked list is already ported or sits on wip/measure-23 (lookup_vmi,
ca1_name = fill_ca1_info's table, vmi_property, fetch_vm, break_pc, find_code1, add_node, clause_term_position, unify_vmi);
`analyseVariables`/`AnalyseVariables2` are `analyse_variables!`/`analyseVariables2!`. Only TWO functions were left: the 6-12 asked
are not there. vm_compile, vm_compile_instruction and `$vm_assert` need `lookup_vmi` (measure-23; a duplicate definition if written
here): wait for the measure-23 merge. fill_ca1_info is covered by measure-23's `ca1_name` (its DIVERGES line says so).

## COMP3C2 (agent, 2026-12-13, edit-only, nothing run): tests, pin and mutant rows are WRITTEN (local, unpushed)
Commits on wip/comp3 after 0bbd838b0: 9c567d6e7 (testsets c11 not_breakable, c12 `$xr_member`/2; header scope REFERENCE -> ALL, src/pl-comp.jl),
648984015 (boot-image `_BI_KERNEL_MISSING_FOREIGN` 132 -> 131, DERIVED, dated comment), 881efd1c3 (tools/mutants/COMP3B.py: 17 rows XR1-XR14, NB1-NB3, TARGETS
now test_comp3_swipl.jl + test_boot_image_swipl.jl; each `old` counted exactly once in src/pl-comp.jl by a `python3 -I` script, ids unique). Then this handoff.
The wip/comp3 tip is the handoff commit; gate/comp3b (90454472c) is still the pushed one. No daemon lane was used; a daemon lane picks this up.

## What a daemon lane runs (in this order; nothing of this was run)
1. `tools/warm.sh fmt` (the new test text is NOT Blue-formatted: long lines in c12 will be rewrapped; re-fit any mutant `old` that fmt rewraps in
   src/pl-comp.jl: the rows XR* quote `pl_xr_member2_va`'s lines, NB* `not_breakable`'s), then `tools/warm.sh check` (includes the Pkg.test-way run, D-0222).
2. test/core_lang/test_comp3_swipl.jl on all three term types, then test/db/test_boot_image_swipl.jl (all three), test/test_type_discipline.jl,
   `tools/pkgtest_way.sh test/core_lang/test_comp3_swipl.jl`, both public scans, then the gate push + `mutants/COMP3B` at the SAME SHA.
3. Read first when a testset is red (the expected values are written from pl-comp.c, not measured):
   * c12 `rule` answers: expected sorted ["b","comp3_xp(_)","comp3_xq"]; if body compiles `comp3_xp(b)` differently (no B_ATOM), drop "b" and XR1's kill claim.
   * c12 `cg`/`cc`/`cm`: only membership and `length == _xr_operands(cl)` are asserted; if `c` of `f(c)` is no CA1_DATA operand the count still holds.
   * `_xr_has(.., p/1)`, `p/2`, `comp3_xq`, `user:comp3_xh(_)`: use `contextModule(gd, ld, ld.environment_frame)` with NO environment frame (test engine has none):
     if it raises, that is the first thing to fix (guard in the test or in the function: ASK the audit, it is a divergence only if upstream's frame-less answer differs).
   * the redo helper uses fresh term refs per answer and `(r & FRG_REDO_MASK) == REDO_INT` as T7 does; `PL_put_clref` on a never-asserted clause (as c04-c05 use).
   * c11: the culprit is `break(Ref, 7)`; `lk_value(child(culprit,3)) == 7`.
   * the pin: expect `missing_foreign` 131 on all three types; if CI says otherwise, the first run's `PIN` line decides (D-0083).
4. Survivors to expect (decide kill or equivalent with the file:line): XR3 (if every operand-bearing instruction sits last), XR9 (needs the erased clause to reach
   the check: c12 sets CL_ERASED on a never-asserted clause), XR13.

## Risks
- Nothing was run: Blue formatting, `_xr_operands` (iterates `codeTable(op).argtype`, assumes the 0x00 terminator is not a CA1_* kind), `LK.CL_ERASED` assignment on
  `ce.flags` (UInt32, mutable struct), `LK.REDO_INT`/`FRG_REDO_MASK`/`FRG_REDO_BITS` names (copied from test_thr_t7_class_a_swipl.jl).
- Header `# TERM TYPES PER CHUNK: ALL` was set per the brief on a file whose helpers use the global `_P` (as test_thr_t7_class_a_swipl.jl, also ALL).
- NOT done and why: vm_compile, vm_compile_instruction, `$vm_assert` wait for the measure-23 merge (lookup_vmi); the wouldBindToDefinition branch of `$xr_member`
  has no mutant row (its test needs a callee found only through a super module).

## COMP3C CI result (2026-12-13, gate/comp3c 1bdab9fa1) — read from the CI logs, nothing run locally
- CI `Julia 1 · files 1/3` (job 151198511637) and Evidence `reference · files 2/2` (job 151198511618) both fail the SAME line:
  `int_mbscoll, mbscoll, mbscasecoll (pl-string.c)`: test/core_text/test_os_string_utf8.jl:153
  (`LK.int_mbscoll(_z("abc"), _z("abd"), false) == LK.mbscoll(_z("abc"), _z("abd"))`; 69410 passed / 1 failed in CI, 41047 passed / 1 failed in Evidence).
- COMP3C touches neither that test file nor src/os/pl-string.jl (`git diff origin/main..HEAD --stat` lists: src/pl-comp.jl, test_comp3_swipl.jl,
  test_boot_image_swipl.jl, static_analysis_manifest.jl, COMP3B.py, port_inventory.md, this handoff). The earlier run at gate/comp3 d9375c055 did not fail there
  (it failed test_boot_image_swipl.jl:370 and test_gate_split.jl:165 only). main 90454472 Evidence is green.
- Both sides of line 153 are one function with one input; a difference needs libc's locale to change between the two calls (src/os/pl-string.jl:142 calls
  mbsrtowcs/wcscoll under the process locale). Cause not yet shown; do not claim it is a flake until the Evidence types 1 and 2 are read.
- Before a third wait: read the per-type result of the Evidence run, and whether `test_comp3_swipl.jl` shares a process with test_os_string_utf8.jl in the failing groups.
