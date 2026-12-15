# PICK-S13 handoff (edit-only: no Julia, no daemon, no push)

Branch wip/s13-zip. Starting tip b3d1cedd4. Carrier: wip/zip1-r1 (4c473fddd, 4bca2b22b, f4861c161, 39ae70373, 516c45d24).
Method change: the lane's pl-zip.jl is a rewrite of the tree's, so a cherry-pick of the carriers would replace the tree's blob/callback
code and its tests. Instead the lane's TEXT of each name was copied by marker range (script, not retyped) into the tree's file.

## Commits
- 503d2794f MODIFIED: include pl-zip.jl after minizip/*.jl (src/LogicKernel.jl); tm_zip + zip_fileinfo back to minizip/zip.jl, the three
  ZLIB_FILEFUNC_MODE_* back to minizip/ioapi.jl (tree text; the zipper struct holds minizip types, so pl-zip.jl must load after them).
- 8ad449af9 ADDED: 9 of the 13 names plus zunlock and valid_transitions, _zip_permission_error; manifest rows for them.

## Names on the stack tip: 9 of 13
zown, zdisown, zlock, zacquire, zrelease, close_zipper, release_zipper, zget_time, zip_close_archive (+ zunlock, valid_transitions, which the plan did not list).

## BLOCKED (4): Sread_zip_entry, Swrite_zip_entry, Sclose_zip_entry, Scontrol_zip_entry
Lane text is `ZipEntry <: AbstractSfilter` with `Sfilter_read/write/close/control` methods and the constants SIO_GETSIZE, SIO_FLUSHOUTPUT,
SIO_SETENCODING. None is defined on this tip or on wip/zip1-r1's own src: they come from the stream layer (commit 1c11623f3 and its
siblings 41d878918, def918807: "SWI-Stream.h io_stream ... SIO_* control actions", another stack). Pick them after that stack's layer is on
the tip; the text is wip/zip1-r1:src/pl-zip.jl lines 447-530 (ZipEntry .. Sfilter_control), uses zrelease, close_zipper (now present).

## What the merge did (structure)
- `zipper`: the tree's 3 fields (path, symbol, serial) first, then the lane's nine; `mapped_file::Any` (the `mapped_file` struct is defined
  later in the file); constructors `zipper(path,symbol,serial)`, `zipper(path)`, `zipper()` keep the tree's calls (tests build `zipper(path)`).
- The tree's blob functions (write_zipper, acquire_zipper(z, UInt64), save/load/unify_zipper 5-arg with `refs`, zipper_blob NOCOPY, initZip!) stay.
- ORIGINAL helper added (not a port): `_ZIPPER_REFS` and `unify_zipper(ld, t, z)` 3-arg over `_query_gd(ld)` and that registry; zacquire/zunlock call it.
- Header: notes 1b, 23, 26, 29 (reworded), 30 appended to the file-wide DIVERGES list; the "Left out ..." line carries a pointer.
- Duplicate `# PORT:` keys: identical to origin/main's own (checked by script).

## Doubtful, for the Julia run
1. Load order: pl-zip.jl now follows minizip/*.jl; pl-ext.jl (uses PL_predicates_from_zip) still follows. If something between old line 80
   and line 117 used a pl-zip name at load time it fails (grep says only function bodies in pl-setup.jl/pl-init.jl do).
2. `zipper` field types `zip64_internal`, `unz64_s` are the UnionAll (parametric) types, as the lane has them.
3. `zip_open_archive` etc. in the tree still return `Union{}` (refusal); close_zipper's `z.mapped_file = nothing` does not call `unmap_file`.
4. Duplicate method risk: tree `acquire_zipper(z, UInt64)` vs lane's `acquire_zipper(z, word)`: the lane's was NOT copied (only the tree's exists).

## NOT picked (still the merge owed, step 2-5 of ZIP-S13B): lane's real zip_open_stream/zip_clone/zip_close_/zipper_goto/zip_file_info_/
zipper_open_current/new_file bodies, zipper_write_text, zip_register_blob, hooks blob; ZIP1 ZP-* / ZIP1-6 mutant rows (1ff158e06, 42909ebf9),
test_zip1_swipl.jl/.pl/.zip, test_zip1_zipper.pl (5c4824060, e0281193a, ce3adc6cb), pl-option.jl OPT_STRING/OPT_DOUBLE (4bca2b22b),
pl-stream.jl Sflush (d2e599fe8), test_stream_swipl.jl:147 (2e4814480). The rows/tests for the 9 picked names come with those.

## Julia checks the merge needs (none run)
1. Load: `tools/warm.sh check` (loadable test) FIRST: the include move, the 12-field struct, `zip64_internal`/`unz64_s`/`ZMemStream` in field types.
2. Per-file runs on all three term types: test_zip2_ioapi.jl (zipper_file, zipper(...) constructors, initZip!), test_zipb_blob.jl (`z.serial`, 3-arg ctor,
   unify_zipper 5-arg), test_zip1.jl, test_minizip.jl, test_minizip_zip.jl (ZLIB mode consts and tm_zip now defined in minizip files),
   test_clause_ref_swipl.jl:565-575 (rank chain), test_r2_status.jl; test/test_type_discipline.jl.
3. Manifest rows (12 added) unrun on all three term types: unify_zipper(LD,Int,zipper), zown, zlock, zunlock, zacquire, _zip_permission_error, zdisown,
   zrelease, close_zipper, release_zipper, zget_time, zip_close_archive. `PL_thread_self(ld)` and `PL_error(... ERR_PERMISSION, mk_sym ...)` forms are
   copied from the lane; confirm they exist in this tree (PL_thread_self(ld) is used at src/pl-thread.jl:321).
4. `tools/pkgtest_way.sh <file>` one at a time for each changed test file once tests are added.
5. Owed to gate: fmt; tests for the 9 names (lane rows kz*/kw* in test_zip1_swipl.jl and ZP-* mutant rows quote the lane's text, re-quote against this file);
   mutant rows with TARGETS test_zip1_swipl.jl + test_zip1.jl + test_zip2_ioapi.jl + test_zipb_blob.jl (D-0238); regenerate docs/port_inventory.md, r2_owners.tsv,
   pkgtest_costs.tsv, unit_costs.tsv, code graph, architecture.md R2 block; tree-filter scan.

# S13-ZIP2 (second agent, edit-only): the stream-layer dependency and the 4 entry-stream names

## Route taken: REBASE AFTER S05, not a cherry-pick (audit D-1461 item 1)
- Carrier 1c11623f3 is an ANCESTOR of wip/s05-stream-file (88f141a8c): S05's stack already holds the layer, and later than that carrier: `AbstractSfilter`,
  `Sfilter_read/write/close/control`, `Sfilterfunctions`, `SCONTROL_NONE`, `Sset_filter`, and SIO_GETSIZE/SIO_GETFILENO/SIO_SETENCODING/SIO_FLUSHOUTPUT/SIO_LASTERROR/
  SIO_GETPENDING/SIO_GETREPOSITION in src/os/pl-stream.jl. Nothing had to be written in the S05 worktree.
- 41d878918 and def918807 are earlier copies of the same STREAMX piece 1 (same subject, only on wip/replay-1b*): superseded by 1c11623f3 on S05; not taken.
- A trial `git cherry-pick -x 1c11623f3` onto S13 gave 4 conflicts in src/os/pl-stream.jl and would have pulled the fields (timeout, tty_size, close_hook, closure)
  of 50+ other S05 commits into one commit: aborted. A trial merge of S05 into S13 was clean; the rebase was clean too.
- Result: NEW BRANCH `wip/s13-zip-on-s05` = the 45 commits of wip/s13-zip (202366c80..9f7a76e6c) rebased `--onto wip/s05-stream-file` (no conflict) + the 3 commits below.
  `wip/s13-zip` is untouched (old tip 9f7a76e6c). The branch is 48 commits above S05's tip 88f141a8c. It lands AFTER S05 (S05 must be on main, or the two gate as a stack).
  A rebased branch gets a new name (never force); the dispatcher decides whether wip/s13-zip is deleted.

## Commits (on wip/s13-zip-on-s05, after the rebased 45)
- 87a03480a ADDED: pl-zip.c Sread_zip_entry, Swrite_zip_entry, Sclose_zip_entry, Scontrol_zip_entry as `Sfilter_*` methods of `ZipEntry <: AbstractSfilter` (+4 manifest rows,
  DIVERGES 31, 32 in the file-wide list; the markers are `# PORT: pl-zip.c <name> as Sfilter_<x>`, one per C name, plus `Szipfunctions as ZipEntry` for the record;
  text = wip/zip1-r1 lines 447-530, re-read against pl-zip.c 732-835; `print(stderr, ...)` for the `Sdprintf` line as in the lane).
- f2bba5368 TEST: 5 testsets appended to test/core_lang/test_zip1.jl (own byte-vector write source `_ZESource`; writer, reader, control rows; the three closing ways).
- 0daa7ae9a TEST: 33 `ZIP1MAP-ZE-*` rows appended to tools/mutants/ZIP1MAP.py (TARGETS test_zip1.jl, the one file that reaches them); `python3 -I tools/mutate_ci.py plan
  tools/mutants/ZIP1MAP.py` exit 0, 62 mutants. 2 rows equivalent with the code reason; BLIND: the stderr line of the SIO_GETSIZE failure, errno = EPERM.

## Names now on the stack tip: 13 of 13 (zown, zdisown, zlock, zacquire, zrelease, close_zipper, release_zipper, zget_time, zip_close_archive + the 4 entry streams),
code unloaded and tests unrun. `Sseek_zip_entry` was already there.

## Gate owes (nothing was run: no Julia)
1. `tools/warm.sh fmt`, then `tools/warm.sh check` (loadable test) FIRST: load order of pl-zip.jl AFTER minizip/*.jl and after src/os/pl-stream.jl (ZipEntry's supertype and the SIO_*
   constants must exist when pl-zip.jl loads; confirm in src/LogicKernel.jl); the 12-field `zipper` struct.
2. Per-file runs on all three term types: test_zip1.jl (new: the five ZE testsets; the open question is `unzReadCurrentFile` returning 800 in one call for len 2000 and
   `zipWriteInFileInZip` with a 3-byte-offset copy), test_zip1_swipl.jl, test_zip2_ioapi.jl, test_zipb_blob.jl, test_minizip.jl, test_minizip_zip.jl; test/test_type_discipline.jl;
   `tools/pkgtest_way.sh test/core_lang/test_zip1.jl` (one at a time, ~3 GB).
3. JET_DISPATCH_FAMILY / JET_DISPATCH_ALLOWED counts in test/static_analysis_manifest.jl (S05's rows for the `Sfilter_*` dispatch): a second method of each `Sfilter_*` function now exists, so the
   JET report counts of Sread_filter/Swrite_filter/Sclose_filter/S_control were "to be measured on the lane": the gate decides them.
4. Regenerate docs/port_inventory.md, r2_owners.tsv, pkgtest_costs.tsv, unit_costs.tsv, the code graph, the architecture.md R2 block (main's version taken at conflicts; none arose);
   the tree-filter scan; the lane's rows kz*/kw* of test_zip1_swipl.jl (Prolog level, need zipper_open_current) are still not picked (see "NOT picked" above).
5. The mutant list ZIP1MAP.py: battery in CI only; the S05 stack's mutants for the stream layer are S05's.
