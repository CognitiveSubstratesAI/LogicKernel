# PORT-Q1 handoff (pl-prims.c class-A, wip/port-q1 in ~/code/lk-portq1, off origin/main 6ef672048)

Edit-only; nothing was run in Julia. Nothing pushed.

## Done (commit 4328a31d9, src/pl-prims.jl + test/static_analysis_manifest.jl)
Predicates (registered in PL_predicates_from_prims in upstream's table order):
`$term_id`/2 (pl_term_id2_va), `$unbind_template`/1 (pl_unbind_template1_va), var_number/2 (pl_var_number2_va).
Helpers: PL_is_ground, PL_is_acyclic, compareStandardOrder (compareStandardOrder_cells), initvisited,
empty_visited, visited (visited_cells), initCyclic, ph_visited (ph_visited_functor_cells).
Manifest rows added for each (all `false` in the third field).

## Test file (written, committed in the TEST commit)
test/core_lang/test_prims_class_a_swipl.jl: swipl differential through clauses (expected strings from
swipl 10.1.20 probed 2026-12-05) plus Julia white-box on the helpers. Header says REFERENCE (it uses `_RDB`),
not ALL as the brief asked; change it if the three-term-type run wants ALL.
Not yet in test/unit_costs.tsv / pkgtest_costs.tsv (unit_costs says never hand-edited; a missing row counts
as the median).

## Skipped, with the reason
- raiseIncomparable: needs ERR_INCOMPARABLE in PL_error and the `incomparable` flag's `error` value, which
  compare_std_cells documents as not carried (the ball holds the cyclic pair). Needs infrastructure.
- Already ported, only under the predicate's Prolog name (the queue lists PRED_IMPL strings): `$depth_limit_except`,
  `$depth_limit_false`, `$factorize_term`, `$seek_list`, `$skip_list`, `$style_check`, `$term_attvar_variables`,
  `$term_size`, `$urgent_exception`, `=`, `=..`, `==`, `@<`, `@=<`, `@>`, `@>=`, `\==`
  (markers: depth_limit_except, ..., unify, univ, equal, std_lt, std_leq, std_gt, std_geq, nonequal).
- ph_visited: the existing ph_visited_cells already was upstream's ph_visited under the marker ph_visitedWord;
  a thin ph_visited_functor_cells carries the ph_visited marker.

## Left of the 29
All 29 are accounted for: 12 ported (incl. the 3 predicates), 1 skipped (raiseIncomparable), 17 already
counted under another marker name (the queue should map PRED_IMPL names to C names).

## First Julia run (in order)
fmt (`warm.sh fmt`; the var_number body was hand-wrapped to 92 columns), check, the new test file on all
three term types, test/static_analysis_manifest.jl users (JET) and test/test_type_discipline.jl.
Watch: (1) `$term_id`/`$unbind_template` on a variable must give instantiation_error (PL_type_error on a
variable does, pl-error.jl:469); (2) ut_* rely on `=..` building reference arguments (needsRef) and on
isRef/unRef on gstack cells; (3) `_alloc_compound!` leaves the argument cells for the test to set.
