# S13AT handoff (edit-only; branch wip/s13at over f4865325e): tests and mutants for the S13AS code. NOTHING WAS COMPILED OR RUN.

## Written (commits, oldest first)
1. 8f0b49486 TEST: the "refused" testset and `_zp_is` of test_zip1_swipl.jl are gone, its header names the ka rows and the round trips. test_leftrows16.jl: the testset
   "PL_set_resource_db_mem (pl-init.c:1687): the archive in memory becomes the resource database" with the helper `_l16_zip1()` (a one-entry archive): garbage and empty
   bytes -> false and `gd.resources_DB === nothing`; a good archive -> true, a `zipper` with ZIP_MEMORY, a reader, no writer; a tail after `size` is ignored; a cut
   archive (`size = length - 22`, the end record lost) -> false and the database is nothing again. LEFTROWS16.py I12/I13 re-pointed (I13 no longer "equivalent").
2. 5e2b7a189 TEST: rows ka0-ka11 appended to test_zip1_swipl.pl (answers queried in swipl 10.1.20 through the driver of the .jl: yes, same, yes, failed, failed, locked,
   distinct, info6, failed, moved, failed, yes); testset "'$rc_handle'/1 answers the zipper of the resource database (kernel rows ka)" (setup: `PL_set_resource_db_mem` over
   `_zp_memzip(["a.txt" => "AB"])`; afterwards the database zipper is ZIP_IDLE, owner 0, no lock, serial 1, `gd.resources_handle !== nothing`, `length(gd.zippers) == 10`)
   and testset "'$rc_handle'/1 stores the handle at the first successful unify only" (`pl_rc_handle1_va` called directly: no database, an atom, a variable twice).
3. da216ac8d TEST: Julia-level testsets at the end of test_zip1_swipl.jl: "zip_open_archive_mem opens a byte vector as a ZIP_MEMORY zipper" and "zip_open_archive writes an
   archive, SopenZIP writes entries and reads them back" (writer fields, two entries, a second open while one is open -> nothing + permission error, reader: mapping in
   `mapped_file`, `/proc/self/maps` names the file while mapped and no longer after `zip_close_archive`, read back "world!"/"hello", a name not found leaves ZIP_SCAN, case
   sensitive, RC_RDWR, a missing file, a garbage file with its mapping released, an unwritable writer path). Helpers: `_zp_readall`, `_zp_mapped`.
4. f55096adb TEST: first pass of tools/mutants/ZIP1*.py and LEFTROWS16.py (python3 -I, every `old` counted in its file): 10 rows with 0 occurrences, all in ZIP1.py (R1,
   J1-J9, dropped; ZIP1.py 235 -> 225 rows) and 5 with 2 (ZIP1F-19, -21, -23, ZIP1G-8, -20: longer `old`, now once). Second pass: all once.
5. 79033e374 TEST: tools/mutants/ZIP1I.py, 39 rows (all `old` once), one `equivalent=` (ZIP1I-15, the copy of a Vector{UInt8}); round trip adds `big.txt` (1000 bytes) and
   `_zp_cur_sizes` (0 < compressed < 100: kills the level-0 row ZIP1I-28); test_zip1.jl comments follow S13AS.
Final counts (python3 -I, last pass): ZIP1 225, ZIP1B 254, ZIP1C 205, ZIP1D 6, ZIP1E 9, ZIP1F 26, ZIP1G 30, ZIP1H 54, ZIP1I 39, ZIP1MAP 62, LEFTROWS16 20: every row once, 0 and >1 none;
py_compile clean.

## What the dispatcher must run (nothing below was run)
- `tools/warm.sh fmt`, then `tools/warm.sh check`.
- Per-file runs on all three term types: test_zip1_swipl.jl, test_leftrows16.jl, test_zip1.jl, test_zipb_blob.jl, test_firstboot_swipl.jl, test_gd_template.jl,
  test/test_type_discipline.jl. Then `tools/pkgtest_way.sh test/core_lang/test_zip1_swipl.jl` (one at a time).
- The mutants: ZIP1I.py and LEFTROWS16.py (I12, I13) via CI after the `mutants/` push; rows of ZIP1F/ZIP1G with the longer `old` (ZIP1F-19, 21, 23, ZIP1G-8, 20).
- First things to look at when a run is red (guesses, not measured): (a) the ka testset: the count `length(gd.zippers) == 10` (each clone and the database get a number at
  their first unify; a clone made by `zip_clone` is unified by the predicate); (b) the round trip: a second `SopenZIP` while an entry is open answers `nothing` only if
  zacquire raises (valid_transitions has no WRITE_ENTRY->WRITE_ENTRY nor READ_ENTRY->SCAN); (c) the unwritable path row assumes `zipOpen2_64` over `ZFileSource` answers
  `nothing` for a path in a directory that is not there; (d) `unzOpen2_64` on the 14-byte cut of the end record is not used: the cut rows cut all 22 bytes;
  (e) `Sgetcode` on the entry stream is read as bytes (ASCII payloads only); (f) `@test_throws AssertionError` needs asserts on (the default).
- Old swipl-side fact kept: `zip_close_/2` of a clone in swipl warns and falls into the debugger at the end of stdin: no row.

## Helper names for the static-analysis manifest
Src helpers: `_zip_mapped_bytes(::mapped_file)` (new in S13AS, still without a manifest row), signatures `zip_open_archive`, `zip_open_archive_mem`, `SopenZIP` (rows exist at
test/static_analysis_manifest.jl 6102-6104). Test-only helpers added (no manifest row needed unless the manifest lists test files): `_zp_readall`, `_zp_cur_sizes`,
`_zp_mapped` (test_zip1_swipl.jl), `_l16_zip1` (test_leftrows16.jl).

## NOT RUN
Julia, warm.sh, fmt, check, per-file runs, pkgtest_way, the mutants, JET/AllocCheck; the rows of the ka testset were checked against swipl only (the .pl loads there).
Not done: nothing of the brief is left. Open doubts of evidence/S13AS/handoff.md (the type of `Snew`, `unsafe_wrap`, `copy_global_data` and test/db/test_gd_template.jl) still need the first run.
