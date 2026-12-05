# SURGE-S1 handoff (src/pl-tabling.c IDG rows, class A)

Branch wip/surge-s1 off origin/main 6ef672048. Edit-only; nothing was run. Nothing was ported: every row exists on main.

## Rows and where they exist (src/pl-tabling.jl, marker `# PORT: pl-tabling.c <name>`, PL_extension entry in the block at ~10870-10930)
- `$idg_add_dyncall/1`: `idg_add_dyncall` :6924, `pl_idg_add_dyncall1_va` :6937; tests test/core_lang/test_tabling_idg_swipl.jl.
- `$idg_add_edge/1`: `idg_add_edge` :6825, `pl_idg_add_edge1_va` :6843; exercised through the tabling call path (test_tabling_idg_swipl.jl, test_boot_image_swipl.jl).
- `$idg_add_mono_dyn_dep/3`: `pl_idg_add_mono_dyn_dep3_va` :9364; test_tabling_monotonic_swipl.jl, test_tabling_events_swipl.jl, test_tabling_w2_swipl.jl.
- `$idg_add_monotonic_dep/3`: `pl_idg_add_monotonic_dep3_va` :9349; test_tabling_tb7rows_swipl.jl, test_tabling_monotonic_swipl.jl.
- `$idg_changed/1`: `idg_changed` :7446, `idg_changed_loop` :7335, `pl_idg_changed1_va` :7468; test_tabling_incr_retractall_upstream_swipl.jl.
- `$idg_edge/3`: `idg_edge_gen` :7109, `pl_idg_edge3_va` :7271; test_tabling_idg_swipl.jl, test_tabling_tb6rows_swipl.jl, test_tabling_idg_sets_upstream_swipl.jl.
- `$idg_false_edge/3`: `pl_idg_false_edge3_va` :7284; test_tabling_idg_swipl.jl, test_tabling_tb6rows_swipl.jl.
- `$idg_falsecount/2`: `pl_idg_falsecount2_va` :7482; nine tabling test files.
- `$idg_forced/1`: `pl_idg_forced1_va` :7531; test_tabling_idg_swipl.jl, test_tabling_tb7rows_swipl.jl and others.
- `$idg_reset_current/0`: `pl_idg_reset_current0_va` :6992; test_tabling_idg_swipl.jl.
The history is the TB6 chunks (git log --all -S"PORT: pl-tabling.c idg_edge as": 5091250a7 and the squash commits up to e1185b08e).

## Ported / blocked / test
Ported: none. Blocked: none. No test file was written: the rows already have tests (list above), so a new file would
be the second copy of tests the TB6/TB7 steps own (TB7/TX1 stay red upstream of this lane, untouched).
