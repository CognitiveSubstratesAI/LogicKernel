# BLOB-READ-2: handoff (forced hand-back at the 150k context cap; the report ~/backups/lk-reports/blob_read_2.md is NOT written: the cap hook allowed only evidence/ writes)

Worktree ~/code/lk-blobread2, branch wip/blob-read2 (from wip/blob-read1 9fa93828). EDIT-ONLY: no Julia run, nothing pushed, no daemon touched.

## PREDICTION (not a measurement)
* test_blob.pl rows `blob_resolve:stream` and `blob_resolve:clause_ref` move red -> green (bd45, bd48 of test_blob_dead_swipl.jl).
* STAY GREEN (pinned, must keep their answers): stale_falls_back (bd23), null_address (bd24), dead_does_not_resolve (bd25), rt321.
* STAY RED: the 3 zipper rows (address, address_other_type, address_other_args): ZIP1.
* BLOB1 mutant E7 (`rd.blobs === :resolve` -> false) is no longer equivalent: killed by bd45-bd48, the white-box testset.

## COMMITS
* 40b7c6b4 src: `blob_address` and the atoms-only `newDeadBlob(atoms, type, text, len)` in src/pl-atom.jl; `_live_blob_writes_as`, `scanLiveBlobs`, `lookupLiveBlob`, `newDeadBlob(gd, ld, type, text, len, resolve)` in src/pl-write.jl (after writeAtomToStream); read_blob_end (src/pl-read.jl) calls the gd/ld form with `_query_gd(ld)`; comments of atom_to_blob_mode_ex and read_term_from_stream reworded; manifest rows (test/static_analysis_manifest.jl: 4 in the T-parametric block next to writeAtom, 2 in _DISPATCH_MANIFEST_TUPLE).
* 6eb7fa6f tests: test/core_text/test_blob_dead_swipl.jl rows bd45-bd56 (12 rows, swipl 10.1.20 pins queried with /tmp/claude-1000/br2/run2.py, a copy of the generator logic), `bd_wr(1).` in the program, `length(_BD_CASES) == 56`, a new white-box testset (blob_address, scanLiveBlobs by address and by type, lookupLiveBlob, newDeadBlob resolve, ambiguity, no-symbol atom); old white-box calls moved to the 4-arg atoms form; comment fix in test_read_stream_swipl.jl.

## UNCOMMITTED in the worktree
* docs/architecture.md: RD1b DIVERGES item (3) rewritten (the address of a live blob is the atom word; path to close D-0200) and a new "BLOB-READ-2" bullet before the "Tier 3" bullet. Needs `git add docs/architecture.md` then a SEPARATE commit call.

## DONE IN BLOB-READ-2b (edit-only)
* 9c0e391e DOC architecture.md + this handoff; cfe5f8b7 TEST rows bd57, bd58 (swipl pins from the generator output), white-box rows: `_live_blob_writes_as` prefix and longer text, the address path (a dead blob whose text embeds its own word, type `foo`);
  1d7fc6e2 TEST tools/mutants/BLOB1.py: 51 mutants (E7 now real; new ids L1 L2 X1-X3 Y1-Y3 N6 N7 Z1-Z6; Z6 EQUIVALENT with its reason). Each `old` counted exactly once.
* `python3 -I tools/test_mutate_ci.py` OK (25 tests); pubscan 9fa93828..HEAD 0/0/0.
* New white-box row is UNVERIFIED on the kernel: it overwrites `atomValue(..).name[1:n]` in place (needs a mutable Vector{UInt8} name) and retries the placeholder's digit count up to 8 times.
* Nothing left to write in this step; what remains is the Julia steps below.

## JULIA STEPS OWED (a free daemon)
`tools/warm.sh fmt` (re-fit the mutant `old` strings after it), `tools/warm.sh check` (Pkg.test-way run, D-0222); test_blob_dead_swipl.jl and test_read_stream_swipl.jl on all three term types (`warm.sh file <f>`); test_type_discipline.jl; `tools/pkgtest_way.sh <file>` one at a time; the upstream harness on test_blob.pl (expect stream and clause_ref green, the three zipper rows red); the mutants/BLOB1 + gate pushes at the SAME SHA with BLOB-READ-1 (this branch is stacked on wip/blob-read1: the BLOB-READ-1 owed steps come first).

## UNVERIFIED ON THE KERNEL (the gate decides)
* bd52 (closure by the type scan): relies on `wrap_predicate/4` binding its 3rd argument to `call(Closure(Args))` and the closure writing `<closure>(foo/1)` for module user (swipl does); if the kernel prints `user:foo/1` the row fails and its pin is swipl's.
* bd55 (trie), bd49 (clause/3 with the resolved reference).
* Performance: the by-type scan for `<text>(...)` writes every text atom that has an interface symbol (one `write_options` each); fine for a toplevel read, noted.
* `_live_blob_writes_as` reads `bufp[]` after `Sflush` and before `Sclose`, the pattern of `atom_to_term`.
* Signature change: newDeadBlob(atoms, type, text, len) dropped its `resolve` argument; the only other callers are in the test file (moved) and the manifest (moved).

## STATE
Daemon: none used; lanes.conf not read or edited. Nothing pushed. Julia steps above are owed.
