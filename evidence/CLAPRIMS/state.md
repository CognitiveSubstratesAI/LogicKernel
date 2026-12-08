# CLAPRIMS: class-A rows of src/pl-prims.c (audit D-1304 (2)c, D-1276 (1), D-1305)

Worktree ~/code/lk-cla-prims, branch wip/cla-prims, base origin/main 6ef67204. Edit-only: NOTHING RUN (no Julia, no daemon).
Pin 18168e62. Queue: 29 class-A candidates of src/pl-prims.c (PORT_QUEUE.md line 511 ff).
NOTE: PORT_NAME_MAP.tsv has NO pl-prims rows (it is MORK/PathMap names); the name map used is `git grep "PORT: pl-prims.c"` in src/pl-prims.jl.

## Row decisions (29 class-A)

SKIPPED, exist by logic (C name -> Julia name, src/pl-prims.jl at base 6ef67204):
- `$depth_limit_except` -> pl_depth_limit_except3_va (registered in PL_predicates_from_prims)
- `$depth_limit_false` -> pl_depth_limit_false3_va
- `$factorize_term` -> pl_factorize_term3_va
- `$seek_list` -> pl_seek_list4_va; `$skip_list` -> pl_skip_list3_va
- `$style_check` -> pl_style_check2_va
- `$term_attvar_variables` -> pl_term_attvar_variables2_va
- `$term_size` -> pl_term_size3_va
- `$urgent_exception` -> pl_urgent_exception3_va
- `=` -> pl_unify2_va; `=..` -> pl_univ2_va; `==` -> pl_equal2_va; `\==` -> pl_nonequal2_va
- `@<` `@=<` `@>` `@>=` -> pl_std_lt2_va, pl_std_leq2_va, pl_std_gt2_va, pl_std_geq2_va
- `PL_is_acyclic` (C: the term_t wrapper of is_acyclic) -> is_acyclic_cells(ld, -(t+1)); every Julia caller inlines it
  (pl-prims.jl pl_acyclic_term1_va, pl_term_singletons2_va, pl-write.jl, os/pl-text.jl), the ERR_NOMEM branch is unreachable (MEMORY_OVERFLOW never returned)
- `PL_is_ground` (C: `ground(valTermRef(t)) == NULL`) -> ground_cells(ld, -(t+1)) == 0, inlined by callers (os/pl-prologflag.jl, pl-coverage.jl)
- `ph_visited` -> ph_visited_cells (PORT marker `ph_visitedWord as ph_visited_cells`; C `ph_visited` is the functor-mark one)
  NOTE: C has both `ph_visited(Functor f, phase)` (line 848) and `ph_visitedWord`; Julia's marker names the latter but `ph_visited_cells(ld, c, mark)` is called with a functor position (ph_ground_cells), i.e. it is the functor one.
- `initCyclic`, `initvisited`, `empty_visited`, `visited`: C macros/inline helpers around the segstack (`initCyclic` is a no-op upstream outside O_CYCLIC debug; `initvisited`/`empty_visited` set up and test LD->cycle.vstack). Julia keeps the stack as ld.cycle_vstack / ld.cycle_cells: `@assert isempty(ld.cycle_vstack|cycle_cells)` at the call sites (src/pl-prims.jl:543, 915, 1567) and `visitedWord_cells`/`unvisit_cells` (3780, 3809). No Julia counterpart as separate function by design (comment at pl-prims.jl ~644).

CODED (this step): see "Pieces" below.
- `$term_id` -> pl_term_id2_va
- `var_number` -> pl_var_number2_va
- `$unbind_template` -> pl_unbind_template1_va

BLOCKED:
- `compareStandardOrder`, `raiseIncomparable`: blocked on the `incomparable` prolog flag's `error` value (LD->prolog_flag.incomparable_error:
  src/os/pl-prologflag.jl:1370 refuses it, `_flag_not_ported setIncomparable`) and on `ERR_INCOMPARABLE` (no such PL_error code on the Julia side,
  `git grep ERR_INCOMPARABLE src` = 0). compare_std_cells (pl-prims.jl ~1620) already declares the not-ported branch. Its C callers (pl-list.c sort) are on main without it.

NEEDS A RULING: none.

## Pieces
1. code + manifest rows: src/pl-prims.jl (pl_term_id2_va after pl_same_term2_va; pl_var_number2_va, pl_unbind_template1_va after pl_numbervars4_va; 3 PL_extension rows in PL_predicates_from_prims in the C table order) and test/static_analysis_manifest.jl (3 names appended to the pl_term_multitons2_va group, (LD, Int, Int, foreign_context{T})).
2. tests (commit 2): test/core_lang/test_term_id_var_number_swipl.jl: 38 rows in one swipl differential (`_rswipl`, rules_common.jl driver) plus the
   kernel-side pins of swipl 10.1.20 (probed 2026-12-07 with the same program: every pin is swipl's answer), plus a big-integer testset on a BigInt term type
   (`var_number('$VAR'(2**70), N)`). `'$term_id'`'s number is a position, so rows compare equal/different/integer/non-negative only.
   QUEUED FOR THE WARM SLOT: `tools/warm.sh file test/core_lang/test_term_id_var_number_swipl.jl` on all three term types, plus
   `tools/pkgtest_way.sh test/core_lang/test_term_id_var_number_swipl.jl` (D-0222), test/test_type_discipline.jl, `tools/warm.sh check`.
   Rows most likely to fail first on the kernel (UNRUN): ub_roundtrip (needs `=..` to make REFERENCE arguments into the term's variables, as upstream's
   term_variables + `=..`), ub_nil (needs `[]` to read as an atom word), vn_nil, ub_zero_arity (`v()`).
3. mutants (commit 3): tools/mutants/CLAPRIMS.py, TARGETS = the new test file only (the three functions are called by no other test file:
   checked with `git grep -l "term_id\|var_number\|unbind_template" test`).

## Divergences declared
- `$term_id` (MEMORY): the id is the functor cell's global position minus one (`(Word)f-gBase`; position 1 = gBase). Under a second thread: nothing
  shared, the position is read in the calling thread's own ld.gstack. Under GC: a collection that compacts the global stack moves the compound, so the id moves
  with it, exactly as upstream's `(Word)f-gBase` moves; no stack shift ever moves a position here (pl-undo.jl:35).

## UNRUN
Everything. Test file(s) queue for the warm slot: `tools/warm.sh file <file>` on all three term types (term_under_test.jl).

## Status at hand-back
- Commits on wip/cla-prims (LOCAL, nothing pushed): code+manifest, test, mutants (16 rows, T1-T4 `$term_id`, V1-V6 var_number, U1-U6 `$unbind_template`; every
  `old` counted exactly once in src/pl-prims.jl; T-1 offset `f - 1` listed as equivalent in the file header).
- Needs before any push: `tools/warm.sh fmt` (my long lines carry trailing comments; fmt may rewrap them, and a rewrap breaks the `old` strings of
  CLAPRIMS.py V1-V5/U1/U3-U5: re-fit them), `tools/warm.sh check`, the per-file run of the new test on all three term types, `tools/pkgtest_way.sh` on it,
  test/test_type_discipline.jl, branch-gate, the public-scan term grep. The mutants/ battery after that.
- Not touched: the lanes, lanes.conf, any daemon, the channel. No Julia process was started by this agent.

## RUN LOG (CLA-PRIMS-RUN agent, second daemon slice, 2026-12-08)
- Daemon start (LOGICKERNEL_WARM_SECOND=1): ready in ~3 min (pid 1380136, warm cache of this tree existed from the first start); home/ built by
  `include(tools/build_home.jl); build_home(home_dir())` through warm.sh send.
- (2) `warm.sh file test/core_lang/test_term_id_var_number_swipl.jl` (all 3 term types): Pass 135/135 (45 each: reference 18m27s, alt 19m46s,
  alt_interned 25m47s; 64m00s total). grep SKIP/broken: 0; the only Warning lines are swipl's own "Singleton variables: [A,B]" of the test's program
  `tv.pl` line 18 (vn_numbervars/ub_roundtrip clause), not a skip. NO source fix was needed: every row, the three pins-of-swipl and the big-integer
  testset passed first time, so the "rows likely to fail first" of the piece-2 note (ub_roundtrip, ub_nil, vn_nil, ub_zero_arity) all passed.
- (2) coordinator's addition (ci/clafile floor): `warm.sh file test/test_r2_status.jl` 128/128 (1m04s): the floor `owned rows >= 144` is untouched here:
  `git grep -e term_id -e var_number -e unbind_template -- docs/r2_owners.tsv` = 0, so no owner line closes. No floor change.
- (2) test/test_type_discipline.jl 45/45 (16m18s). Neighbours of the touched area, all exit 0, no SKIP/broken: test_same_term_swipl 126/126 (x3),
  test_numbervars_cells 186/186 (x3), test_manifest_entries 9/9, test_lint_globals 9/9.
- (3) `warm.sh fmt` ("no changed .jl file": it diffs against HEAD, and the branch's edits are committed) so the formatter was run by snippet on the three files
  changed vs origin/main: rewrote src/pl-prims.jl (one continuation line re-indented, in var_number) and the new test (a trailing comma, an `@info` wrap).
  The re-indent broke the `old` of CLAPRIMS-V3: re-fitted (old and new); all 16 mutants' `old` counted exactly once in src/pl-prims.jl by a script.
  `warm.sh check` #1: FAIL in 170 s, INVENTORY-DRIFT + COVERAGE-DRIFT only; `warm.sh inventory` (438 files, port_check clean) regenerated docs/port_inventory.md;
  commit 2b4f22260 (FIXED). `warm.sh check` #2 at 2b4f22260 (WARM_TIMEOUT_S=14400): PASS in 1345 s (manifest_owned 1209 s; Blue, port_check, manifest, term scopes,
  meta files, inert guard, source greps). The Pkg.test-way run inside check is "over budget, left to the branch-gate": run by hand, below.
- (4) `tools/pkgtest_way.sh` (LOGICKERNEL_INERT_MEM_MAX=5G): test_r2_status.jl passed. test_term_id_var_number_swipl.jl FAILED twice (30 failed, 1 errored, "existence_error
  procedure var_number/2 / $term_id/2", frames in ~/code/lk-tb7/src/pl-wam.jl): TOOLING FAULT, not the port. tools/pkgtest_way_load.jl: `Revise.stale_load` throws
  StaleCacheError(Preferences) (another lane rebuilt Preferences' cache) AFTER it had loaded the newest LogicKernel cache of ANOTHER checkout (lk-tb7's); the catch
  branch prints "stale_load not possible ... loading normally" and returns :normal WITHOUT the pkgtest_way_foreign check, so `using LogicKernel` finds lk-tb7's
  module already loaded (D-0249's guard only runs on the success path). Workaround, the documented override `LOGICKERNEL_PKGTEST_WAY_NO_STALE=1` (this checkout's
  own cache): test_term_id_var_number_swipl.jl "passed the way Pkg.test runs it", peak 3080 MiB (cap 5G, oom_kill 0), 26 min; test_r2_status.jl re-run with it: passed, 317 MiB.
  Suggested tool fix (not made here: tools are outside this step): in the catch of pkgtest_way_load, run the same foreign check on `Base.loaded_modules` and re-exec
  with NO_STALE=1 when LogicKernel is already loaded. Expect the same false red in any lane's gate run while Preferences' cache and the newest LogicKernel cache disagree.
- NOT run: static analysis/JET/Aqua/AllocCheck, mutants (the CLAPRIMS.py list is unrun), bench, branch-gate. No BLOCKED row besides compareStandardOrder/raiseIncomparable above. Nothing pushed.
