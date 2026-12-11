# TAB3 handoff (edit-only; nothing was run, no Julia, no push, no daemon touched)

Base 008acd0b3 (TAB2E done). Result: NO code was written. The dedup pass leaves 0 codable names of pl-tabling.c (fewer than 3), so the
step stops here, as its brief says.

## The dedup pass (one pass, by code read)
- C side: the 545 top-level definitions of `git -C ~/dev-zone/swipl-devel show 18168e629eab:src/pl-tabling.c` (regexp on column-0 `name(`
  followed by `{`, plus every `PRED_IMPL`), against every `# PORT: pl-tabling.c <name>` over `src` INCLUDING `src/os` (an extraction over
  `src/*.jl` alone shows `tbl_is_restraint_flag` as missing: it is at src/os/pl-prologflag.jl, marker present on HEAD).
- Every PRED_IMPL is registered (the `$tbl_reeval_wait/prepare_top/prepare/abandon` entries show under another spelling,
  `pl_tbl_reeval_*_va`, src/pl-tabling.jl:8270-8410 and the table at :11054-11058).
- Names with no marker on HEAD after that (non-PRED): `drop_trie`, `take_trie`, `table_needs_work`, `claim_answer_table`, `new_trie_array`,
  `free_trie_array`, `register_waiting`, `unregister_waiting`, `thread_waits_for_trie`, `stat_deadlock`, `is_deadlock` (x2),
  `wait_for_table_to_complete`, `cleanupTabling`, `pair_map_init/free/find`, `sdg_init`, `free_node_array`, `dep_free_queue`,
  and the O_DEBUG printers `print_dl_dependency`, `print_delay`, `print_answer`, `print_answer_table`, `print_worklist`, `put_delay_info`.

## Coded: none. Skipped, with the reason
- TH1 (O_PLMT, :333-386 and :11972-12227): drop_trie, take_trie (both inside `#ifdef O_PLMT`, they write `atrie->tid`), table_needs_work,
  claim_answer_table, new_trie_array, free_trie_array, register_waiting, unregister_waiting, thread_waits_for_trie, stat_deadlock,
  is_deadlock, wait_for_table_to_complete.
- cleanupTabling: reasoned only (brief); TB3 half, header src/pl-tabling.jl:26.
- Held by representation (as TAB2E): pair_map_init/free/find (Dict-based pair_map), sdg_init (symbols interned), free_node_array
  (vector dropped), dep_free_queue (`empty!`; atoms are not reference counted).
- The six O_DEBUG printers are ALREADY CODED on another line: `git grep` over main and all wip refs finds `# PORT: pl-tabling.c
  print_worklist | print_dl_dependency | print_delay | print_answer | print_answer_table | put_delay_info` on wip/surge-s22 (commits
  2bc801fee code, 94e516423 test, deea75bd1 format; handoff evidence/SURGE-S22/handoff.md) and `put_delay_info` also on wip/s8gate and
  wip/surge-s8. I had drafted the same six functions (collected-message route `_qlf_Sdprintf!`/`_qlf_pl_write!`, manifest block
  `_manifest_tab3`) before the grep returned; the draft was discarded (git restore, nothing committed) to avoid a second port.
- `tbl_is_restraint_flag`: coded (src/os/pl-prologflag.jl:1450-1462 on HEAD and the wip/ar1 line).

## Risks / next
- wip/surge-s22 is not an ancestor of wip/tabplan: when both go to a gate, expect a merge of the same six names (take the S22 text).
- There is no pure-logic pl-tabling.c function left to port apart from TH1 and cleanupTabling. The remaining TAB work is the measure
  steps of evidence/TABPLAN/plan.md section 5 (re-measure, E3, t_tt22, INT3) and TH1 (threads).
- The TAB2E Julia gates are still owed (fmt, check, per-file x3, pkgtest_way of test_tab2e_swipl.jl, mutants/TAB2E push): see
  evidence/TAB2E/handoff.md "Left".

## Daemon
None started, used or stopped; lanes.conf untouched.
