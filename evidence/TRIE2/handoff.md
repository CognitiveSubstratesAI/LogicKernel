# TRIE2 handoff (edit-only, branch wip/trie1, worktree ~/code/lk-lane-trie1; nothing pushed, no Julia run)

## Commits (over 032f56ce8, the TRIE1 piece)
- 86630bfe3 tools/mutants/TRIE2.py (22 mutants for the 14 TRIE1 functions) + exact-text rows in `_tr_acc_rows` (e.what ==, culprit == 0, `@test_throws MethodError unlock_children(1)`).
- 6c44e37ab UPSTREAM: write_trie_ref, release_trie_ref, save_trie, load_trie, unify_node_id, start_trie_code, clean_trie_compile_state:
  src/pl-trie.jl (before `PL_predicates_from_trie`), testset `_tr_hook_rows` in test_trie_swipl.jl, 7 JET rows in the manifest
  (`_manifest_tr1`), 21 more mutants (TRIE2.py: 43 in all, python3 -I mutchk: 0 bad, `old` once each).
  `trie_gen_unify_data` now ends in `unify_node_id(ld, Data, tr, nid, nothing)` (was the inline `PL_unify_int64(.., trie_node_handle)`);
  `unify_node_id` is a second method of the pl-prof.jl generic of that name (other arity/types).

## Left for a later piece (pl-trie.c functions without a PORT marker on this branch)
- grow_codes, move_buffer: sizing pass / TmpBuffer (kernel compiles in one pass into vectors; nothing observable to port).
- print_key, print_keys: inside `#if 0` (debugging help; needs print_val).
- block_index, clear_trie_gen_state, destroy_ukey_state, gen_state_leaf, release_trie_value: carried by wip/port-q3 (not duplicated).
- trie_insert_insert, trie_lookup_gen, trie_lookup_delete: `#if O_NESTED_TRIES`, defined nowhere at the pin.
- $trie_property marker form (see TRIE1/state.md); the PRED_IMPLs are counted under their `pl_*` names.
wip/next1 and wip/thra3 carry no pl-trie.c PORT marker (checked by git grep).

## What a gate run still has to prove (all owed)
tools/warm.sh fmt (the new test lines were hand-wrapped; Blue may rewrap -> RE-FIT any TRIE2.py `old` it touches), check,
test_trie_swipl.jl on all three term types, test_type_discipline.jl, `tools/pkgtest_way.sh test/core_lang/test_trie_swipl.jl`,
test_trie_gen_swipl.jl (the unify_node_id call site), JET manifest rows, then the TRIE2 mutants push and gate.
Risks to look at first: `save_trie` row relies on `clearPrologFlagMask!(ld, PLFLAG_REPORT_ERROR)` silencing the warning on a
`_tr_engine` database; `_tr_hook_rows` builds tries until serial 17 (assumes a fresh gd; it uses `length(gd.tries)`).
TR2-S2 is a declared DEFERRED KILL (no row reads save_trie's warning text).
The D-0164 term grep over the diffs: it matched nothing. No daemon started or used; I do not know the lane state of the two daemons.
