# LEFTROWS15 state (lane leftrows15, wip/lane-leftrows15, base ec694e9b4, edit-only; nothing compiled, nothing run)

Pin 18168e62 (upstream C: ~/dev-zone/swipl-devel). Piece 1 and the code of piece 2 are committed; the test file of piece 2 is on disk,
UNCOMMITTED (the context cap hit); piece 3 not started.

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

## UNCOMMITTED on disk (next agent: finish, commit as TEST)
- test/foreign/test_put_dict_leftrows15.jl (written, NOT staged): testsets PL_put_bool, tag/pairs ordered by key word (atoms made in a known order so the
  word order is kz < ka < km), no tag / no pairs, integer keys, a value linked (unbound variable shared), duplicate key (formal duplicate_key, t left alone).
  TWO EDITS still to make in it: replace `@test LK.PL_get_atom(ld, t) == _lp_sym("true")` by `@test lk_eq(LK.PL_get_atom(ld, t), _lp_sym("true"))` and
  `@test LK.PL_get_atom(ld, u) != LK.PL_get_atom(ld, t)` by `@test !lk_eq(LK.PL_get_atom(ld, u), LK.PL_get_atom(ld, t))` (T need not define `==`).
- tools/mutants/LEFTROWS15.py: add after the P-block (before the closing `]`) mutants for piece 2, `file=` src/pl-fli.jl (PL_put_bool) and src/pl-dict.jl (PL_put_dict),
  `targets=["test/foreign/test_put_dict_leftrows15.jl"]` (no caller in src/ until piece 3's put_hints; then add test_index_leftrows15.jl):
  B1 swap true/false in `PL_put_atom(ld, t, mk_sym(T, val ? Symbol("true") : Symbol("false")))` (the `PL_put_atom(` prefix makes it unique: PL_unify_bool has the same ternary),
  B2 `return true` -> false after it; D1 tag always `word(0)`; D2 `-(values + i + 1)` -> `-(values + 1)`; D3 `kw = _tagged_int_word(T, keys[i + 1])` -> `kw = word(0)`;
  D4 `dict_order(ld, p0)` -> `dict_ordered(ld, p0 + 2, len, Val(true))` (no sort); D5 the `Undo!(ld, m)` line -> `ld.slots[t + 1] = consPtr(...)`;
  D6 `ld.slots[ex + 1] = dupl` -> `word(0)`; D7 `for i in 0:(len - 1)` -> `0:(len - 2)`; D8 success `return true` -> false. Not mutated: the gTop pop (the exception allocates after it).
  Verify with `python3 -I .../scratchpad/chk2.py tools/mutants/LEFTROWS15.py` (cwd = worktree). The Python edit I tried at the cap did NOT run.

## Piece 3 (NOT STARTED): pl-index.c init_dict_keys, put_args, put_hints, `$candidate_indexes/3`
C at pl-index.c:3555-3655. `init_dict_keys`: atoms speedup, ln_buckets, list, arguments, hash_info, arg_info (static atom globals: in Julia, plain Symbols/`mk_sym(T, ...)`
or a const tuple; GC/atom-registration DIVERGES). `put_args(t, args)`: count the leading non-zero entries of `args` (MAX_MULTI_INDEX, `hash_hints.args` is a 4-tuple of UInt8 here),
build the list from the last to the first with PL_put_integer + PL_cons_list. `put_hints(t, hints)`: 4 new term refs; PL_put_float(speedup), PL_put_integer(ln_buckets),
PL_put_bool(list), put_args, then `PL_put_dict(t, hash_info, 4, keys, values)` (this piece's PL_put_dict; key order speedup, ln_buckets, list, arguments). `$candidate_indexes/3`:
get_procedure(A1, GP_RESOLVE|GP_NAMEARITY), PL_get_integer_ex(A3), `not_less_than_zero` domain_error on A3 (3 args: correct here), hints vector of `max` hash_hints, ctx as in
set_candidate_indexes!, `candidate_indexes!` (returns `(ok, n)`), unify the list of put_hints dicts with A2, nil at the end. Unregistered; marker
`# PORT: pl-index.c $candidate_indexes as pl_candidate_indexes3_va`. swipl 10.1.20 answers for reference: `'$candidate_indexes'(foo/1, L, -1)` -> domain_error(not_less_than_zero, -1).
Query swipl for expected rows (`'$candidate_indexes'(d/2, L, 10)` on consulted facts) before writing the test.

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

## Questions for the dispatcher
1. `sort_indexes!` is now wired into `set_candidate_indexes!` (upstream does it): confirm the JIT tests still give the same `indexed` lists (gate run).
2. Daemon: none used; no struct changed. lanes.conf untouched.
