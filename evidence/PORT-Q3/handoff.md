# PORT-Q3 handoff (pl-trie.c class A), written edit-only on wip/port-q3 (base origin/main 6ef672048)

Pin: swipl-devel 18168e62 (the queue's pin and the file's UPSTREAM header). The checkout at ~/dev-zone/swipl-devel is a later commit
(cf6960c2, has TRIE_LOCAL / release_local_trie); the pin's text was read with `git show 18168e62:src/pl-trie.c`.

## The 18 class-A rows

Ported now (src/pl-trie.jl, one PORT marker each, DIVERGES lines, manifest rows in test/static_analysis_manifest.jl):
- release_trie_value (release_value calls it; a trie with a symbol stays: the atom unregister it stands for has no effect here)
- gen_state_leaf (trie_gen_raw calls it where the choice on top was read inline)
- clear_trie_gen_state (trie_gen_raw's FRG_CUTTED branch calls it; the pl-tabling.jl callers at 4923/4995/6443 still inline
  `clear_trie_state!` + FTRUE: left untouched, they could call it in a later tabling step)
- destroy_ukey_state (as `destroy_ukey_state!`: empties the three vectors; called at the end of unify_trie_path! and unify_trie_term)
- block_index (accessor of `b.index`; block_find and index_entry read the index through it)

Already ported under another name (found by `git grep "# PORT: pl-trie.c"` and the file's own markers):
- `$trie_compile`  -> trie_compile as pl_trie_compile2_va
- `$trie_gen_node` -> trie_gen_node as pl_trie_gen_node3_va
- `$trie_insert_abstract` -> trie_insert_abstract as pl_trie_insert_abstract3_va

Skipped, with the reason:
- acquire_key, release_key, register_chunk_keys, link_chunk, unlink_chunk, register_trie_clause_atom: the kernel has no atom reference
  counts, no atom GC and no global chunk list; the header of src/pl-trie.jl (audit D-0453 Q5) names exactly these as refused. Left as is.
- move_buffer: it moves a TmpBuffer when upstream copies the trie_gen_state to the foreign-state heap; the Julia state is a pool record
  at a fixed index with Vector fields, so no buffer changes address. No Julia home.
- trie_insert_insert/3, trie_lookup_gen/3, trie_lookup_delete/3: inside `#ifdef O_NESTED_TRIES` / `#if O_NESTED_TRIES`, defined nowhere;
  swipl 10.1.20 answers `existence_error(procedure, trie_insert_insert/3)` (queried). The table PL_predicates_from_trie already
  records this. Nothing to register.

## Commits
- 31b5f8285 ADDED: the five ports + manifest rows
- the test + mutants + this handoff follow in the next commit (see git log)

## Files
- test/core_lang/test_trie_class_a_swipl.jl (ALL term types, white-box; internal functions have no swipl-visible output, the header says so)
- tools/mutants/PORTQ3.py (9 mutants, TARGETS = 59 trie/table test files per D-0238; the destroy call in unify_trie_path! is equivalent by
  construction and has no row)

## Risks for the first Julia run
1. `release_trie_value(gd, t::trie{T})`: valueTriePtr must return `trie{T}` (it does: registry::Vector{trie{T}}); a JET complaint would
   be about `t.symbol != 0` only if symbol is not a word.
2. unify_trie_path! now has `rc = BOOLEX_TRUE` then `break`; if `boolex_t` is not the type of BOOLEX_TRUE the loop-carried rc is Union-typed (JET/inference).
3. In the test: `LK.index_entry(b, 1)` adds a duplicate slot (one more nonzero entry); `pool.states[k]` after `free_foreign_state!` is reused
   for k2 (same record). `tr.registry = gd.tries` assignments assume the field is mutable (it is assigned that way in pl-tabling.jl:3179).
4. `LK.trie_serial!` and `LK.triePtrValue` are defined in pl-tabling.jl (same module).
5. destroy_ukey_state! also runs at the early exit of unify_trie_term; nothing reads the state after it.

## First-run command order
1. `tools/warm.sh fmt`, `tools/warm.sh check`
2. `tools/warm.sh file test/core_lang/test_trie_class_a_swipl.jl` on all three term types
3. `tools/warm.sh file` on test/core_lang/test_trie_swipl.jl and test_trie_gen_swipl.jl (the callers changed: block_find, index_entry, release_value,
   trie_gen_raw, unify_trie_path!, unify_trie_term), and test_trie_preds_swipl.jl
4. `test/test_type_discipline.jl`
5. JET via the manifest (rows added next to the functions' neighbours), then `tools/pkgtest_way.sh test/core_lang/test_trie_class_a_swipl.jl`
6. push mutants/PORT-Q3 at the WIP SHA, branch-gate, the D-0164 term scan, gate push (dispatcher's order)
