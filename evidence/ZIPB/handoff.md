# ZIPB state (wip/zipb in ~/code/lk-lane-zipb, stacked on wip/zip2 b85f5dd64, NOT pushed, nothing run)
Class B (10): $rc_handle, acquire_zipper, load_zipper, save_zipper, unify_zipper, write_zipper, zacquire, zip_close_, zip_close_archive, zrelease.
Commits:
(MUT5) 3. tools/mutants/ZIPB.py (27 mutants, ZIPB-1..27, every `old` counted once in src/pl-zip.jl; ZIPB-24 recorded equivalent: zipper_blob is NOCOPY, not UNIQUE, so lookupBlob's `fresh` is always true) + test_zipb_blob.jl gains rows killing the payload bytes, the pointer text, a zipper with a number and no symbol, and a fresh zipper against a term bound to foo. NOT RUN: the new rows are unrun; if one is red, fix the row, not the mutant.
1. 033fd4b83 ADDED write_zipper, acquire_zipper, save_zipper, load_zipper, unify_zipper (src/pl-zip.jl; zipper struct gains symbol, serial; manifest rows)
2. 58122a18a TEST test/core_lang/test_zipb_blob.jl (4 testsets), hand values from the pin
Skipped (MUT5 re-checked: zown, zdisown, zlock, zunlock, the zipper_state enum and the state/owner/lock fields of `zipper` do not exist on this branch; callees of zacquire/zrelease, so left): zacquire, zrelease (callees zown, zdisown: class C, simpleMutex; the ReentrantLock fold of pl-thread.jl:957 applies, port them with
  zlock/zunlock to unblock both); zip_close_archive (close_zipper: zipClose, unzClose, munmap).
Already ported under another marker name (queue name mismatch, no work): `$rc_handle` = `# PORT: pl-zip.c rc_handle` (pl_rc_handle1_va, DIVERGES 3),
  `zip_close_` = `# PORT: pl-zip.c zip_close` (pl_zip_close2_va).
Design note: unify_zipper takes the registry of zippers as an argument (refs::Vector{zipper}); a PL_global_data field needs `zipper` defined before
  src/pl-global.jl (gd.undo_refs precedent) and then get_zipper can read blobs back (PL_get_blob + type == zipper_blob); not done.
Gate steps left: fmt (Blue), tools/warm.sh check, test_zipb_blob.jl x3 term types, test_zip1_swipl.jl + test_zip2_ioapi.jl (zipper struct changed: 3 fields),
  test/test_type_discipline.jl, pkgtest_way.sh test_zipb_blob.jl, mutants (TARGETS: test_zipb_blob, test_zip1_swipl, test_zip2_ioapi), inventory regen.
Risks: the save_zipper row asserts truePrologFlag(report_error) on an unbooted setupProlog database and the ERROR: text on user_error; unify_zipper row
  asserts lookupBlob answers a new atom for a second zipper (non-unique NOCOPY type).
