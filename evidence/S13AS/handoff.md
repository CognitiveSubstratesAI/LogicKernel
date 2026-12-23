# S13AS handoff (edit-only; branch wip/s13as over 7e9a1334e; stopped at the context cap: the tests and mutants are NOT written)

## Ported (src, committed)
- ada8936bc ADDED: `zip_open_archive_mem` (pl-zip.c 1385-1412: `unzOpen2_64` over a `ZMemStream`, flag ZIP_CLOSE_STREAM_ON_CLOSE, input type ZIP_MEMORY, path
  nothing), `zip_open_archive` (1328-1383: RC_RDONLY maps the file with `map_file` and opens the bytes with the mem function, keeps `mapped_file` and `path`; a failed
  open unmaps; any other flags open a zip writer over the file with `zipOpen2_64(file, 0, nothing, ZFileSource())`, input type ZIP_FILE), `_zip_mapped_bytes`
  (new, ORIGINAL: `unsafe_wrap(Vector{UInt8}, mf.start, n)`, no copy), `close_zipper` now calls `unmap_file` (header DIVERGES 1b text edited), `'$rc_handle'/1`
  (`pl_rc_handle1_va`, pl-zip.c 1179-1195: both branches; `PL_register_atom` omitted, header 3 and 30), `PL_set_resource_db_mem` (src/pl-init.jl: sets
  `gd.resources_DB`, nothing again when the open fails). State: two fields appended after `zippers` in `PL_global_data` (src/pl-global.jl): `resources_DB::Union{Nothing, AbstractZipper}`,
  `resources_handle::Union{Nothing, T}`; src/pl-setup.jl passes `nothing, nothing`. THIS IS A STRUCT EDIT: the warm daemon restarts by itself.
- a26dd532f ADDED: `SopenZIP` (pl-zip.c 1423-1465): reader: zacquire SCAN "goto", `unzLocateFile`, zacquire READ_ENTRY "open_current", `unzOpenCurrentFile`, flag
  ZIP_RELEASE_ON_CLOSE, `Snew(ZipEntry(z), SIO_INPUT, Sfilterfunctions)`; writer: zacquire WRITE_ENTRY "new_file", `zset_time`, `zipOpenNewFileInZip4_64` (deflated, level 6,
  zip64 off), output entry stream. Returns `nothing` (NULL) on failure; a zacquire permission error stays pending.
- UNCOMMITTED in the working tree when stopped (committed with this handoff): src/pl-zip.jl comment line numbers fixed to the pin (zip_open_archive 1328-1383, mem 1385-1412,
  SopenZIP 1423-1465, rc_handle 1179-1195).
- No NotPortedError is left in src/pl-zip.jl (grep: none). The header's DIVERGES 3, 29, 30, 1b, 34 and item 1 were edited.

## What is STILL OWED (the next agent; nothing below exists yet)
1. TESTS broken or stale by the src edit (fix them first):
   - test/core_lang/test_zip1_swipl.jl ~675-692: testset "zip_open_archive, zip_open_archive_mem and SopenZIP are refused" must go (the three now succeed or answer nothing);
     `_zp_is` is then unused (delete it, ~line 200); header comment (lines 6-8) still says the refusal; the testset at ~191 ("'$rc_handle'/1 fails") stays TRUE (no DB at boot).
   - test/core_lang/test_leftrows16.jl 197-203: the three `@test_throws LK.NotPortedError LK.PL_set_resource_db_mem(...)` lines are now false: `PL_set_resource_db_mem(ld, UInt8[1,2,3], 3) == false`
     and `gd.resources_DB === nothing`; with `_zp_memzip` bytes it is true and `gd.resources_DB` is a zipper with input_type ZIP_MEMORY. Its mutant rows tools/mutants/LEFTROWS16.py I12/I13 (line ~90):
     the `old` text `db = zip_open_archive_mem(ld, view(data, 1:size), RC_RDONLY)` no longer occurs (now `gd.resources_DB = zip_open_archive_mem(ld, view(data, 1:size), RC_RDONLY)`): re-point
     both rows (python3 -I count, exactly once).
2. KERNEL ROWS ka0-ka11 (append to test/core_lang/test_zip1_swipl.pl; the append was BLOCKED by the cap, nothing was written). Rows (each queried in swipl 10.1.20, fresh process per row, expected answer after `->`):
   ka0 `'$rc_handle'(H), (blob(H,zipper)->R=yes;R=no)` -> yes; ka1 two calls, `H1==H2` -> same; ka2 `zip_clone(H,C)`, `C \== H, blob(C,zipper)` -> yes;
   ka3 `err('$rc_handle'(foo),R)` -> failed; ka4 `err('$rc_handle'(1),R)` -> failed; ka5 `zip_lock(H), zip_unlock(H), R=locked` -> locked;
   ka6 two clones differ -> distinct; ka7 clone, `zipper_goto(C,first)`, `zip_file_info_(C,_,I)`, `I=info(_,_,_,_,_,_)` -> info6; ka8 clone, `err(zipper_goto(C,file('no/such/entry')),R)` -> failed;
   ka9 clone, `zipper_goto(C,first)` twice -> moved; ka10 clone, first, `err(zipper_goto(C,next),R)` -> failed (the boot archive has ONE entry, `$prolog/state.qlf`; so the kernel archive must have ONE entry too);
   ka11 clone of a clone, `blob(D,zipper), D \== C` -> yes. All state-changing rows use a clone (the database zipper stays idle). Rows to AVOID (swipl): `zip_close_(Clone, c)` on a clone
   prints a warning and enters the debugger on EOF; `zipper_goto(H,first)` twice then `next` on the database itself leaves it in ZIP_SCAN for later rows.
   The .jl testset: `kernel_run(_TL, _ZP_PL, names, (gd, ld) -> @test LK.PL_set_resource_db_mem(ld, bytes, length(bytes)))` with `bytes = _zp_memzip(["a.txt" => "AB"])` (defined at ~line 301);
   expected `_row("kaN", _a(answer))`: yes, same, yes, failed, failed, locked, distinct, info6, failed, moved, failed, yes. Do NOT read a stored entry back from `_zp_memzip` bytes: its crc field is 0
   (a full read plus close answers a crc error); use archives written by the kernel's own writer for any read-back.
3. .jl-ONLY testsets (the plan, not written): (a) `zip_open_archive_mem`: fields (reader, writer nothing, input `ZMemStream`, ZIP_MEMORY, flags == ZIP_CLOSE_STREAM_ON_CLOSE, path nothing, mapped_file nothing,
   state ZIP_IDLE); `UInt8[1,2,3]` and `UInt8[]` -> nothing; flags 0 -> `AssertionError`; (b) writer round trip: `z = zip_open_archive(ld, tmp, 0)` (writer, ZIP_FILE, path == tmp, input nothing), `SopenZIP(ld, z, "x.txt", RC_WRONLY)`
   (state ZIP_WRITE_ENTRY, flag RELEASE set), `LK.Sfputs(Vector{UInt8}("hello"), s)`, `LK.Sclose(s) == 0` (state back to ZIP_IDLE), a second entry "y/z.txt", `zip_close_archive(z) == 0`;
   (c) read: `r = zip_open_archive(ld, tmp, RC_RDONLY)` (ZIP_MEMORY, mapped_file !== nothing, path == tmp, reader), `SopenZIP(ld, r, "y/z.txt", RC_RDONLY)` read with a `Sgetcode` loop -> "world!"
   (state ZIP_READ_ENTRY while open), close -> ZIP_IDLE; a second SopenZIP while an entry is open -> nothing with `PL_exception(ld, 0) != 0` (clear it); a missing name -> nothing and state ZIP_SCAN;
   `RC_RDWR` takes the mapping branch; /proc/self/maps names the file while mapped and no longer after `zip_close_archive(r)` (guard `isfile("/proc/self/maps")`); `read(tmp)` bytes through
   `zip_open_archive_mem` read back "hello"; a missing file, a garbage file (mapping released) and an unwritable writer path -> nothing; (d) `PL_set_resource_db_mem` good/garbage/truncated
   (the DB is reset to nothing by a failed call after a good one), `pl_rc_handle1_va` FFALSE with no DB, FTRUE with one, same atom twice (`gd.resources_handle`).
4. MUTANTS tools/mutants/ZIP1I.py (format of ZIP1H.py; TARGETS: test_zip1_swipl.jl, test_zip1.jl, test_zipb_blob.jl, test_firstboot_swipl.jl, test_leftrows16.jl, D-0238): rows for `RC_RDONLY` test inverted,
   map_file branch, `r.mapped_file = mf` dropped, `unmap_file(mf)` on failure dropped, `r.path = file` dropped, writer input_type, ZIP_CLOSE_STREAM_ON_CLOSE dropped, ZIP_MEMORY -> ZIP_FILE, `@assert` dropped,
   `reader === nothing && return nothing` dropped, close_zipper `unmap_file(mf)` dropped, SopenZIP: ZIP_SCAN/ZIP_READ_ENTRY/ZIP_WRITE_ENTRY swapped, `unzLocateFile` case flag, the level 6, ZIP_RELEASE_ON_CLOSE dropped (both branches),
   SIO_INPUT/SIO_OUTPUT swapped, `rc == 0` inverted, rc_handle branches (`h === nothing`, `db !== nothing`, handle not stored, `PL_unify_atom` replaced), PL_set_resource_db_mem field not assigned.
   Each `old` EXACTLY ONCE (python3 -I). Then the python3 -I pass over every row of every tools/mutants/ZIP1*.py first and last: rows whose `old` was the three refusal bodies are in ZIP1.py
   (ZIP1-G-/ZIP1-U- rows for zip_open_archive, zip_open_archive_mem, SopenZIP; grep `NotPortedError` and the names), ZIP1G.py, ZIP1D-F: drop the 0-occurrence rows, fix the >1 ones, state counts in the commit message.
5. Existing tests that mention the refusals: test/core_lang/test_zip1.jl 16 and 215 (comments), test/core_lang/test_firstboot_swipl.jl 169-172 (the comment says '$rc_handle'/1 FAILS: still true).

## Helpers for static-analysis manifest rows (owed)
`_zip_mapped_bytes(::mapped_file)` (new, ORIGINAL). Signatures changed: `zip_open_archive(LD, String, Int)` and `zip_open_archive_mem(LD, Vector{UInt8}, Int)` now return `Union{Nothing, zipper{LD}}`; `SopenZIP(LD, zipper, String, Int)` returns
`Union{Nothing, IOSTREAM}` (their rows exist at test/static_analysis_manifest.jl 6102-6104; they allocate, check the flag). `pl_rc_handle1_va` row exists.

## Doubts
- `Snew(ZipEntry(z), UInt32(SIO_INPUT), Sfilterfunctions)` returns possibly a type wider than `Union{Nothing, IOSTREAM}`: first run owed.
- `unsafe_wrap(Vector{UInt8}, ptr, n)` with a `Ptr{UInt8}` start: first run owed; `ZMemStream(data)` keeps the vector (no copy), so a clone made before `zip_close_archive` reads unmapped memory after it (as upstream).
- `gd.resources_handle::Union{Nothing, T}` is deep-copied by `copy_global_data` (policy :deep, nothing in the template): check test/db/test_gd_template.jl (it lists fields?).
- PL_set_resource_db_mem copies a non-`Vector{UInt8}` argument (`view(...)` is a SubArray): a divergence for a memory region, noted in the comment.
- swipl warns and falls into the debugger (EOF on stdin) when `zip_close_` runs on a clone: no row.

## NOT RUN
Julia, warm.sh, fmt, check, per-file runs (all three term types: test_zip1_swipl.jl, test_zip1.jl, test_zipb_blob.jl, test_firstboot_swipl.jl, test_leftrows16.jl, test_gd_template.jl, test/test_type_discipline.jl),
tools/pkgtest_way.sh on test_zip1_swipl.jl, the mutants, JET/AllocCheck. Nothing was compiled: every line of src written this step is untested.
