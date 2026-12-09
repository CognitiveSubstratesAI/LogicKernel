# LEFTROWS13 state (lane leftrows13, wip/lane-leftrows13, base ec694e9b4, edit-only; nothing compiled, nothing run)

Pin 18168e62; upstream C = ~/dev-zone/swipl-devel (git rev-parse 18168e62 resolves there). Piece 1 hit the 150k cap after the pl-srcfile.c and
pl-qlf.c code. NOT DONE: the test file, the mutant script, the pl-index.c rows (all for new agents). Nothing was run.

## Done (committed)
- 4dd446839 ADDED pl-srcfile.c (src/pl-srcfile.jl, src/pl-incl.jl `SF_MAGIC_DESTROYING`, manifest rows "LEFTROWS13"):
  `putSourceFileArray!(gd, where, sf|nothing)`, `registerSourceFile!` (now searches from `no_hole_before` for a NULL slot, as upstream),
  `indexToSourceFile` (a slot whose record's magic != SF_MAGIC is NULL -> nothing), `freeList!(::Vector)`, `unallocSourceFile(sf)`,
  `freeSymbolSourceFile(sf)`, `cleanupSourceFileArray!(gd)`, `cleanupSourceFiles!(gd)` (frees every entry, empties the Dict and the vector,
  `files_no_hole_before = 1`), `clearSourceAdmin(gd, ld, name)` (calls system:'$clear_source_admin'/1 with PL_call_predicate; `halt_cleaning == CLN_DATA`
  returns true; startCritical/endCritical not ported), `destroySourceFile!(gd, sf)` (returns the name or nothing; a destroyed record stays in its slot
  with magic 0 = the NULL), `LOCKSRCFILE(sf)` (acquire, no mutex), `UNLOCKSRCFILE(sf)` (release, result dropped, returns nothing).
  `releaseSourceFile` is NOT changed and does not call destroySourceFile! (its TEMPORARY DIVERGES comment says why: pinned answers in
  test_source_file_swipl.jl; the wiring is the wip/d387 line's LB6 step).
- 4585ab9e8 ADDED pl-qlf.c (src/pl-qlf.jl before `PL_predicates_from_wic`, manifest rows "LEFTROWS13"): `zigzag_encode`, `qlfPutInt64`, `qlfPutInt32`,
  `qlfPutDouble` (little endian), `PL_qlf_put_int64/int32/double(x, s::IOSTREAM)::Bool` (= `Sferror(s) == 0`), `PL_qlf_put_atom(ld, a, s)` and
  `PL_qlf_get_atom(ld, s)` (only the fatalError branch: `ld.qlf_write_state` is always nothing, there is no read state; both are a Julia `error`),
  `qlfCleanup(ld)` (returns nothing: write_state always NULL), `mp_cpsign(hdrsize, mpsize)`, `mpz_hdr_size(hdrsize) -> (limpsize, wsize)` (8-byte limb and word).

## Skipped, with reasons
pl-srcfile.c: `$set_source_files`, `$unload_file`, `$clause_from_source`, `$flush_predicate`, `$flushed_predicate` and `unloadFile`, `endReconsult`,
`delete_old_predicates`, `delModuleSourceFile` ... are ALREADY PORTED on the wip/d387 line (src/pl-srcfile.jl there: `# PORT: pl-srcfile.c unload_file as
pl_unload_file1_va` etc., old marker form without the `$`, so the queue counts them LEFT); not on this base and not redone here (a second copy would
collide). `acquireSourceFile_d` / `releaseSourceFile_d` are the O_DEBUG variants (`acquireSourceFile`/`releaseSourceFile` are the ported bodies).
pl-qlf.c: `$close_wic`, `$open_wic`, `$map_id`, `$unmap_id`, `$qlf_open`, `$qlf_close`, `$qlf_load`, `$qlf_module`, `$qlf_sources`, `$qlf_versions`,
`$qlf_is_compatible`, `$file_hash` are refusal shells here (marker `qlf_close as pl_qlf_close0_va`, old form) and have real bodies on wip/d387 (pl-qlf.jl
1664-1846 there); `loadWicFd/loadWicFile/loadWicFromStream`, `freeXRSymbol`, `freeMapping` (PL_unregister_atom: no atom GC) have no base (XrTable,
wic_state exist only on d387). `PL_qlf_get_int64/int32/double` need `qlfGetInt64/qlfGetInt32/qlfGetDouble`, defined only on d387 (pl-qlf.jl 724, 749,
1163 there): the three wrappers are `(ok, value)` tuples as d387's `PL_qlf_get_uint32` (`v = qlfGetInt64(s); (Sferror(s) == 0, v)`): to add on that line.
pl-index.c: NOT started in this lane; the decisions of LEFTROWS3 (state.md "Row decisions, src/pl-index.c") and LEFTROWS9 (deleteClauseList!,
deleteClauseBucket!, delClauseFromIndex! done) stand: ci_* done, memory release rows skipped (GC), debug rows (checkClauseIndexSizes, checkClauseIndexes,
sizeofClauseIndexes, listIndexGenerations) skipped, ci_set_flag blocked (constants), deleteIndexesDefinition needs halt, `$candidate_indexes/3` and
`init_dict_keys` need a dict builder (`PL_put_dict` has no twin; src/pl-dict.jl `put_dict`). What is left for a new agent: read pl-index.c
`init_dict_keys` and `$candidate_indexes` against src/pl-dict.jl; if no dict put exists, record the skip and stop.

## Pieces 2 (LEFTROWS13b, Sonnet, edit-only, nothing run)
- 3190e2229 TEST test/core_lang/test_srcfile_qlf_leftrows13.jl (term-generic via rules_common.jl's `_R`; written NOT RUN): 15 testsets. srcfile: destroySourceFile!
  (name, table, NULL slot, no_hole_before, magic 0, lists emptied, second destroy = nothing, lowest hole wins), registerSourceFile! hole reuse (single, two holes,
  append, same name registers a new record), indexToSourceFile (0, past the end, destroyed, DESTROYING), unalloc/freeSymbol/freeList!, putSourceFileArray!,
  cleanupSourceFileArray!/cleanupSourceFiles!, LOCKSRCFILE/UNLOCKSRCFILE (+1/-1, release without reference raises), clearSourceAdmin (CLN_DATA true; a
  system:'$clear_source_admin'(Name) fact added with compileClause/assertDefinition! on `_RDB_unbooted()` answers true for its name and false for another;
  undefined: false, exception cleared). qlf: zigzag_encode, qlfPutInt64 (0 -> 80, -1 -> 81, 1 -> 82, 63 -> fe, -64 -> ff, 64 -> 00 81, 8191, 8192, Int64 max/min),
  qlfPutInt32 (incl. Int32 max/min, sign extension), qlfPutDouble (1.0 -> 00..f0 3f, -0.0, 2.0, -1.5, Inf, 0.1), PL_qlf_put_* (true + bytes), the fatalError texts
  of PL_qlf_put_atom/get_atom (`at index 0` and, after one Sgetc, `at index 1`), qlfCleanup, mp_cpsign, mpz_hdr_size. Expected values from the C at 18168e62.
  NOT written: a PL_qlf_put_* row on a stream WITH an error (what Sputc does to an input stream is unknown; the rows would be guesses).
- b7adae5dc TEST tools/mutants/LEFTROWS13.py: 61 mutants (chk2.py: no duplicate ids, every `old` once), 2 declared equivalent (destroySourceFile! NULL store,
  mpz_hdr_size wsize = limpsize). TARGETS: the new file only for the destroy group, clearSourceAdmin, LOCK/UNLOCK, cleanup, every qlf row (no caller in src/);
  registerSourceFile!/indexToSourceFile mutants (R1, R3, R4, R5, I1-I3, P2) also name the 9 other test files that register or look up files. Header lists the not-listed ones.
- pl-index.c leftovers: SKIPPED, nothing committed. `init_dict_keys` and `$candidate_indexes/3` (with `put_hints`, `put_args`) need `PL_put_dict` (pl-fli.c:4519:
  globalize the values, allocGlobal, dict_functor, linkValI, dict_order) which has NO twin in the tree (src/pl-dict.jl has put_dict = the cell-level merge of put_dict/3, not
  the fli builder) and `PL_put_bool` (0 hits in src/pl-fli.jl). Both are pl-fli.c rows with word-level stack work; `init_dict_keys` is only the key atoms for them.
  Port them together on a pl-fli.c piece (PL_put_dict, PL_put_bool) then `put_args`, `put_hints`, `$candidate_indexes/3` (unregistered; `hash_hints`, `candidate_indexes!` exist in
  src/pl-index.jl:98, :2309). `$set_candidate_indexes/2` has no `_va` port either (same file; get_procedure + PL_get_integer_ex exist): a smaller piece that can go first.

## What is NOT done
Only the gate (below) and the pl-index.c piece above.

## Gate step list (for the agent that gates)
`tools/warm.sh fmt` (aligned comments), `warm.sh inventory` (regenerate: docs/port_inventory.md was NOT edited), `warm.sh check`, the new test file x3 term types,
`test/test_type_discipline.jl`, `tools/pkgtest_way.sh <test file>`, JET row check of `PL_qlf_put_atom` (its `return true` is dead code: the field is typed Nothing),
the existing test/db/test_source_file_swipl.jl and every test that consults a file (registerSourceFile!/indexToSourceFile changed), term grep, mutants/LEFTROWS13.

## Rows most likely to fail first (UNRUN guesses)
1. `registerSourceFile!` loop: `gd.files_array[index].magic` for index in `no_hole_before:length` when no_hole_before == length+1 (no iteration): fine; a stale
   `files_no_hole_before` below a live prefix just scans live files (correct).
2. `clearSourceAdmin`: `lookupProcedure(mk_sym(T, Symbol("\$clear_source_admin")), 1, MODULE_system(gd))` creates an undefined procedure when the boot has none;
   `PL_call_predicate` on it then raises/fails (existence_error pending on `ld`): the test must clear the exception (PL_clear_exception) after the false row.
3. Manifest AllocCheck booleans are all `false` guesses; `LK.freeList!` has two rows (Vector{PR}, Vector{module_t{T}}).
4. The `# (pl-qlf.c:...)` line citations were fixed by grep; `mpz_hdr_size` uses 8-byte limbs.

## Struct changes
None (pl-incl.jl only gained a constant; pl-global.jl untouched: its header comment still says "no source file is destroyed").

## Questions for the dispatcher
1. Do pl-srcfile.c / pl-qlf.c rows ported on wip/d387 (old marker form `unload_file as pl_unload_file1_va`, no `$`) get re-marked there so the queue counts them? They are
   still LEFT in PORT_QUEUE.md; this lane did not touch them to avoid a second copy.
2. Should `releaseSourceFile` call `destroySourceFile!` + `clearSourceAdmin` (upstream's body)? Doing it here would change test_source_file_swipl.jl's pinned answers; recommend: on the d387 line.
3. Daemon: none used; no struct change. lanes.conf untouched.
