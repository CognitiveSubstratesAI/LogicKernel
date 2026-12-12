# QLF2A state (edit-only port of the 26 class-A functions of src/pl-qlf.c)

Worktree ~/code/lk-lane-qlf2, branch wip/qlf2a (NOT wip/qlf2: that name is an older, unrelated branch at 319871abf, checked out in ~/code/lk-qlf2),
base 6852d28f65f2f4cd2a2890f22004389d76a6f6ae. Local only, NOT pushed.

## Done: all 26 functions, 3 code commits (src/pl-qlf.jl only, appended after the PL_predicates_from_wic table)
- a27926156 zigzag_decode, qlfGet4BytesInt, qlfPut4BytesInt, qlfPutUInt32, qlfPutString, qlfPutStringW, getMagicString, putMagic,
  hashStreamContent (+ STR_NOLEN, FNV1A_64_OFFSET, FNV1A_64_PRIME; helper _qlf_cbytes)
- 24570e43f clauseFlags, predicateFlags, src_file_status (+ PRED_*, CLAUSE_* constants)
- 6c2ba149f initXR, destroyXR, lookupXrId, initSourceMarks, closePredicateWic, qlfLoadError_ctx, init_rlabels, exit_rlabels, push_rlabel,
  init_wlabels, exit_wlabels, freeMapping, get_id, runInitialization (+ structs wic_state{T}, xr_table, qlf_state{T}, path_translated{T},
  source_mark, vm_rlabel, vm_rlabel_state, vm_wlabel, vm_wlabel_state; xr_table(previous) and wic_state{T}() constructors)

## NOT done (next agent): the TEST file and manifest rows
- No test row written yet. Plan: test/core_lang/test_qlf2_classa.jl modelled on test/core_lang/test_srcfile_qlf_leftrows13.jl
  (header `# TERM TYPES PER CHUNK: ALL — src/pl-qlf.jl ...`, include term_under_test.jl, rules_common.jl; helpers _sq_db, _sq_bytes via
  LK.Sopenmem; read side via LK.Sopen_string(bytes, n, "r")). Rows per function (expected values from the C text, comment each):
  zigzag_decode (0->0, 1->-1, 2->1, 3->-2, 0xffff..ffff -> typemin(Int64); round trip with zigzag_encode), qlfGet4BytesInt (bytes 00 00 01 02 -> 258;
  ff ff ff fe -> -2; 80 00 00 00 -> typemin(Int32)) and qlfPut4BytesInt bytes, qlfPutUInt32 (0 -> 80; 127 -> ff; 128 -> 00 81; typemax -> 7f 7f 7f 7f 8f),
  qlfPutString (length varint then bytes; STR_NOLEN stops at NUL), qlfPutStringW (UInt32 vector with a code point > 0x7f: count, then UTF-8
  bytes; fd.encoding restored), getMagicString (reads "abc\0"; maxlen 3 -> nothing (quirk: NUL in last slot); EOF -> nothing), putMagic (bytes + 0, returns true),
  hashStreamContent (empty -> FNV1A_64_OFFSET; "a" -> 0xaf63dc4c8601ec8c, known FNV-1a 64 of "a"; error stream -> 0), clauseFlags (a fact via _radd! has UNIT_CLAUSE -> 0x01;
  set cl.flags to each of SSU_COMMIT_CLAUSE/SSU_CHOICE_CLAUSE/CL_HEAD_TERMS -> 0x02/0x04/0x08), predicateFlags (def.flags bits; kernel class: P_LOCKED and not HIDE_CHILDS
  -> PRED_SYSTEM, else PRED_SYSTEM|PRED_HIDE_CHILDS), src_file_status (isfile/system four combos -> Int('s'/'u'/'S'/'U')),
  xr_table + lookupXrId (set blocks directly: id 1..7 in preallocated; id 8 -> blocks[4][1]), initXR/destroyXR/initSourceMarks/closePredicateWic on wic_state{_R}()
  (closePredicateWic writes 'X' to a memory stream and clears currentPred), push_rlabel order (descending ids), init/exit_wlabels, freeMapping (returns nothing),
  qlfLoadError_ctx (ErrorException text "[FATAL ERROR: <file>: QLF format error at index = N (f:l)]"), get_id (atom -> atom; f(a) -> (name,1); unbound -> nothing),
  runInitialization (nothing -> false; a file whose '$run_initialization'/2 exists on a booted db -> true).
- Manifest rows in test/static_analysis_manifest.jl next to the LEFTROWS13 block (~line 6059): type-free entries
  (LK.zigzag_decode, Tuple{UInt64}, false), (LK.qlfGet4BytesInt, Tuple{LK.IOSTREAM}, false), (LK.qlfPut4BytesInt, Tuple{Int32, LK.IOSTREAM}, false),
  (LK.qlfPutUInt32, Tuple{UInt32, LK.IOSTREAM}, false), (LK.hashStreamContent, Tuple{LK.IOSTREAM}, false), (LK.putMagic, Tuple{String, LK.IOSTREAM}, false),
  (LK.getMagicString, Tuple{LK.IOSTREAM, Vector{UInt8}, Int}, false), (LK.freeMapping, Tuple{UInt64, UInt64}, false), the label-state functions;
  per-type rows (_M1.._M3 blocks) for get_id, runInitialization, predicateFlags, clauseFlags, src_file_status if the manifest lists per type.

## Points for the gate
- Struct types in pl-qlf.jl: check `test/test_type_discipline.jl` accepts `wic_state{T}` fields; `Table{Nothing, typeof(freeMapping)}` needs freeMapping defined before (it is).
- get_id is faithful to a C quirk: `*id = f` after the colon2 branch overwrites the procedure's definition (comment in the code).
- freeMapping and the XR/id tables carry no free hook (no atom GC; freeXRSymbol (class B) belongs to a later step).
- Gate steps left: tests + manifest rows, fmt (JuliaFormatter, margin 92), check, per-file x3, type discipline, inventory regen (docs/port_inventory.md),
  pkgtest_way for the new test file, mutants/QLF2A (tools/mutants/*.py with TARGETS = the new test file and test_srcfile_qlf_leftrows13.jl).
- A daemon is not in use by this lane (edit-only).

## QLF3 update (2026-12-12, edit-only, context cap hit at the end)
Commits on wip/qlf2a (local, NOT pushed), after 3dee64b27:
- 9c6d9630d TEST test/core_lang/test_qlf2_classa.jl (+ evidence/QLF2A/oracle_qlf_bytes.txt: swipl 10.1.20 qlf head/tail bytes, FNV vectors)
- 826a8c37c ADDED manifest rows (typed block after qlfCleanup in `_manifest_index`, type-free block after mpz_hdr_size)
- next commit: tools/mutants/QLF2A.py (37 mutants, every `old` counted exactly once in src/pl-qlf.jl by a script; 1 declared equivalent H5)
Test file: 26 function groups, all three term types (header present), nothing run. Oracle rows: magic line (getMagicString/putMagic) and the two
4-byte part marks 0x5a, 1 (qlfGet4BytesInt/qlfPut4BytesInt) against swipl's own .qlf bytes; FNV-1a vectors from the published values + python loop.
TO DO (small, next agent):
1. test_qlf2_classa.jl, getMagicString testset, in the EOF case ("ab", buf zeros(8), maxlen 8) add after `=== nothing`:
   `@test buf[3] == 0xff` and `@test buf[4] == 0x00`  (kills mutant QLF2A-M3; without it M3 survives).
2. Risks read by eye, no problem found: wic_state{T}() has 18 args = 18 fields; `Table{Nothing, typeof(freeMapping)}` is after freeMapping and
   `newHTable(16, nothing, LK.freeMapping)` has exactly that type (row in the test file checks fieldtype); initXR's `newHTable(256)` is Table{Nothing,Nothing}.
   Not verified by running: Stell on a Sopen_string stream (row copies LEFTROWS13's `s.position = s.posbuf; s.posbuf.byteno = N` trick),
   Sputcode to a Sopenmem stream with ENC_UTF8, get_id of `user:p(a)` on an unbooted db, runInitialization with a system fact.
3. Gate steps left: fmt (many test lines exceed margin 92: JuliaFormatter will reflow), check, per-file x3 of test_qlf2_classa.jl, test_type_discipline,
   inventory regen (docs/port_inventory.md), tools/pkgtest_way.sh test/core_lang/test_qlf2_classa.jl, push mutants/QLF2A at the WIP SHA, term-scan grep, gate push.
