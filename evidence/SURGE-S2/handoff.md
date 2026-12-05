# SURGE-S2 handoff (src/pl-tabling.c, the `$tbl_wkl_*` and `$tbl_propagate_*` rows)

Branch wip/surge-s2 off origin/main 6ef672048. Edit-only: nothing was run.

## Result: no code to port
All ten queue rows are in src/pl-tabling.jl on main, each with its `# PORT: pl-tabling.c <name> as pl_<name>N_va` marker, its
`PL_extension` entry and a static-analysis manifest row. Each body was read against `git show 18168e629eab:src/pl-tabling.c`.

## Already exists: src/pl-tabling.jl
- `$tbl_wkl_add_answer/4`: `pl_tbl_wkl_add_answer4_va` (:4378), over `wkl_add_answer` (:1600).
- `$tbl_wkl_add_suspension/2,3`: `pl_tbl_wkl_add_suspension2_va`/`3_va` (:1822, :1838), over `wkl_add_suspension` (:1622).
- `$tbl_wkl_answer_trie/2`: `pl_tbl_wkl_answer_trie2_va` (:1912; DIVERGES noted: `unify_trie`).
- `$tbl_wkl_done/1`: `pl_tbl_wkl_done1_va` (:1900).
- `$tbl_wkl_is_false/1`, `$tbl_wkl_negative/1`: `pl_tbl_wkl_is_false1_va`, `pl_tbl_wkl_negative1_va` (:6360-6390; TB4b block).
- `$tbl_wkl_make_follower/1`: `pl_tbl_wkl_make_follower1_va` (:1848).
- `$tbl_wkl_table/2`: `pl_tbl_wkl_table2_va` (:2834; DIVERGES noted: `unify_trie`).
- `$tbl_propagate_start/1`, `$tbl_propagate_end/1`: `pl_tbl_propagate_start1_va`, `..end1_va` (:9429-9455; DIVERGES: the flag is a Bool).
The ported code matches the C at the pin (checked: wkl_done, wkl_negative, wkl_is_false, wkl_answer_trie, wkl_table, propagate_*). The only
difference noticed is the line numbers cited in the propagate markers (10494-10499, 10501-10506) against 10482-10493 in the pinned file:
a comment-only fix, left alone because TB7 owns that block.

## Blocked on: nothing.

## Test (the one piece written)
test/tabling/test_tabling_wkl_rows_swipl.jl, header `TERM TYPES PER CHUNK: ALL`, hand-built worklists, no program run. Rows with no
dedicated test before (only the boot-image row and the manifest named them): `$tbl_wkl_done/1`, `$tbl_wkl_is_false/1`,
`$tbl_wkl_answer_trie/2`, `$tbl_wkl_table/2`, `$tbl_wkl_add_suspension/2` (new cluster, joined cluster, tnot form, riac, scheduling,
type_error on a bad handle). `add_answer`, `make_follower`, `negative`, `propagate_*` already have rows (test_tabling_answers_swipl.jl,
test_tabling_tb3rows_swipl.jl, test_tabling_worklist_swipl.jl, test_tabling_wfs_swipl.jl, test_tabling_tb7rows_swipl.jl).
Expected values are read off the C (no swipl goal reaches a hand-built worklist); the comment in the file says so.

## First-run risks (the file is UNVERIFIED)
- `LK.PL_unify_integer`, `LK.PL_put_int64`, `LK.cluster{_WK}(k)`, `LK.tbl_component{_WK}()`, `LK.trie_serial!`, `lk_answer`, `lk_sym` are
  used as the neighbouring tabling tests use them; a name or arity slip would show on the first run.
- `$tbl_wkl_add_suspension/2` with a bare integer as the suspension term (upstream passes dependency/5): `new_suspension` only records it.
- test/tabling/ is a new directory: runtests.jl discovers by directory, so no registration; check that no file-count guard lists directories.
- No struct changed (no daemon restart). No manifest or architecture row changed (no new function).

## Left for the gate
fmt, check, the file on the three term types, test_type_discipline, tools/pkgtest_way.sh test/tabling/test_tabling_wkl_rows_swipl.jl.
