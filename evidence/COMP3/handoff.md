# COMP3 handoff (state 2026-12-13 ~07:30Z)

Worktree ~/code/lk-lane-comp3, branch wip/comp3 (base main 6852d28f6). Code committed (acbcdd04c); the test file
test/core_lang/test_comp3_swipl.jl (c01-c09) passes 100/100 on each of the three term types (300/300, no skip); the 31 mutants of
tools/mutants/COMP3.py are NOT yet run (CI battery, once). The lane needs a built home tree: copied from lk-lane-stackb (`cp -a home`).
Owed, in order: (1) lk_gate_evidence.sh (check, per-file x3, type_discipline, scans); (2) push gate/comp3 + mutants/COMP3;
(3) the local static-analysis run of the 19 manifest rows was stopped after 1 h (CI runs it): read it by name in the Evidence run.
Next code piece: PL_assert (pl-comp.c:9235); other blocked functions are listed below.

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
5. tools/mutants/COMP3.py (format of tools/mutants/MOD3a.py); TARGETS must name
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
