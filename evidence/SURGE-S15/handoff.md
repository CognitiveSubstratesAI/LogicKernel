# SURGE-S15 handoff (pl-prims.c class A: $term_id $unbind_template = =.. == @< @=< @> @>= \==)

Edit-only; nothing was run. Nothing pushed. Branch wip/surge-s15 off origin/main 6ef672048.

## Result: every row already exists; no code, no test file, no manifest row written

The queue names are PRED_IMPL strings; the C names are in the right column
(`PRED_IMPL(...)` lines of src/pl-prims.c @ 18168e629eab).

| queue row | C name | where it exists |
|---|---|---|
| `=` | unify | main: src/pl-prims.jl:1835 `# PORT: pl-prims.c unify as pl_unify2_va` |
| `=..` | univ | main: src/pl-prims.jl:3342 `# PORT: pl-prims.c univ as pl_univ2_va` (registered at :5343) |
| `==` | equal | main: :2073 `# PORT: pl-prims.c equal as pl_equal2_va` |
| `\==` | nonequal | main: :2088 `# PORT: pl-prims.c nonequal as pl_nonequal2_va` |
| `@<` | std_lt | main: :2241 `... as pl_std_lt2_va` |
| `@=<` | std_leq | main: :2252 `... as pl_std_leq2_va` |
| `@>` | std_gt | main: :2261 `... as pl_std_gt2_va` |
| `@>=` | std_geq | main: :2270 `... as pl_std_geq2_va` |
| `$term_id` | term_id | wip/port-q1 (44cd5baf7, also remotes/origin/gate/wip-port-q1): src/pl-prims.jl:2182 `# PORT: pl-prims.c term_id as pl_term_id2_va` |
| `$unbind_template` | unbind_template | wip/port-q1 (44cd5baf7): src/pl-prims.jl:3560 `# PORT: pl-prims.c unbind_template as pl_unbind_template1_va` |

already exists: marker added: none needed (all eight main rows carry their marker already; the
marker list main_markers.txt shows them under the C names unify/univ/equal/nonequal/std_*).

## Rows ported: none. Blocked: none.

## Why no test file
The test file name test/core_lang/test_prims_class_a_swipl.jl is free on main, but wip/port-q1 already
carries a file of that exact name for the same rows (its handoff: evidence/PORT-Q1/handoff.md, which
lists the same eight names as "already ported under the predicate's Prolog name"). Writing it again
here would create a second file of one name and a merge conflict, so none was written.

## Left for the dispatcher
Nothing in this lane. Land wip/port-q1 (gate/wip-port-q1) for $term_id and $unbind_template; the
queue should map PRED_IMPL strings to C names so rows like these are not re-issued.
