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

## STILL TO DO (next agent, edit-only)
1. Commit docs/architecture.md (subject `UPSTREAM: ... (swipl-devel 18168e62)`, body `[WIP, unrun]`).
2. Two more rows, answers already queried from swipl 10.1.20 (the generator file /tmp/claude-1000/br2/newcases.py holds all 14 NEW rows, bd45-bd58, and /tmp/claude-1000/br2/out.txt the driver lines; re-run `LC_ALL=C python3 -I /tmp/claude-1000/br2/run2.py` if the scratch is gone; it reads the driver and program out of the test file):
   * bd57 `bd_dead('<stream>(0x1234)', D), bd_res('<stream>(0x1234)', B), ( D == B -> R = same ; R = fresh )` -> swipl `fresh` (a dead blob of another type is no candidate: kills a scan that drops the type filter).
   * bd58 `A = '<text>(0x1)', bd_res(A, B), ( A == B -> R = same ; blob(B, Ty), R = Ty )` -> swipl `text` (a text atom writes quoted, so no match; kills a scan that writes unquoted).
   Pin lines: t_bd57 .../1(a[102,114,101,115,104]), t_bd58 .../1(a[116,101,120,116]) with the `t_bdNN` codes as the other pins (take them from out.txt). Insert the cases after bd56 in `_BD_CASES`, the pins after the t_bd56 pin (before t_bd90), `length(_BD_CASES) == 58`, headers "bd01-bd58".
3. White-box row to add for the address path (mutants L1/L2 below): make a dead blob whose text embeds its OWN word: create `<foo>(0x000..)` with newDeadBlob(atoms,...), compute `string(word; base=16)`, retry until the digit count equals the placeholder's zero count, overwrite `LK.atomValue(at, w).name[1:len]` in place with `<foo>(0x<hex>)`, give it a symbol (`LK._blob_term!`), then `lookupLiveBlob(gd, ld, "foo", text, n) == w` (by address; no atom of type `foo` exists, so the type scan alone finds nothing).
4. tools/mutants/BLOB1.py: E7 becomes a real mutant (remove its `equivalent=`, kill rows: bd45, bd46, bd47, bd48, the white-box `newDeadBlob(gd, ld, ..., true)`); fix the header lines 12-14 (the EQUIVALENT note about resolve). Additions (file W = src/pl-write.jl, A = src/pl-atom.jl; each `old` exactly once, check with a python3 -I count; TARGETS unchanged):
   * L1 lookupLiveBlob: `    if addr !== nothing\n` -> `    if false\n` (KILL the item-3 row).
   * L2 `(found != 0 || ambiguous) && return found` -> `ambiguous && return found` (KILL the item-3 row).
   * S1 `found != 0 && return (UInt64(0), true)` -> `found != 0 && return (found, false)` (KILL bd53, white-box ambiguity).
   * S2 swap `(by_addr ? at.atom == addr : btype.name == type_name)` (KILL bd47, white-box).
   * S3 drop the type filter in the type branch: `: btype.name == type_name)` -> `: true)` (KILL bd57).
   * W1 `view(b, 1:len) == view(text, 1:len)` -> `true` (KILL `!_live_blob_writes_as(.., s1, t2, ..)` of the white-box); W2 drop `outlen[] == len &&` (ADD a white-box row: `!_live_blob_writes_as(gd, ld, s1, t1[1:end-1], length(t1)-1)`); W3 `options.flags = PL_WRT_QUOTED` -> `options.flags = 0` (KILL bd58).
   * N6 newDeadBlob(gd, ld, ...) `if resolve` -> `if false` (KILL bd45); N7 `live != 0 && return live` -> `false && return live` (KILL bd45).
   * blob_address in A: `addr << 4` -> `addr << 3` (KILL 0x63c0850), `UInt8('a') <= c <= UInt8('f')` -> `<= UInt8('g')` (KILL `0xg`), `|| addr == 0)` dropped (KILL `0x0`), `text[d] != UInt8(',') && text[d] != UInt8(')')` -> `text[d] != UInt8(',')` (KILL `0x1f,x` is a comma: it is `<clause>(0x..)` with `)` that dies: the row `addr("<clause>(0x63c0850)")`).
   Equivalent to RECORD (reason): `len - s + 1 < 4` boundary (the next test of the digits fails the same way).
5. Final: `python3 -I tools/test_mutate_ci.py`; `bash ~/backups/lk-tools/pubscan.sh 9fa93828..HEAD` (0/0/0); write ~/backups/lk-reports/blob_read_2.md (opening with the prediction above and the Julia steps).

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
