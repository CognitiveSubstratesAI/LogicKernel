# S13AO handoff: S13Y piece 4b (zip_lock/1, zip_unlock/1), zipper_goto/2, zipper_open_current/3

State: edit-only, NOTHING RUN (no Julia, no warm.sh, no fmt, no check, no pkgtest_way). Branch wip/s13ao over wip/s13am 2a0869478.
The agent reached the 150k cap: TWO pieces are COMMITTED, the THIRD is in the WORKING TREE UNCOMMITTED (code and .pl rows), its .jl testset is NOT yet in the file.

## Committed
1. 61c7abeff ADDED zip_lock/1, zip_unlock/1 (pl-zip.c 706-726): `get_zipper`, then `zlock(ld, z)` / `zunlock(ld, z)`. Rows kl0-kl8 in test_zip1_swipl.pl (expected
   values swipl 10.1.20's, queried one by one); the rows kz2, kz3 (refusals) removed; testsets "count the locks" and "leave the owner and the lock count".
2. 3585a7158 ADDED zipper_goto/2 (pl-zip.c 972-1043): get_zipper; `z.reader === nothing` -> `PL_warningX("Not open for reading")`, false; `zacquire(ZIP_SCAN, "goto")`;
   `PL_get_atom`: first/next (unzGoToFirstFile/unzGoToNextFile), else domain_error(zipper_goto, A2); END_OF_LIST -> zrelease + false; other rc -> stderr line + `error` (assert(0));
   `file(Name)` (`PL_cvt_i_string`, `_zip_cstr`, `unzLocateFile(.., 1)`); `offset(Pos)` (`PL_get_int64_ex`, `unzSetOffset64(reinterpret UInt64)`; failure -> zrelease +
   existence_error(zip_entry, Pos)); else zrelease + type_error(zipper_goto, A2). Rows kg0-kg19 (swipl-queried), kz4 removed; testsets "walks the entries" and "leaves the zipper in ZIP_SCAN, or releases it".
   NOT a row (recorded in the .pl comment): `next` after `offset(Pos)` on the LAST entry: swipl 10.1.20 ends the process there (unzSetOffset64 sets num_file = entry count) and the
   kernel raises an `error` (assert(0)); and a `file(Name)` of 256 bytes or more (UNZ_PARAMERROR -> assert(0)). BLIND for mutants.

## UNCOMMITTED in /home/shivaji1012/code/lk-lane-rg1 (a new agent: read, then commit with `TEST`/`ADDED`, stage ALL files first, the hook wants an index equal to the tree)
- src/pl-zip.jl: `pl_zipper_open_current3_va` is the body of pl-zip.c 1060-1138 (replaces the refusal): options (`zipopen3_options`), `stream_encoding_options` -> `(enc, bom)`,
  `bom == -1 -> 1`, type text (SIO_TEXT) / binary / else domain_error(type), get_zipper, no reader -> warning + false, `zacquire(ZIP_READ_ENTRY, "open_current")`,
  `release` (default true) sets ZIP_RELEASE_ON_CLOSE, `reposition` reads `unzGetCurrentFileInfo64` (no name/extra/comment buffers) for the size, `unzOpenCurrentFile(z.reader) == UNZ_OK` ->
  `Snew(ZipEntry(z), UInt32(flags), Sfilterfunctions)`, `s.encoding = enc`, `Ssetbuffer(s, nothing, size)` if reposition && size != 0, `ScheckBOM(s) < 0` -> `PL_release_stream(ld, PL_acquire_stream(s))`,
  else `PL_unify_stream(ld, A2, s)`; a failed open: `PL_warningX("Failed to open current")`, false. Header note S13AO added. Local variable `size` shadows Base.size (rename if a JET row complains).
- test/core_lang/test_zip1_swipl.pl: kz6 removed, rows ko0-ko16 added (expected values from swipl queried, listed in evidence/S13AO/ko_testset.jl.txt).
- test/core_lang/test_zip1_swipl.jl: NOT edited yet. The text to insert and the edit of the "refused" testset is in evidence/S13AO/ko_testset.jl.txt. Until then `_zp_names("kz")` is still
  `(0, 5, 6)` in the .jl and the kz6 tuple still expects the refusal, so the file FAILS: do this first.
- The writer/reader archives of the kg and ko rows are written by the kernel's own entry streams (ke rows): if kg1 or ko0 fails, read the writer (ke25) before the reader.
- Swipl notes for rows with a warning (kg0, kg17, ko7): `swipl` enters its debugger on the `Not open for reading` warning unless `debug_on_error` is false; the rows are kernel-only, no .out line.

## NOT DONE
- tools/mutants/ZIP1G.py (none written). Stale rows of tools/mutants/ZIP1.py to remove after counting their `old` in src/pl-zip.jl (each must occur 0 times to be removed):
  ZIP1-G-zip_lock / ZIP1-G-zip_unlock (lines ~40-45, `old` starts "    z === nothing && return FFALSE\n    throw(\n        NotPortedError{T}(\n            mk_sym(T, :zip_lock)"),
  ZIP1-U-zip_lock / ZIP1-U-zip_unlock (~109-112), and the same rows for zipper_goto and zipper_open_current (grep `zipper_goto`, `zipper_open_current`, `kz4`, `kz6` in ZIP1.py).
  Planned ZIP1G rows (TARGETS test_zip1_swipl.jl, test_zip1.jl, test_zipb_blob.jl, test_firstboot_swipl.jl): zlock/zunlock call swapped (kl2, kl5), `zlock(ld, z) ? FTRUE`->FFALSE (kl0),
  get_zipper failure not left (t12-t23); goto: `z.reader === nothing` -> `false` (kg0, kg17), ZIP_SCAN -> ZIP_IDLE in the acquire (kg1..), `:first`/`:next` swapped (kg1), END_OF_LIST no zrelease (kg2 + state
  testset), unzLocateFile case flag 1 -> 0 (BLIND: names of one case), domain_error name text (kg3), `PL_cvt_i_string` dropped (kg7), `zip_entry` text (kg12), offset zrelease dropped (state testset),
  type_error zrelease dropped (state testset); open_current: `ZIP_READ_ENTRY` -> ZIP_SCAN (ko3), release flag default true -> false (the second testset), `bom == -1 && (bom = 1)` removed (ko8),
  `SIO_TEXT` dropped (ko15), `s.encoding = enc` dropped (ko14, ko15), `ScheckBOM` condition inverted (ko8, ko9), `release` ignored. Each `old` must occur once (python3 -I count); py_compile.
- test_firstboot_swipl.jl: the `-c (no files)` pin of S13AN names `$rc_handle` failing; the NEXT call after `$rc_handle` is NOT reached (the predicate still fails, DIVERGES 3): the pin is unaffected by this step.
- docs/architecture.md (ZIP1 refusal table: now `zip_lock`, `zip_unlock`, `zipper_goto`, `zipper_open_current` rows are gone; lines ~2860, 7635-7644) and docs/port_inventory.md need the Julia generator.

## New helper functions
None. The three predicates are in `_manifest_zip` already (test/static_analysis_manifest.jl:6109): the bodies now call `zlock`, `zunlock`, `zacquire`, `unzGoToFirstFile`, `unzGoToNextFile`, `unzLocateFile`,
`unzSetOffset64`, `unzGetCurrentFileInfo64`, `unzOpenCurrentFile`, `Snew(::ZipEntry...)`, `ScheckBOM`, `Ssetbuffer`, `PL_acquire_stream`, `PL_release_stream`: a JET row may see dynamic dispatch on the union `z.reader`.

## Next refusal
`zip_file_info_/3` (pl-zip.c 1143-1175, `unzGetCurrentFileInfo64` + `unzGetOffset64` + `zget_time`, all written) and `zip_clone/2` (`unzClone` exists, unzip.jl:195). Beyond zip: `$rc_handle` (DIVERGES 3) is what the `-c` path meets
(copy_resource/3 of library(qsave): `$rc_handle` fails first, so zipper_goto/open_current are not yet reached there).

## Doubts
`PL_warningX` for `PL_warning` (does it print and fail without a debugger?); `zset_time` etc. from S13AM; the reader over an INPUT stream (`unzOpen2_64` + `ZStreamSource`) is first run here; the 5000-byte rows ko11-ko13.

## Per-file runs owed (all three term types), then the gates
test/core_lang/test_zip1_swipl.jl (after the .jl edit), test_zip1.jl, test_zipb_blob.jl, test_firstboot_swipl.jl, test/test_type_discipline.jl, `tools/pkgtest_way.sh` on test_zip1_swipl.jl; fmt (Blue style by hand, unchecked).

## S13AP: done / NOT RUN (edit-only; no Julia, no warm.sh, no push)
Branch wip/s13ap over wip/s13ao ff6fcb424.
- DONE test/core_lang/test_zip1_swipl.jl: the ko testset and the ZIP_RELEASE_ON_CLOSE testset inserted before the S13AM text; `_zp_names("kz")` is (0, 5), the kz6 tuple is gone,
  the refused testset names zip_clone and zip_file_info_. A python3 -I script: the row names of the .pl (kl0-kl8, kg0-kg19, ko0-ko16) all have an expectation in the .jl and no
  expectation lacks a row.
- DONE tools/mutants/ZIP1G.py: 30 rows (lock/unlock, goto, open_current, and ZIP1G-C6/C7/C8/C10 as the successors of the ZIP1.py rows); every old occurs once, py_compile passes. Two rows
  are `equivalent` with the code reason (ZIP1G-12 case flag, ZIP1G-23 the bom default). BLIND (header): `release(false)`, the `reposition` buffer, the `Failed to open current` warning.
  The planned "PL_cvt_i_string dropped" row is written as `fname === nothing && return FFALSE` dropped (ZIP1G-14).
- DONE tools/mutants/ZIP1.py: 12 rows removed (counted 0 each); ZIP1E-4 repaired (old occurred 4 times). Every row of every tools/mutants/ZIP1*.py file now counts exactly 1.
- STILL OWED (same as the S13AO list): the per-file runs on three term types, test_zip1.jl, test_zipb_blob.jl, test_firstboot_swipl.jl, type discipline, pkgtest_way, fmt, check;
  docs/architecture.md and docs/port_inventory.md need the Julia generator. The KILL texts of ZIP1G are expectations, no verdict.
- DOUBT: ZIP1G-C6 (the old row was accepted equivalent, D-0919): in the new body `enc, bom = nothing` is a MethodError, so the row is written as a KILL of t49/t50; the run decides.
  ZIP1.py's TARGETS is still test_zip1_swipl.jl alone (D-0238 asks for every file that reaches the code).
