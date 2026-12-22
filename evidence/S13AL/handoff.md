# S13AL handoff: S13Y piece 4a, `zip_close_/2` (pl-zip.c 676-698)

State: edit-only, NOTHING RUN (no Julia, no warm.sh, no fmt, no check, no pkgtest_way). Branch wip/s13al over wip/s13ak a6d66587f.

## What is ported
- src/pl-zip.jl `pl_zip_close2_va`: the C body in its order. `get_zipper(A1)`; the comment is an unbound variable or read as `PL_get_chars` with
  `CVT_ATOM|CVT_STRING|CVT_EXCEPTION|REP_UTF8` (= `PL_cvt_i_string`), checked BEFORE the acquire; `zacquire(z, ZIP_CLOSE, &prev, "close")`;
  `prev == ZIP_READ_ENTRY` returns true and leaves the close to `Sfilter_close` (the delay; `PL_register_atom` has no twin, DIVERGES 30 already
  there); else `close_zipper(z) == 0` returns true, else the warning `zip_close/2 failed` (`PL_warningX`) and false.
- The comment is only validated, as in the C: `close_zipper` calls `zipClose(zf, NULL)`. No minizip refusal is left on this path: `zipClose` and
  `unzClose` were already written, so there is no named refusal inside zip_close_/2.
- Header note added (S13AL line). No helper added: no static-analysis manifest row is needed (`pl_zip_close2_va` is already in `_manifest_zip`;
  `PL_cvt_i_string` has its row).

## Tests (kernel-only, expected values from the C by reading; swipl was NOT queried)
- test/core_lang/test_zip1_swipl.pl: kz1 removed (the old refusal row); new rows kc0-kc9 on a writer over `open_null_stream`: atom/variable/string comment
  (kc0-kc2), `f(x)` and `42` give `type_error(string, _)` (kc3, kc4: PL_get_text names `string` when CVT_STRING is set, pl-text.c 448-463), second close
  `permission_error(close, zipper, _)` (kc5), a refused comment leaves the zipper open (kc6), `close_parent(true)` closes the stream (kc7), `false`
  leaves it (kc8), 22 bytes of end record reach the stream (kc9: minizip's end-of-central-directory of an empty archive; UNVERIFIED by a run, the
  first thing to read if the testset fails).
- test/core_lang/test_zip1_swipl.jl: `_zp_names("kz")` is kz0, kz2..kz6; the kz1 text row is gone; testset "zip_close_/2 closes a zipper (kernel-only rows kc)";
  testset "delays the close of a zipper with an open entry, closes an idle one now" (calls `pl_zip_close2_va` directly: READ_ENTRY keeps the path, state
  ZIP_CLOSE; an idle zipper loses its path).
- test/core_lang/test_firstboot_swipl.jl: the `-c (no files)` pin, edited in this commit (see below).
- tools/mutants/ZIP1.py: the two rows on the old refusal (ZIP1-G-zip_close_, ZIP1-U-zip_close_) removed (their `old` text no longer exists). New file
  tools/mutants/ZIP1E.py, 9 rows, TARGETS = test_zip1_swipl.jl, test_zip1.jl, test_zipb_blob.jl, test_firstboot_swipl.jl (D-0238). Mutant to row:
  1 inverted variable test: kc1, kc0 and the delay testset; 2 comment unchecked: kc3, kc4, kc6; 3 action text: kc5; 4 refused acquire goes on: kc5;
  5 delay for another state and 6 delayed close fails: the delay testset; 7 close_zipper not called: kc9, kc7, the delay testset (y.path); 8 get_zipper
  failure not left: t6-t11; 9 acquire to ZIP_IDLE (no transition): kc0 and the rest (permission_error on the first close). NOT killed by any row:
  the warning branch (`close_zipper != 0`, the `PL_warningX` text) needs a writer whose `zipClose` fails: still without a row (a candidate for a later piece).

## The NEXT refusal of `swipl -f none -F none -c`
Read from the code path (qsave.pl 178-186, 405-407): `write_state` -> `zip_open_stream` (written) -> `write_zip_state` -> `save_options` ->
`zipper_open_new_file_in_zip(RC, '$prolog/options.txt', Fd, [])` = piece 4c, refused at entry with culprit `zipper_open_new_file_in_zip`, text
"a zip entry writer: options extra, comment, time; deflate (pl-zip.c:889)", step ZIP1. Before this piece the same refusal was raised first but
the cleanup `zip_close(RC, ...)` (library/zip.pl 97-99 -> `zip_close_/2`) raised its own and won. Now the cleanup succeeds and the first one
propagates (then `finalize_state(exception(_), ...)` closes the stream with force(true) and deletes the file; no new refusal expected there, UNVERIFIED).
The pin in test_firstboot_swipl.jl:169-179 is edited in this commit: the testset name says `zipper_open_new_file_in_zip`, and
`@test occursin("zipClose", err.what)` is `@test occursin("zip entry writer", err.what)`; `err.step == "ZIP1"` stays. If the run shows another
culprit, read `err.what` and edit the same line again.

## Open pieces (the next piece is a new agent)
- 4b `zip_lock/1`, `zip_unlock/1` (`zlock`, `zunlock` exist; pl-zip.c 700-730). NOT on the `-c` path before 4c (library zip uses them in a call around
  `zipper_open_current`, zip.pl 136-138).
- 4c `zipper_open_new_file_in_zip/4` (pl-zip.c ~889-980): the NEXT refusal of the firstboot row; options extra/comment (OPT_STRING), time (OPT_DOUBLE),
  method/level/zip64 (check src/os/pl-option.jl, DIVERGES 2), `zipOpenNewFileInZip4_64` (exists), `zset_time`, the entry stream (`ZipEntry`).
- 4d library(qsave) itself beyond the zip: `$open_wic`/qlf writer onto the entry stream, `save_resources`, `save_program`, `compileout`.
- Regenerate docs/architecture.md's generated refusal table (needs Julia; the zip_close_ refusal row (ZIP1 count 13 to 12) is stale) and
  docs/port_inventory.md if port_check lists `pl_zip_close2_va` as a stub.

## Per-file runs owed (all three term types each), then the gates
test/core_lang/test_zip1_swipl.jl, test/core_lang/test_firstboot_swipl.jl (both edited); also test_zip1.jl and test_zipb_blob.jl (the TARGETS, same source),
test/test_type_discipline.jl, `tools/pkgtest_way.sh` on each edited test file, one at a time; fmt (written by hand in Blue style, unchecked).

## NOT RUN
Everything Julia. Doubts: kc9's 22 bytes; the kc rows expect `type_error(string, _)` from `PL_get_text` (the kernel's port was not read); whether the
NotPortedError passes `finalize_state` as it stands; `ZIP1E-1`'s `old` ends with two spaces before the comment (occurs exactly once, counted).

## Known difference found by the first run (kc7), checklist item
- swipl 10.1.20 (queried): `open_null_stream(S), zip_open_stream(S, Z, [close_parent(true)]), zip_close_(Z, c), is_stream(S)` fails (row answer `closed`). The kernel raises `existence_error(stream, _)` from is_stream/1: `close_zipper` closes the parent with the raw `Sclose` (src/pl-zip.jl), `S__close` marks the stream closed and `erased` only when references are held, and the registration is cleared by the kernel's closers AFTER `Sclose` (src/os/pl-stream.jl DIVERGES of S__close). Upstream runs that hook inside `Sclose`. Pinned in kc7 as `ex(stream)`.
- Open item: put the pl-file.c close hook (freeStream) into the raw `Sclose` path, so every direct caller (zip, others) leaves the stream unregistered; then kc7 expects `closed` (the .pl comment and the jl expectation say so).
