# TAB2E handoff (edit-only step; nothing was run, no Julia process, no push, no daemon touched)

Base d0a16052a (TAB2C handoff). The agent stopped at the 150k cap (forced hand-back) after the code commit and the test file.

## Done
- UPSTREAM commit a45d6806c (src/pl-tabling.jl, src/pl-proc.jl, test/static_analysis_manifest.jl): seven functions of pl-tabling.c at
  18168e629eab that carried no `# PORT:` marker, by reading C and Julia:
  * `unify_arg_term` (:5445) WIRED: `unify_dependency` calls it for its five arguments (was inline `_PL_get_arg` + `PL_unify`).
  * `collect_orphan_dynamic_table` (:4584) WIRED: `sweep_orphan_dynamic_tables` passes it to `map_trie_node` (was a closure).
  * `tbl_is_predicate_attribute` (:11494): the function already existed as `_tbl_is_predicate_attribute` (src/pl-proc.jl) under a
    "# Upstream:" comment; it now has `# PORT: pl-tabling.c tbl_is_predicate_attribute as _tbl_is_predicate_attribute`.
  * `TNOT`, `UNTNOT` (:3588-3596), `idg_flag_name` (:9003-9024, O_DEBUG), `pair_hash` (:9347): pure functions with NO caller (the
    suspension keeps `is_tnot` as a field; `pair_map` is Dict-based). DIVERGES says so.
  Manifest rows added (collect_orphan_dynamic_table, TNOT, UNTNOT, unify_arg_term, idg_flag_name, pair_hash). Comments naming `idg_flag_name`
  and `TNOT/UNTNOT` as "not kept / not needed" were re-stated.
- test/core_lang/test_tab2e_swipl.jl (rows te01-te07), written blind, UNRUN. No swipl oracle: all six functions are internal to the C file;
  expected values by hand with arithmetic comments; the pair_hash words were computed with Python 64-bit masked integers.
  te06/te07 build two tables with the helpers copied from test_tab2c_swipl.jl (`_te_db`, `_te_table!`) and use `idg_add_child` to give
  one table a dependent: all unrun, first-run failures in those helpers are possible.

## Left (the next agent)
1. Mutants: the draft is evidence/TAB2E/TAB2E.py.draft (34 mutants). `git mv` it to tools/mutants/TAB2E.py (the "git mv" naming a
   tools/ path may need a plain `cp` + `git add`), run `python3 -I ~/backups/lk-reports/mutchk.py tools/mutants/TAB2E.py`, fix every
   `old` whose count is not 1 (C2/C3 use a long multi-line `old` ending at the sweep's PORT marker, check the exact blank lines), expect
   bad 0 and union == TARGETS; remove the DRAFT header lines.
2. Cost rows (guesses, flag them in the commit message): test/pkgtest_costs.tsv `core_lang/test_tab2e_swipl.jl	3.0` in sorted place
   (after test_tab2c_swipl.jl, line 159) and test/unit_costs.tsv `core_lang/test_tab2e_swipl.jl	3.0` (sorted by path; the file says
   "never hand-edited" but the brief asks for the row).
3. Commits: TEST (test file + cost rows), ADDED (mutants), DOC (this handoff, with evidence/TAB2E/). The test file is currently UNSTAGED/UNCOMMITTED.
4. `bash ~/backups/lk-tools/pubscan.sh d0a16052a..HEAD tab2e` expect 0/0/0 (write "the D-0164 terms" in messages).
5. Gate order (a Julia agent): `tools/warm.sh fmt` + `check` (the diff was length-checked by hand for 92 columns only), the test file
   on all three term types, test/test_type_discipline.jl, `tools/pkgtest_way.sh test/core_lang/test_tab2e_swipl.jl`, then the
   mutants/gate pushes. If port_check shows inventory drift: `julia tools/port_check.jl --write-inventory` (not run); the marker
   `pl-tabling.c tbl_is_predicate_attribute as _tbl_is_predicate_attribute` sits in src/pl-proc.jl (precedent: `pair_map`'s marker in
   src/pl-incl.jl), watch port_check for MARKER-ORPHAN/DEF-MISMATCH there.

## Skipped (listed, not coded)
- gapscan (cache stale) listed 22; with idg_dependency_error* (TAB2C) done and my own extraction (371 top-level names + git grep of every
  `# PORT: pl-tabling.c <name>` at HEAD, and every PRED_IMPL registered), the remaining unmarked names are exactly:
  - TH1 / thread-bound: `drop_trie`, `take_trie`, `table_needs_work`, `claim_answer_table`, `new_trie_array`, `free_trie_array`,
    `register_waiting`, `unregister_waiting`, `thread_waits_for_trie`, `stat_deadlock`, `is_deadlock`, `wait_for_table_to_complete`,
    `cleanupTabling` (some need a `tid` field or a thread table).
  - Held by representation: `pair_map_init/free/find` (Dict-based `pair_map`, would need an open-addressing `pair_count` struct),
    `sdg_init` (symbols interned), `free_node_array` (vector dropped), `dep_free_queue` (`empty!` of the queue; Julia atoms are not
    reference counted).
  - O_DEBUG print functions: `print_dl_dependency`, `print_delay`, `print_answer`, `print_answer_table`, `print_worklist`, `put_delay_info`
    (not in the kernel; they print with Sdprintf).
  - `trie_lookup_flat` (the gapscan's last hit) is pl-trie.c's and is ported (src/pl-trie.jl:1427).
  Conclusion: pl-tabling.c has no pure-logic function left without a marker after this step; what remains is TH1 (threads) and the
  measure steps of evidence/TABPLAN/plan.md section 5 (steps 2-3: the re-measure, E3, t_tt22, INT3).

## Daemon
I never started, used or stopped a daemon; lanes.conf is the dispatcher's. No CI runs. pubscan: not yet run (see Left 4).
