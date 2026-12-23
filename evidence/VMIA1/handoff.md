# VMIA1/VMIA2 handoff (piece A of evidence/VMIPLAN1/plan.md; base 060f8df0e, wip/compplan1)

Edit-only, no Julia process, no push. VMIA1 coded the B_EQ/B_NEQ part and hit the context cap; VMIA2 coded the rest and
makes ONE commit `UPSTREAM: pl-vmi.c B_EQ_VV B_EQ_VC B_NEQ_VV B_NEQ_VC debug_eq_vv debug_neq_vv I_FAIL I_TRUE C_FASTCOND A_ADD_FC
(swipl-devel 18168e629eab)`.

## Dedup (VMIA1)
`git grep` of `procedures_strict_equal2|procedures_not_strict_equal2|procedures_is2|debug_eq_vv|debug_neq_vv` over HEAD, wip/stacka,
wip/wam1, wip/d387, wip/ar1-pin, wip/next1, wip/gcplan1: each ref holds only the older comment naming `debug_eq_vv` as uncoded; no
ref codes piece A. Merge risk: wip/stacka, wip/wam1, wip/d387, wip/ar1-pin, wip/gcplan1 all edit src/pl-wam.jl (other labels).

## Coded
1. src/pl-global.jl: fields `procedures_is2`, `procedures_strict_equal2`, `procedures_not_strict_equal2` after `procedures_arg3`
   (GD layout change: the warm daemon restarts by itself).
2. src/pl-setup.jl: three more `dc_proc` positional arguments (the only positional constructor call; `copy_global_data` is
   @generated from the fields).
3. src/pl-ext.jl `setBuiltinPredicateProperties!`: LOOKUPPROC(is2), (strict_equal2), (not_strict_equal2) before arg3 (upstream
   order, pl-ext.c:368-371 at the pin).
4. src/pl-wam.jl: `B_EQ_VV`, `B_EQ_VC`, `B_NEQ_VV`, `B_NEQ_VC` flag-off branches (argument slots at `argFrameP(ld.lTop, 0)` by
   `_slot_copy!`/`_argp_store!`, then `debug_eq_vv`/`debug_neq_vv`, two new helper labels, each `# PORT:` + `# DIVERGES:`).
5. (VMIA2) `C_FASTCOND`: first statement `!truePrologFlag(ld, PLFLAG_VMI_BUILTIN) && @goto C_IFTHENELSE` (pl-vmi.c:2820-2823).
6. (VMIA2) `I_FAIL` / `I_TRUE`: the flag-off branch calls fail/0 / true/0 via `lookupProcedure(…, 0, MODULE_system(gd))` per
   call (pl-vmi.c:3155-3185); no `# DIVERGES` line (I_CALL has none for the same frame form).
7. (VMIA2) `A_ADD_FC`: after `_deref_loc`, the flag-off branch builds `+(B, add)` (`allocGlobalCells!` 3 cells, `_functor_plus`,
   `_cell_link_lower!` as `bArgVar`, `consInt`), `_slot_new_var!` as `globaliseFirstVar(rp)`, then calls `is/2`
   (pl-vmi.c:4101-4121).
8. (VMIA2) docs/port_inventory.md row 274: 269 | 164 -> 271 | 166. Row 443 (coverage, VMI() names only) unchanged.
9. Manifest: no new method (labels and fields only); `PL_next_solution_guarded`, `setBuiltinPredicateProperties!`,
   `copy_global_data` are already entries.

## State of the test and mutants (VMIA2)
- test/core_lang/test_vmiplan1_swipl.jl (promoted from evidence/VMIPLAN1/test_vmiplan1_swipl.jl.draft, the harness of
  test_arg_body_swipl.jl): 81 cases, 82 pinned lines from swipl 10.1.20 (two runs byte-identical, 2026-12-11): inf_vb01-04,
  vb16-27 (`vi_infr`), g_/o_ pairs for vr01-vr10, answer rows g_x*/o_x* (==, \==, the condition, fail, a cut after a call,
  A_ADD_FC's sums), depth rows g_d*/o_d* (call_with_depth_limit: the called frame's level, m10's kill). Type tests (piece B) and
  slow_unify (piece C) stay `@test_skip`. Cost rows 3.0 (a guess) in test/pkgtest_costs.tsv and test/unit_costs.tsv.
- tools/mutants/VMIPLAN1.py: m01-m12, `mutchk.py` bad 0, union == TARGETS (10 files). m10 may survive if the kernel's
  `pushFrame!` already sets the level (then: record it equivalent with the code reason, or add a row).
- Nothing was run on the kernel: the pins are swipl's; the gate decides.

## Gate order (Julia lane, after the commit)
fmt; `tools/warm.sh check` (with the Pkg.test-way run); `julia tools/port_check.jl --write-inventory` (its diff must be empty against
item 8); test/core_lang/test_vmiplan1_swipl.jl on all three term types; test_arg_body_swipl.jl and test_debug_flag_swipl.jl (the
flag's users; their pins must hold: results are identical on and off); test/test_type_discipline.jl; `tools/pkgtest_way.sh
test/core_lang/test_vmiplan1_swipl.jl`; alloc bench with the dispatcher's go (a flag test now sits in B_EQ_*/B_NEQ_*/C_FASTCOND/
I_FAIL/I_TRUE/A_ADD_FC). A moved `inf_*` row of test_arg_body_swipl.jl would mean the baseline `true` changed (its `-> true` now
calls true/0 with the flag off): `ag_infr` subtracts it.

## Risks
GD struct change restarts the daemon. I_TRUE/I_FAIL do one `lookupProcedure` per call with the flag off (upstream does the same).
vb17/vb19 (+3) rest on deep_backtrack's `inferences++` into a CHP_JUMP after a called predicate fails (pl-vmi.c:6871) versus
shallow_backtrack for the inline fail: the kernel must count the same.
