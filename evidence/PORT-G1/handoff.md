# PORT-G1 handoff (worktree ~/code/lk-portg1, branch wip/port-g1, base fafe85ad)

## Finding
The base already holds partial_compare/3 (pl-prims.jl pl_partial_compare3_va, registered at pl-prims.jl:5901; tests
test_partial_compare_swipl.jl, mutants PARTIALCMP.py) and the consumers of `incomparable=error` (c5399d0d: compare_std_cells,
compareStandard_cells, compareStandardOrder_cells, raiseIncomparable, ERR_INCOMPARABLE in pl-error.jl, nat_sort err/culprit in
pl-list.jl). SKIP-AUDIT-1 read the older baseline 88b83b5e. Left for this step: the engine copy, the stale notes, rows, mutants.

## Commits (wip/port-g1)
- 0baa7496 copy_local_data!: ldnew.prolog_flag_incomparable_error = ldold's (pl-thread.c:2299); notes in pl-thread.jl / pl-prologflag.jl corrected.
- b8da67f5 test/core_lang/test_incomparable_swipl.{pl,out,jl}: rows t0-t74 from swipl 10.1.20, LK-ONLY testset, pkgtest_costs.tsv line. Nothing run.

## PORT-G2 (this agent): state at its end
- c8cd0a17 TEST: test_incomparable_swipl.out regenerated for t0-t85 by the driver of test_bisim_swipl.jl under ~/.local/bin/swipl 10.1.20
  (the first 75 lines byte-identical to the committed ones; t75-t78 = err(representation_error(standard_order), system:msort/2), t79-t85 = ab);
  the .jl asserts 86 rows and 0:85, its header names t75-t85. The .pl, .out and .jl agree.
- cbff5932 TEST: tools/mutants/PCMP.py, 23 rows (each `old` exactly once, checked by a python3 -I count script), TARGETS = the union of
  TS_CMP / TS_SORT / TS_ENG (D-0238: also test_unify_swipl.jl and test_read_term_swipl.jl, which call compareStandard_cells). One
  declared equivalent: PCMP-E1 (the culprit vector always allocated; reason with file:line in the row). `python3 -I tools/test_mutate_ci.py` passes.
- pl-btree.c: upstream's only caller of `compareStandard(.., false)` there is `$btree_find_node/5` (pl-btree.c:87), registered by
  REG_PLIST(btree) (pl-ext.c:525) and used by library/assoc.pl get_assoc/3 (assoc.pl:200-203, under `:- if(current_predicate('$btree_find_node'/5))`).
  The kernel has NO counterpart: src/ has no pl-btree.jl, no `$btree_find_node` and no REG_PLIST(btree) in pl-ext.jl (per-file greps of src/*.jl and
  src/os/*.jl for btree, btree_find, find_node: only the atom `btree` in pl-atom.jl and unrelated "subtree" comments in pl-prof.jl); the kernel's
  vendored library/assoc.pl takes its `:- else.` branch (compare/3 per node), which already honours the flag. Nothing to port for the flag; the
  whole of pl-btree.c is a separate piece (one predicate, 5 args, type_error(btree, A2) checks, a walk with compareStandard and unify_ptrs).
  When it is ported, its `d == CMP_ERROR` return false is the flag's raise (compareStandard_cells already raises and answers CMP_ERROR).

## Risks for the first run (nothing was run)
Rows t46 (setof/3), t67-t69 (dict_create/3), t70-t74 (engine_create/engine_next/engine_destroy) depend on other ports; a failure there may not be the flag's.
Rows rely on with_flag/2 = setup_call_cleanup/3 + once/1 and `res/2` catching error(E, Ctx) and reading context(PI, _): the kernel's context
must be system:compare/3, system:(@<)/2, system:sort/2, system:sort/4, system:msort/2, system:keysort/2 as swipl's.
The upstream pl-btree.c caller is settled above (no kernel counterpart). The first run is on the Julia side: nothing in this branch has been run.
Predicted upstream file moving: tests/core_lang/test_compare_cyclic.pl (19/20 at the baseline: the partial_*/flag_* tests; flag_thread stays skipped, threads=false).
