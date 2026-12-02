# PORT-G1 handoff (worktree ~/code/lk-portg1, branch wip/port-g1, base fafe85ad)

## Finding
The base already holds partial_compare/3 (pl-prims.jl pl_partial_compare3_va, registered at pl-prims.jl:5901; tests
test_partial_compare_swipl.jl, mutants PARTIALCMP.py) and the consumers of `incomparable=error` (c5399d0d: compare_std_cells,
compareStandard_cells, compareStandardOrder_cells, raiseIncomparable, ERR_INCOMPARABLE in pl-error.jl, nat_sort err/culprit in
pl-list.jl). SKIP-AUDIT-1 read the older baseline 88b83b5e. Left for this step: the engine copy, the stale notes, rows, mutants.

## Commits (wip/port-g1)
- 0baa7496 copy_local_data!: ldnew.prolog_flag_incomparable_error = ldold's (pl-thread.c:2299); notes in pl-thread.jl / pl-prologflag.jl corrected.
- b8da67f5 test/core_lang/test_incomparable_swipl.{pl,out,jl}: rows t0-t74 from swipl 10.1.20, LK-ONLY testset, pkgtest_costs.tsv line. Nothing run.

## UNCOMMITTED STATE IN THE TREE (the next agent must settle it first)
test/core_lang/test_incomparable_swipl.pl has rows t75-t85 appended (the four nat_sort comparison sites: msort([A,B]), [a,A,B],
[a,A,a,B], [a,b,a,A,a,B] and culp/4 culprit rows t79-t85, oracle answers: t75-t78 err(representation_error(standard_order),system:msort/2),
t79-t85 all `ab`). The .out (75 rows) and the .jl (asserts `length(names) == 75`, names t0..t74, the header comment) are NOT yet
regenerated, so the tree is inconsistent. To finish: regenerate the .out with the DRIVER of test_bisim_swipl.jl run by
~/.local/bin/swipl (`fz_run(File, Names)`), change the .jl counts to 86 / 0:85, add the "t75-t85" note to its header, commit.
(Or `git checkout test/core_lang/test_incomparable_swipl.pl` to drop them.) The simulation of nat_sort that found the four sites is
scratchpad natsim.py (lost with the session): site 1 = [A,B], 2 = [a,A,B], 3 = [a,A,a,B], 4 = [a,b,a,A,a,B].

## Left: tools/mutants/PCMP.py (not written), each `old` exactly once. Planned rows (id: file, old -> new):
TS_CMP = test_incomparable_swipl, test_partial_compare_swipl, test_compare_cells, test_compare_swipl, test_acyclic_cells,
test_cyclic_term_swipl, test_flag_setters_swipl, test_set_flag_swipl (all core_lang). TS_SORT = test_incomparable_swipl,
test_sort_cells, test_sortlist_swipl, test_sort. TS_ENG = test_incomparable_swipl, test_engines_swipl. TARGETS = union.
- src/pl-prims.jl compare_std_cells: `(rc2 == CMP_INCOMPARABLE && ld.prolog_flag_incomparable_error)` -> `(rc2 == CMP_INCOMPARABLE)` | `&& !ld...` | `rc2 == CMP_UNDECIDED && ...` (killed by t0, t10).
- compareStandard_cells: `cul = ld.prolog_flag_incomparable_error ? Int[0, 0] : nothing` -> `cul = nothing` (t0, LK-ONLY); `if rc == CMP_INCOMPARABLE` -> `if rc == CMP_UNDECIDED` (t0); `(cul::Vector{Int})[1], cul[2]` swapped (t15).
  The `Int[0, 0]` always-allocated variant is EQUIVALENT (an allocation only; under arbitrary the walk never writes the pair).
- compareStandardOrder_cells one-liner `) where {T} = compare_std_cells(ld, l1, l2, CMP_MODE_ORDER, cul)` -> `CMP_MODE_EQUAL, cul)` (sorts fail) and `, nothing)` (LK-ONLY `cul != [0,0]`).
- raiseIncomparable: `_deref_loc(ld, l1), _deref_loc(ld, l2))` swapped (t15, t16).
- src/pl-error.jl ERR_INCOMPARABLE branch: `:representation_error, 1), inner)` -> `:type_error, 1), inner)`; `:standard_order, 2),` -> `:partial_order, 2),`; the two pushWordAsTermRef args swapped (t15, t20); `if id == ERR_OCCURS_CHECK` -> `if id == ERR_INCOMPARABLE` (check each old is unique: the occurs_check branch has similar lines).
- src/pl-list.jl: `(c < CMPEX_LESS || c > CMPEX_GREATER) && return c` -> `false && return c` (t31, t34, t35: descending); pl_nat_sort `err[] == CMP_INCOMPARABLE && raiseIncomparable(ld, culprit[1], culprit[2])` -> dropped, and indices swapped (t79-t85); `if err[] != CMPEX_EQUAL` -> `if false`; in nat_sort each of the 4 `if c < CMPEX_LESS || c > CMPEX_GREATER` -> `if false`, the old strings made unique by the preceding `_sort_compare(ld, L, p, q, ...)`, `(L, q, r, ...)`, `"\n                c = _sort_compare(ld, L, q, p"` (16 spaces, newline first), `"\n            c = _sort_compare(ld, L, q, p"` (12 spaces, newline first); rows t41 (site 1), t76 (2), t77 (3), t78 (4).
- src/pl-thread.jl: `    ldnew.prolog_flag_incomparable_error = ldold.prolog_flag_incomparable_error\n` -> "" (t70, t74; targets TS_ENG).
Then: manifest rows (no new function: none expected), `git diff --check`, `bash ~/backups/lk-tools/pubscan.sh fafe85ad..HEAD`,
`python3 -I tools/test_mutate_ci.py`, forward-type-reference and one-line `where` scans over changed files.

## Risks for the first run (nothing was run)
Rows t46 (setof/3), t67-t69 (dict_create/3), t70-t74 (engine_create/engine_next/engine_destroy) depend on other ports; a failure there may not be the flag's.
Rows rely on with_flag/2 = setup_call_cleanup/3 + once/1 and `res/2` catching error(E, Ctx) and reading context(PI, _): the kernel's context
must be system:compare/3, system:(@<)/2, system:sort/2, system:sort/4, system:msort/2, system:keysort/2 as swipl's.
The upstream pl-btree.c compareStandard(.., false) caller was not checked (no pl-btree.jl in src/ at this base).
Predicted upstream file moving: tests/core_lang/test_compare_cyclic.pl (19/20 at the baseline: the partial_*/flag_* tests; flag_thread stays skipped, threads=false).
