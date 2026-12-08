# LEFTROWS10 state (edit-only lane, worktree lk-lane-leftrows10, base bfc946978)

Order: pl-prims.c, pl-init.c, pl-atom.c. Pin swipl-devel 18168e62.

## pl-prims.c (14 rows)
- ALREADY PORTED before this lane (marker present, registered in pl-prims.jl): $is_char ($is_char_code, $is_char_list,
  $is_code_list at pl-prims.jl:2827-2892), $term_id (2159), $unbind_template (3820), $filled_array (3788),
  term_hash/4 (marker `term_hash4`, pl-prims.jl:5799, registered 5905). The queue was frozen before these landed.
- append_text_to_buffer: its logic lives in `atomic_list_concat` (parts vector + PL_concat_text); PORT marker added there.
- $depth_limit, $depth_limit_true: already ported (pl-prims.jl:5314, 5349, registered 5936).
- unvisit, popVisited: PORTED here as `unvisit_marked_cells`, `popVisited_cells` (pl-prims.jl after unvisit_cells; cells
  visited stack); manifest rows, test in test_walks_cells.jl (NOT RUN), mutants P1-P6 in tools/mutants/LEFTROWS10.py.
- API_STUB (D): not a function.

## pl-init.c
(not started)

## pl-atom.c
(not started)

## SKIPPED
