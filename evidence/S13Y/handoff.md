# S13Y handoff: the ZIP writer behind `swipl -f none -F none -c` (test_firstboot_swipl.jl:165)

State: edit-only, NOTHING RUN (no Julia, no warm.sh, no fmt, no check). Branch wip/s13y, piece 1 committed (SHA in the report).

## What the reading found
- The minizip writer is already in Julia: `src/minizip/zip.jl` (zipOpen2_64, zipOpenNewFileInZip4_64, zipWriteInFileInZip, zipCloseFileInZip*, zipClose,
  central directory) over deflate from `src/zlib4pl.jl` (ccalls into Zlib_jll; no package added). The reader `src/minizip/unzip.jl` and the sources
  (`ZFileSource`, `ZStreamSource`, `ZMemSource`, `src/minizip/ioapi.jl`) too. So no "store first" slice is needed: deflate exists.
- What the NotPortedError at firstboot:165 was: `pl_zip_open_stream3_va` threw before calling `zipOpen2_64` (src/pl-zip.jl, pl-zip.c:620), and
  `get_zipper` answered `nothing` for every term (no registry of zippers: the blob payload named nothing).
- WHAT `-c` WITH NO FILES DOES (boot/toplevel.pl:1139 `$compile`, library/qsave.pl `qsave_toplevel` -> `qsave_program(Out, ...)` with `compileout`):
  it writes a SAVED STATE, not an empty archive: `open(File, write, StateOut, [type(binary)])`, `make_header`, `zip_open_stream(StateOut, RC, [])`,
  `write_zip_state` (save_options, save_resources, lock_files, save_program, save_foreign_libraries), `zip_close(RC, [comment(...)])`. So the test needs the
  whole of qsave_program, not the zip writer alone; the deflate method IS needed (entries are written with `zipper_open_new_file_in_zip`, default method
  deflated). One slice cannot make firstboot:165 green; expect a NEXT refusal after zip_open_stream.

## Piece 1 (committed): `zip_open_stream/3`, `get_zipper`
- src/pl-zip.jl `pl_zip_open_stream3_va`: the whole of pl-zip.c 585-630 (options, `PL_get_stream`, zipper with ZIP_STREAM input, path `<stream>`,
  `close_parent` -> ZIP_CLOSE_STREAM_ON_CLOSE, `zipOpen2_64` on an output stream, `unzOpen2_64` on an input stream over `ZStreamSource(ld)`,
  the error exit releases the stream and warns `zip_open/4 failed`). DIVERGES note 33 added; header notes 1 and the opening paragraph rewritten.
- src/pl-zip.jl `zipper_of_word` (ORIGINAL) and `get_zipper` (PORT marker kept): finds the zipper by the blob payload = number in `gd.zippers`.
  The 3-argument `unify_zipper` pushes a new zipper into `gd.zippers` and sets `gd.zip_serial = length(gd.zippers)`.
- `AbstractZipper` (src/pl-incl.jl, next to AbstractMessageQueue); field `zippers::Vector{AbstractZipper}` in `PL_global_data` (src/pl-global.jl, after
  `zip_serial`), constructor argument in src/pl-setup.jl (`AbstractZipper[]`); `gd_template.jl` deep-copies it (policy :deep, no edit needed by reading).
  `zipper{LD} <: AbstractZipper`.
- Test rows (expected values from the C: the pin's comment in the .pl says `current_output(S), zip_open_stream(S, Z, []), blob(Z, zipper)` is true; I could
  not query swipl here): test/core_lang/test_zip1_swipl.pl rows kw0-kw2 (kernel-only), test_zip1_swipl.jl testsets "zip_open_stream/3 on an output stream makes
  a zipper" and the get_zipper rows (zipper registered, found by `get_zipper`, second slot). The old rows kr0-kr2 (the refusal of zip_open_stream) are
  removed; kr3-kr6 (zipper_open_new_file_in_zip refusal) stay. The input-stream row kr1 is dropped (the pin's answer is "an upstream fault", not pinned).

## OPEN, ranked (the next piece is a new agent; Julia is owed for all of it)
1. Run fmt, `tools/warm.sh check`, test_zip1_swipl.jl / test_zip1.jl / test_zipb_blob.jl / test_zip2_ioapi.jl / test_minizip*.jl on all three term types,
   test_type_discipline.jl, `tools/pkgtest_way.sh` per changed test file. Likely trouble spots (never compiled): `zipper_of_word` return annotation,
   `ZStreamSource(ld)` inferring `ZStreamSource{PL_local_data{T}}` against the `zipper.writer` Union field, `vals[1] isa Bool`, `PL_warningX` call, the
   `unify_zipper(ld, A2, z)` Bool vs foreign_t, `@test gd.zippers == LK.AbstractZipper[z]`. Table row `lint_globals` / unchecked-access rows for
   `gd.zippers[Int(serial)]` (bounds checked before) may want a row like the trie's.
2. tools/mutants/ZIP1.py: rows `old` strings that no longer match (the refusal texts of zip_open_stream): ZIP1-S3..S10 (the writer/reader refusal text, culprit,
   step; lines about 60-80), the ZIP1-U-* "equivalent" reasons that say "get_zipper answers nothing for every term" (lines ~100-128, now false: a real zipper
   reaches `zip_clone`, `zip_close_`, `zip_lock`, `zip_unlock`, `zipper_goto`, `zip_file_info_`, `zipper_open_current` refusals). Replace with mutants of the
   new body (kill by kw0-kw2: culprit of the failing exit, `ZIP_CLOSE_STREAM_ON_CLOSE` flag, SIO_OUTPUT test flipped, `append` argument, the release on the error
   exit, get_zipper's range guard) and add kernel rows that hand a REAL zipper (`zip_open_stream` on current_output) to each of the seven predicates to kill the
   former equivalents (each ends in NotPortedError at its refusal). TARGETS (D-0238): test_zip1_swipl.jl, test_zip1.jl, test_zipb_blob.jl, test_zip2_ioapi.jl.
   `mutants/ZIP1.py` also counts toward the 256-row cap (252 now).
3. docs/architecture.md: the generated refusal table (line ~2859, ZIP1 13 refusals, rows naming zipOpen2_64 / unzOpen2_64 of zip_open_stream) and the pl-global
   field table are regenerated by the tool (needs Julia): regenerate; also docs/port_inventory.md if port_check lists `zippers` as ORIGINAL.
4. Next code, in order along qsave's path (each ends in a named refusal until written):
   a. `zip_close_/2` (pl-zip.c 645-680): `zacquire(z, ZIP_CLOSE, ...)` and `close_zipper` exist; replace the refusal after `get_zipper` by the C body (comment
      via `PL_get_chars` CVT_ATOM|CVT_STRING|REP_UTF8; `PL_register_atom` is no twin). `zipClose(zf, nothing)` takes the comment as the C's NULL: the C passes NULL.
   b. `zip_lock/1`, `zip_unlock/1` (`zlock`, `zunlock` exist).
   c. `zipper_open_new_file_in_zip/4` (pl-zip.c ~889-980): option table extra/comment (OPT_STRING), time (OPT_DOUBLE), method/level/zip64: check
      src/os/pl-option.jl reads those types (DIVERGES 2 says it does not); then `zipOpenNewFileInZip4_64` (exists), `zset_time`, an entry stream `SopenZIP`-like
      for writes (`ZipEntry`, `Swrite_zip_entry` exist).
   d. then library(qsave) itself: `$open_wic`/qlf writer to the entry stream, `save_resources`, `save_program`: unknown depth, each its own piece (read qsave.pl
      first); `compileout` option and where the output file goes.
5. test_firstboot_swipl.jl:165 stays red until 4a-4d; run it after each piece to read the NEXT named refusal.

## NOT RUN
Everything Julia (fmt, check, any test, pkgtest_way, the three term types, type discipline, mutants, JET). Nothing pushed, no branch-gate, no term-scan grep over
the final diff beyond writing the texts without the banned words.
