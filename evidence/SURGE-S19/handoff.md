# SURGE-S19 handoff (src/pl-dict.c and src/pl-index.c class A, 12 queue entries)

Branch wip/surge-s19 off origin/main 6ef672048. Edit-only: nothing was run. Piece 1 (code + manifest + architecture rows) and
piece 2 (the test file) are written. Test file: test/core_lang/test_dict_index_class_a_swipl.jl (name was free).
UPSTREAM pin: 18168e629eab.

## Ported
src/pl-dict.jl (after `pl_for_dict`, and `cmp_kv_pos` before `get_name_ex`):
- `PL_for_dict(ld, dict, func, closure, flags)` with `dict_helper{L,F,C}` and `public_for_dict_helper`. Public callback form
  `func(ld, key, value, closure)::Int` (the local data is explicit; upstream reads it from the thread). It calls `pl_for_dict`.
- `PL_get_dict_key(ld, key::word, dict, value)` (`get_dict_ex(…, false)` then `dict_lookup_ptr`, value set with `_slot_from_cell!`).
- `kv_code` (struct) and `cmp_kv_pos(k1, k2)`. Their upstream caller `resortDictsInCodes` (the clause-code rewrite of a loaded .qlf)
  is not in the kernel, so `cmp_kv_pos` is called only by the test.
src/pl-index.jl:
- `index_of_word(ld, loc)` = `_index_key_loc` at the location `loc` dereferences to (the non-inlined form for tabling).
  It sits after `_value_index_key`, away from wip/thr-qts's `getIndexOfTerm` (after `_argv_key`).
- `deleteClauseList!(cl, clause)` (placed before `addClauseToListIndexes!`); the header notes of the file (the unported list, and the one before
  `gcClauseList!`) no longer name it (`deleteClauseBucket` and `delClauseFromIndex` are still left out).
Manifest rows (test/static_analysis_manifest.jl, `_manifest_index`): `index_of_word` (false), `deleteClauseList!` (false: not on
the lookup path, the error arm allocates), `PL_for_dict`, `public_for_dict_helper`, `PL_get_dict_key` (false), `cmp_kv_pos` (true,
allocation-free), and a module-level stand-in callback `_manifest_dict_cb` next to `_manifest_sink`. docs/architecture.md: the
pl-dict.jl and pl-index.jl rows extended.

## Already exists (left as it is)
- `compare_dict_entry`: the order `dict_order` sorts by (`sortperm` on the dereferenced key words), src/pl-dict.jl `dict_order`
  (the comment names it).
- `compare_term_refs`: `dict_order_term_refs` (`sortperm` on the key words of the term-stack pairs), src/pl-dict.jl.
- `cmp_dict_index`: `pl_dict_sort_indexes` (`compareStandard_cells` on the key cells), src/pl-dict.jl.
- `canIndex`: inline in `bestHash!` (`_argv_key(av, i) != 0`, src/pl-index.jl:2178; the DIVERGES comment at 2156 names `canIndex`).
- `free_keys_in_assessment_set`, `free_assessment_set`: nothing to do, the garbage collector releases the key vectors
  (src/pl-index.jl:2475 in `candidate_indexes!`: "the keys are garbage collected").
- `initClauseIndexing`: `initClauseIndexing!(gd)` in src/os/pl-prologflag.jl (defines the five `ci_*` flags from the constants
  `MIN_SPEEDUP`, …; ORIGINAL marker there, no PORT marker because that file has no `UPSTREAM: pl-index.c` header).
No marker for any of the 12 names on main (main_markers.txt) or on a wip ref (`git log --all -S"PORT: pl-dict.c <name>"`, same for
pl-index.c): the only hits were `compare_dict_entry` inside a message about `dict_ordered`/`dict_order`, and `canIndex` in old
index commits that predate the cell-based keys. `getIndexOfTerm` is on wip/thr-qts only (not one of my rows).

## Blocked on
Nothing blocked on atom GC, engine core or threads. `cmp_kv_pos` waits for a caller (`resortDictsInCodes`, no .qlf loader).

## Hot path
pl-index is a hot path, but nothing ported here is called by the clause-index lookup (`firstClause!`, `nextClause!`, `createIndex!`,
`bestHash!`): `index_of_word` and `deleteClauseList!` have no caller in src. No existing hot function was changed. Bench owed: no
(there is no change to a hot function); the dispatcher decides.

## Test file (piece 2)
`test/core_lang/test_dict_index_class_a_swipl.jl`; header `TERM TYPES PER CHUNK: ALL`; includes term_under_test.jl and
core_lang/rules_common.jl (engine `_rdb`, as the Q8 test). Rows: PL_get_dict_key (atom keys, a compound value, an unbound value,
no key, a non-dict, a list of pairs, the empty dict); PL_for_dict (sorted order [1, 2, a, b] = swipl `dict_pairs/3` order; the set
of pairs unsorted; stop on a non-zero return and its value; empty dict; `ld` passed; `public_for_dict_helper` directly);
cmp_kv_pos (hand-written from the C, unsigned keys, sort); index_of_word (atom, compound functor, equal numbers and strings, variable,
reference chains, equals `_argv_key`); deleteClauseList! (middle, first, last, only, all, a clause not in the list, `erased_clauses` untouched).
Expected values: swipl where it can be asked (the dict_pairs order; the swipl answer was not probed again in this step, it is the
documented order of `dict_pairs/3`: standard order of the keys, numbers before atoms); the rest from the C, named in the header.

## First-run risks
- `index_of_word` on a number or a string: a term type without a `gnd_key` keys them 0 (a wildcard); the rows assert equal keys
  and, only where the key is not 0, different keys for different values.
- `PL_for_dict` with `typeof(_manifest_dict_cb)` and `dict_helper{LD, F, Int}` in the manifest: the manifest-file function is the
  precedent of `_manifest_sink`; JET follows `h.func(h.ld, …)` through the `dict_helper` type parameters.
- `deleteClauseList!`'s `number_of_clauses -= UInt32(1)` (field is `UInt32`).
- Test `_s19_dict` puts an unbound variable value (`d`) and an integer key through `PL_get_dict_ex(…, DICT_GET_PAIRS)`; the list
  elements are `-`/2 pairs.
- `LK.argv_frame(ld, t)` with `base = t` the term reference (so `_argv_loc(v, i) = -(t + i + 1)`).
- Left for the gate: fmt, check, the file on three term types, test_type_discipline, port_check --write-inventory, pkgtest_way
  (test/pkgtest_costs.tsv gets its row there).

## REGISTER lines
None: nothing for the private register came out of these rows.

## Struct changed
A struct was ADDED (`dict_helper`, `kv_code`); no existing struct changed, so no daemon restart for that. A new method in a loaded
file restarts nothing by itself.
## Daemon
Not asked (edit-only step): the dispatcher knows which daemon is free.
