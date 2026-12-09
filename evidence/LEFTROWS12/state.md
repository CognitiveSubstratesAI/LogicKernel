# LEFTROWS12 state (lane leftrows12, worktree ~/code/lk-lane-leftrows12, branch wip/lane-leftrows12, base ec694e9b4; edit-only, NOTHING RUN)

Pin 18168e62. Rows from ~/backups/lk-reports/progress_main/PORT_QUEUE.md. Forced hand-back at the 150k cap (first agent).
NOT DONE AT ALL: the test file (test/core_lang/test_leftrows12_rows.jl), tools/mutants/LEFTROWS12.py, inventory counts (`warm.sh inventory`).

## Per file (in the brief's order)
- pl-term.c (10 rows): ALL SKIPPED, no edit. No src/pl-term.jl; the file is the termcap layer (HAVE_TGETENT: tgetent, tgoto, tputs,
  tgetstr), none of which the Julia side has. `tputc` (A row) is only the output callback of `tputs`, nothing could call it.
  getModuleFunction (Windows), initTerm, lookupEntry, tty_goto, tty_put, tty_size, cleanupTerm, tty_get_capability: termcap/ioctl.
- pl-bag.c (7 rows): ALL SKIPPED, no edit. src/pl-bag.jl's file header already says: mem pool (init_mem_pool, alloc_mem_pool, alloc_record,
  clear_mem_pool = Julia's GC), cleanup_bags (thread end), markAtomsAnswers/markAtomsFindall (atom GC, mutex).
- pl-indirect.c (7 rows): 1 PORTED, 9621228bf ADDED `extern_indirect_no_shift` in src/pl-trie.jl (same body as extern_indirect, DIVERGES said;
  the unify walk of pl-trie.c :3290 now calls it, was extern_indirect; manifest row). SKIPPED (the Julia table holds values: no blocks, hash
  buckets, reference counts; intern_indirect's DIVERGES): clean_block, create_indirect, rehash_indirect_table, allocate_indirect_block,
  bump_ref, reserve_indirect.
- pl-funct.c (6 rows): 1 PORTED, b3c111e3d ADDED `functor_space(functors::functors_t)` (src/pl-funct.jl, (2<<MSB(highest))*8 + highest*40, C sizes);
  `statistics(functor_space, X)` in src/pl-prims.jl now calls it (was 0): BEHAVIOUR CHANGE, a non-zero integer as swipl answers;
  test_sys_swipl.pl t4 only checks the type of each key, not the value (read, not run). Manifest row. SKIPPED, reasons in the pl-funct.jl header:
  maybe_free_functor_tables (no `prev` chain), cleanupFunctors (table dies with the database), checkFunctors (#if TEST; inCore/isArom absent),
  pl_current_functor (UNREGISTERED not done: needs current_functor/2 with FRG_REDO over the array; left for the pin step), FUNCTOR (API macro).
  Absence record written: ~/code/CognitiveSubstratesAI/workflows/absence_verified/funct (the commit hook demanded it; workspace repo, not committed).
- pl-write.c (6 rows): 2 PORTED, f9892ab67 ADDED `needs_quotes`/`pl_needs_quotes1_va` and `put_quoted_codes`/`pl_put_quoted_codes4_va` +
  `put_quoted_options` in src/pl-write.jl, UNREGISTERED (not in PL_predicates_from_write; its comment says the pin step registers them).
  put_quoted_codes uses PL_scan_options, term_stream_handle, PL_get_char (= PL_get_char_ex here), PL_get_text + PL_canonicalise_text_ex +
  text_code_at, putQuoted, streamStatus (as put_token). Manifest rows x4. SKIPPED, listed in the file header: writeBlob (DIVERGES branch of
  writeAtom), var_name_ptr (= varName), write_wchars (= write_chars), mpz_get_str_ex (GMP).
- pl-zip.c (6 rows): 1 PORTED, c71e34b52 ADDED `Sseek_zip_entry(handle, pos, whence) = (-1, ESPIPE)` (src/pl-zip.jl, the (pos, errno) pair of
  the stream layer's seek functions; manifest row `Tuple{Nothing, Int64, Int}`). The queue's `zip_file_info_`/`zip_close_` are the PRED names of
  the ported zip_file_info/zip_close (already ported). SKIPPED: load_zipper, save_zipper (blob save/load hooks), unmap_file (munmap/Windows).
- os/pl-glob.c (5 rows): 1 FIXED-UP, 1a3233de8 MODIFIED: the marker was `compareBagEntries as sort_expand`, so neither counted; now a
  `compareBagEntries(ld, s1, s2)` function and `sort_expand` using it (behaviour same: `cmp` on Strings = strcmp order); manifest row.
  SKIPPED (header comment of pl-glob.jl): free_expand_info, expand_entry, mb_add_path, utf8_opendir (glob_info buffers = a Vector{String}; readdir).
- pl-bf.c (6 rows): ALL SKIPPED, no edit (read the C, 78 lines): libbf allocator wrappers (default_realloc/free, my_bf_realloc/free,
  initBF -> bf_context_init, bf_not_implemented = libbf callback). No libbf in Julia, no src/pl-bf.jl.
- NOT REACHED: pl-bisim.c (5), pl-privitf.c (2), pl-termhash.c (2), pl-pro.c (9), pl-main.c (7), os/pl-locale.c (6), pl-string.c (3),
  os/pl-beos.c (4).
  Notes for the next agent: pl-bisim.jl header (DIVERGES 2) already says the array pool (bs_pool, pool_alloc, pool_create) has no twin and free_graph/
  free_automaton free tmp arrays -> those 4 rows are SKIP (reason: no pool, Vectors); `cmp_leaf_r` is the sort_r form of `cmp_leaf` (src/pl-bisim.jl:149,
  `cmp_leaf(ld, ctx, a, b)`): probably a marker-only row (the Julia sort! takes cmp_leaf; check line 304 of the C and the Julia number_leaves at :184).
  pl-main.c: __asan_default_options, force_malloc_dependency = C runtime build options (skip); main/claim_control_c/wmain = process entry (skip).
  os/pl-beos.c = BeOS dlopen (skip all 4). os/pl-locale.c: localeconv/my_wcsdup are libc wrappers (check src/os/pl-locale.jl first; brief says likely skip).
  pl-privitf.c allocList/unifyList, pl-termhash.c push_var/push_attvar, pl-string.c addUTF8Buffer/backSkipUTF8, pl-pro.c `$call_no_catch`/`$can_yield`:
  check src/pl-pro.jl, pl-termhash.jl, pl-string.jl (pl-privitf.jl does not exist: PL_get_char lives in pl-string.jl:471 with a pl-privitf.c marker).

## Gate step must run (nothing run here)
`tools/warm.sh fmt` (long signatures in the new pl-write.jl code; the manifest rows), `warm.sh check`, the new test file once written on all three term
types, test/test_type_discipline.jl, `warm.sh inventory` (pl-trie/pl-funct/pl-write/pl-zip/pl-glob counts; not hand-edited here), static analysis
(manifest rows all `false` = AllocCheck not required; guesses), test_trie_swipl.jl (extern_indirect_no_shift is on the unify path), test_lb2b_swipl.jl
(sort_expand), test_sys_swipl.pl (statistics keys), the existing write tests for pl-write.jl.
Rows most likely to fail first (unrun): put_quoted_codes (`text_code_at(txt, i)::Int` after PL_canonicalise_text_ex on a code LIST: if the text of
a list is not canonicalised by PL_get_text, check `PL_text_length`); `PL_get_char(ld, A2, false)` accepting a one-char atom as quote.

## Tests/mutants to write next (suggested; swipl values from the C, not from our output)
- test/core_lang/test_leftrows12_rows.jl (header form of test_ressymbol_rows.jl in lane 7: `include(joinpath(@__DIR__, "..", "term_under_test.jl"))`, `lk_term_type(...)`):
  extern_indirect_no_shift == extern_indirect on a table with 1.0, "s", big; functor_space: highest=1 -> (2<<0)*8+1*40 = 56 for an empty table is NOT
  possible (builtins), so test `functor_space(f) == (2 << MSB(f.highest))*8 + f.highest*40` and that it grows by 40 per new functor (and that it
  exceeds the previous value after lookupFunctorDef of a fresh name); statistics via qp_statistics(:functor_space) > 0; needs_quotes ('a' false,
  'A' true, 'a b' true, [] true (reserved: unquoted_atom false), '\$needs_quotes'(1) type_error(atom? PL_get_atom_ex)); put_quoted_codes: "a'b" with quote 0'\'
  -> `a\'b`, "\n" -> `\n`, character_escapes_unicode(true) vs false on a code above 0x7f, a non-text third argument -> error; Sseek_zip_entry == (-1, ESPIPE)
  (ESPIPE = 29, pl-stream.jl:1220); compareBagEntries: flag file_name_case_handling case sensitive: "B" < "a"; insensitive: "a" < "B", equal ignoring case = 0.
- tools/mutants/LEFTROWS12.py modelled on CLAPROC2U.py (dict id/file/old/new/targets): e.g. functor_space `* 8` -> `* 4`, `* 40` -> `* 8`,
  `2 << MSB` -> `1 << MSB`; extern_indirect_no_shift call dropped; needs_quotes `!unquoted_atom` -> `unquoted_atom`; put_quoted flag branch
  (`charescape_unicode == -1 &&` -> `charescape_unicode == 1 &&`), `rc && (rc = streamStatus` dropped, `>= 0` -> `> 0`; Sseek_zip_entry ESPIPE -> EINVAL;
  compareBagEntries `cmp(s1, s2)` -> `cmp(s2, s1)`, branch swap. TARGETS must include the new test file + test_trie_swipl.jl (indirect), test_lb2b_swipl.jl
  (sort_expand), test_sys_swipl*.jl / the statistics tests (functor_space), the write test files (git grep -l "write_term\|print_message" test for the
  quoting paths; put_quoted is not reached by existing tests). Check each `old` occurs ONCE in its file with a `python3 -I` script.

## Struct changes: NONE (no struct or field touched; daemon not restarted by this lane). No Julia run, no push. A daemon is free for the dispatcher (this lane started none).

## Questions
1. pl_current_functor: port unregistered (nondeterministic over functors.array, FRG_REDO with ForeignRedoInt)? Recommend: yes, a next piece, together with current_functor/2 test against swipl 10.1.20.
2. statistics(functor_space) now non-zero: accept (swipl's own answer is a size too)? Recommend: yes.
