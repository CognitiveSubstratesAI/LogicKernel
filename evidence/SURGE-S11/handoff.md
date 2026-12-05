# SURGE-S11 handoff (src/pl-proc.c class A, 10 queue rows)

Branch wip/surge-s11 off origin/main 6ef672048. Edit-only: nothing was run.

## Ported (src/pl-proc.jl, src/pl-ext.jl)
- `pl_require` (`'$require'/1`, `FRG(..., META)` pl-ext.c:133): `get_procedure(GP_RESOLVE)`, else `GP_DEFINE`. Entry added to
  the `foreigns` table of src/pl-ext.jl right after `$c_current_predicate`/2 (a NEW built-in name: if the boot Prolog text defines
  `'$require'/1` itself the load now meets a system predicate; nothing in the repo does).
- `activePredicate(defs, def)`: `defs` a vector of definitions or `nothing`, identity comparison.
- `setDynamicDefinition_unlocked`: marker on the existing `_setDynamicDefinition!` (the function already ran; the C name had no marker).
  The `PLFLAG_PROTECT_STATIC_CODE` refusal (`ERR_MODIFY_STATIC_PREDICATE`) stays out: the function has no `ld` and the flag is false
  by default (DIVERGES comment says so). Needs a signature change to take `ld`: next step, with its callers.
- Manifest: `pl_require`, `activePredicate` (2 rows). docs/architecture.md: one entry after the PR1 abolish entry.

## Already exists
- `$cgc_params`/6, `$default_predicate`/2: commit f85a0f208 (also 96f3765a4), `PORT: pl-proc.c cgc_params as pl_cgc_params6_va`, `... default_predicate as
  pl_default_predicate2_va`, on ~48 wip branches (e.g. wip/atomapi-replay, wip/b1-preds), NOT on main. The commit adds three
  `PL_global_data` fields (`clauses_cgc_*`) and edits src/pl-setup.jl: a struct change, so it was not re-done here.
- `initProcedures`: the kernel creates `GD->procedures.dirty` with the global data (`procedures_dirty`, src/pl-global.jl:186; note in src/pl-ext.jl).
- `isProtectedCRef`, `unprotectCRef`: O_DEBUG-only in C (`(void)0` otherwise); the release behaviour is the comments in `pl_retract1_va` (src/pl-proc.jl, "unprotectCRef(ctx->chp.cref): (void)0").
- `setDynamicDefinition_unlocked`: see above (inlined, marker added).

## Blocked on
- `register_atom_clause`, `unregister_atom_clause`: need `forAtomsInClause` (walk the atoms of a compiled clause) and `PL_register_atom` / `PL_unregister_atom`;
  the kernel has no atom GC and no atom reference counts. f85a0f208 records the same skip. Needs the atom-GC design, not a clause/definition struct change.
- `gcClauseRefs`/`lingerClauseRef` (the callers of `activePredicate`): need `GD->clauses.lingering` and `predicates_in_use()` (the engine's active-definition scan).

## Test: test/core_lang/test_proc_class_a_swipl.jl (on every term type)
- `'$require'/1`: 15 goals, pinned swipl 10.1.20 lines (`_PR_SWIPL`) plus the differential where swipl is installed; the procedures left in `user` are undefined.
- registration order, `activePredicate` rows, `setDynamicDefinition!` flag rows (both methods).

## First-run risks
- Goal 4/15 use `'$get_predicate_attribute'(P, defined, D)`: swipl answers 0 for an undefined predicate; the kernel's attribute reader may answer differently.
- The goals call `'$require'` through `_rcall` (`lookupProcedure` in `user`, then resolution): relies on the new `foreigns` entry being reachable like `abolish/1`.
- `get_procedure(GP_RESOLVE)` with `1` or an unbound term: the error forms (`type_error(callable,1)`, `instantiation_error`) come from `get_head_functor`.
- Manifest `activePredicate` rows use `Vector{D}` / `Nothing`; the gate may want `Vector{Definition{T}}` spelled as the neighbouring rows do.
- Struct changed: no. No daemon restart.

## First-run command order
tools/warm.sh fmt; tools/warm.sh check; the test file on three term types; test/test_type_discipline.jl; the manifest; port_check --write-inventory; tools/pkgtest_way.sh <test file>.
