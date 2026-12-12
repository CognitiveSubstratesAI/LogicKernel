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
