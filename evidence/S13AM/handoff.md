# S13AM handoff: S13Y piece 4c, `zipper_open_new_file_in_zip/4` (pl-zip.c 889-945)

State: edit-only, NOTHING RUN (no Julia, no warm.sh, no fmt, no check, no pkgtest_way). Branch wip/s13am over wip/s13al 4c673423d.
The agent hit the context cap (150k) before finishing: PIECE 1 is committed, PIECE 2 (tests) is in the WORKING TREE UNCOMMITTED, and the rest is open.

## Piece 1 (COMMITTED 2ad35c6fe): the code
- src/pl-zip.jl `pl_zipper_open_new_file_in_zip4_va` replaces the refusal: the C body in its order. `ftime = floor(time())`; `PL_scan_options` over the new
  const `zip_new_file_options` (extra, comment OPT_STRING; time OPT_DOUBLE; method OPT_ATOM; level OPT_INT; zip64 OPT_BOOL); level 1-9 else
  `domain_error(zip_level, L)`; method `deflated` (Z_DEFLATED) or `store` (0) else `domain_error(zip_method, M)`; `get_zipper(A1)`; the name by
  `PL_cvt_i_string` (= `PL_get_chars` CVT_ATOM|CVT_STRING|CVT_EXCEPTION|REP_UTF8); `zacquire(z, ZIP_WRITE_ENTRY, "new_file")`; `zset_time`;
  `zipOpenNewFileInZip4_64(z.writer, name, zipfi, extra, extralen, nothing, 0, comment, imethod, level, 0, -MAX_WBITS, DEF_MEM_LEVEL, Z_DEFAULT_STRATEGY,
  nothing, 0, 0, 0, zip64)` (VERSIONMADEBY = 0); on rc == 0: `Snew(ZipEntry(z), SIO_OUTPUT, Sfilterfunctions)`, `z.flags |= ZIP_RELEASE_ON_CLOSE`,
  `PL_unify_stream(A3, s)`; else false (the zipper stays in ZIP_WRITE_ENTRY, as upstream).
- src/os/pl-option.jl `get_optval`: new `OPT_STRING` branch (`PL_get_text` with CVT_ALL|CVT_EXCEPTION, `PL_mb_text` REP_UTF8, returns the bytes as a
  `Vector{UInt8}`); the value union is `Union{Nothing, Bool, Int, Float64, Vector{UInt8}, T}` in the three places; header note.
- Header of pl-zip.jl: DIVERGES 2 retired (text says so), line 24 and an S13AM note edited.
- NEW HELPERS for the dispatcher's static-analysis rows (I added none): `zip_new_file_options` (a const tuple, no row), `_zip_cstr(b::Vector{UInt8})` (bytes
  up to the first NUL, strlen), `pl_zipper_open_new_file_in_zip4_va` (already in `_manifest_zip`, test/static_analysis_manifest.jl:6110; its body now calls
  `ZipEntry(z)` on a `zipper` that is not concrete: a dynamic dispatch a JET row may report) and the edited `get_optval` (a row exists; the union is wider).

## Piece 2 (UNCOMMITTED, in the working tree of /home/shivaji1012/code/lk-lane-rg1): tests. Commit with `TEST:` prefix after a read-through
- test/core_lang/test_zip1_swipl.pl: kr3-kr6 (the refusal rows) removed; rows ke0-ke25 added (ke0-ke15 error answers, ke16-ke22 byte counts, ke19 stream
  properties, ke24 leaves an entry open, ke25 reads the local and central headers back from a file). EXPECTED VALUES ARE swipl 10.1.20's (queried with
  the same goals, one by one): ke0 type_error(zipper,foo); ke1 instantiation_error; ke2 domain_error(zip_level,0); ke3 domain_error(zip_method,bar);
  ke4 domain_error(zip_level,10); ke5 type_error(integer,x); ke6 type_error(float,x); ke7 type_error(bool,maybe); ke8 type_error(string,f(x)); ke9
  instantiation_error; ke10 type_error(list,notalist); ke11 type_error(atom,1); ke12 type_error(string,f(x)); ke13 instantiation_error; ke14
  permission_error(new_file,zipper,blob(zipper)); ke15 permission_error(close,zipper,blob(zipper)); ke16 110; ke17 197; ke18 114; ke19 r(stream,write,binary);
  ke20 117; ke21 136; ke22 198; ke23 true; ke25 r(l(0,0,2,5,0,0,0), l(8,2,6,5,3,0,5), l(8,6,3,5,20,0,3), differ).
- test/core_lang/test_zip1_swipl.jl: the old "zipper_open_new_file_in_zip/4 is refused" testset replaced by three: "opens an entry stream (kernel-only rows
  ke)" (names ke0-ke25, the whole expected list), "an open entry holds the zipper in ZIP_WRITE_ENTRY with ZIP_RELEASE_ON_CLOSE; closing it releases it"
  (reads `gd.zippers[1]` after ke24, ke16, ke13) and "zip_new_file_options and _zip_cstr". The registration-table testset still lists the predicate (arity 4).
  UNVERIFIED: the kernel's byte counts (its deflate vs zlib), ke19's properties, ke25 (needs tmp_file, read_stream_to_codes, delete_file in the kernel's
  boot library), the type_error(string, ...) of the OPT_STRING branch (the kernel's PL_get_text with CVT_LIST|CVT_STRING). Read these first on a failure.
  In the second testset, after ke16 the zipper is in ZIP_CLOSE and path nothing; if the entry close does not reach `zrelease` the expectation is wrong.

## Still to do (the next agent; ZIP1.py edit was blocked by the cap, NOT applied)
1. tools/mutants/ZIP1.py: delete the three rows `ZIP1-N1`, `ZIP1-N2`, `ZIP1-N3` (their `old` text, "a zip entry writer", no longer exists); change the label of
   `ZIP1-T-new_file` to say KILL ke0-ke25; header line "kz0-kz6 and kr3-kr6" to "ke0-ke25".
2. NEW tools/mutants/ZIP1F.py in the style of ZIP1E.py. TARGETS = test_zip1_swipl.jl, test_zip1.jl, test_zipb_blob.jl, test_firstboot_swipl.jl (the entry call is on
   the `-c` path). Rows planned (each `old` occurs once in src/pl-zip.jl; count them): `level < 1` to `level < 0` (ke2); `level > 9` to `level > 10` (ke4); text
   "zip_level" to "zip_levels" (ke2, ke4); the deflated branch `        imethod = Z_DEFLATED\n` to `Cint(0)` (ke18, ke25 flags); the store branch
   `        imethod = Cint(0)\n    else\n        ex` to Z_DEFLATED (ke16, ke17, ke25); default level `: 6\n` to `: 0` (ke14, ke19: domain error); default method `:deflated)`
   in `mk_sym(T, :deflated)` to `:store` (ke18, ke22); default zip64 `(vals[6]::Bool) : false` to `: true` (ke16); `Cint(zip64 ? 1 : 0)` to `Cint(0)` (ke21, ke25);
   `vals[3] isa Float64 && (ftime = vals[3]::Float64)` removed (ke25: the DOS times of entries a and b would be the same: `same` not `differ`); extra passed as
   nothing (ke25 local extra length 3 and 20); comment passed as nothing (ke25 central comment length 5 and 3); `zacquire(... "new_file")` text edited (ke14); the
   acquire result ignored `ok || return FFALSE` after the acquire (ke14: second entry goes on); `z.flags |= ZIP_RELEASE_ON_CLOSE` removed (second testset); `rc == 0` to
   `rc != 0` (ke16...); `-MAX_WBITS` to `MAX_WBITS` (zlib header bytes: ke18 size 114 differs); `Sfilterfunctions` stream flags `SIO_OUTPUT` to `SIO_INPUT` (ke19);
   `_zip_cstr`: `findfirst(iszero, b)` to `findfirst(!iszero, b)` (the _zip_cstr testset); pl-option.jl OPT_STRING branch: `CVT_ALL` to `CVT_ATOM` (ke20/ke21 numbers
   as comment: a number is refused), `PL_mb_text` dropped (equivalent for UTF-8 text? check), TARGETS test_zip1_swipl.jl + test_firstboot_swipl.jl for the option file.
   BLIND (record as such): the `zip64` retry of minizip beyond the flag, `time` zone conversion (only differ/same is pinned).
3. test/core_lang/test_firstboot_swipl.jl: the `-c (no files)` pin (lines ~167-179: testset name "...zipper_open_new_file_in_zip...", `@test occursin("zip entry writer", err.what)`)
   is now STALE: the zipper entry is opened. READ the path in qsave.pl 178-186, 405-407 (`save_options` writes '$prolog/options.txt' through the entry stream, then
   `zip_close/1`, then the `$open_wic`/qlf writer onto the next entry `$prolog/state.qlf`, `save_resources`, `save_program`, `compileout`) to find the NEXT culprit and
   edit the pinned `err.what` (a `NotPortedError`: print `err.culprit`, `err.what`, `err.step` in a run). Not read by this agent. If the kernel's `swipl -c` now
   runs to success, the pin must become the success check (read the testset).
4. Commit the tests (`TEST:`), the mutant lists, the pin edit; regenerate docs/architecture.md refusal table (needs Julia: ZIP1 count drops by one; line 2860/7644
   DIVERGES (2) text) and docs/port_inventory.md.
5. tools/mutants/ZIP1MAP.py ZIP2 comment (line ~123, "no Prolog call opens an entry stream") is now stale prose; its rows stay valid.

## Open checklist items (kernel pieces)
- The entry stream is `Snew(ZipEntry(z), UInt32(SIO_OUTPUT), Sfilterfunctions)`: no stream function table is missing; `Szipfunctions_repositioning` (a seek that is ESPIPE) stays DIVERGES 31.
- `zipper_open_current/3` (4d, the entry READER) and `zip_lock/1`, `zip_unlock/1` (4b) are still refused.
- kc7's known difference (S13AL handoff: the close hook in the raw `Sclose`) stays open.

## Per-file runs owed (all three term types each), then the gates
test/core_lang/test_zip1_swipl.jl (edited), test/core_lang/test_firstboot_swipl.jl (after the pin edit), test_zip1.jl and test_zipb_blob.jl (targets), any test that scans options
(test_thr_t5_class_a_swipl.jl, test_thr_t6_class_a_swipl.jl: `get_optval` union is wider), test/test_type_discipline.jl, `tools/pkgtest_way.sh` on each edited test file one at a time; fmt
(Blue style written by hand, unchecked); static-analysis manifest rows by the dispatcher (see the helper list above).

## NOT RUN
Everything Julia. Doubts: the `ZipEntry(z)` call on a non-concrete `zipper`; `PL_get_text` flag CVT_ALL for OPT_STRING (CVT_LIST text path); `zset_time` on the kernel's `PL_localtime_r`; the
deflate byte counts; `tmp_file/read_stream_to_codes/delete_file` in ke25.

## S13AN: done / next refusal / NOT RUN (edit-only agent, branch wip/s13am)
DONE (one commit each, python3 -I py_compile run on the mutant files):
1. tools/mutants/ZIP1.py: rows ZIP1-N1, N2, N3 dropped (each `old` counted 0 times in src/pl-zip.jl); ZIP1-T-new_file and the header name ke0-ke25 (the
   kr3-kr6 mentions are gone); the ZIP1MAP.py ZIP2 comment no longer says no Prolog call opens an entry stream. Commit ff322c837.
2. tools/mutants/ZIP1F.py (26 rows, TARGETS the four test files). A script ran every row: each `old` occurs exactly once in its file (src/pl-zip.jl, one row in
   src/os/pl-option.jl), old != new, ids unique. The KILL claims are by reading the ke rows, NOT run. BLIND (stated in the header): the clock default of `ftime`, the
   `rc != 0` failure return of minizip, the time-zone conversion. Commit aa484cf03.
3. test/core_lang/test_firstboot_swipl.jl: the `-c (no files)` pin. NEXT CALL on the path, by reading home/library/qsave.pl: save_options (done, writes
   options.txt through the entry), then save_resources(RC, runtime) -> copy_resources/1 -> `'$rc_handle'/1`, which FAILS in the kernel (src/pl-zip.jl, DIVERGES 3).
   So write_zip_state fails, the cleanups run (zip_close/2, finalize_state deletes a.out) and `$compile` (boot/toplevel.pl 1139-1143) prints goal_failed and halts 1:
   a plain return with st == 1, NO NotPortedError on the path before it. After `$rc_handle` would answer: zipper_goto/2 (pl-zip.c:989, step ZIP1) in copy_resource/3, then
   zipper_open_current/3 (pl-zip.c:1118, 4d); then save_program reaches `$open_wic`/2 (written). The pin is NOT MEASURED, so it accepts a plain return with st != 0 OR a
   NotPortedError with step and what set. The first run names the real outcome: replace the row by it (the status and stderr lines, or err.culprit/what/step).
   Doubts of the reading: the cleanup zip_close/2 on a zipper in an unknown state; `atomics_to_string`, `format/3` on the entry stream and `'$cmd_option_val'` for every doption
   inside save_options. Commit cac3c7a93.

NOT RUN: everything Julia (no fmt, check, per-file run, pkgtest_way). Owed to the dispatcher: the per-file runs of test_firstboot_swipl.jl (all three term types) and the
S13AM list above; the ZIP1F battery by CI; docs/architecture.md refusal table and docs/port_inventory.md regeneration (needs Julia).
