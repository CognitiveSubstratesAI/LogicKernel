# TRIE1 (pl-trie.c) state, edit-only, branch wip/trie1 (base dae96ac03)

## Finding (premise corrected)
src/pl-trie.jl is already on main (3800 lines, 178 PORT markers, ported by the earlier TR1-TR4 steps). The "134" in
PROGRESS_computed.md is the PORTED count per ref (135 on main of 168 functions), not the unported count. The functions without a
counted marker at origin/main: 34 (finish-line table) / 37 (stale PORT_QUEUE).

## Cut: already on a ref (wip/port-q3 carries a PORT marker, not on main)
block_index, clear_trie_gen_state, destroy_ukey_state, gen_state_leaf, release_trie_value.

## Not coded, with the reason (nothing to port at the pin or a settled design)
- trie_insert_insert, trie_lookup_gen, trie_lookup_delete: inside `#if O_NESTED_TRIES`, defined nowhere at the pin (header of the
  predicate table in src/pl-trie.jl).
- print_key, print_keys: inside `#if 0` (debugging help).
- grow_codes, start_trie_code, clean_trie_compile_state: the sizing pass does not exist (one pass into vectors, DIVERGES of
  `trie_compile_state`); move_buffer: no tmp_buffer in the kernel.
- write_trie_ref, release_trie_ref, save_trie, load_trie: `PL_blob_t` has no write/release/save/load slots (DIVERGES of `trie_blob`).
- unify_node_id: the handle is `trie_node_handle`, inline in `trie_gen_unify_data` (needs PL_unify_pointer as a function).
- $trie_property: marked as `trie_property` (name form); the finish-line tool lists it for its O_TRIE_STATS / O_PLMT branches.

## Coded (commit 1)
load_children, publish_children!, lock_children, unlock_children (single thread, DIVERGES);
acquire_key, release_key, mark_new_key, register_chunk_keys, release_chunk_keys, link_chunk, unlink_chunk, markAtomsInTries,
freeZombieTrieChunks, register_trie_clause_atom (refused by name, "atom GC family", as PL_register_atom). 14 functions.
Test rows: test/core_lang/test_trie_swipl.jl (testset "trie accessors ...", `_TT` and `_TW`), JET rows in test/static_analysis_manifest.jl.

## What a run still has to prove (nothing was run: edit-only)
fmt, check, test_trie_swipl.jl on all three term types, test_type_discipline.jl, tools/pkgtest_way.sh test_trie_swipl.jl,
the static-analysis manifest rows (JET), a mutant list (not written). No oracle rows: these rows are white-box (no swipl value).
