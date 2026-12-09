# LEFTROWS15 state (lane leftrows15, wip/lane-leftrows15, base ec694e9b4, edit-only; nothing compiled, nothing run)

Pin 18168e62 (upstream C: ~/dev-zone/swipl-devel). Pieces 1, 2 and 3 are written and committed (edit-only; nothing compiled or run).

## Done (committed)
- 6bbe6d25e ADDED `$set_candidate_indexes/2` as `pl_set_candidate_indexes2_va` (src/pl-proc.jl before `PL_predicates_from_proc`; here because
  pl-index.jl is included before `PL_local_data` exists; UNREGISTERED) and `sort_indexes!(cip, count)` (src/pl-index.jl; pl-index.c:3476, stable
  insertion sort by decreasing speedup), which `set_candidate_indexes!` now calls before `setIndexes!` as upstream does (CHANGED BEHAVIOUR of an existing
  function: the old Julia lacked the sort; it is the identity where candidate_indexes! already returns sorted indexes). Manifest rows (AllocCheck false).
  DIVERGES: Max < 0 names A2 in the domain_error (the C names A3, past the predicate's 2 arguments: swipl 10.1.20 raises an API error); a foreign
  definition has an empty `impl_clauses` (swipl 10.1.20 stops with a fatal error on `'$set_candidate_indexes'(write/1, 10)`).
  NOT touched: `get_existing_index` still has the older `from` form (the pin's C restarts from the first slot each time: same answers for distinct hints).
- f2aaada5c TEST test/db/test_index_leftrows15.jl (8 testsets, expected values from swipl 10.1.20 queries: d/2 (100 facts) -> [arg 1, 128 buckets, speedup 100.0],
  e/2 -> [1 (100.0), 2 (5.0, 8 buckets)], f/2 reversed, c/3 -> [3], [1,2] (5.834961891174316), [2] (2.958165168762207), [1] (2.0); Max 1, Max 0; h/1 and n/2 no index;
  nosuch/2 true; user: qualifier; second call keeps the same ClauseIndex object; errors: instantiation_error, type_error(integer, a), type_error(integer, 1.5),
  Max -1 pinned as this kernel's domain_error(not_less_than_zero, -1)) and tools/mutants/LEFTROWS15.py (S1-S6 sort_indexes!/set_candidate_indexes!, P1-P10
  `$set_candidate_indexes`; chk2.py clean).
- 0b70f231e ADDED `PL_put_bool` (src/pl-fli.jl after PL_put_atom) and `PL_put_dict(ld, t, tag::Union{Nothing,T}, len, keys::AbstractVector{T}, values::term_t)`
  (src/pl-dict.jl after PL_get_dict_ex): ensureGlobalSpace(size) (no GC site), Mark, allocGlobalCells!, dict_functor, tag word (word(0) = unbound), per pair
  `_dict_link!` (linkValI) then the key word (`_tagged_int_word` else `_atom_word!`), `dict_order`; TRUE -> `ld.slots[t+1] = consPtr(p0, TAG_COMPOUND|STG_GLOBAL)`;
  else Undo!/DiscardMark, `PL_duplicate_key_error` on a term ref holding `dupl`. No globalizeTermRef (slots hold no unbound word). Manifest rows added
  (`Tuple{LD, Int, Union{Nothing, T}, Int, Vector{T}, Int}` for PL_put_dict, `Tuple{LD, Int, Bool}` for PL_put_bool).

## Piece 2 TEST (committed fdcb738e4, ec28e5727)
- test/foreign/test_put_dict_leftrows15.jl (5 testsets; atoms compared with `lk_eq`) and mutants B1, B2, D1-D8 in tools/mutants/LEFTROWS15.py
  (targets: that file and, since put_hints calls PL_put_bool/PL_put_dict, test/db/test_index_leftrows15.jl). chk2.py clean.

## Piece 3 (code + manifest 0dec91a4e; the test rows and mutants C1-C21 in the commit after it)
- src/pl-proc.jl, after `pl_set_candidate_indexes2_va`: `init_dict_keys(::Type{T})` (returns `(keys, hash_info, arg_info)`, atoms made per call),
  `put_args(ld, t, args)`, `put_hints(ld, t, hints)`, `pl_candidate_indexes3_va` (UNREGISTERED; marker `# PORT: pl-index.c $candidate_indexes as
  pl_candidate_indexes3_va`). ctx and `ac` as in `set_candidate_indexes!`; `candidate_indexes!` returns `(ok, n)`; `n` hints go through
  put_hints / PL_unify_list(tail, head, tail) / PL_unify(head, tmp), then PL_unify_nil(tail). Manifest rows for the four (AllocCheck false).
- DIVERGES (D-1303 (3) sentences): the malloc'd hints are a Julia vector (second thread: local to the call, nothing shared; GC: lifetime is the GC's,
  no free by hand); the static atom globals are made per call (second thread: each call builds its own, upstream's one-time fill is a benign race
  on equal atoms; GC: atom lifetime belongs to the term layer, nothing registered until PL_put_dict's `_atom_word!`); a foreign definition's
  clause list is its empty `impl_clauses` (as for `$set_candidate_indexes`).
- Tests (test/db/test_index_leftrows15.jl, 5 new testsets, NOT RUN): expected values from swipl 10.1.20 `'$candidate_indexes'(PI, L, Max)` on
  d/2, e/2, f/2, g/2, s/3, c/3 (Max 10, 2, 1, 0), r(f(I), a) (list:true, ln_buckets 0, speedup 1.0), h/1, n/2, nosuch/2, user:d/2, errors.
  swipl's ln_buckets: 6 for the 100-fact arguments (the `buckets` of `indexed/1` is 128), 2 for 5-value arguments. Dicts are read by key name
  (the stored order depends on atom creation order). Mutants C1-C21 (TARGETS: the new test file only: the functions have no other caller).
  The facts in swipl were asserted (dynamic); the kernel's are compiled static clauses: the same `candidate_indexes` assessment (a mismatch would
  be a finding for the gate).

## Answer to question 1 (sort_indexes! wiring), read once
`set_candidate_indexes!` (src/pl-index.jl:2483) is called from src/pl-index.jl:602 (first lookup of a static predicate at depth 0:
`set_candidate_indexes!(ctx.predicate, clist, 10, true)`), from :2633 (`update_primary_index!` for a PINDEX_MAYBEDEEP predicate with fewer than
MIN_CLAUSES_FOR_INDEX clauses: `..., 10, false`), and by `$set_candidate_indexes`. Tests reaching it: test/db/test_jit.jl and test_index_swipl.jl
(JIT units that first-call a static predicate: already in SORT_TARGETS of S1-S6), test/db/test_index_argv.jl:25, test_reload_blocks_swipl.jl:347 and
test/core_lang/test_tagged_ints.jl:53 (they call `update_primary_index!` directly; only a MAYBEDEEP predicate reaches the sort). Not added: sorting is the
identity where `candidate_indexes!` already returns the indexes sorted, so these cannot kill an S mutant the three listed files do not.

## Gate step list (for the agent that gates)
`tools/warm.sh fmt` (aligned comments: several new inline comments), `warm.sh inventory` (regenerate), `warm.sh check`, the new test files x3 term types
(test/db/test_index_leftrows15.jl, test/foreign/test_put_dict_leftrows15.jl), test/type_discipline, `tools/pkgtest_way.sh <file>` each, JET row check of the new manifest rows,
the existing test/db/test_jit.jl and test_index_swipl.jl (sort_indexes! now runs in set_candidate_indexes!), term grep, mutants/LEFTROWS15.

## Rows likely to fail first (UNRUN guesses)
1. test_index_leftrows15: `putSlotValue!(ld, a + 1, term, pvm)` puts into term_t `a` (slot = term_t + 1: from `_rcall`'s `args + i`); the c/3 row's speedups/order and the
   first row's `fixed_indexes` initial false; `unify_index_pattern` buckets (128/8) = swipl's.
2. `pl_set_candidate_indexes2_va` type: `PL__ctx::control_t{T}` is `foreign_context{T}` (as test_file_leftrows11 builds it).
3. PL_put_dict: `_PL_get_arg` on a dict term and `PL_get_name_arity` of a dict (the reading helpers); `Mark`/`Undo!`/`DiscardMark` pairing; the duplicate row (formal's first
   argument read as an atom).
4. Manifest AllocCheck booleans all guessed false.
5. `$candidate_indexes` rows: `_lr_cand`'s term references (A1 a, A2 a+1 a fresh variable, A3 a+2); `_lr_hint_list` reads dicts with `_PL_get_arg` (arg 1 tag, key at 3+2j,
   value at 2+2j: the layout dict(Tag, V1, K1, ...)); the list:true row (r/2) and s/3's two 100.0 hints in swipl's order [1], [2]; the `Float64(Float32)` speedups
   5.834961891174316 / 2.958165168762207 are compared with atol 1e-4 (swipl prints the widened float); in PL_put_dict `ensureGlobalSpace` inside put_hints.

## Questions for the dispatcher
1. `sort_indexes!` is now wired into `set_candidate_indexes!` (upstream does it): confirm the JIT tests still give the same `indexed` lists (gate run).
2. Daemon: none used; no struct changed. lanes.conf untouched.
