# PICK-S03 handoff (edit-only; nothing run, nothing pushed)

Branch wip/s03-comp-wam, tip before: b788d84e2. Rows: STACKPLAN278.tsv, assigned_stack S03 (15 rows; FOREACH_VMH was already on the tip: 14 to bring).

## Picked (cherry-pick -n with the foreign hunks dropped, or -x)
| names | source commit | tip commit |
|---|---|---|
| clause_term_position (`$clause_term_position`), find_code1, find_if_then_end, add_node, add_1_if_not_at_end | 1e31060cb (wip/port-i1) | 26325f4ba (only the new functions + 5 manifest rows: the commit's context carried `break_pc`, which the tip holds at another place: dropped) |
| fetch_vm (`$fetch_vm`), vmi_property (`$vmi_property`), unify_vmi (+ ca1_name, lookup_vmi, same commit) | 67dda6235 (wip/port-i1) | a70ba0ce6 (the two PL_extension rows merged into the tip's table; 4 manifest rows) |
| test | 5bf3c8591, 9375f635a (test/db/test_clause_vm_swipl.{jl,pl,out}) | dea8b9578, 5625cefe1 |
| mutants | 7afdc1bcc tools/mutants/FETCHVM.py (48 rows) | b0d8d4318, then bb34b2a56 (TARGETS: test/db/test_break_pc_swipl.jl does not exist here and test/core_lang/test_break_pc_swipl.jl never calls the mutated predicates: dropped; TARGETS = test_clause_vm_swipl.jl, test_body_code_swipl.jl) |

Not taken: b1a33b639 / 2c982efa9 (the November line of the same functions on wip/ar1-pin2: an older body, "UNTESTED", unify_functor already on the tip), docs/r2_owners.tsv and evidence/COMP-EXT (generated / foreign lane).

## Already on the tip (no pick needed; the plan row was stale or counts a DIVERGES line)
- BINAIRY_FLOAT_FUNCTION, BINAIRY_INT_FUNCTION, UNAIRY_FLOAT_FUNCTION: `# DIVERGES: (pl-arith.c <macro>)` lines, src/pl-arith.jl:929, :1375, :1425 (commit fe82f3cc8 = REMGAP1). A macro has no `# PORT:` key.
- resetVars (src/pl-comp.jl:180), make_atoms_reachable (:6922): `# DIVERGES: (pl-comp.c ...)` lines of COMPGAP3, on the tip. The plan's "first refs" for resetVars were comment mentions. Platform / mark-free names: no `# PORT:` key possible.
- FOREACH_VMH: `# PORT: pl-wam.c FOREACH_VMH` src/pl-wam.jl:4216.

## BLOCKED
- S_THREAD_LOCAL (pl-vmi.c:3496): only on 89c120798 (THR-TL1, 34 files, 2027 insertions: per-thread Definition copies `localDefinition`/`getLocalProcDefinition`/`getProcDefinitionForThread` in pl-wam, `ld.thread_local`, GET_LD task-local, reload generation, `setThreadLocalDefinition!` rewrite) and it renumbers every VMI code from 162 up by one (S_INCR_DYNAMIC ... T_*), which touches the opcode tables, supervisors, test_body_code rows and ~12 mutant lists. That is the thread stack's code. The marker alone (const + code_info row + run-loop label) cannot be taken without the renumbering and the supervisor/Definition body. Missing dependency: THR-TL1 (thread stack).

## Checks done (reading/python only)
- `# PORT:` duplicate keys: tip 14 = origin/main 14, none new; one `# PORT:` per picked name (counted 1 each).
- Manifest: one row each for pl_clause_term_position3_va, find_code1, find_if_then_end, add_node, add_1_if_not_at_end, lookup_vmi, pl_vmi_property2_va, unify_vmi, pl_fetch_vm4_va (ca1_name is a const).
- FETCHVM.py: `python3 -I tools/mutate_ci.py plan` exit 0, 48 rows, each `old` exactly once in src/pl-comp.jl.
- Referenced identifiers of the added code all defined on the tip (python scan; the leftovers are comment words).

## Doubtful
- Tip's pl-comp.jl already registers `pl_clause_term_position3_va` (PL_extension row) while the function was missing: the tip did not load before this pick if it was reached.
- 67dda6235 declares its own `unify_vmi`; the tip has `unify_functor` (COMP-EXT line) and a DIVERGES comment at pl-comp.jl ~5411 about `unify_vmi`: not compared by running.
- ca1_name, lookup_vmi are in no plan row: they came with the commit.
- D_BREAK: `$vmi_property(d_break, _)` is an existence error (commit's DIVERGES line); S10 owns it.

## Gate owes
fmt; check (Pkg.test-way); test/db/test_clause_vm_swipl.jl on all three term types, plus test/compile/test_body_code_swipl.jl; test/test_type_discipline.jl; `tools/pkgtest_way.sh test/db/test_clause_vm_swipl.jl`; regenerate docs/port_inventory.md, r2_owners.tsv, pkgtest_costs.tsv/unit_costs.tsv (row for test_clause_vm_swipl.jl); tree-filter; mutants/FETCHVM push at the WIP SHA once the list is committed (it is); JET on the 9 manifest rows.
