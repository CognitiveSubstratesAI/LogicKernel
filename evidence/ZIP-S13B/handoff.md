# ZIP-S13B handoff (edit-only; no Julia run, no push)

Branch wip/s13-zip, from abf9107ee (S13A tip). Picks with `git cherry-pick -x`, oldest first; a conflict was resolved by hand and
completed with `git commit --no-edit`.

## Picked (22 of zip1-r1's 35; step (1) of the S13A handoff, all pure additions)
cd0e57d9e (zlib ccall layer, Project.toml Zlib_jll, README, test_package.jl), 15ae1b675 529d8cd21 51b0e3b9d (ioapi.jl, unzip.jl part 1),
6ae1790ca a4646a6ae 94f52fb5a, b8db2ab3f 4426a6c28 6ed73df94, fd7d0155b d0c325b5a a5034e1bf (unzip.jl, test_minizip.jl, ZIP1 UZ rows),
ebeb341f4 85a2feca4 952c48a91 84e85c078 da3afc236 e8441c584 41bb9a3cf 5f76459e8 08a289bdd (zip.jl, test_minizip_zip.jl, ZIP1 ZW rows),
2cac9fe96 (duplicate ZFilefunc64_32 constructor removed). Then one fitting commit (subject "ZIP-S13B minizip/zlib layers: tree copies win ...").
Names now written (C names with markers): zlib4pl.c layer in src/pl-zlib.jl (no `# PORT:` line of pl-zip.c); ioapi.c call_zopen64,
call_zseek64, call_ztell64; unzip.c functions of unzOpen2_64 .. unzReadCurrentFile, unzGetOffset64, unzSetOffset64 (`# PORT: unzip.c ...`);
zip.c functions zipOpen2_64, zipOpenNewFileInZip4_64, zipWriteInFileInZip, zipCloseFileInZip(Raw64), zipClose and their local helpers
(`# PORT: zip.c ...`). Include lines (src/LogicKernel.jl 114-117): pl-zlib.jl, minizip/ioapi.jl, minizip/unzip.jl, minizip/zip.jl, after pl-load.jl
and before pl-ext.jl; pl-zip.jl (line 80) is included BEFORE them.

## Duplicates ruled against the tree (tree wins)
- ioapi.jl: the 17 `# PORT: pl-zip.c <zopen64_file .. zclone_mem>` lines are now plain comments ("its # PORT marker is on pl-zip.jl's <name>, the tree's
  copy"). The CODE stays: its `zio_*` methods (types ZFileSource/ZStreamSource/ZMemSource, ZMemStream) are what unzip.jl and zip.jl call; the tree's
  `zopen64_file` etc. take `opaque::Nothing` and `mem_stream`. Two realisations of the same C functions: the merge (below) collapses them.
- zip.jl: structs `tm_zip` and `zip_fileinfo` removed (pl-zip.jl:531, 543 have them, same fields). ioapi.jl: consts ZLIB_FILEFUNC_MODE_READ/WRITE/CREATE
  removed (pl-zip.jl:105-111). No manifest row named them.
- Held out of this piece, by design: 4c473fddd 5c4824060 1ff158e06 f4861c161 4bca2b22b e0281193a ce3adc6cb 42909ebf9 39ae70373 d2e599fe8 516c45d24
  2e4814480 (13 commits: pl-zip.jl rewrite, its tests and rows, pl-option.jl, pl-stream.jl Sflush, test_stream_swipl.jl:147).

## Wording
Ten comment lines of the picked zip.jl, five of unzip.jl, one of ioapi.jl and one of test_minizip_zip.jl (line 224) carried the phrases the brief bans for a
statement of what is missing: reworded to "no code yet (by design)" / "left out by design", in the code, the test and the mutant rows that quote them
(ZIP1C ZW-145 `old` and `new` stay equal to the file).

## Mutant lists (checked by script, no Julia: every `old` once in its file, `new != old`, ids unique over all lists; `mutate_ci.py plan` exit 0 for each)
- ZIP1.py had 711 rows (> MATRIX_MAX 256: plan refused): split into ZIP1.py (252: pl-zip.jl 77, ioapi 23, pl-zlib 2, unzip 150), ZIP1B.py (254: unzip 124,
  zip.jl 130), ZIP1C.py (205: zip.jl). Row text is unchanged except as listed here.
- TARGETS (D-0238): ioapi/unzip rows: test_minizip.jl + test_minizip_zip.jl (the writer tests read their archives with unzOpen2_64/unzReadCurrentFile);
  zip.jl rows: test_minizip_zip.jl (test_minizip.jl calls no zip* writer); pl-zlib rows: test_zlib_ccall.jl + both. ZLIB1.py TARGETS gained test_minizip.jl and
  test_minizip_zip.jl (unzip/zip call the zlib wrappers). ZIP1.py got a TZ constant.
- Nine rows were broken in the lane itself (old text twice, or none): ZW-29, 30 (init_linkedlist), 58 (Write_LocalFileHeader), 126, 136, 137, 138, 145
  (zipOpenNewFileInZip4_64) were extended with neighbouring lines of the intended occurrence; ZIP1-R1 (`$rc_handle`) matched nothing because the tree's ZIP1-MAP
  block sits between it and zip_open_archive: its `old` now is the whole function.
- Counts: ZIP1 252, ZIP1B 254, ZIP1C 205, ZLIB1 69 (targets 3 files), ZIP2 37, ZIPB 27, ZIP1MAP 29. All under 256.

## struct_fields_added
evidence/ZIP-S13B/struct_fields_added.txt (new types only; no existing struct altered; new dependency Zlib_jll).

## Plan for src/pl-zip.jl (step 2: NOT made; no edit to pl-zip.jl in this step)
Lane file wip/zip1-r1:src/pl-zip.jl is 947 lines, the tree's 829. By name (script, no Julia):
- In both: PL_predicates_from_zip, RC_* consts, SopenZIP, acquire_zipper, get_zipper, map_file, pl_* predicate wrappers (zip_open_stream3, zip_clone2, zip_close2,
  zip_lock1, zip_unlock1, zipper_open_new_file_in_zip4, zipper_goto2, zipper_open_current3, zip_file_info3, rc_handle1), unify_zipper, zip_open_archive,
  zip_open_archive_mem, zip_open_stream_options, zipopen3_options, zipper (struct), zipper_blob, zset_time.
- Lane only (take from the lane): ZIP_* state/flag consts, ZipEntry, Sfilter_read/write/close/control (entry streams), zown, zdisown, zlock, zunlock,
  valid_transitions, zacquire, zrelease, release_zipper, close_zipper, zget_time, zip_new_file_options, zip_register_blob, _zip_cstr, _zip_permission_error.
- Tree only (keep from the tree, or drop as below): Sseek_zip_entry (re-add: the lane's entry stream has its own seek? check Scontrol), save_zipper, load_zipper,
  write_zipper, initZip!, zipper_file, MapFileApi/MAPFILE_* and map_file/unmap_file/mapped_file (ZIP1-MAP), the mem_stream and z*_file/_stream/_mem callbacks.
Merge, in order:
 1. Base = the lane's file (real zipper: 11 fields symbol, writer, reader, input, path, input_type, state, flags, owner, lock_count, mapped_file).
 2. DROP from the tree (marker, manifest row, mutant row together): struct zipper (3 fields), zipper_blob const + initZip! + write_zipper/acquire_zipper/unify_zipper
    (lane has acquire_zipper, unify_zipper with blob_new!, zip_register_blob as initZip), zset_time/tm_zip/zip_fileinfo (lane's zset_time at 536 uses zip.jl's types; the
    tree's `tm_zip`/`zip_fileinfo` now live in pl-zip.jl for the already-picked zip.jl: keep ONE pair and delete the other line by line), zopen64_file .. zclone_mem
    (17 names) and mem_stream: their `# PORT:` markers move to the ioapi.jl `zio_*` code (restore the 17 markers there at that moment, and drop the tree's callbacks), zipper_file
    (lane has `z.path`), save_zipper/load_zipper only if the lane drops them (the lane's header says they are no hook: no qlf; then the tree's `_manifest_zip_plain` rows go).
    initZip! in src/pl-setup.jl:731 becomes `zip_register_blob(atoms)` (the lane's name) or keep the name `initZip!` as a one-line alias.
 3. KEEP from the tree on top of the lane's file: ZIP1-MAP block (map_file with MapFileApi, unmap_file, mapped_file, MAP_FAILED) and DROP the lane's `map_file(file)::Vector{UInt8}`
    (STACKPLAN: the read(file) map_file is dropped). The lane's `mapped_file::Vector{UInt8}` field then becomes `Union{Nothing, mapped_file}`; its readers
    (zip_open_archive) change with it: this needs a Julia run.
 4. The `serial` tests: test_zipb_blob.jl (26 `zipper(` uses, `z.serial` at lines 26, 30, 66, 83, 96) and test_zip2_ioapi.jl (4) build `zipper(path)` and read `serial`/`refs`.
    Two ways: (a) rewrite them onto the lane's blob (z.symbol, blob_new!, no registry, `zipper()` zeroed constructor): the ZIPB mutants (27) and ZIP2 (37) rows are then re-quoted
    against the new text; (b) keep `serial::Int` as a 12th field and the `refs` registry beside the lane's blob (tests untouched, a divergence kept). Recommended: (a); the registry
    exists only because the tree had no blob table entry for a zipper, which the lane supplies.
 5. Then the S02/S03/S05/S09/S11 hunks (pl-option.jl OPT_STRING/OPT_DOUBLE from 4bca2b22b, pl-stream.jl Sflush d2e599fe8, test_stream_swipl.jl:147 2e4814480).
    test_clause_ref_swipl.jl (rank chain row for the zipper, b85f5dd64) follows the blob registration.
 6. TARGETS after the merge (D-0238): every ZIP1/ZIP1B/ZIP1C row on pl-zip.jl and the minizip files gains test_zip1_swipl.jl, test_zip1.jl and test_zip1_zipper.pl's driver;
    the lane's own ZP-* / ZIP1-6 rows (commits 1ff158e06, 42909ebf9) come with the held commits.
Not made as an edit because: step 3-4 move a struct used by 7 test files and by pl-setup.jl, and nothing can be loaded to check it in this step.

## Gate owes (nothing was run: no Julia, no daemon, no push)
fmt (JuliaFormatter Blue on the picked files and tools); `tools/warm.sh check`; per-file runs on all three term types of test_zlib_ccall.jl, test_minizip.jl,
test_minizip_zip.jl, test_zip1_swipl.jl, test_zip2_ioapi.jl, test_zipb_blob.jl, test_zip1.jl; test/test_type_discipline.jl; `tools/pkgtest_way.sh <file>` one at a time for
those changed files (Zlib_jll is a new [deps] entry: the Pkg.test-way run is the one that sees it); regenerate docs/port_inventory.md, docs/r2_owners.tsv, test/pkgtest_costs.tsv
(test_zlib_ccall/test_minizip/test_minizip_zip rows are missing), test/unit_costs.tsv, the code graph and the architecture.md R2 block; tree-filter scan; boot pin (initZip! at
src/pl-setup.jl:731 was already added in S13A; a new blob rank chain is owed only with the merge). `check` includes the loadable test of the four new `include` lines: the includes
come after pl-zip.jl and use `tm_zip`/`zip_fileinfo`/`ZLIB_FILEFUNC_MODE_*` from it (a load error there is the first place to look). The manifest `_manifest_minizip_for` rows
(ZStreamSource over `PL_local_data{T}`) are unrun on all three term types.
