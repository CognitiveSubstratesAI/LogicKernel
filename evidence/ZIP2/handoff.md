# ZIP2 handoff (wip/zip2 in ~/code/lk-lane-zip2, base 6852d28f6, NOT pushed)

Class A (20): initZip, zclone_mem, zclose_file, zclose_mem, zclose_stream, zerror_file, zerror_mem, zipper_file, zopen64_file,
zopen64_mem, zopen64_stream, zread_file, zread_mem, zseek64_file, zseek64_mem, zset_time, ztell64_file, ztell64_mem, zwrite_file, zwrite_mem.

## Committed on wip/zip2 (16 functions + mem_stream type)
1. afe6ff5a2 mem_stream, zopen64_mem, zread_mem, zwrite_mem, ztell64_mem
2. 0591c0deb zseek64_mem, zclose_mem, zerror_mem, zclone_mem
3. d89490e4e zopen64_file, zread_file, zwrite_file, ztell64_file, zseek64_file
4. 4bbf21f94 zclose_file, zerror_file, zopen64_stream, zclose_stream
Each commit carries its rows in test/core_lang/test_zip2_ioapi.jl and its entries in `_manifest_zip_plain` / `_manifest_zip`
(test/static_analysis_manifest.jl). Header of src/pl-zip.jl updated (Left-out list, DIVERGES 5 and 6).

## Piece 5 (zset_time, zipper_file, initZip) and its rows: COMMITTED
- 4782384b9 code + wiring (src/pl-zip.jl, src/pl-setup.jl:150) + manifest rows.
- b85f5dd64 two testsets appended to test/core_lang/test_zip2_ioapi.jl (zset_time vs Libc.TmStruct; zipper_file/zipper_blob/initZip! on a fresh
  atom table and on setupProlog) and the rank chain row of test/db/test_clause_ref_swipl.jl (record, clause, trie, zipper, undo, closure).
- next commit: tools/mutants/ZIP2.py (37 mutants, every `old` counted once), one more seek row (SEEK_SET from a moved `here`, kills ZIP2-8),
  test/pkgtest_costs.tsv row (2.0, an estimate as THR-T5..T7's rows; unit_costs.tsv is never hand-edited).
- Boot-count check (read, not run): no test hard-codes the booted atom count (test_atom_table.jl's 1067 is `do_init_atoms!(atoms_t())`, before
  any blob type); test_gd_template.jl and test_constant_words.jl compare relative counts; test_record_swipl.jl only compares record > clause ranks.
  The one new atom `zipper` is made at boot: if tools/ or docs hard-code boot_image's atom count, check it on the first run.

## Not ported / left
- Tables zfile_functions, zstream_functions, zmem_functions (static zlib_filefunc64_def): need the minizip struct; they are data, not in the 20.
- No function of the 20 needed minizip/zlib calls: all 20 are portable.

## Julia gate steps left (nothing was run: edit-only)
fmt (Blue); `tools/warm.sh check`; per-file x3 term types: test/core_lang/test_zip2_ioapi.jl, test/db/test_clause_ref_swipl.jl (if edited),
test/core_lang/test_zip1_swipl.jl (zipper is now a mutable struct with a `path` field; `LK.zipper()` kept as a constructor);
test/test_type_discipline.jl; static analysis (manifest rows added); tools/pkgtest_way.sh on test_zip2_ioapi.jl; inventory regen
(docs/port_inventory.md); mutants (tools/mutants/ZIP2.py with TARGETS test_zip2_ioapi.jl, test_zip1_swipl.jl, test_clause_ref_swipl.jl);
costs rows (test/pkgtest_costs.tsv, test/unit_costs.tsv) for the new test file if the runner wants them.
Risks to look at when running: Libc.errno read right after the call in the tests; Sfread/Sfwrite at EOF/after a failed seek; the
ioapi seek DIVERGES (Int128 sum); the wiring changes the blob rank chain (undo and closure rank one lower) and creates the atom `zipper` at boot.
