# TAB2C handoff (edit-only step; nothing was run, no Julia process, no push, no daemon touched)

State: HEAD = the DOC commit on top of 784b55e56 (ADDED mutants) on top of 5a638f24b (TEST) on top of 1a2be5604 (UPSTREAM). Base 940510225.

## Done
- UPSTREAM 1a2be5604 (src/pl-tabling.jl, test/static_analysis_manifest.jl): `idg_dependency_error` and `idg_dependency_error_dyncall`
  (pl-tabling.c 8115-8151 at 18168e62), wired into `idg_add_child` (shared parent, private child -> the error; every other shared
  edge keeps the named TH1 refusal) and `trie_for_dynamic_predicate` (shared table + thread-local callee -> the dyncall error; else the TH1 refusal).
  Single-thread behaviour is unchanged: a shared table cannot be made on this build.
- TEST 5a638f24b: test/core_lang/test_tab2c_swipl.jl (rows ta01-ta05), cost row in test/pkgtest_costs.tsv (3.0), probes
  evidence/TAB2C/probe_shared_*.pl/.out (swipl 10.1.20). ta03 (dyncall error text) has no oracle: swipl 10.1.20 never reaches that branch; by hand.
  UNRUN: the test file has never been executed.

## Left
1. DONE (TAB2D): tools/mutants/TAB2C.py written (31 mutants, E9 and A6 equivalent); the `old` strings of E5, E6, F2, F3, F5, F6, F7 were lengthened;
   `python3 -I ~/backups/lk-reports/mutchk.py tools/mutants/TAB2C.py`: bad 0, union == TARGETS, T2C first in every list. The draft was removed.
2. Gate order (a Julia agent): `tools/warm.sh fmt` and `check`, `warm.sh file test/core_lang/test_tab2c_swipl.jl` on all three term types,
   test/test_type_discipline.jl, `tools/pkgtest_way.sh test/core_lang/test_tab2c_swipl.jl`, push mutants/TAB2C at the WIP SHA, the D-0164 terms grep, then
   gate/ + mutants/ at the same SHA. If port_check shows inventory drift: `julia tools/port_check.jl --write-inventory` (not run).
3. The refusal `what` texts of ta04/ta05 were compared with src/pl-tabling.jl by reading (TAB2D): "variant_table" (the `what` of variant_table(shared)),
   "idg_add_child" (idg_add_child: an edge with a shared table), "trie_for_dynamic_predicate" (trie_for_dynamic_predicate: a shared table) all occur
   as substrings, so no test change. The test file is still UNRUN; first-run failures elsewhere are possible (written blind).

## Skipped (listed, not codable now)
- TH1 / thread-bound: drop_trie, take_trie (also needs a `tid` field the trie struct lacks: a struct change restarts a daemon), table_needs_work,
  claim_answer_table, new_trie_array, free_trie_array, thread_waits_for_trie, stat_deadlock, is_deadlock, wait_for_table_to_complete, cleanupTabling.
- Representation items already held in another form by earlier design: TNOT/UNTNOT (the `is_tnot` field), unify_arg_term (held inline in
  unify_dependency), pair_hash and pair_map_init/free/find (held by the Dict-based `pair_map`), sdg_init (symbols are interned),
  free_node_array (the vector is simply dropped).
- O_DEBUG print functions (not in the kernel). The `concurrent` mark of idg_add_child: TH1.
- Plan step 2 (the re-measure) and step 3 (E3, t_tt22, INT3): need the CI measure.

## Daemon
I never started, used or stopped a daemon; whether one is free is unknown to me (the dispatcher's lanes.conf is authoritative).
No CI runs. pubscan: see the hand-back message.
