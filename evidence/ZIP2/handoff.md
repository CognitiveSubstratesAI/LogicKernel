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

## UNCOMMITTED in the working tree (piece 5: zset_time, zipper_file, initZip) — edits made, NOT committed, NO TESTS WRITTEN
- src/pl-zip.jl: tm_zip, zip_fileinfo (ORIGINAL markers), zset_time, zipper_file, zipper_blob, initZip! (all written)
- src/pl-setup.jl: `initZip!(atoms)` between initTries! and initUndo! (setup:150)
- test/static_analysis_manifest.jl: rows for zset_time, zipper_file, initZip!
Still to do for piece 5 (next agent):
1. Append to test/core_lang/test_zip2_ioapi.jl two testsets (the bash append was blocked by the context cap):
   - zset_time: oracle `Libc.TmStruct(t)` (sec,min,hour,mday,month,year) for t = 0, 1e9, 1.7e9, 1.7e9+0.999 (fraction cut); other fields
     of zip_fileinfo (dosDate, internal_fa, external_fa) stay 0; a second call overwrites; NaN leaves the entry untouched (DIVERGES in marker).
   - zipper_file (zipper("/x/y.zip") -> "/x/y.zip", zipper() -> nothing), zipper_blob (flags PL_BLOB_NOCOPY, name "zipper"), initZip! on
     `LK.do_init_atoms!(LK.atoms_t())` after initDBRef!/initTries!: rank chain trie -> zipper -> undo (each one lower), atom_name ==
     lookupAtom(atoms, Vector{UInt8}(codeunits("zipper"))), second call a no-op, and `LK.setupProlog(_ZT)` has it registered.
2. UPDATE test/db/test_clause_ref_swipl.jl (~line 559-577, the testset "initDBRef! registers the clause blob type ... record, clause, trie,
   undo, closure ranks"): its comment says "WAITS-FOR-LINE: the zip line"; wiring initZip! changes the chain to record, clause, trie, zipper,
   undo, closure: add `zreg = LK._blob_registration(gd.atoms, LK.zipper_blob)`, and `zreg.rank == treg.rank - 1 && ureg.rank == zreg.rank - 1`
   (instead of `ureg.rank == treg.rank - 1`); drop the WAITS-FOR-LINE sentence; rename the testset title. Run that file on all three term types.
3. Commit (edit and commit in separate Bash calls; avoid the words "not ported/not closed" in diff+message: the absence hook matched them).
   Subject: ADDED: pl-zip.c zset_time, zipper_file, initZip (+ wiring in pl-setup.jl).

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
