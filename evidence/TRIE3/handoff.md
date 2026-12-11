# TRIE3 handoff (edit-only, branch wip/trie1, worktree ~/code/lk-lane-trie1; nothing pushed, no Julia run, no code written)

## Result: fewer than 8 uncoded pl-trie.c functions remain; the step stops without code
Method: the function definitions of pl-trie.c at swipl-devel 18168e629eab (`git show 18168e629eab:src/pl-trie.c`, 5244 lines; definitions found by "name at column 0 after a return-type line", plus `advance_node` whose type shares its line, which is ported) were
compared with every `PORT: pl-trie.c <name>` marker under src/ on wip/trie1 (186 markers) and with wip/tabplan, wip/stacka, wip/tabe3,
wip/alloc1 and wip/port-q3 (git grep of the 12 names below). The gapscan directory under ~/backups/lk-reports holds no pl-trie
list (only pflag, pl-vmi, pf_blobs), so it was not a source.

## The 12 definitions without a marker on wip/trie1
On wip/port-q3 (marker present there, so not duplicated here): block_index (:533), release_trie_value (:2390), destroy_ukey_state
(:2958), clear_trie_gen_state (:3446), gen_state_leaf (:4009).
On no ref, and nothing to port at the pin:
- print_key (:2126), print_keys (:2141): inside `#if 0 /* debugging help */`; they call print_val (not in the kernel) and are
  not compiled by upstream either.
- trie_insert_insert (:4365), trie_lookup_gen (:4404), trie_lookup_delete (:4429): inside `#ifdef O_NESTED_TRIES` (:4355-4461),
  defined nowhere at the pin; the registration lines (:5213) sit in the same `#if`. src/pl-trie.jl records the three as not registered.
- grow_codes (:4518): grows the clause buffer of the sizing/second compile pass; the kernel compiles in ONE pass into vectors
  (DIVERGES of `trie_compile_state`, src/pl-trie.jl:3300), so no capacity bookkeeping exists to port.
- move_buffer (:4049): its only callers are :4161-4163 in `trie_gen_raw`, moving a stack-allocated `trie_gen_state`'s three
  TmpBuffers into a heap `nstate` when the generator leaves a choice point. The kernel's state is a heap object already and the
  buffers are `Vector`s throughout the kernel (`initBuffer` appears only as comments), so there is no TmpBuffer and no caller.
Writing a Julia body for grow_codes or move_buffer would be dead code (no caller, nothing observable to test); not done.

## Remainder
After wip/port-q3 lands, 7 stay: print_key, print_keys, trie_insert_insert, trie_lookup_gen, trie_lookup_delete, grow_codes,
move_buffer. (The scan's other unmatched lines, 17 PRED_IMPL and 2 POP lines, are counted under their `pl_*` names or are macros.)

## Suggestion for the dispatcher
pl-trie.c is finished apart from those 7 (reasoned, not coded) once wip/port-q3 lands. TRIE1/TRIE2 on wip/trie1 (still owed: fmt, check,
three term types, type discipline, pkgtest_way, mutants push, gate; see TRIE2/handoff.md) is the work that remains for this file.
