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
2. tests: see below once written.

## Divergences declared
- `$term_id` (MEMORY): the id is the functor cell's global position minus one (`(Word)f-gBase`; position 1 = gBase). Under a second thread: nothing
  shared, the position is read in the calling thread's own ld.gstack. Under GC: a collection that compacts the global stack moves the compound, so the id moves
  with it, exactly as upstream's `(Word)f-gBase` moves; no stack shift ever moves a position here (pl-undo.jl:35).

## UNRUN
Everything. Test file(s) queue for the warm slot: `tools/warm.sh file <file>` on all three term types (term_under_test.jl).
