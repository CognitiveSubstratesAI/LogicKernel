# QLFB state (QLFB3 piece), edit-only, nothing was run, nothing pushed

Worktree ~/code/lk-lane-qlfb, branch wip/qlfb (on wip/qlf2a). The old state file ~/backups/lk-reports/qlfb_state.md
is NOT refreshed (cap hook): this file replaces it.

## Commits after 7afe4ddc1
- fe2669cbe cherry-pick of wip/int-g2 883c4df3a: PL_unify_uint64, fileContentHash, `$file_hash` real (tests table in test_qlf_swipl.jl resolved).
  (It also added a hashStreamContent + FNV copy that duplicated QLF2A's; removed in the next commit.)
- d3cdb4336 cherry-pick of 0ae0dd457 fitted: Qgetc, qlfGetInt64, qlfGetInt32, qlfError, qlfVersion, qlfIsCompatible, open_qlf_file,
  qlfInfo, PL_QLF_LOADVERSION, PL_QLF_VERSION, qlfMagic, VM_SIGNATURE, `$qlf_versions/6`, `$qlf_is_compatible/1` real, wic_state{T}(file)
  constructor (int-g2's reduced wic_state struct dropped; QLF2A's wic_state{T} is the one), block placed after wic_state{T}.
  test_qlf_swipl.jl rows for the two predicates added (renamed local `real` to `realq`, `v1()` helper added).
- e787b1ff2 qlfGetString (one function, want_length switch), qlfGetStringW, qlfGetUInt32, qlfGetDouble, PL_qlf_get_int64/int32/uint32/double,
  PL_qlf_put_uint32 + manifest rows.
- 7d668d0a3 test/core_lang/test_qlfb.jl: testsets for all of the above (expected values from the C text, round trips through QLF2A writers).

Functions claimed this piece: 17 (Qgetc, qlfGetInt64, qlfGetInt32, qlfGetUInt32, qlfGetDouble, qlfGetString, qlfGetStringW, qlfError,
qlfVersion, qlfIsCompatible, open_qlf_file, qlfInfo, fileContentHash, PL_qlf_get_int64, PL_qlf_get_int32, PL_qlf_get_uint32,
PL_qlf_get_double, PL_qlf_put_uint32 = 18 with put_uint32) plus constants and 3 predicates made real ($file_hash, $qlf_versions, $qlf_is_compatible).

## Left (next agent)
1. tools/mutants/QLFB.py does NOT exist yet. 27 mutant rows (each `old` counted exactly once in src/pl-qlf.jl) are in
   evidence/QLFB/mutants_pending.json as [id, label, old, new, kill-testset]; write them as `dict(id="QLFB-<id> <label>", file="src/pl-qlf.jl",
   targets=TARGETS, old=..., new=...)` like tools/mutants/QLF2A.py. TARGETS: test/core_lang/test_qlfb.jl, test/files/test_qlf_swipl.jl,
   test/core_lang/test_qlf2_classa.jl, test/core_lang/test_srcfile_qlf_leftrows13.jl. Rows for the nine earlier functions (savedXR,
   savedXRConstant, savedXRPointer, saveXRBlobType, sourceMark, writeSourceMarks, writeWicTrailer, qlfSaveFileName, freeXRSymbol) still to add.
   P5 label should read "PL_qlf_get_double negates the value".
2. Still-blocked read side (design note): int-g2's ad8ce1e82 ($qlf_sources: qlfSourceInfo, qlfFilesInfo, pushPathTranslation,
   popPathTranslation, qlfFixSourcePath, loadFileName, qlfLoadFileHash, PL_put_uint64 in pl-fli.jl) and 58073ee0e (loadXR, loadXRc, getAtom,
   getBlob, XrTable, storeXrId, qlfModuleInfo) were tried by cherry-pick and conflict structurally: int-g2 uses a Vector-of-pairs qlf_state and
   an xr_entry table, QLF2A has qlf_state{T}/path_translated{T} (linked list of atoms) and xr_table of UInt64 words with lookupXrId. They must
   be re-written against QLF2A's types (do not cherry-pick). Do these as the next piece, in the C order: qlfGetString file-name use ->
   pushPathTranslation/popPathTranslation/qlfFixSourcePath/loadFileName/qlfLoadFileHash/qlfSourceInfo/qlfFilesInfo (+ `$qlf_sources`),
   then storeXrId/loadXRc/loadXR. PL_put_uint64 from ad8ce1e82's pl-fli.jl hunk applies cleanly.
3. Duplicates to watch at integration: int-g2 has its own wic_state struct, zigzag_decode, getMagicString, FNV1A_64_*, qlfPutUInt32 copies.
4. Not yet checked: that the moved header block (after wic_state{T}(), before lookupXrId) has no use-before-definition at load time;
   `String(_qlf_cbytes(magic))` in qlfVersion; the PL_get_file_name call returns String-or-nothing as qlfInfo expects.

## Gate steps owed
fmt (JuliaFormatter Blue 92), `tools/warm.sh check`, per-file x3 for test_qlfb.jl and test/files/test_qlf_swipl.jl, test_type_discipline.jl,
`tools/pkgtest_way.sh test/core_lang/test_qlfb.jl` (then test_qlf_swipl.jl), inventory regen, mutants/QLFB at the WIP SHA, branch-gate,
term-scan grep, then gate/ + mutants/ at one SHA.

# QLFB4 piece (edit-only, nothing was run, nothing pushed)

## Commits on wip/qlfb after afac352a4
- 3a263f227 tools/mutants/QLFB.py: 63 rows (27 pending incl. P5 relabelled "PL_qlf_get_double negates the value", the nine earlier
  functions, $qlf_close/$close_wic/$map_id/$unmap_id). Every `old` counted once; TARGETS = test_qlfb.jl, test_qlf_swipl.jl,
  test_qlf2_classa.jl, test_srcfile_qlf_leftrows13.jl (all exist).
- c28133587 pl-fli.jl PL_put_uint64 (int-g2 ad8ce1e82 hunk), manifest row, test in test_qlfb.jl, mutant rows PU1-PU4.
- 096eb41ee pl-qlf.jl, written against QLF2A's qlf_state{T}/path_translated{T} (not cherry-picked): PATH_ISDIR, pushPathTranslation,
  popPathTranslation, qlfFixSourcePath, loadFileName, qlfLoadFileHash, qlfSourceInfo, qlfFilesInfo (ORIGINAL split of qlfInfo's files0
  block), Q_FILES, qlfInfo now takes `files0` (9 args: callers of `$qlf_versions`/`$qlf_is_compatible` updated), `$qlf_sources` real.
  Manifest rows for all (qlfInfo row widened to 9 args).
- 2aa28bd2c tests: test_qlfb.jl (qlfLoadFileHash; push/pop/fix/loadFileName; qlfSourceInfo/qlfFilesInfo/qlfInfo Q_FILES on file-backed
  streams built from QLF2A writers) and test_qlf_swipl.jl ($qlf_sources moved from `refused` to `real`; hand-made state file row).

## UNCOMMITTED in the working tree (the cap hit before the commit): commit these first
1. tools/mutants/QLFB.py: 40 more rows (PT1-8, PP1-2, FX1-6, LN1-2, LH1-3, SI1-7, FI1-6, QI1-4, QS1-2), file now has 107 rows; each
   `old` counted once. FX2 ("if startswith(raw, ls.save_dir)" without has_moved) is EQUIVALENT: unmoved state has save_dir = load_dir =
   "" so the rewrite is the identity: add `equivalent="src/pl-qlf.jl qlfFixSourcePath: unmoved dirs are empty, the rewrite is the identity"`
   (check the key form in tools/mutants/LEFTROWS13.py first).
2. test/core_lang/test_qlfb.jl: ld.messages count assertions around popPathTranslation (unmoved: same; moved: grows, since
   `$translated_source/2` is undefined in the unbooted db and the call's failure is reported). If the kernel reports differently, adjust
   the assertion (a gate run decides).
Commit message prefix: TEST: / ADDED:, ends with the Co-Authored-By line.

## Functions claimed in QLFB4: pushPathTranslation, popPathTranslation, qlfFixSourcePath, loadFileName, qlfLoadFileHash, qlfSourceInfo,
PL_put_uint64, `$qlf_sources` (PRED_IMPL) = 8 (+ qlfFilesInfo, an ORIGINAL helper, not counted). Before this piece QLFB claimed 18.

## Left
- The XR reader: storeXrId, loadXRc, loadXR, getAtom, getBlob, getBlobType, qlfModuleInfo ($qlf_module): rewrite against QLF2A's
  xr_table (UInt64 words, lookupXrId) per the design note above; not started.
- $qlf_sources has no swipl oracle row: probe swipl 18168e62 on the hand-made bytes of test_qlf_swipl.jl (header + saved path + F/L/D
  entries + index) and pin the answer (the dispatcher owns that probe).
- Unchecked by any run: file-backed streams in _qb_reader (Sopen_file returns (stream, errno)); `_PL_get_arg(ld, i, t, a)` argument
  order; `PL_get_name_arity` on a list cell answers ('[|]', 2); PL_put_term(ld, dst, src) order; `LK.sym_text`; qlfInfo's early
  `rval` when `ok` is false.
- Duplicates to watch at integration (item 3 of the older note) still stand.

## Risks
- pushPathTranslation's DirName/common-tail loop was traced by hand for /old/sub vs <d>/new/sub (load_dir "<d>/new/", save_dir "/old/").
- popPathTranslation calls the undefined `$translated_source/2` in tests; if PL_call_predicate raises instead of returning false the
  test's `ld.messages` assertion may need a different witness.

## Gate steps owed
Commit the two working-tree edits, then: fmt (Blue 92; several new code lines in pl-qlf.jl exceed 92), `tools/warm.sh check`, per-file x3
for test_qlfb.jl and test/files/test_qlf_swipl.jl, test_type_discipline.jl, `tools/pkgtest_way.sh test/core_lang/test_qlfb.jl` then
test_qlf_swipl.jl (one at a time), inventory regen, mutants/QLFB at the WIP SHA, branch-gate, term-scan grep, gate/ + mutants/ at one SHA.
Daemon status: this agent never used a daemon.
