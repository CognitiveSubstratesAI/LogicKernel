# ZIP-S13A handoff (edit-only; no Julia run, no push)

Branch wip/s13-zip, from origin/main 202366c80. Picks with `git cherry-pick -x`, oldest first.

## Taken
- zipb / zip2 (shared first 6 commits, then zipb's blob pieces, then zip2's mutants): all 11 picked, no conflict.
  afe6ff5a2 0591c0deb d89490e4e 4bbf21f94 4782384b9 b85f5dd64 033fd4b83 58122a18a 1441a8fd1 1893cb09d.
  Names: zopen64_file zread_file zwrite_file ztell64_file zseek64_file zclose_file zerror_file zopen64_stream zclose_stream
  mem_stream zopen64_mem zread_mem zwrite_mem ztell64_mem zseek64_mem zclose_mem zerror_mem zclone_mem zset_time
  zipper_file zipper_blob initZip (as initZip!) write_zipper acquire_zipper save_zipper load_zipper unify_zipper.
  Mutant files: tools/mutants/ZIP2.py (37), tools/mutants/ZIPB.py (27).
- zip1-map (wip/zip1-map): all 4 picked (5e8539451 dcf311847 7b0f82a46 bcc5e0ac2). Names: mapped_file, MAP_FAILED,
  map_file, unmap_file. Mutants: tools/mutants/ZIP1MAP.py (29). STACKPLAN: wip/zip1's read(file) map_file dropped, as ordered.
  Conflicts (src/pl-zip.jl header comment + DIVERGES list, the list of names in test/static_analysis_manifest.jl,
  one comment-line hunk) resolved by keeping both sides; the map block's DIVERGES item is numbered 7 (main's header has 1-6).

## Owed: zip1-r1 (all 35 commits)
zip1-r1 is a second, complete design of the same file: its `zipper` struct carries the minizip reader and writer
(zip64_internal, unz64_s, ZMemStream) and 25 of its 35 commits are the minizip and zlib layers (src/minizip/{ioapi,unzip,zip}.jl,
src/pl-zlib.jl; names of ioapi.c/unzip.c/zip.c and zlib4pl.c, not pl-zip.c). Its pl-zip.jl (4c473fdd, 4bca2b22) rewrites the
whole file and is loadable only with those layers; its `zipper` has 11 fields where ZIPB's has 3 (path, symbol, serial) and ZIPB's
tests (test_zipb_blob.jl, test_zip2_ioapi.jl) construct `zipper(path)` and read `serial`. The two designs also both define
zset_time, zipper_file, zipper_blob, initZip, write_zipper, acquire_zipper, unify_zipper, get_zipper. A cherry-pick of the pl-zip.c
commits without the minizip layers cannot load, and a blind whole-file merge cannot be checked in an edit-only step, so none of the
35 was picked and no mid-pick tree was left. Names only in zip1-r1 (the 8+ not yet in the tree): zown, zdisown, zlock, zunlock,
valid_transitions, zacquire, zrelease, close_zipper, release_zipper, zip_close_archive, zget_time, the entry streams
(Sread_zip_entry, Swrite_zip_entry, Sclose_zip_entry, Scontrol_zip_entry, Szipfunctions), zip_new_file_options.
Also in zip1-r1 and shared with other stacks: src/os/pl-option.jl (OPT_STRING, OPT_DOUBLE: 4bca2b22) and src/os/pl-stream.jl
(Sflush writing a Julia IO's buffer: d2e599fe), test/files/test_stream_swipl.jl:147 (2e448148).
Recommended next piece (ZIP-S13B), in order: (1) pick the three minizip/zlib commit groups of zip1-r1 as pure additions
(cd0e57d9 .. 08a289bd and 2cac9fe9; ioapi.jl, unzip.jl, zip.jl, pl-zlib.jl, test_minizip*.jl, ZLIB1.py, ZIP1.py ZW-/UZ- rows);
(2) then pl-zip.jl: take zip1-r1's file as the base (closer to C: real zipper), and re-add from the ZIPB tree only the names zip1-r1
lacks (the file/stream/memory callbacks and mem_stream, save_zipper, load_zipper, Sseek_zip_entry as it stands), deleting ZIPB's
duplicates (struct zipper, zipper_blob, unify_zipper, initZip, write_zipper, acquire_zipper, zset_time, zipper_file) with their
markers and manifest rows, re-quoting the ZIP2/ZIPB mutant rows and moving ZIPB's `serial` tests onto zip1-r1's registry-free
blob (or keeping `serial` as an added field); (3) the S02/S03/S05/S09/S11 hunks last. This needs a Julia run: it is not an
edit-only piece.

## Generated files
No pick touched a generated file except test/pkgtest_costs.tsv (one row from 1893cb09d for test_zip2_ioapi.jl, added cleanly:
kept; regenerate it with the rest). docs/port_inventory.md, docs/r2_owners.tsv, test/unit_costs.tsv, code graph and the
architecture.md R2 block are not touched; the r2_owners / architecture.md edits of zip1-r1 (4c473fdd, 4bca2b22) are owed with it.

## Duplicates ruled
None among the taken lanes: one marker per C name (50 `# PORT: pl-zip.c` lines, no repeat after dropping ` as ...`).
Against main: 19 names already there stay as main has them; ZIP1-MAP's map_file replaces nothing (main had none).

## Files touched in shared areas
src/pl-setup.jl: one line (`initZip!(atoms)` in the boot sequence, from 4782384b9). No edit to src/os/pl-option.jl or src/os/pl-stream.jl.
src/pl-zip.jl: header comment (ZIP2, ZIPB and ZIP1-MAP paragraphs), DIVERGES 5-7, the new blocks; test/static_analysis_manifest.jl:
`_manifest_zip_plain` (one list, ZIP2, ZIPB and ZIP1-MAP rows). test/db/test_clause_ref_swipl.jl: the booted rank chain row for the
zipper (b85f5dd64).

## struct_fields_added
`zipper` (was an empty struct; now path, symbol, serial: alters the layout, restarts the warm daemon), new types: mem_stream,
tm_zip, zip_fileinfo, mapped_file, MapFileApi. Boot: initZip! registers the zipper blob type (the booted rank chain has the zipper
between trie and undo).

## Checks (read-only, no Julia)
- block balance of src/pl-zip.jl by token count: 62 openers, 62 `end`; main 18/18. src/pl-setup.jl: same count as main.
- mutate_ci.py plan exit 0: ZIP2 count 37, ZIPB 27, ZIP1MAP 29. TARGETS: ZIP2 test_zip2_ioapi, test_zip1_swipl, test_clause_ref_swipl;
  ZIPB test_zipb_blob, test_zip1_swipl, test_zip2_ioapi; ZIP1MAP test_zip1. Not re-checked against D-0238 for this tree: test_zip1_swipl.jl
  (main's) also exercises get_zipper and the refusals, ZIP1MAP's TARGETS lists test_zip1.jl only (the functions are called nowhere else).
- Not run: fmt, check, per-file runs on three term types, Pkg.test way, gate. Open before any push.
