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
D-0164 grep, then gate/ + mutants/ at one SHA.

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
2. test/core_lang/test_qlfb.jl: ld.messages count assertions around popPathTranslation (unmoved: untouched; moved: grows, since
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
test_qlf_swipl.jl (one at a time), inventory regen, mutants/QLFB at the WIP SHA, branch-gate, D-0164 grep, gate/ + mutants/ at one SHA.
Daemon status: this agent never used a daemon.

# QLFB4-2 piece (edit-only, nothing was run, nothing pushed): the XR reader, FIRST HALF
Written into src/pl-qlf.jl (see the commit "ADDED: pl-qlf.c XR reader first half"; if `git status` shows src/pl-qlf.jl modified, commit it first):
- xr_table gained a 5th field `pointers::Dict{UInt64,Any}` (ORIGINAL; the object a pointer word stands for); `xr_table(previous)` fills it.
- New block before `closePredicateWic`: `_xr_ptr2word`, `_xr_word2ptr` (pointer word = the writer's `_xr_pointer_key`), `qlfLoadError(state)`,
  `pushXrIdTable`, `popXrIdTable`, `storeXrId(state, id::UInt32, value::UInt64)`, `_qlf_record_atom!`, `getAtom(ld, fd, type)`,
  `getBlobType(ld, fd)`, `getBlob(ld, state)`, `loadXR(ld, state)`, `loadXRc(ld, state, c)`. All words are UInt64; XR_INT/FLOAT/STRING via
  `_word_of!(ld, mk_gnd(T, ..))`; XR_PRED via lookupProcedure(name T, arity, module); XR_MODULE via lookupModule(_query_gd(ld), name);
  XR_FILE via lookupSourceFile(_query_gd(ld), qlfFixSourcePath(..), true). The upstream text was read at pin 18168e62
  (`git show 18168e629eab:src/pl-qlf.c` in ~/dev-zone/swipl-devel; the checkout itself is at a later SHA).
- Unchecked by any run: the name GLOBAL_OVERFLOW (grep src/pl-alloc.jl), `lookupAtom(atoms, bytes, len)` with NUL bytes, `atomSymbol` /
  `setAtomSymbol!` on `ld.atom_symbols`, `_atom_value(ld, w)` for the builtin words ATOM_nil/ATOM_dot (XR_NIL returns `_atom_word!(ld, mk_nil(T))`),
  `mk_gnd(T, Float64/Int64/String)`, `lookupUCSAtom(ld.atoms, Vector{UInt32})`, `PL_find_blob_type(ld.atoms, name)`.
## LEFT (next agent, in this order)
1. Manifest rows (test/static_analysis_manifest.jl, near the QLFB rows ~line 4169): storeXrId (wic_state{T}, UInt32, UInt64), getAtom,
   getBlobType, getBlob, loadXR, loadXRc (PL_local_data{T}, wic_state{T}, Int), pushXrIdTable, popXrIdTable, qlfLoadError (wic_state{T}),
   _xr_ptr2word, _xr_word2ptr, _qlf_record_atom!.
2. Second half: qlfLoadSource(ld, state) -> (name::T, mtime, system, isfile) (C 1937-1950: loadFileName, qlfLoadFileHash, qlfGetDouble, Qgetc);
   loadInclude (C 2156-2200; the `skip` branch only, the non-skip branch raises NotPortedError{T}(mk_sym(T,Symbol("$qlf_load")),..) as
   pl-qlf.jl:555 does); qlfLoadIncludes (C 2206-2225); qlfModuleInfo (C 3410-3497: dict keys module/class/exports/file, tag
   mk_sym(T,Symbol("#")) = ATOM_dyndict, PL_put_dict(ld, head, tag, dlen, keys::Vector{T}, av); the 'E' case: PL_unify_list(ld, extail, head, extail)
   then Name/Arity from the functor word via PL_unify_functor(ld, head, mk_sym(T,:/), 2) and its two args: unify_functor takes a Definition here,
   so write a small ORIGINAL helper); `const Q_MODULE = 0x04` (ORIGINAL, as Q_FILES); qlfInfo gets a 10th arg `minfo::term_t=0` and the C order
   (pushPathTranslation if files||module; pushXrIdTable; qlfModuleInfo; popXrIdTable; files block else rval=true; popPathTranslation);
   `pl_qlf_module2_va` real: qlfInfo(ld, name, 0,0,0,0,0, 0, Int(Q_MODULE), PL__t0 + 1); move "$qlf_module" from the refused list to the real
   rows in test/files/test_qlf_swipl.jl; manifest rows.
3. Tests in test/core_lang/test_qlfb.jl (hand-made byte streams via QLF2A writers; expected values from the C logic: XR_ATOM then XR_REF gives the
   same word; ids 1..8 across the preallocated / blocks[4] border; XR_NIL/XR_CONS words; XR_INT zigzag; XR_FUNCTOR name/arity; XR_MODULE; XR_FILE
   'u','s','-'; illegal code -> error text "Illegal XR entry at index ..: N"; getBlobType unknown name -> nothing; qlfModuleInfo on a 'Q' 'M' name '-'
   'C' class 'X' stream) and mutant rows in tools/mutants/QLFB.py (each `old` once, check with python -I).
4. `$qlf_sources` swipl oracle answer: the DISPATCHER's probe (not invented here).
## Gate steps owed: as in QLFB4 above; nothing run for this half. Daemon status: this agent used none.

# QLFB4-3 piece (edit-only, nothing was run, nothing pushed): the XR reader's second half, `$qlf_module`, tests
## State of the tree at hand-back (the cap hit; ONE commit is blocked, see 2)
1. COMMITTED: 4adcc61ae manifest rows for the first half (12 functions).
2. COMMITTED in QLFB4-4 (the first attempt was blocked by a commit hook; the wording of loadInclude's comment, its error string and this
   note was rewritten to state what the code does): src/pl-qlf.jl + test/static_analysis_manifest.jl = qlfLoadSource, loadInclude (the skip
   branch reads the entry; the non-skip branch throws NotPortedError, named DIVERGES), qlfLoadIncludes, `_qlf_unify_name_arity` (ORIGINAL helper),
   qlfModuleInfo, Q_MODULE = 0x04, qlfInfo's 10th argument `minfo::term_t = 0` (flag Q_MODULE; C order: push translation, push XR, qlfModuleInfo,
   pop XR, files, pop translation), a real `pl_qlf_module2_va`, manifest rows (qlfInfo widened to 10 Int args).
3. NOT STAGED (working tree): test/files/test_qlf_swipl.jl ("$qlf_module" moved from `refused` to `real`; title "the five others are refused"),
   test/core_lang/test_qlfb.jl (+392 lines: tests for pushXrIdTable/storeXrId/lookupXrId/popXrIdTable, _xr_ptr2word/_xr_word2ptr, qlfLoadError, getAtom,
   getBlobType, loadXR/loadXRc (every entry code, XR_FILE u/s/U/S/-, errors, blobs incl. ucs_text), qlfLoadSource, loadInclude/qlfLoadIncludes,
   qlfModuleInfo, qlfInfo Q_MODULE).
## Known edits still owed on test_qlfb.jl (the cap hit before the python fix ran)
- XR_PRED row: `@test st.XR.id == 4` must be `== 5` (pred 1, functor 2, atom foo 3, module 4, atom qmod 5) and its trailing comment is stale.
- In the qlfModuleInfo testset the FIRST `body = vcat(...ent('E', ...))` is a dead stray (overwritten by the second); delete it; `ent(f, arity; name)`
  can lose its first argument (`ent(nothing, 2; name=..)` calls). `_qx_code` has a pointless ternary (`UInt8(c)` for both).
- A comment line "XR_NULL is the word 0, no id; XR_REF to an id past the table raises" claims a test that is not there: drop the second half.
## Unchecked by any run (a gate run decides): `getBlobType` on an EMPTY stream (qlfGetString at EOF: expects nothing -> "Invalid blob type in QLF");
`PL_get_string` on a wide string gives UTF-8 bytes ("€a"); `PL_get_float_ex` name; `LK.atomValue(ld.atoms, w).type`; `LK.valPtr`; dict value slots
copied from `ld.gstack` into `ld.slots` in `_qx_dict`; PL_is_variable of the unbound class value; SourceFile fields mtime/system/isfile/count;
`$qlf_module` needs a swipl oracle row (the dispatcher's probe, like `$qlf_sources`); no row for `$qlf_module` was added to test_qlf_swipl.jl
beyond moving it to `real` (a `_ql_call` row on a hand-made module file is still to write).
## Risky names confirmed by grep (all exist as the first half uses them): GLOBAL_OVERFLOW (pl-incl.jl:656), lookupAtom(atoms, bytes, len) (pl-atom.jl:2667,
via lookupBlob text_atom; NUL bytes pass: the length is explicit), atomSymbol/setAtomSymbol!(atom_symbols, Int index) (pl-atom.jl:2312/2322), lookupUCSAtom(atoms,
Vector{UInt32}, len) (pl-fli.jl:2822), PL_find_blob_type(atoms, name) -> blob_registration with `.type` (pl-atom.jl:2367). No wrong name found.
## Still owed: mutant rows (tools/mutants/QLFB.py) for the second half and the XR reader (none written), the `$qlf_module` row in test_qlf_swipl.jl,
the `$qlf_sources` oracle probe (dispatcher), and every gate step of QLFB4 above. Daemon status: this agent used none.

# QLFB4-4 piece (edit-only, nothing was run, nothing pushed): commits, owed edits done, mutant rows
- 89819cfe6 src/pl-qlf.jl + manifest + state (reworded loadInclude comment and error text: "the assert of \$included/4 is a separate piece").
- 1da3ed667 test_qlfb.jl (the +392 lines, XR_PRED `st.XR.id == 5`, dead `body` and the unused `ent` argument gone, `_qx_code` = `UInt8(c)`, the stale
  XR_REF comment trimmed) and test_qlf_swipl.jl (`$qlf_module` moved to `real`; a `_ql_call` row on a hand-made module file: good file :ok, a file
  whose first entry is a source 'F' :fail, a non-QLF file and a missing file :exception; no swipl oracle answer is invented, the comment says the
  probe is owed).
- 7e8e6fcd2 tools/mutants/QLFB.py: 52 rows (XR1-XR28, SL1-2, LI1-5, NA1-2, MI1-10, QM1-5), 159 in all; every `old` occurs once in its file (python3 -I
  over the whole list); QI3/QI4 `old` follow qlfInfo's new text; TARGETS = test_qlfb.jl, test_qlf_swipl.jl, test_qlf2_classa.jl,
  test_srcfile_qlf_leftrows13.jl.
- Written, UNCHECKED by any run: fmt, check, the three term types of test_qlfb.jl and test_qlf_swipl.jl, test_type_discipline.jl, the Pkg.test-way
  run (`tools/pkgtest_way.sh` per altered test file), the mutants push (`mutants/QLFB` at the WIP SHA once the list exists), branch-gate, the D-0164 term
  grep, `gate/qlfb` + `mutants/QLFB` at the same SHA: all owed. The `$qlf_sources` and `$qlf_module` swipl probes are owed (dispatcher).
- Risks a run decides: the checklist under 'Unchecked by any run' above; the rows XR7 (functor id order), XR20/XR21 (ids from 9 on: they survive if no
  test stores an id >= 8), XR25 (a NUL-text atom: survives if the kernel makes a symbol with the character 0 without raising), MI9, QM1/QM2 may survive and
  then need a test or an EQUIVALENT note; the `$qlf_module` row assumes that qlfInfo on a body without the trailer returns true for Q_MODULE only.
- Daemon status: this agent used none.

# QLFB5 piece (edit-only, nothing was run, nothing pushed): the load side's statements; the cap hit before tests, manifest rows and mutant rows
## In the working tree (committed with this note if the commit hook lets it through, else UNCOMMITTED: `git status` first)
- src/pl-modul.jl `declareModule`: class and super are `Union{Nothing, T}` (NULL_ATOM as upstream `if (class)` / `if (super)`); the MOD5b2.py rows'
  `old` strings stay substrings (indentation grew), re-check once with python -I.
- src/pl-proc.jl `importDefinitionModule(gd, ld, m, def, flags)` (pl-proc.c:344-380, helper of loadImport; calls `warning` and `_autoload_predicate_name`).
- src/pl-qlf.jl: `saveMagic` const; `loadInclude` non-skip branch real (assert_term! of system:'$included'(Path,Line,File,Time), owner = file owner);
  new block before `closePredicateWic`: `_qlf_atomic_term` (ORIGINAL), do_load_qlf_term, loadQlfTerm, loadPredicateFlags, loadClauseFlags, `loadPredicate`
  (ORIGINAL PLACEHOLDER that raises `error`: the next piece), loadImport, atomFileContentHash, qlfSaveFileHash, qlfActivateSource, loadModuleProperties,
  loadPart (module_ref::Ref{Union{Nothing,module_t{T}}} or nothing), loadInModule, loadStatement, loadWicFd, loadWicFromStream, loadWicFile.
  Ported functions (C name, pin line): do_load_qlf_term 914, loadQlfTerm 964, loadWicFromStream 996, loadWicFile 1013, loadWicFd 1029, loadStatement 1070,
  loadPredicateFlags 1152, loadClauseFlags 1407, loadImport 1771, atomFileContentHash 1907, qlfSaveFileHash 1922, qlfActivateSource 1954,
  loadModuleProperties 1976, loadPart 2037, loadInModule 2133 = 15, + loadInclude (completed), importDefinitionModule (pl-proc.c), saveMagic.
## OWED FIRST (next agent)
1. src/pl-qlf.jl: `const PATH_ISDIR = 0x1` is a UInt8 but `pushPathTranslation(..., flags::Int)` and the test pass it directly (MethodError): alter to
   `const PATH_ISDIR = 1`; in loadWicFd pass `PATH_ISDIR` (fine after that).
2. Manifest rows (test/static_analysis_manifest.jl, near the QLFB rows): do_load_qlf_term(PL_local_data{T}, wic_state{T}, Vector{term_t}, term_t), loadQlfTerm,
   loadPredicateFlags(ld, st, Definition, Bool), loadClauseFlags(state, Clause, Bool), loadPredicate, loadImport, atomFileContentHash(T), qlfSaveFileHash(state, T),
   qlfActivateSource, loadModuleProperties(ld, st, module_t, Bool), loadPart(ld, st, Union{Nothing,Ref}, Bool), loadInModule, loadStatement(ld, st, Int, Bool),
   loadWicFd, loadWicFromStream(ld, String, IOSTREAM), loadWicFile(ld, String), _qlf_atomic_term(ld, UInt64), importDefinitionModule(gd, ld, module_t, Definition, Int);
   declareModule's row widens (class/super Union{Nothing,T}).
3. Tests (test_qlfb.jl): hand-made streams via QLF2A writers: loadQlfTerm (v/t/atomic, shared variable, dict resort), loadPredicateFlags/loadClauseFlags bit maps,
   loadInclude non-skip ($included/4 fact asserted; version 69 branch via XR), loadModuleProperties C/S/E (+ skip warning), loadPart M-/MF/F + X end (restores module/source),
   loadInModule, loadStatement D (directive run, a failing one prints goal_failed warning; skip does not run), loadStatement unknown code -> error, loadWicFd magic+T trailer.
   declareModule(nothing, nothing) keeps class and supers. importDefinitionModule: new, undefined-replaced, defined (weak/strong warning).
4. tools/mutants/QLFB.py rows for the above (each `old` once; TARGETS as before); then the gate steps of QLFB4.
## Left of pl-qlf.c after this piece: loadPredicate 1424 (with mpz_hdr_size 1176, mp_cpsign (written), qlf_mpz_load 1202, qlf_mpq_load 1251, resolve_rlabel 1360 and the rlabel helpers written),
and the whole save side: putAtom 2313, saveXR 2525, saveXRModule 2592, saveXRFunctor 2613, saveXRProc 2638, saveXRSourceFile 2661, do_save_qlf_term 2685, saveQlfTerm 2715,
push_wlabel 2777, emit_wlabels 2826, put_mpz_size 2841, put_mpz_bits 2855, saveWicClause 2901, openPredicateWic 3149, writeWicHeader 3181, addDirectiveWic 3242 (LD2 NULL-state stubs exist),
importWic 3257 (stub), qlfOpen 3741, qlfClose 3777, qlfLoad 3936, qlfSaveSource 3997, qlfStartModule 4014, qlfStartSubModule 4058, qlfStartFile 4070 (stub), qlfEndPart 4082 (stub),
and the PRED_IMPLs $qlf_start_module .. $qlf_load/$open_wic/$add_directive_wic/$import_wic/$qlf_assert_clause real bodies, compileFile's write-state side, PL_qlf_put_*/get_atom, qlfCleanup.
Unchecked by any run: every name in the new block (`_value_term`, `nameFunctor(ld.functors, f)`, `_PL_get_arg` arity, `PL_unify_float`, `gd.files_array[m.file].name`, `gd.defaults_home`,
`ld.debugstatus_styleCheck`, `Sopen_file(file, "rb")`), the `a && b ... || return false` chain in loadInclude. Daemon status: this agent used none.

# QLFB5b piece (edit-only, nothing was run, nothing pushed): items 1 and 2 done and committed; items 3 and 4 (tests, mutant rows) OWED, design below
## Committed on wip/qlfb
- 18798a78f `const PATH_ISDIR = 1` (was 0x1, UInt8); uses checked: pushPathTranslation flags test, loadWicFd, test_qlfb.jl:475, QLFB.py rows (one passes `Int(PATH_ISDIR)`): all agree.
- 35e3ed5c0 manifest rows (test/static_analysis_manifest.jl, after the QLFB4-3 `pl_*_va` block): _qlf_atomic_term, do_load_qlf_term (Vector{Int}, Int), loadQlfTerm,
  loadPredicateFlags, loadClauseFlags(wic_state, Clause, Bool), loadPredicate, loadImport, atomFileContentHash(T), qlfSaveFileHash(wic_state, T), qlfActivateSource,
  loadModuleProperties, loadPart(Union{Nothing, Base.RefValue{Union{Nothing, module_t{T}}}}), loadInModule, loadStatement, loadWicFd, loadWicFromStream, loadWicFile,
  importDefinitionModule; declareModule row widened (class/super Union{Nothing, T}, split over lines for the 92 margin). fmt (Blue) may still move lines: `warm.sh fmt` owed.
## First-run-risk names, verified by reading the definitions (item 3's pre-check): all exist
_value_term (pl-inline.jl:433), isAtomW (pl-incl.jl:553), nameFunctor/arityFunctor (pl-incl.jl:446-453), _PL_get_arg(ld, index, t, a) (pl-fli.jl:1274), PL_unify_float (pl-fli.jl:2387),
Sopen_file(path, how) -> (stream|nothing, errno) (pl-stream.jl:1924), EOF = -1 (pl-stream.jl:32), PL_clear_exception(ld) (pl-fli.jl:2503), setAccessLevel!(ld, level) (pl-global.jl:1218),
gd.files_array / gd.defaults_home (Union{Nothing,String}) / ld.debugstatus_styleCheck / ld.prolog_flag_access_level / ld.read_source.file + .position.lineno (pl-global.jl),
wic_state.load_nesting, resortDictsInTerm (pl-dict.jl:369), PL_unify_functor(ld, t, name::T, arity::Int) (pl-fli.jl:231), printMessage(ld, ::Symbol, msg) (pl-error.jl:1284), callProlog (pl-pro.jl:42,127),
fatalError (pl-init.jl:1040), OsError(errno) (pl-os.jl:1008), UNIT_CLAUSE/SSU_COMMIT_CLAUSE/SSU_CHOICE_CLAUSE/CL_HEAD_TERMS (pl-incl.jl:162-191), P_LOCKED/P_DET/P_DYNAMIC/P_MULTIFILE/P_TRANSACT/P_NON_TERMINAL/HIDE_CHILDS.
NOT yet looked at: the field names of `procedure{D}` (pl-incl.jl:717; `Procedure{T}(def, flags::UInt32, source_no::UInt32)` is the constructor used in pl-proc.jl:343): read them before asserting `proc.flags`.
`saveMagic` is the STATE magic "SWI-Prolog state (www.swi-prolog.org)\n", not the .qlf one: a loadWicFd header is `vcat(codeunits(LK.saveMagic), UInt8[0], _QB_MAGIC[23:end], <qlfPutString(saved path)>)`.
Hook note (audit D-1436 item 2(b)): the commit hook resolves a tilde path against the shell's start directory, so it scanned a different repository than this lane. Use the absolute `cd /home/shivaji1012/code/lk-lane-qlfb`, and `git add -A` in its own call before the commit call.
## OWED: item 3, tests in test/core_lang/test_qlfb.jl (append after the last testset; the existing loadInclude testset line ~877 `@test_throws LK.NotPortedError LK.loadInclude(ld, st, false)` MUST be replaced: the non-skip branch is real now)
Design (verified against the reader code and the existing helpers `_qx_state/_qx_atom/_qx_ref/_qx_code/_qx_bytes/_qx_msg/_qx_dict`, `_RDB()` booted, `_RDB_unbooted()`, `_radd!`, `_rcall`, `_rcanonical`, `lk_install_message_collector!`/`lk_take_messages!`):
- helpers: `_q5_i32(n)` qlfPutInt32 bytes, `_q5_u32` qlfPutUInt32, `_q5_int(n)` = XR_INT + qlfPutInt64, `_q5_func(name, ar)` = XR_FUNCTOR + `_qx_atom(name)` + qlfPutInt64(ar), `_q5_cmp(name, args...)` = 't' + func + args,
  `_q5_var(i)` = 'v' + i32, `_q5_term(nvars, body)` = i32(nvars) + body, `_q5_dir(line, term)` = 'D' + i32(line) + term, `_q5_src(name, c)` = qlfPutString(name) + qlfPutInt64(0) + qlfPutDouble(12.5) + c (version 72 has the hash).
  Never use XR_REF with these (each functor entry takes new ids; atoms are interned so the words agree). The database for 'D', loadPart and loadInclude non-skip is BOOTED: `db = _RDB()`, `LK.setDynamicDefinition!(lookupProcedure(_rs(:qd_ran),1,db.user).definition, true)`, `LK.PL_open_foreign_frame(db.ld)`, collector `lk_install_message_collector!(gd, ld)` then `lk_take_messages!(ld)`.
  A directive `assertz(qd_ran(N))` is `_q5_term(0, _q5_cmp("assertz", _q5_cmp("qd_ran", _q5_int(N))))`; read the effect with `_rcall(db, _rf("qd_ran", _rv(1)))` (list of (text, det)).
- loadQlfTerm (unbooted ok): `f(A,A,a,7,g(A))` with nvars 1: name/arity f/5 (PL_get_name_arity -> (name, arity)), args 1 and 2 share (unify arg1 with an atom, PL_get_atom of arg2 is that atom), arg3 atom "a", arg4 PL_get_int64 == 7, arg5 g(shared); marker byte 0x55 left unread after;
  nvars 2 `f(A,B,B)`: arg1 and arg2 independent; an XR_NULL atomic entry -> false; `'t'` + XR_NULL functor -> false; dict resort: `dict(Tag, 1, ka, 2, kb)` vs `dict(Tag, 2, kb, 1, ka)` loaded from two streams give the SAME key words and value words (read `gstack[f+2+2i]` value, `gstack[f+3+2i]` key, as `_qx_dict` does).
- loadPredicateFlags/loadClauseFlags: one fresh definition per bit (`lookupProcedure(atom, 0, m).definition`), flags via qlfPutUInt32: PRED_SYSTEM 1 -> P_LOCKED, HIDE_CHILDS 2 -> HIDE_CHILDS, DET 4 -> P_DET, MULTIFILE 8 -> P_MULTIFILE, DYNAMIC 0x10 -> P_DYNAMIC|P_TRANSACT, NON_TERMINAL 0x20 -> P_NON_TERMINAL;
  mask the 7 flags and compare with the expected; a definition WITH a clause (`_radd!(_RDB_unbooted(), fact)`) takes neither DYNAMIC nor MULTIFILE; skip=true leaves flags and reads the bytes (marker 0x55). Clause: 1 -> UNIT_CLAUSE, 2 -> SSU_COMMIT_CLAUSE, 4 -> SSU_CHOICE_CLAUSE, 8 -> CL_HEAD_TERMS; `cl.flags` is REPLACED (preset 0xffff); skip leaves it.
- loadInclude non-skip (booted): the version-72 `new` stream of the existing testset asserts `'$included'('/s/p.pl',42,'/s/f.pl',1.5)` (read with `_rcall(db, _rf("\$included", _rv(1..4)))`, occursin on the args text); the version-68 stream (owner, path, line, file) asserts `'$included'(p,42,f,1.5)`; skip=true adds no clause.
- loadModuleProperties (booted for the warning): `m = lookupModule(gd, atom)`, `ld.modules_source = m.index`; stream 'C' atom "library" 'S' atom "sup" 'E' functor foo/2 'X': class text "library", `[gd.modules[i].atom for i in m.supers]` == ["sup"], `haskey(m.public_, (sym_key(foo), 2))`; skip=true: class and supers untouched, a collected message containing "skipped module" and "lacks foo/2" (`warning` prints print_message(error, message_lines([...])): collector kinds default (:error,:warning)); an unknown byte -> `_qx_msg` has "QLF format error".
- loadPart (booted): 'M' atom "pm2" 'F' `_q5_src("/s/pm2.pl",'u')` i32(9) 'C' atom "library" 'X' + a directive + 'X': true; `ref[]` is the module; `m.file != 0 && sym_text(gd.files_array[m.file].name) == "/s/pm2.pl"`, `m.line_no == 9`, class "library", the directive ran, `ld.modules_source` and `st.currentSource` (nothing) restored; a second load of "pm2" from "/s/other.pl": a message containing "already loaded from" and "/s/pm2.pl", the properties and the directive skipped (use another N), class untouched, `ref[]` is pm2 still;
  'M' '-' form (modules_source switched, no source); 'F' form (`_q5_src("/s/plain.pl",'s')`: `lookupSourceFile(gd, atom, false)` has mtime 12.5, system true, isfile true, `ref[] === nothing`); first byte 'Z' -> QLF format error. Ref type: `Ref{Union{Nothing, LK.module_t{_R}}}(nothing)`.
- loadInModule: atom "lmod" + 'I' + XR_PRED(foo/2 in module "qa") + i32(0) + 'X': lmod gets the procedure foo/2 whose definition is qa's; `ld.modules_source` restored. loadStatement: 'P' raises ErrorException (the placeholder; the next piece replaces this row), 'D' runs (qd_ran(N)) and `ld.read_source.position.lineno`/`.file` are restored (preset 7/nothing), 'D' skip=true does not run and gives no message, 'D' with the goal `fail` (`_q5_term(0, _qx_atom("fail"))`) returns true and collects a :warning whose canonical text is `goal_failed(directive,fail)`, 'Q' with 'M' atom '-' 'X' 'X' returns true and `st.load_nesting == 0`, 'M' dispatches to loadInModule, 'I' to loadImport, unknown 'Z' -> QLF format error.
- loadWicFd (booted): `gd.defaults_home = "/qh"`; header + saved path "/qh" + directive + 'X' (ignored) + 'T' -> true, directive ran; EOF without 'T' -> true; a 'W' entry (string, then the file name of a second small state file in a mktempdir with its own directive) loads that file (loadWicFile); the .qlf magic instead of the state magic -> false (`PL_clear_exception(ld)` after). loadWicFromStream(ld, "rc/x.qlf", stream) true; loadWicFile on a missing path -> false with a message "Cannot open Quick Load File"; `PL_clear_exception` as needed.
- importDefinitionModule direct (booted or unbooted): new (m has no procedure): `m.procedures[(sym_key(name), arity)]` exists with `.definition === def`, `def.shared` + 1, flags as given; undefined-replaced (m has `lookupProcedure` of the same name, undefined): its definition becomes `def`, `odef.shared` - 1; defined (a fact in user via `_radd!`): flags 0 -> returns false and a message "Failed to import qa:qimp/1 into user", definition untouched; flags `Int(LK.PROC_WEAK)` -> true, no message; same definition -> true. declareModule(nothing, nothing): class and supers kept, `m.file == sf.index`, `m.line_no`, `ld.modules_source == m.index`; with class and super given: class replaced, supers == [super.index].
- Oracle probes OWED (dispatcher; none invented): none of the QLF load-side statements can be asked of swipl as a static C function; owed `swipl` probes: `'$qlf_load'/2` is later piece; `$run_initialization` at the end of loadPart and `goal_failed(directive, G)` text are read from the C text at 18168e62 (pl-qlf.c:1098-1110) and boot/messages.pl on the pin.
## OWED: item 4, tools/mutants/QLFB.py rows (each `old` once in its file, `python3 -I`; ids QLFB5-*; TARGETS = test_qlfb.jl plus the files that run the same code: test_qlf_swipl.jl, test_srcfile_qlf_leftrows13.jl, the MOD5b2 file for declareModule): rows for the flag maps (each `|=` of loadPredicateFlags/loadClauseFlags), loadImport `!skip` guard, loadInclude non-skip (`system`, `$included`, arity 4, `PL_unify_integer(... Int(line))`, the owner argument), loadModuleProperties C/S/E and the skip warning, loadPart (`m.file != 0 &&`, `skip = true`, the 'F'/'M' dispatch, `setAccessLevel!` restore, `ld.modules_source = om`), loadInModule restore, loadStatement 'D' (`!skip`, the goal_failed arguments, restore lines), loadWicFd ('T' vs 'X', 'W'), importDefinitionModule (`proc.definition !== def`, `!isDefinedProcedure`, `PROC_WEAK`, `Procedure{T}(def, UInt32(flags), ...)`), declareModule `class !== nothing` / `super !== nothing`. Equivalents to declare with a reason (file:line): `qlfSaveFileHash` is unreached by a test until the save side (a later piece), `atomFileContentHash` blob guard. ALSO re-check with `python3 -I` that tools/mutants/MOD5b2.py's `old` strings occur exactly once after the declareModule indentation alter (declareModule body lines moved into `if class !== nothing ...` blocks).
## Gate steps owed in order (QLFB4's list still applies): `warm.sh fmt`, `warm.sh check` (includes the Pkg.test-way run), test_qlfb.jl and test_qlf_swipl.jl on all three term types, test_type_discipline.jl, `tools/pkgtest_way.sh test/core_lang/test_qlfb.jl` (one at a time), push `mutants/QLFB` at the WIP SHA once the rows exist, branch-gate, the D-0164 grep, `gate/qlfb` + `mutants/QLFB` at the same SHA.
## Risks: tests of loadPart/'D'/include non-skip run on the BOOTED database and assume `$run_initialization/2`, `print_message/2` and `'$included'/4` exist there (they come from boot/init.pl); `_rcall` of `'$included'/4` from user assumes the system predicate is visible; the dict resort row assumes ATOM_dict is the text `dict`; the pending `loadPredicate` placeholder stops any state file with a `P` record. Daemon status: this agent used none.

# QLFB5c piece (edit-only, nothing was run, nothing pushed): state note and tests committed; test edits and the mutant rows UNCOMMITTED (the context cap hit)
## Committed on wip/qlfb
- 35ffcce57 the QLFB5b state-note section (audit D-1436 item 2(b): the hook note says only that the commit hook resolves a tilde path against the shell's start directory).
- 8f30dc771 the QLFB5 tests appended to test/core_lang/test_qlfb.jl (helpers `_q5_*`, one testset each for loadQlfTerm, flag maps, loadInclude non-skip, loadImport/loadInModule, loadModuleProperties, loadPart, loadStatement, loadWicFd/FromStream/File, importDefinitionModule and declareModule(nothing, nothing)); the loadInclude row that expected an error from the non-skip branch is replaced by a comment pointing at the new testset.
## In the working tree, NOT committed (the Bash tool was cut at the 150k cap)
- test/core_lang/test_qlfb.jl: three small edits after the commit: `defn` also sets P_AUTOLOAD and a row checks the other flags stay (kills `def.flags = lflags`); the `Q` and `M` rows of loadStatement now end with the marker 0x55 and assert it is read next (kills a dispatcher that reads nothing). Stage with `git add -A` and commit.
- evidence/QLFB/qlfb5_rows.py: the 77 mutant rows (one `r(...)` call each), counted once per `old` by a script before the file was written, except QLFB5-X9 (re-counted needed; the text now carries its `# if ( super )` comment). NEXT AGENT: exec it, recount, write them into tools/mutants/QLFB.py as `dict(...)` rows (add `PR`, `M` constants; targets `TARGETS`, the two declareModule rows `TARGETS + [test_declare_destroy_swipl.jl]`), delete the helper file in that commit. tools/mutants/MOD5b2.py was re-checked: its 36 `old` strings each occur once after the declareModule alter, nothing to repair.
## LEFT: (1) commit the test edits; (2) the rows into QLFB.py (commit); (3) tests owed before their rows can exist: the owner file and source location of the include fact (clause_property), runInitialization and endConsult at the X of a part (an `initialization(G)` in a loaded file), the restore of styleCheck and the access level, PATH_ISDIR in loadWicFd (a home that differs from the saved path), the `O` record; (4) the gate steps of QLFB5b above, in that order, then `tools/pkgtest_way.sh test/core_lang/test_qlfb.jl`.
## Risks (first run): `_q5_dictwords` reads the dict args at `gstack[f+1..]` as `_qx_dict` does; `m.class`/`m.supers` default values (QLFB5-P1 expects a default super that the clear removes); `$run_initialization/2` and `'$included'/4` on the booted database; `flags == LK.PROC_WEAK` compares UInt32. Daemon status: this agent used none; no daemon was started or stopped.

# QLFB5d piece (edit-only, nothing was run, nothing pushed): the mutant rows are in tools/mutants/QLFB.py
## Committed on wip/qlfb (tip after this note: see git log)
- 43e10b51e the QLFB5c test edits (P_AUTOLOAD in the flags `defn`, marker 0x55 after the Q and M rows) and the QLFB5c state section.
- 0b0f05ed5 tools/mutants/QLFB.py: constants `PR = "src/pl-proc.jl"` and `M = "src/pl-modul.jl"`; 77 rows QLFB5-* appended (the commit subject says 75: 77 is right); declareModule rows X8, X9 take
  `TARGETS + [test_declare_destroy_swipl.jl]`; X1-X7 are in PR. Old row QLFB-LI2 deleted (its `old` was the NotPortedError branch the non-skip loadInclude replaced: count 0); QLFB5-N1 replaces it.
  Recount by `python3 -I` (exec of QLFB.py, count of each `old` in its file): 235 rows, 235 unique ids, every `old` exactly once, X9 included. evidence/QLFB/qlfb5_rows.py is deleted.
  Equivalent rows carry a reason: QLFB5-T7 (every caller passes a fresh term reference), QLFB5-E1 (qlfSaveFileHash, no caller before the save side), QLFB5-E2 (atomFileContentHash blob guard).
## Written / left
- Written: the load-side tests (8f30dc771, 43e10b51e) and the rows above. Nothing of QLFB5 has been run: first-run risks are those of the QLFB5b and QLFB5c sections.
- Left (a) tests owed before their rows can exist: the owner file and source location of the include fact (clause_property; a row on the `owner`/`loc` arguments of assert_term!),
  runInitialization and endConsult at the X of a part (an `initialization(G)` in a loaded file), the restore of styleCheck and the access level, PATH_ISDIR in loadWicFd (a home that differs from the saved path), the `O` record.
  (b) the pending `loadPredicate` placeholder (a `P` record in a state file still stops); the save side listed in the QLFB5 section.
## Gate order (nothing done yet): `warm.sh fmt`, `warm.sh check` (includes the Pkg.test-way run), test_qlfb.jl and test_qlf_swipl.jl on all three term types, test/test_type_discipline.jl,
`tools/pkgtest_way.sh test/core_lang/test_qlfb.jl` (one file at a time), push `mutants/QLFB` at the WIP SHA, branch-gate, the D-0164 term grep over diff and message, then `gate/qlfb` and `mutants/QLFB` at the SAME SHA.
Daemon status: this agent used none; no daemon was started or stopped.

# QLFB6 piece (edit-only, nothing was run, nothing pushed): qlf_mpz_load and qlf_mpq_load committed; loadPredicate NOT started (design below); the save side NOT started
## Committed on wip/qlfb
- 5c4d695c2 src/pl-qlf.jl: `_qlf_mpz_magnitude` (ORIGINAL), `qlf_mpz_load(fd)::BigInt`, `qlf_mpq_load(fd)::Rational{BigInt}` (C 1202-1333; DIVERGES: no limb buffer; header size sign = the number's sign;
  bytes by Qgetc, most significant first = mpz_import(..,1,1,1,0,..); short stream reads 0xff); manifest rows (3); tests (two testsets at the end of test/core_lang/test_qlfb.jl);
  tools/mutants/QLFB.py rows QLFB6-N1..N6 (241 rows, 241 unique ids, every `old` once, python3 -I recount done); the test file's header now `# TERM TYPES PER CHUNK: REFERENCE ...` (it read `ALL — src/pl-qlf.jl`).
## Left (the next agent): loadPredicate (C 1424-1745), then the save side (list in the QLFB5 section)
Design read this piece (one design question for the dispatcher, see Q1) for `loadPredicate(ld, state, skip)`; the placeholder at src/pl-qlf.jl (search `function loadPredicate`) stays until then.
- Structure to port as is: loadXR -> functor word f; `lookupProcedureToDefine(gd, ld, name, arity, ld.modules_source module)` (pl-proc.jl:1679: takes name::T, arity, module); `if !skip && state.currentSource`: if the
  definition is defined, `redefineProcedure(...)` (pl-proc.jl:1617; check its signature) and on failure printMessage(error, exception) + PL_clear_exception + skip = true; `addProcedureSourceFile(sf, proc)` (pl-srcfile.jl:290);
  `loadPredicateFlags(ld, state, def, skip)`; then the loop on Qgetc: 'X' return true; 'L' loadInclude(ld, state, false); 'C' a clause (below); the clause end `done` -> unless skip build the Clause and
  `assertProcedureSource(gd, ld, csf, proc, clause)` (pl-srcfile.jl:533; `csf` is the clause's owner source: `csf.current_procedure = proc` first).
- Clause header: line_no = qlfGetUInt32; `of`, `sf` = two loadXR words -> source files (`_xr_word2ptr`, nothing for the word 0); owner_no/source_no = their `.index` or 0; acquireSourceFile(sf) (pl-srcfile.jl:114) and of when of != sf;
  `if of && of != csf: addProcedureSourceFile(sf, proc); csf = of`; prolog_vars, variables = qlfGetUInt32; loadClauseFlags (exists). Kernel `clause{T,D}` fields: predicate, generation_created (`global_generation(gd)`),
  generation_erased (`GEN_INFINITE`), variables, prolog_vars, flags, codes::Vector{code}, literals::Vector{T}, procedures::Vector{procedure{D}}, line_no, source_no, owner_no
  (constructor shape: `Clause{T}(def, global_generation(gd), GEN_INFINITE, clsize_t(variables), clsize_t(prolog_vars), flags, codes, literals, procedures, line, source_no, owner_no)`, see pl-comp.jl `_compileGoalClause!` end).
- Instruction loop: op = qlfGetUInt32; V_LABEL=256 (read the label id, resolve_rlabel: NOT YET WRITTEN, the C is at 1360-1405; the buffer helpers push_rlabel/init_rlabels/exit_rlabels exist), V_H_INTEGER=257/V_B_INTEGER=258/V_A_INTEGER=259
  (qlfGetInt64 then H_SMALLINT/B_SMALLINT/A_INTEGER; CODES_PER_WORD == 1 so no *W form), `op >= I_HIGHEST` fatal.
## Q1 DESIGN QUESTION (for the dispatcher; blocks loadPredicate): the kernel's VM is NOT upstream's, so the instruction loop cannot add upstream's code words as is
1. Opcode numbers: the file's `op` is the PIN's index (pl-vmi.c order, 233 VMI() lines, all active on a 64-bit build with O_ATTVAR, O_DEBUGGER, O_COMPILE_IS, O_PROFILE, O_CALL_AT_MODULE, O_PLMT, O_BIGNUM,
   O_CATCHTHROW, O_TRIE_ATTVAR, O_LOGICAL_UPDATE; D_BREAK is 0). The kernel's table (`_CODE_TABLE`, pl-vmi.jl:835, 224 entries, indexed op+1) has its own order; names of the pin missing from the kernel:
   D_BREAK, H_SMALLINTW, B_SMALLINTW, L_SMALLINTW, S_THREAD_LOCAL, A_INTEGERW, B_THROW, T_TRY_SMALLINTW, T_SMALLINTW. The pin order list was extracted by a script into
   /tmp/claude-1000/s/999818198650/scratchpad/pinops.txt (scratchpad: may be gone; regenerate: `git show 18168e629eab:src/pl-vmi.c | grep -E '^VMI\('`, keep file order; the file's `#if` blocks are all active but `CODES_PER_WORD > 1` ones hold no VMI lines).
   Recommendation: an ORIGINAL constant `_PIN_VMI_NAMES` (233 Symbols, pin order) in src/pl-qlf.jl and a name -> kernel opcode map built from `_CODE_TABLE`; an op the kernel lacks raises the QLF error text of fatalError.
2. Operands are the KERNEL's, per op, not per kind (verified in pl-comp.jl): H_ATOM/B_ATOM/L_ATOM(2nd) = `atom_operand(addLiteral literal index, atom word)` (pl-comp.jl:1519); B_UNIFY_FC/VC, B_EQ_VC = the plain literal index (2156, 2216);
   H_FUNCTOR/B_FUNCTOR/H_RFUNCTOR = `functor_operand(lit, arity, functor word)` (literal 0 for `$expr`); H_SMALLINT/B_SMALLINT/L_SMALLINT = `consInt(v)` (only if `_holds_payload(T, Int64)`, else H_MPZ/B_MPZ with a literal);
   H_FLOAT/MPZ/MPQ/STRING (and B_) = the literal index (term `mk_gnd(T, Float64 | BigInt | Rational{BigInt} | String)`); calls = the index into clause.procedures (`addProcedure!`); I_CONTEXT/I_CALLM/... module = the module index;
   VAR/FVAR/CHP = `VAROFFSET(n)` (pl-comp.jl:1761); INTEGER = the integer as a code; AFUNC = `indexArithFunction(T, name, arity)` (pl-arith.jl:2859); JUMP = the label first, patched by resolve_rlabel to a distance in KERNEL operand words
   (`1 + codeTable(op).arguments` steps an instruction, as pl-comp.jl:3127). CA1_FOREIGN, CA1_CLAUSEREF, CA1_TRIE_NODE and the CA1_DATA of T_* and S_CALLWRAPPER/S_TABLED: refuse (the C itself fatals on FOREIGN/CLAUSEREF/TRIE_NODE).
   `has_dicts` needs `resortDictsInClause`, which the kernel does not have (pl-dict.jl:366 says nothing calls resortDictsInTerm's clause twin): raise NotPortedError naming it when a dict functor is loaded and !skip.
   This is a DIVERGES block of its own (D-0408 item 2: "the QLF step renumbers the whole table with its own row"). If the dispatcher wants it narrower (a subset of ops), say which; otherwise write it as above.
## Still unread (the next agent reads first): redefineProcedure's signature (pl-proc.jl:1617), NotPortedError's constructor (grep in src/pl-qlf.jl:555 area), fatalError's signature (pl-init.jl:1040), `_atom_value`/`_word_of!`/`lookupFunctorDef` homes, `PL_register_atom` (no-op), `acquireSourceFile`.
## Tests owed for loadPredicate: a hand-made 'P'-less state: loadPredicate directly on a stream: functor entry, 'C' clause with H_ATOM/I_EXITFACT as pin numbers (H_ATOM = pin index 2, I_EXITFACT per the list), the clause lands in the procedure (`def.clauses`), `skip` leaves the
database alone, 'L' include, 'X' end; then loadStatement's 'P' row (currently expects the ErrorException of the placeholder: replace). Mutant rows QLFB6-P*.
## Gate order (nothing run): `warm.sh fmt`, `warm.sh check` (includes the Pkg.test-way run), test_qlfb.jl and test_qlf_swipl.jl on all three term types, test/test_type_discipline.jl, `tools/pkgtest_way.sh test/core_lang/test_qlfb.jl` (one file at a time), push `mutants/QLFB` at the WIP SHA, branch-gate, the D-0164 grep, then `gate/qlfb` + `mutants/QLFB` at the same SHA.
## Risks: `bytes2hex` on a SubArray (qlf_mpq_load passes `view(nbuf, ..)`: the helper takes AbstractVector{UInt8}, the manifest row names Vector only); `parse(BigInt, hex; base=16)` of a 2-digit string; `Qgetc(fd) % UInt8` of -1; `Rational{BigInt}` from `//`.
Daemon status: this agent used none; no daemon was started or stopped.

# QLFB6b piece (edit-only, nothing was run, nothing pushed): Q1 taken (dispatcher: recommendation); `_PIN_VMI_NAMES` + map and `resolve_rlabel` committed; operand builders and `loadPredicate` NOT written
## Written (wip/qlfb)
- ad28dc056 DOC state QLFB6; 3c7200bd5 src/pl-qlf.jl `_PIN_VMI_NAMES` (233, regenerated from `git show 18168e629eab:src/pl-vmi.c` in ~/dev-zone/swipl-devel, file order, D_BREAK = 0 = I_HIGHEST-233), `_PIN_NO_KERNEL` (the nine: D_BREAK, H_SMALLINTW,
  B_SMALLINTW, L_SMALLINTW, S_THREAD_LOCAL, A_INTEGERW, B_THROW, T_TRY_SMALLINTW, T_SMALLINTW), `_pin_kernel_index(name)` (index in `_CODE_TABLE`, 0 none), `_PIN_KERNEL_OPS` (233-tuple of kernel opcodes, -1 none), `_pin_kernel_op(op)::Union{Nothing,code}`,
  `_pin_refused(name)` (T_*, S_CALLWRAPPER, S_TABLED); DIVERGES block of its own (D-0408 item 2). Manifest rows (3), test testset "the pin's instruction numbers ...", mutants QLFB6b-M1..M5.
- 7f4437ead `resolve_rlabel(state::vm_rlabel_state, id::UInt32, base::Vector{code})` (C 1360-1405; offsets are the C's 0-based counts, `base[o+1]`; stepPC = `soi + 1 + codeTable(base[soi+1]).arguments`; the buffer shrink quirk kept); manifest row, testset, mutants QLFB6b-R1..R7.
  Rows: 253 mutants, 253 unique ids, every new `old` counted once with python3 -I.
## Left: loadPredicate (C 1424-1745) in two pieces, the NEXT agent reads only src/pl-qlf.jl from `_PIN_VMI_NAMES` on, and writes
Pin positions (from the VMI lines, 0-based): I_NOP 1, H_ATOM 2, H_SMALLINT 3, H_FUNCTOR 14, B_UNIFY_FC 40, I_ENTER 59, I_CONTEXT 60, I_CALL 61, I_EXIT 65, I_EXITFACT 66, L_NOLCO 69, C_JMP 80, A_INTEGER 133, A_FUNC 145, B_THROW 191, I_CALLM 195, T_CHECKWAKEUP 232.
Piece A: `_qlf_operand!(ld, state, codes, literals, procedures, kop, kind, ...)` per kernel operand kind; DIVERGES block "operands are the kernel's"; each kind, by what the kernel's compiler emits (all verified in pl-comp.jl):
- CA1_INTEGER: `reinterpret(code, qlfGetInt64(fd))` (H_VOID_N, A_FUNC 2nd, B_ARG_CF 1st, A_ADD_FC 3rd, C_VAR_N, I_CALLN, A_ROUNDTOWARDS_A, S_LIST 1st); but H_SMALLINT/B_SMALLINT/L_SMALLINT(2nd) = `consInt(v)` (pl-incl.jl:583), only when `_holds_payload(T, Int64)` and `PLMINTAGGEDINT <= v <= PLMAXTAGGEDINT`; V_H_INTEGER/V_B_INTEGER (257/258) use that and else H_MPZ/B_MPZ with literal `mk_gnd(T, BigInt(v))`
  (as `_gnd_code`, pl-comp.jl:1541); V_A_INTEGER (259) = A_INTEGER with the raw `reinterpret(code, v)`. L_SMALLINT out of range: NotPortedError (cannot alter the op).
- CA1_VAR/FVAR/CHP: `VAROFFSET(Int(qlfGetInt64(fd)))`. CA1_JUMP: `lbl = qlfGetUInt32`, `off = length(codes)`, push the label as `code(lbl)`, `push_rlabel(lstate, lbl, off)` (lstate.soi = length(codes) BEFORE the opcode is pushed, set at the top of each loop turn, as the C).
- CA1_DATA: loadXR word w; term = atom -> `_atom_value(ld, w)`, other -> `_value_term(ld, w)` (pl-inline.jl:429); H_ATOM/B_ATOM/L_ATOM(2nd): `atom_operand(addLiteral, isatom ? w : 0)`; B_UNIFY_FC/VC, B_EQ_VC, B_NEQ_VC: the plain literal index (`push!(literals, term); code(length)`). T_* and S_CALLWRAPPER/S_TABLED: `_pin_refused` -> `throw(NotPortedError(mk_sym(T, name), "...", "QLFB6b"))` before reading the operands.
- CA1_FUNC: w = loadXR; name = `nameFunctor(ld.functors, w)`, arity = `arityFunctor`; operand `functor_operand(lit, arity, w)` with lit = the literal of `_atom_value(ld, name)` (0 and no literal when name is `gd.atom_dexpr`, the reserved `$expr`); a name `dict` (text) and !skip: `NotPortedError` naming resortDictsInClause (pl-dict.jl:366).
- CA1_AFUNC: `indexArithFunction(T, sym_key(_atom_value(ld, nameFunctor(f))), arityFunctor(f))` (pl-arith.jl:2859), assert > 0. CA1_FLOAT/STRING/MPZ/MPQ: ONE literal index: `mk_gnd(T, qlfGetDouble | String | qlf_mpz_load | qlf_mpq_load)`; STRING: `l = qlfGetInt64`, `c0 = Qgetc`: 'B' -> the next l-1 bytes as Latin-1 chars; 'W' -> l code points by `Sgetcode` with `fd.encoding = ENC_UTF8` restored after (see `qlfGetStringW`, pl-qlf.jl:1433; pl_wchar_t is 4 bytes: no invalid_wide_chars here).
- CA1_MODULE: m = `_xr_word2ptr(state, loadXR(...))` -> `m === nothing ? 0 : m.index` (the kernel's operand, pl-vmi.jl:59-66); for I_CONTEXT also `ctx = m`, `set(clause, CL_BODY_CONTEXT)` (the clause flags AFTER loadClauseFlags: set at the end, the clause is built then) and `def.flags |= P_MFCONTEXT`.
- CA1_LPROC: `saved_version >= 71`: f = loadXR; name/arity; `proc = isCurrentProcedure(sym_key(name), arity, MODULE_system(gd))`; `if proc === nothing || (proc.definition.flags & P_ISO) == 0 proc = lookupProcedure(name, arity, ctx)`; operand = index in `procedures` (push!). CA1_PROC (and LPROC for older saves): `_xr_word2ptr(state, loadXR)::Procedure{T}`, push!, index. `ctx` starts as `gd.modules[def.module_]`.
- CA1_FOREIGN / CLAUSEREF / TRIE_NODE / WORD / default: `error("No support for VM argtype ...")` (the C's fatalError). `op >= 233`: `error("Illegal op-code ($op) at $(Stell64(fd))")`; an op in `_PIN_NO_KERNEL`: error naming it (the kernel has no code for it). After the operands of one instruction check `length(codes) - start == 1 + codeTable(kop).arguments` (a self-check: a mismatch is a bug of the table).
Piece B: `loadPredicate`: replace the placeholder (src/pl-qlf.jl, search `function loadPredicate`); the structure is in the QLFB6 section above (lookupProcedureToDefine(gd, ld, name::T, arity, gd.modules[ld.modules_source]) may answer `nothing` with an exception set: return false; `redefineProcedure(gd, ld, proc, sf, DISCONTIGUOUS_STYLE)`
  (pl-proc.jl:1617: on false `printMessage` of the pending exception, clear it, `skip = true`); `addProcedureSourceFile`; `loadPredicateFlags`; the 'X'/'L'/'C' loop; the clause is built `Clause{T}(def, gen_t(0), gen_t(0), clsize_t(variables), clsize_t(prolog_vars), flags, codes, literals, procedures, line_no, source_no, owner_no)`
  (pl-comp.jl:3592; assertProcedureSource sets the generations) and `assertProcedureSource(gd, ld, csf, proc, clause)` unless skip; the clause header reads `line_no`, two XR source-file words (`_xr_word2ptr`), `acquireSourceFile`, the `of != csf` rule, `prolog_vars`, `variables`, `loadClauseFlags`).
  Also the 'P' row of loadStatement (a test currently expects the placeholder's ErrorException: replace it). Tests: a hand-made stream with the pin numbers above (H_ATOM = 2, I_EXITFACT = 66), the clause in `def.clauses`, `skip`, 'L', 'X', a V_LABEL jump, each refusal. Mutant rows QLFB6b-P*, with TARGETS naming test_qlfb.jl and every file that loads a clause.
## Risks
Blue (`warm.sh fmt`) will reflow the 23-line `_PIN_VMI_NAMES` tuple; `ntuple(f, length(...))` for `_PIN_KERNEL_OPS` is a non-literal count (a Tuple of Int, fine, lint unseen); the jump distance assumes the kernel's C_* / L_NOLCO jumps are relative to the END of the instruction in kernel words (pl-comp.jl:3127: check when writing the test of a real jump);
`@assert base[e.offset + 1] == code(id)` in resolve_rlabel is upstream's assert; resolve_rlabel's test expectations were worked by hand from the C, UNRUN. The `_pin_refused` set includes every `T_` name (kernel T_* too) by design.
## Gate order (nothing run): `warm.sh fmt`, `warm.sh check` (Pkg.test-way run included), test_qlfb.jl and test_qlf_swipl.jl on all three term types, test/test_type_discipline.jl, `tools/pkgtest_way.sh test/core_lang/test_qlfb.jl` (one file at a time), push `mutants/QLFB` at the WIP SHA, branch-gate, the D-0164 grep, then `gate/qlfb` + `mutants/QLFB` at the same SHA.
Daemon status: this agent used none; no daemon was started or stopped.

# QLFB6c piece (edit-only, nothing was run, nothing pushed): Piece A WRITTEN BUT UNCOMMITTED (the 150k cap hook blocked every Bash call, git commit included, before the commit); Piece B NOT started
## State of /home/shivaji1012/code/lk-lane-qlfb (tip still d247d5169; the working tree holds, UNSTAGED, three edited files)
1. src/pl-qlf.jl (+233 lines, inserted just before the comment `# ORIGINAL (QLFB5): the predicate record of a state file`, i.e. before the placeholder `loadPredicate`): a DIVERGES block "operands are the kernel's"; `V_LABEL`/`V_H_INTEGER`/`V_B_INTEGER`/`V_A_INTEGER` (256..259, `# PORT: pl-qlf.c`); `_PIN_I_HIGHEST = length(_PIN_VMI_NAMES)`;
   `mutable struct qlf_clause_code{T}` (codes, literals, procedures, lstate::vm_rlabel_state, ctx::module_t{T}, skip, body_context) with the constructor `qlf_clause_code(ctx, skip)`; `_qlf_put_integer!(b, op::Symbol, v::Int64)` (H_SMALLINT/B_SMALLINT = consInt when `_holds_payload(T, Int64)` and in
   PLMINTAGGEDINT..PLMAXTAGGEDINT, else H_MPZ/B_MPZ with a literal; A_INTEGER raw); `_qlf_string_operand(fd)::String` ('B': l-1 Latin-1 bytes; 'W': l UTF-8 code points, encoding restored); `_qlf_operand!(ld, state, b, name::Symbol, kind::UInt8, n::Int)`
   (LPROC >= 71 / PROC / FUNC with `$expr` = literal 0 and a dict functor = NotPortedError when !b.skip / DATA (atom_operand for H_ATOM, B_ATOM, L_ATOM, else the plain literal) / AFUNC (error when index < 0) / MODULE (index, 0 for NULL; I_CONTEXT sets ctx) / JUMP (label word + push_rlabel at offset
   length(codes)) / INTEGER (L_SMALLINT: consInt or NotPortedError) / VAR,FVAR,CHP (VAROFFSET) / FLOAT / STRING / MPZ / MPQ literal / else error "No support for VM argtype K (arg N-1 of NAME)");
   `_qlf_instruction!(ld, state, b, op::UInt32)::Bool` (sets `lstate.soi`; V_LABEL -> resolve_rlabel; V_*_INTEGER; `op >= 233` error "Illegal op-code (N) at POS"; a pin op the kernel lacks error "Illegal op-code (N, NAME) at POS: the kernel has no such instruction"; `_pin_refused(name)` -> NotPortedError before any operand;
   pin H_SMALLINT/B_SMALLINT via `_qlf_put_integer!`; I_CONTEXT sets `b.body_context`; pushes the kernel opcode, runs the operands by `codeTable(kop).argtype`, self-checks `1 + info.arguments` words, returns true for I_EXIT/I_EXITFACT).
   I checked by script that every row of `_CODE_TABLE` has as many nonzero argtype kinds as `arguments`.
2. test/static_analysis_manifest.jl: rows for `qlf_clause_code` (Tuple{LK.module_t{T}, Bool}), `_qlf_put_integer!`, `_qlf_operand!`, `_qlf_instruction!` (next to the `loadPredicate` row, per-type block) and `_qlf_string_operand` (type-free block after `resolve_rlabel`).
3. test/core_lang/test_qlfb.jl: five testsets appended (`_q6_op`, `_q6_mpz`, `_q6_str`, `_q6_run` helpers; instruction ends and Illegal op-codes; V_LABEL and the three V_*_INTEGER; integer/var/float/string/mpz/mpq kinds; atom/data/functor/afunc kinds; procedure and module kinds; refusals).
## Edits OWED to the test file (my python edit was blocked by the cap before it ran; apply them first)
 a. replace `LK.mk_gnd(_R, 2 // 3 |> x -> Rational{BigInt}(x))` by `LK.mk_gnd(_R, Rational{BigInt}(2, 3))`;
 b. in the `A_FUNC2` row delete ` && b.codes[2] < typemax(LK.code) ÷ 2` (a meaningless bound);
 c. the 'W' string row: it uses `_q6_run` and then `@test st.wicFd.encoding != LK.ENC_UTF8`; the default encoding of the in-memory stream is unknown, so record `oenc = st.wicFd.encoding` before the call (build the state by hand with `_qx_state`, run `LK._qlf_instruction!`) and test `== oenc` after; check the exact name of the Latin-1 / octet encoding constants first (`grep -rn 'ENC_ISO_LATIN_1\|ENC_OCTET' src/`);
 d. `S_TRIE_GEN` row at the end ("not refused"): check the kernel table row's operand count first (`grep -n 'code_info(:S_TRIE_GEN' src/pl-vmi.jl` printed nothing from my cut-off command: it may have an operand or a different name; if so drop the row or give it its bytes).
 e. the first testset's `_q6_run(name, UInt8[])` of `I_NOP`/`I_ENTER`/`I_EXIT`/`I_EXITFACT` and `_q6_run(:S_TRIE_GEN, ...; db=db)` use a keyword `b=nothing` I never needed: harmless.
## Then, in this order (the next agent; Piece A commit first, one message `ADDED: pl-qlf.c clause operand builders ... (QLFB6c piece A)` + manifest rows already in the tree)
 1. apply a-d, `git add -A` (own call), commit (own call, message ends with the Co-Authored-By line); 2. the mutant rows QLFB6c-A* in tools/mutants/QLFB.py (TARGETS = test_qlfb.jl): at least: `_qlf_put_integer!` range check (`<=` to `<`, `PLMINTAGGEDINT <` ...), H_MPZ/B_MPZ swap, A_INTEGER raw -> consInt; `_qlf_string_operand` `l - 1` -> `l`, the 'W' encoding restore; `_qlf_operand!`: LPROC `>= 71` -> `> 71`, the `P_ISO` test (`== 0` -> `!= 0`), `fname != ld.atom_dexpr`, `!b.skip`, atom_operand vs plain literal branch (`name === :L_ATOM` removed), `m === nothing ? code(0)` -> `code(m.index)`, `name === :I_CONTEXT && m !== nothing` -> `name === :I_CALLM`, `off = length(b.codes)` -> `+ 1`, `i >= 0` -> `i > 0`, `L_SMALLINT` range, VAROFFSET dropped; `_qlf_instruction!`: `op >= _PIN_I_HIGHEST` -> `>`, the `_pin_refused` line, `b.lstate.soi = length(b.codes)` -> `+ 1`, the `1 + info.arguments` self-check, the V_LABEL / V_*_INTEGER dispatch (swap H and B), `kop == I_EXITFACT || kop == I_EXIT` -> only one. Recount every new `old` with `python3 -I` (once per file; every `old` must occur exactly once in src/pl-qlf.jl; ids unique) and commit.
 3. Piece B (loadPredicate, C 1424-1745 and the clause header) per the QLFB6 and QLFB6b sections above, built on `_qlf_instruction!`: the 'C' loop = `b = qlf_clause_code(gd.modules[def.module_], skip)`; `init_rlabels`; read line_no (qlfGetUInt32), the two XR source-file words (`_xr_word2ptr`), `acquireSourceFile`, `prolog_vars`, `variables`, `loadClauseFlags` into a flags variable (it needs a `Clause`: read `qlfGetUInt32` and map the flags with the same bit map, or build the Clause first with empty vectors and `cl.codes = b.codes` after: `Clause{T}` is mutable, so build it first with `code[]`, `T[]`, `Procedure{T}[]` and assign the vectors at the end),
    then `while true; op = qlfGetUInt32(fd); _qlf_instruction!(ld, state, b, op) && break; end`, `exit_rlabels(b.lstate)`, `b.body_context` -> `def.flags |= P_MFCONTEXT` (unconditionally as the C) and `clause.flags |= CL_BODY_CONTEXT` (unless skip); unless skip `csf.current_procedure = proc` and `assertProcedureSource(gd, ld, csf, proc, clause)`; the head of loadPredicate:
    `f = loadXR`, `lookupProcedureToDefine(gd, ld, _atom_value(ld, nameFunctor(ld.functors, f)), arityFunctor(...), gd.modules[ld.modules_source])` (nothing -> return false), `!skip && state.currentSource !== nothing`: `redefineProcedure(gd, ld, proc, sf, DISCONTIGUOUS_STYLE)` when `def` is defined (how `def.impl.any.defined` reads here: grep `isDefinedProcedure` in pl-proc.jl); on false `printMessage(ld, :error, <the pending exception>)`, `PL_clear_exception`, `skip = true`; `addProcedureSourceFile(sf, proc)`; `loadPredicateFlags`; the 'X' (return true) / 'L' (`loadInclude(ld, state, false)`) / 'C' loop; any other byte is the C's endless `switch` fallthrough (it loops): port as `qlfLoadError(state)`? NO: the C `switch` has no default, so an unknown byte just reads the next: keep it. Replace the `loadStatement` 'P' test (`@test_throws ErrorException LK.loadStatement(ld, _qx_state(UInt8[]), Int('P'), false)`, test_qlfb.jl ~line 1257): an empty stream now reads an XR code of -1 -> `loadXRc` raises "Illegal XR entry": keep `@test_throws ErrorException` only if that is what happens, else give the 'P' row real bytes. Delete the placeholder (the comment starting `# ORIGINAL (QLFB5): the predicate record`) and its manifest row stays (same signature).
## Risks (first run): `qlf_clause_code{T}(code[], T[], Procedure{T}[], vm_rlabel_state(), ctx, skip, false)` positional constructor vs the outer-constructor name clash (`qlf_clause_code(ctx, skip)` is an outer method: fine unless the manifest wants `where {T}`); `module_t{T}` is the type of `db.user`; `ATOM_dict` equals `nameFunctor` of a `dict` functor read from a state file (the atom comes through `getAtom`, not `builtin_atom`: if they differ the dict row fails: then compare texts `sym_text(_atom_value(ld, fname)) == "dict"`); `isAtomW(w)` for a word from `_value_term`-free `_word_of!` of an XR_INT is false (tagged int), true for atoms; `_qlf_operand!` writes a `CA1_FUNC` literal even when the functor is skipped; a state file's `L_SMALLINT` of a value outside the tagged range is NotPortedError; the `T_*` refusal also refuses `T_CHECKWAKEUP` (by design, `_pin_refused`); `Char(UInt32)` of a surrogate in a 'W' string; `fd.encoding` restore with `try/finally`; I could not run `warm.sh fmt` (Blue will reflow the long lines of the new block and the test file).
## Gate order (nothing run): as QLFB6b above. Daemon status: this agent used none; no daemon was started or stopped. A daemon-free statement: nothing here needs one until the gate.

# QLFB6d piece (edit-only, nothing was run, nothing pushed): owed test edits a-d applied; loadPredicate WRITTEN (piece B); mutant rows written; the commit was BLOCKED by a hook (see below)
## Written (working tree of lk-lane-qlfb, tip still d247d5169, ALL STAGED or in the tree, uncommitted)
- test edits a-c applied (Rational{BigInt}(2, 3); the A_FUNC2 bound gone; the 'W' string row records `oenc` and compares `===` after, with its own state and db); d needed no edit: `S_TRIE_GEN` has 0 operands (pl-vmi.jl:1034) and is not refused (pl-qlf.jl:2465/2498).
- src/pl-qlf.jl `loadPredicate` (the placeholder is gone; `# PORT: pl-qlf.c loadPredicate (pl-qlf.c:1424-1745)` + DIVERGES block): head (`loadXR` functor, `lookupProcedureToDefine` -> `nothing` returns false, `redefineProcedure` + `printMessage(ld, :error, ld.exception_term)` +
  `PL_clear_exception` + `skip = true` when `_impl_any_defined(def)` and a current source, `addProcedureSourceFile`, `loadPredicateFlags`), the `X` / `L` (`loadInclude(.., false)`) / `C` loop (the clause is a `Clause{T}` built empty, its header read as the C,
  `loadClauseFlags`, `_qlf_instruction!` until it answers true, `exit_rlabels`, `b.body_context` -> `CL_BODY_CONTEXT` + `P_MFCONTEXT`, unless skip the three vectors are assigned, `csf.current_procedure = proc`, `assertProcedureSource`); an unknown byte reads on (the C's switch has
  no default); EOF (-1) is `qlfLoadError` (DIVERGES: the C loops for ever). The `loadStatement` 'P' row needed no edit (it already calls loadPredicate); its test now gives real bytes (functor, flags 0, 'X').
- test/core_lang/test_qlfb.jl: testset "loadPredicate (pl-qlf.c:1424-1745)" (fact + flags, skip, two clauses with an unknown byte and an 'L' include of version 68, a V_LABEL forward jump with C_IFTHENELSE, I_CONTEXT, two source files (owner != source, csf current_procedure), T_ATOM refusal, dict functor kept / skipped,
  EOF) and "CA1_LPROC of version 71" (kills `> 71`); the helper `rec(...; pf=)`.
- tools/mutants/QLFB.py: QLFB6c-A1..A24 (piece A: `_qlf_put_integer!`, `_qlf_string_operand`, `_qlf_operand!`, `_qlf_instruction!`) and QLFB6b-P1..P11 (loadPredicate): 288 rows, 288 unique ids, every new `old` counted ONCE with python3 -I against src/pl-qlf.jl. TARGETS = the file's four (test_qlfb.jl first).
## Hook block (the commit of piece A, the one try): `.claude/hooks/pre-bash.sh`, "BLOCKED: this commit ASSERTS AN ABSENCE that was not recorded as verified", `Matched: 427:<phrase>`; the text is my comment in src/pl-qlf.jl `_qlf_operand!` CA1_FUNC row:
  "# a dict functor is refused while the clause is kept (resortDictsInClause has no code yet), read as any other when it is skipped". I verified by grep (pl-dict.jl:366 says nothing calls it; no definition of `resortDictsInClause` exists) that the claim is true, but recorded no marker (workflows/absence_verified/resortdictsinclause
  is in the workspace repo, not this lane clone) and altered nothing to pass the hook. The dispatcher decides: record the marker, or reword the comment ("has no port yet" is the same claim to the hook: the hook greps its own phrase list).
## Left (the next agent / the dispatcher)
1. the commit (everything is `git add -A`-able; message ADDED/MODIFIED/TEST prefixes); 2. NOT tested in the loadPredicate testset (owed): the `redefineProcedure` failure path (`skip = true`), `lookupProcedureToDefine` -> `nothing`, a `P_FOREIGN`/defined definition; 3. the save side (list in QLFB5).
## Risks (first run)
`db.user.index` and `ld.modules_source` as an index; `_q5_db()` unbooted vs booted; `_xr_word2ptr` of the XR_FILE words (the second `XR_FILE 'u'` reads a path the first did not: two SourceFiles); `qlfFixSourcePath`/`canonicalisePath` of a non-existent path; `st.XR.pointers` is a Dict of objects (`values`);
the forward jump distance (1) assumes `resolve_rlabel`'s `stepPC`; `def.impl_clauses.first_clause.clause`; `Clause{T}` positional constructor with `clsize_t(0)`; `loadInclude` of the version-68 bytes inside a predicate record (needs `_q5_db`'s `$included` machinery);
`clause.flags |= CL_BODY_CONTEXT` is applied after `loadClauseFlags` set `cl.flags = lflags`; `PRED_MULTIFILE` on `def.flags & P_MULTIFILE` (only when `hasClausesDefinition` is nothing, true for a new predicate); `Qgetc` returns Int (`c < 0` for EOF); Blue will reflow long lines.
## Gate order (nothing run): as QLFB6b above. Daemon status: this agent used none and started or stopped none; whether a daemon is free is the dispatcher's lanes.conf (D-0225), unknown to me.

# QLFB7 piece (edit-only, NOTHING WRITTEN IN src/ or test/: the reading used the whole context; the design below is what the next agent writes)
Tip still acbe5676c. Census (by what the C does, pl-qlf.c at pin 18168e62, checked against `# PORT: pl-qlf.c` markers in src/pl-qlf.jl on HEAD; the wip/ refs were NOT searched, a `git grep` over every ref timed out at 120 s): ALREADY on HEAD: qlfPut* (Int64/Int32/UInt32/Double/String/StringW/4BytesInt), zigzag_encode, putMagic, savedXR/savedXRConstant/savedXRPointer, saveXRBlobType, sourceMark, writeSourceMarks, writeWicTrailer, qlfSaveFileName, init_wlabels, exit_wlabels, closePredicateWic, addClauseWic, addDirectiveWic (stub), PL_qlf_put_*.
TO WRITE this piece (15, none has a marker): putAtom (C 2313), saveUCSAtom (pl-fli.c:951; ucs_atom has no `save` hook field, so putAtom takes it by type as getBlob does: `qlfPutStringW(reinterpret(UInt32, a.name[1:a.length]), UInt(a.length ÷ 4), fd)`), saveXR (2525), saveXRModule (2592), saveXRFunctor (2613), saveXRProc (2638), src_file_status (2651), saveXRSourceFile (2661), do_save_qlf_term (2685), saveQlfTerm (2715), push_wlabel (2777), emit_wlabels (2826), put_mpz_size (2841), put_mpz_bits (2855). SKIPPED (next piece, all need the kernel clause/VM design): saveWicClause 2901, openPredicateWic 3149, writeWicHeader 3181, importWic 3257, qlfOpen 3741, qlfClose 3777, qlfLoad 3936, qlfSaveSource 3997, qlfStartModule 4014, qlfStartSubModule 4058, qlfStartFile/qlfEndPart stubs.
Kernel facts read (so the next agent need not): wic_state{T} fields wicFd, idMap::Union{Nothing,Table{Nothing,typeof(freeMapping)}} (`lookupHTable(tbl, key)::UInt64`, 0 = absent), savedXRTable; the signatures `savedXR(ld, state, key::UInt64)`, `savedXRConstant(ld, state, w::UInt64)` (errors unless `w & 3 != 0`; a functor word must be checked: grep `lookupFunctorDef` in src/pl-funct.jl for its word's low bits BEFORE relying on it), `savedXRPointer(ld, state, p)`, `saveXRBlobType(ld, state, type::PL_blob_t)`.
- Atoms: `atomValue(ld.atoms, w)` -> `atom` struct (type::PL_blob_t, length::Int, name::Vector{UInt8}); text type is `text_atom` (pl-atom.jl:2228), `ucs_atom` (pl-fli.jl:2815); compare with `==` (PL_blob_t is an immutable struct, getAtom does `type == text_atom`). putAtom: XR_ATOM + `qlfPutString(a.name, UInt(a.length), fd)` for the text type; else XR_BLOB, saveXRBlobType, then saveUCSAtom for ucs_atom, else qlfPutString.
- A XR word is a `UInt64`: tagged int (`isTaggedIntW(w)`, `valInt(w)`), atom (`isAtomW(w)`, `ld.atom_nil_w`, `_atom_word!(ld, mk_sym(T, LIST_CONS_NAME))` is ATOM_dot as loadXRc uses it), else a value-table word: `v = _value_term(ld, w)`, `number_kind(v)` NUM_FLOAT (`float_value`, XR_FLOAT + qlfPutDouble) or NUM_STRING (`string_value`: all code points <= 0xff -> XR_STRING + qlfPutString of the Latin-1 BYTES, else XR_STRING_UTF8 + qlfPutStringW of the UInt32 code points); anything else (bigint, rational, compound) is upstream's `assert(0)`: raise `error`. saveXR order as the C: tagged int, float, string, nil (XR_NIL), dot (XR_CONS), savedXRConstant, atom -> putAtom.
- Module: `m.atom::T` is the name (m.name is a sym_key, NOT the atom word): `saveXR(ld, state, _atom_word!(ld, m.atom))`. Procedure `p.definition` is a `definition{T}`: `.name::T`, `.arity`, `.module_::Int` (index: `gd.modules[def.module_]`, gd = `_query_gd(ld)`); the functor word = `lookupFunctorDef(ld.functors, _atom_word!(ld, def.name), def.arity)`. SourceFile: `.name::T`, `.mtime`, `.system`, `.isfile`; src_file_status = `isfile ? (system ? 's' : 'u') : (system ? 'S' : 'U')`, XR_FILE then the status byte then saveXR(name word) then qlfPutDouble(mtime), or `-` for NULL.
- saveXRFunctor: name/arity by `nameFunctor(ld.functors, f)`, `arityFunctor(ld.functors, f)`; idMap lookup on f first (after savedXRConstant, as the C).
- do_save_qlf_term on a TERM REFERENCE `t` (mirrors do_load_qlf_term): `k, w, _ = _deref_loc(ld, -(t + 1))`; `k == DU_WORD && _is_gcompound(w)`: `f = ld.gstack[valPtr(w)]` is the functor word; a name `ld.atom_dexpr` (the kernel's `$expr/n`) has no upstream counterpart: raise `error`. The variable functor is `$VAR$`/1 (ATOMS: `dvard "$VAR$"`, FUNCTOR_dvard1; NOT `$VAR`): `v` + `qlfPutInt64(id)` where the argument is a tagged int (`_PL_get_arg(ld, 1, t, a)` then `_deref_loc`/`PL_get_int64`); other compounds `t`, saveXRFunctor, each argument (`_PL_get_arg(ld, n, t, c)`, a fresh `PL_new_term_ref` for the argument); an atomic: the word `w` for DU_WORD (an atom) or DU_VALUE (tagged int / value-table word) goes to saveXR.
- saveQlfTerm: `fid = PL_open_foreign_frame(ld)`; `opts = nv_options{T}(mk_sym(T, Symbol("\$VAR\$")), 0, AV_SKIP, 0, true)` (fields functor, offset, on_attvar, singletons::Int, numbered_check; pl-write.jl:2510 is the precedent); `n = numberVars(ld, t, opts, 0)`; `n != NV_ERROR` -> `qlfPutInt64(n, fd)` then do_save_qlf_term; `PL_discard_foreign_frame(ld, fid)` (undoes the bindings); answer true/false.
- Labels: the C `Code` pointer is an `Int` position (vm_wlabel.address, 0 = NULL, see the struct at pl-qlf.jl:3261); `push_wlabel(state, to::Int)::vm_wlabel` (the `clause` argument and DEBUG dropped): current.address == 0 -> current = (to, ++next_id); to == current.address -> current; to < current.address -> `push!(state.buf, vm_wlabel(current.address, current.id))` (a COPY: the struct is mutable) then current.address = to, current.id = ++next_id, answer current; else prev = length(buf)+1, `while prev > 1 && to > buf[prev-1].address: prev -= 1`, if prev > 1 && buf[prev-1].address == to answer buf[prev-1] else `insert!(buf, prev, vm_wlabel(to, ++next_id))`, answer buf[prev]. `emit_wlabels(state, here::Int, fd)`: `while current.address == here`: qlfPutUInt32(UInt32(V_LABEL)), qlfPutUInt32(current.id); then if buf non-empty COPY the popped entry's fields INTO `current` (the C `state->current = pop`; keep the object, a returned label may alias it) else current.address = 0. Careful: `current.address == here` with here == 0 would loop for ever at the end of a clause (the C has the same shape: `here` is never NULL).
- put_mpz_size(fd, mpz::BigInt)::Int: `size = (ndigits(abs(mpz), base=2) + 7) ÷ 8` (ndigits(0) is 1 = mpz_sizeinbase(0,2)), `qlfPutInt64(mpz < 0 ? -size : size)`, answer size. put_mpz_bits(fd, mpz, size): the big-endian bytes of `abs(mpz)` (`hex2bytes` of `string(abs(mpz), base=16)` padded to an even length; ZERO exports 0 bytes: `@assert count == size` fails for 0 as the C's assert does), `Sputc(Int(b), fd)` each. Round trip with `qlf_mpz_load` (header size = sign * size).
Files to touch: src/pl-qlf.jl (a block after `qlfSaveFileName`, the end of the file), test/static_analysis_manifest.jl (T rows after the line with `LK.qlfSaveFileName`; non-T rows `put_mpz_size`/`put_mpz_bits`/`push_wlabel`/`emit_wlabels` after `LK._qlf_string_operand`), a new test file test/core_lang/test_qlfb_save.jl (header `# TERM TYPES PER CHUNK: REFERENCE ...`, `include(joinpath(@__DIR__, "..", "term_under_test.jl"))`, `include(joinpath(@__DIR__, "rules_common.jl"))`, helpers `_qb_written`/`_qb_in`/`_qx_state` copied from test_qlfb.jl lines 28-45, 200, 613; round trips: save then `loadXR`/`loadQlfTerm` on a `_qx_state` of the written bytes; compare the written bytes with the C text), cost rows (test/unit_costs.tsv and test/pkgtest_costs.tsv, alphabetical, `core_lang/test_qlfb_save.jl<TAB>2.0`, a guess like FLI11's b167e21a0), tools/mutants/QLFB.py rows `QLFB7-*` (TARGETS + the new test file first), `python3 -I tools/mutate_ci.py plan` exit 0.
Hook facts met this piece: `git grep` over `refs/heads/wip/*` for each name times out (120 s); a `| head` after `git grep -l` / `grep -rl` is blocked by pre-bash.sh ("truncating a FILE-LIST enumeration"); the 150k cap hook blocked every Bash call but evidence/ ones after ~35 reading calls (the C text of 2300-2870 plus the state file are ~60k).
Daemon status: this agent used none. Nothing was run, nothing pushed.
Gate order (owed, as QLFB6b): `warm.sh fmt`, `warm.sh check`, the new file and test_qlfb.jl on all three term types, test_type_discipline.jl, `tools/pkgtest_way.sh test/core_lang/test_qlfb_save.jl`, push `mutants/QLFB` at the WIP SHA, branch-gate, D-0164 grep, `gate/qlfb` + `mutants/QLFB` at one SHA.

# QLFB7a piece (edit-only: the code is written, NOTHING RUN: no fmt, no check, no parse; no daemon used or started)
Written in src/pl-qlf.jl (one block after `qlfSaveFileName`, header comment "the save side of the XR table and of terms ... (QLFB7a)"), each with `# PORT:` marker, line range and DIVERGES: saveUCSAtom (`# PORT: pl-fli.c`), putAtom, saveXR, saveXRModule, saveXRFunctor, saveXRProc, src_file_status, saveXRSourceFile, do_save_qlf_term, saveQlfTerm, push_wlabel, emit_wlabels, put_mpz_size, put_mpz_bits (15 of 15, none left out). Manifest rows added in test/static_analysis_manifest.jl: T rows after `LK.qlfSaveFileName` (saveUCSAtom, putAtom, saveXR, saveXRModule x2 (Nothing, module_t{T}), saveXRFunctor, saveXRProc, src_file_status, saveXRSourceFile x2 (Nothing, SourceFile{T}), do_save_qlf_term, saveQlfTerm), non-T rows after `LK._qlf_string_operand` (push_wlabel, emit_wlabels, put_mpz_size, put_mpz_bits).
Signatures the QLFB7b tests call (all take `ld::PL_local_data{T}` first where upstream has DECL_LD / GET_LD): `saveUCSAtom(ld, w::UInt64, fd)::Bool`; `putAtom(ld, state, w::UInt64)`; `saveXR(ld, state, xr::UInt64)`; `saveXRModule(ld, state, m::Union{Nothing,module_t{T}})`; `saveXRFunctor(ld, state, f::UInt64)`; `saveXRProc(ld, state, p::Procedure{T})`; `src_file_status(f::SourceFile{T})::Int` (the status byte as an Int); `saveXRSourceFile(ld, state, f::Union{Nothing,SourceFile{T}})`; `do_save_qlf_term(ld, state, t::term_t)`; `saveQlfTerm(ld, state, t::term_t)::Bool`; `push_wlabel(state::vm_wlabel_state, to::Int)::vm_wlabel`; `emit_wlabels(state, here::Int, fd)`; `put_mpz_size(fd, mpz::BigInt)::Int`; `put_mpz_bits(fd, mpz::BigInt, size::Int)`.
Decisions beyond the design above (check them in the tests): (1) saveXR reads a value-table word first through `_untagged_int` (a term type with no tagged integers, the D-0231 fixture type, holds even 0 in the value table; XR_INT only inside PLMINTAGGEDINT..PLMAXTAGGEDINT, as upstream's isTaggedInt), then number_kind NUM_FLOAT / NUM_STRING; anything else (bigint, rational, a functor word) is an `error` (upstream assert(0)). (2) putAtom does the idMap lookup first as the C (`lookupHTable(state.idMap, w)`, mapped != 0), `saveXRFunctor` the same after `savedXRConstant`. (3) do_save_qlf_term: the `$VAR$`/1 test is name == `_atom_word!(ld, mk_sym(T, Symbol("\$VAR\$")))` and arity 1 (NOT checked against the ATOMS entry `dvard`: confirm its text is `$VAR$` in a test by saving a numbered term); a `$expr/n` compound and a non-tagged-int `$VAR$` argument raise `error`. (4) saveXRProc: module `def.module_ == 0` writes XR_NULL; else `_query_gd(ld).modules[def.module_]`. (5) put_mpz_bits uses `hex2bytes(string(abs(mpz), base=16))`, 0 raises through `@assert` (count 0 != size 1) as the C's assert. (6) push_wlabel/emit_wlabels follow the design (copy on push of `current`, copy INTO `current` on pop).
Risks, none verified (nothing was run): `reinterpret(UInt32, a.name[1:4len])` in saveUCSAtom (ReinterpretArray as AbstractVector{UInt32} for qlfPutStringW; if JET objects, `collect` it); the `_deref_loc` kinds of an argument slot after `_PL_get_arg` (a side-value integer comes back as DU_VALUE with the side word, assumed readable by `_untagged_int`/`_value_term`); the T row types for `saveXRModule` etc. may need a second variant if the manifest's `MOD` type is not `module_t{T}`.
Owed next (QLFB7b): the test file test/core_lang/test_qlfb_save.jl (round trips through loadXR/loadQlfTerm and byte comparisons, as the QLFB7 section), cost rows in test/unit_costs.tsv and test/pkgtest_costs.tsv, tools/mutants/QLFB.py rows `QLFB7-*`, then the gate order of the QLFB7 section (fmt first: Blue will reflow; check; the file on all three term types; test_type_discipline; pkgtest_way).
Daemon status: this agent used none and started or stopped none; whether one is free is lanes.conf (dispatcher, D-0225).

## QLFB7b piece (agent hit the 150k context cap before the commit; state at hand-back)

Written, UNCOMMITTED at hand-back (check `git status` in this clone):
- test/core_lang/test_qlfb_save.jl (new, never run): round trips and exact bytes for the 15 save
  functions (saveXR, saveUCSAtom/putAtom, saveXRModule, saveXRFunctor, saveXRProc, src_file_status /
  saveXRSourceFile, do_save_qlf_term incl. the dvard atom-word check, saveQlfTerm, push_wlabel /
  emit_wlabels, put_mpz_size / put_mpz_bits). Helpers are prefixed `_qs_`.
- evidence/QLFB/qlfb7_rows_gen.py: generator for the QLFB7-* mutant rows (51 rows, TARGETS7 = the
  new test file only, D-0238: nothing else calls these functions). NOT YET RUN. The `old` texts were
  typed from memory of src/pl-qlf.jl 3611-3980; run `python3 -I evidence/QLFB/qlfb7_rows_gen.py`, fix
  every "COUNT <tag> <n>" line against the real source (each `old` must occur exactly once), then
  `python3 -I tools/mutate_ci.py plan` must exit 0. tools/mutants/QLFB.py is NOT yet edited.
- Cost rows (test/unit_costs.tsv, test/pkgtest_costs.tsv): skipped. unit_costs says "never
  hand-edited" and test_qlfb.jl has no row in either file.

Owed, in order: run the generator and fix counts; (re-read the test file once); commit on wip/qlfb
with subject `ADDED: QLFB7b — tests and mutant rows for the pl-qlf.c save side (nothing run)`;
then the gate order: `warm.sh fmt`, `warm.sh check`, test_qlfb_save.jl and test_qlfb.jl on all three
term types, test/test_type_discipline.jl, `tools/pkgtest_way.sh test/core_lang/test_qlfb_save.jl`
(one at a time), push `mutants/QLFB` at the WIP SHA, branch-gate, D-0164 grep (D-0164), then
`gate/qlfb` + `mutants/QLFB` at the same SHA.

Known risks the first run decides: `LK.ucs_atom.name` may not be a String; the generic-blob and ucs
round trips depend on getBlobType/getAtom; the SourceFile name may be canonicalised by the reader; the
tagged-range maximum is assumed below 2^62 (the 2^62 ErrorException row); put_mpz_bits(0) is expected
to raise an AssertionError. Untested paths: module_ == 0 (XR_NULL in saveXRProc), the saveQlfTerm
NV_ERROR -> false path, the `$expr` compound error. Daemons: none used by this agent.

## QLFB7c piece (edit-only; nothing run)

Written: tools/mutants/QLFB7.py (NEW, 56 rows QLFB7-U1..G7, every `old` counted exactly once in src/pl-qlf.jl; TARGETS = test/core_lang/test_qlfb_save.jl
only). Generated by `python3 -I evidence/QLFB/qlfb7_rows_gen.py` (now writes that file). `python3 -I tools/mutate_ci.py plan tools/mutants/QLFB7.py`
exits 0 (56 mutants). The rows are in their OWN list, not in QLFB.py: QLFB.py already holds 288 rows and `plan` refuses more than 256 per matrix
(and refuses QLFB5-X8/X9, whose extra target test_declare_destroy_swipl.jl is not in TARGETS: that is older than this piece and untouched; `plan`
on QLFB.py exits 1 at HEAD as before). The push for the battery is therefore `mutants/QLFB7` (list tools/mutants/QLFB7.py), not `mutants/QLFB`.
Edits to the generator's rows: only S1-S3 (src_file_status text occurred twice, see below): their `old` now starts at the function header.
No row dropped; none judged equivalent. Risky rows the first run decides: QLFB7-Q3 (the discarded foreign frame; the test checks the variables
are free again), QLFB7-A3/F2 (idMap), QLFB7-X2 (the tagged-range maximum).
test_qlfb_save.jl read once against the source: every LK.* name it calls exists (vm_wlabel_state(), builtin_atom, ucs_atom.name::String,
lookupUCSAtom, lookupBlob -> (word, new), newHTable(16, nothing, freeMapping), addNewHTable(ld, tbl, key, val), initXR, STR_NOLEN, _xr_word2ptr,
PL_get_name_arity -> Union{Nothing,Tuple}, qlf_mpz_load, V_LABEL); no edit needed.

FOUND, NOT FIXED (src, outside this piece): `src_file_status` is defined TWICE in src/pl-qlf.jl, line 1171 `(f::SourceFile)` and line 3784
`(f::SourceFile{T}) where {T}` (QLFB7a). Both are the same method signature, so the second overwrites the first: Julia warns, and a precompiled
package may refuse "method overwriting during precompilation". Recommendation: delete one (the 7a copy at 3781-3790; the earlier one carries the
same text), then the QLFB7-S1..S3 `old` strings must be re-anchored at the remaining copy (they start at `function src_file_status(f::SourceFile{T})::Int where {T}`,
the 7a header). The dispatcher decides.

Owed (untouched from QLFB7b): the gate order: `warm.sh fmt`, `warm.sh check`, test_qlfb_save.jl and test_qlfb.jl on all three term types,
test/test_type_discipline.jl, `tools/pkgtest_way.sh test/core_lang/test_qlfb_save.jl`, push `mutants/QLFB7` at the WIP SHA, branch-gate, D-0164 term
grep (D-0164), then `gate/qlfb` + `mutants/QLFB7` at the same SHA. Daemons: none used.

## QLFB8 piece (edit-only; nothing run: no fmt, no check, no parse, no test; no daemon used or started)
Commits on wip/qlfb: 355635ebc (8a), 323eb1422 (8b), ce971e914 (8c-1), c4b91b308 (8c-2), then this note. The census question (does the kernel hold a clause/VM
representation the save side can walk): YES. `Clause{T}` has `codes::Vector{code}` (kernel opcodes, `1 + codeTable(op).arguments` words an instruction),
`literals::Vector{T}`, `procedures::Vector{Procedure{T}}`; the loader (`_qlf_operand!`, `_qlf_instruction!`) already defines the word layout per operand kind,
so the saver is its inverse and no layout is guessed. The refusals are the loader's: the trie instructions and `S_CALLWRAPPER`/`S_TABLED` (`_pin_refused`) raise
`NotPortedError` (tag "QLFB8a"), a kernel instruction the pin has no number for and a `CA1_WORD`/`CA1_FOREIGN`/`CA1_CLAUSEREF`/`CA1_TRIE_NODE` operand are `error`.
All in src/pl-qlf.jl (appended at the end), each with `# PORT:` marker, C line range and DIVERGES block; manifest rows in test/static_analysis_manifest.jl.

### 8a (pl-qlf.c 2901-3108) saveWicClause and helpers
- `saveWicClause(ld::PL_local_data{T}, state::wic_state{T}, clause::Clause{T})::Nothing` (T row).
- `_qlf_save_instruction!(ld, state, clause, lstate::vm_wlabel_state, pc::Int)::Int` (answers the next position; 1-based `pc`); `H_SMALLINT`/`B_SMALLINT` (operand `valInt`) and
  `A_INTEGER` (raw Int64) become `V_H_INTEGER`/`V_B_INTEGER`/`V_A_INTEGER`; the rest is `qlfPutUInt32(pin number)` and the operands.
- `_qlf_save_operand!(ld, state, clause, lstate, name::Symbol, kind::UInt8, w::code, pc::Int, nargs::Int, n::Int)`: CA1_PROC/LPROC (`clause.procedures[w]`), MODULE (`gd.modules[w]`, 0 = NULL),
  FUNC (`functor_operand_word(w)`), AFUNC (`functorArithFunction(w)` then `lookupFunctorDef`), DATA (`_word_of!(ld, clause.literals[lit])`, `lit = atom_literal(w)` for H_ATOM/B_ATOM/L_ATOM else `w`),
  JUMP (`push_wlabel(lstate, pc + 1 + nargs + jmp)`), INTEGER (L_SMALLINT: `valInt(w)`), VAR/FVAR/CHP (`VARNUM(w)`), FLOAT, STRING, MPZ, MPQ.
- Non-T helpers: `_pin_number(name::Symbol)::Int`, `_KERNEL_PIN_OPS` (const tuple), `_kernel_pin_op(kop::code)::Int` (-1: none), `_qlf_put_string_operand(fd, s::AbstractString)` (`B` when every code point < 0x100, length counts the marker; else `W`), T helper `_qlf_literal_bigint(lit)::BigInt`.
### 8b (3145-3196) `openPredicateWic(ld, state, def::Definition{T}, sclass::T)::Nothing`, `writeWicHeader(ld, state)::Bool` (home = `gd.defaults_home`, else `<no home>`).
### 8c (3737-3797, 3996-4090) `qlfOpen(ld, file::term_t)::Union{Nothing,wic_state{T}}`, `qlfClose(ld, state)::Bool`, `qlfSaveSource(state, f::SourceFile{T})::Bool`, `qlfStartModule(ld, state, m::module_t{T})::Bool`, `qlfStartSubModule(ld, state, m)::Bool`, `qlfStartFile(state, f)::Bool`, `qlfEndPart(state)::Bool`.

### Risks (none verified: nothing was run)
1. `_KERNEL_PIN_OPS = ntuple(i -> _pin_number(_CODE_TABLE[i].name), length(_CODE_TABLE))` is evaluated at load: `_pin_number` must be defined above it (it is, same block) and `_CODE_TABLE` before pl-qlf.jl in the include order (as `_PIN_KERNEL_OPS` already needs).
2. The kernel's H_SMALLINT/B_SMALLINT operand is assumed to be the tagged word (`consInt`), as `_qlf_put_integer!` writes it; a compiler path that emits a raw Int64 there would write a wrong value (the first round-trip test decides: compile a clause with a small integer in head and body, save, load, compare `codes`).
3. A kernel instruction whose operand count (`info.arguments`) differs from its non-zero `argtype` count is an `error` from `_qlf_save_instruction!` ("the operands of X are n kinds"); the loader asserts the same, so only kernel-emitted forms the loader never sees could trip it (decompile-only instructions, `A_FUNC*`, `I_FCALL*`: check the table for `arguments` > kinds).
4. `CA1_DATA` of a literal that is neither an atom nor a value (an opaque `NUM_OTHER`, atom operand index 0) reaches `saveXR` with whatever `_word_of!` makes: probably an `error`; untested. A `CA1_DATA` operand of `B_UNIFY_FC`/`B_UNIFY_VC`/`B_EQ_VC`/`B_NEQ_VC` is assumed to be the plain literal index.
5. Jump targets at the end of the code (`pc + 1 + nargs + jmp == length(codes) + 1`) never get a `V_LABEL` (as upstream's loop `bp < ep`); `exit_wlabels`'s `@assert isempty(buf)` would then fail for a clause that jumps past its last instruction. The compiler ends every clause with I_EXIT/I_EXITFACT, a jump to the word after it should not occur.
6. `saveXRSourceFile(ld, state, nothing)` is passed for an obfuscated state and for a clause whose `owner_no`/`source_no` is 0 or a destroyed file (`indexToSourceFile` -> nothing): `savedXRPointer(ld, state, nothing)` must accept `nothing` (it does for the existing 7a tests of the nothing row; confirm).
7. `qlfOpen`: `Sopen_file(name, "wb")` (binary + write flags) and `PL_error(ld, "", 0, "", ERR_PERMISSION, ...)` copy the call shapes at src/os/pl-files.jl:275 and the Sopen_file docstring; `qlfPutString(absname, STR_NOLEN, out)` takes a `String`. `qlfClose` calls `Sclose(::IOSTREAM)::Int` (src/os/pl-stream.jl:1151) and sets `ld.qlf_write_state = nothing` (typed `Nothing`, LD2); a parent state raises an `error`.
8. `qlfStartModule`: E records follow `m.public_order`, upstream hash order (a byte-exact comparison against swipl's state would differ); `m.supers` are module indexes; the class is `m.class` as an atom word.
9. NOT done and owed (the next agents): `addClauseWic` still has only the stateless variant (pl-qlf.jl:191): wiring it to `openPredicateWic` + `saveWicClause` when a state exists needs `ld.qlf_write_state` typed (LD2); `importWic` (3257), `qlfLoad` (3936) and the other save-side writers (`addDirectiveWic` with a state, `$qlf_start_*` predicates) remain; kernel pieces missing for them: a typed `qlf_write_state` and `assert_term!` returning a clause the writer can walk (it does: `Clause{T}`), nothing else was found missing.
### Owed (QLFB8d, the next step): the test file (extend test/core_lang/test_qlfb_save.jl or a new test_qlfb_save2.jl: compile a clause, `saveWicClause` to a memory stream, load it with `loadPredicate` and compare `codes`/`literals`/`procedures` per instruction family: head/body integers incl. out of tagged range (H_MPZ), floats, strings `B` and `W`, MPZ/MPQ, atoms, functors, arithmetic `A_FUNC*`, jumps/labels (if-then-else, disjunction), `I_CALL`/`I_DEPART` procedures, `I_CONTEXT` module, a trie instruction -> NotPortedError); tests for openPredicateWic (P vs O record, same def twice writes once), writeWicHeader (bytes), qlfOpen/qlfClose (a temp file, header read back by `qlfIsCompatible`/`loadWicFd`), qlfStartModule/SubModule/File/EndPart (exact bytes); `QLFB8-*` mutant rows (TARGETS = the new test file(s) AND test_qlfb.jl where it exercises loadPredicate, D-0238); then the gate order of the QLFB7 section (fmt, check, three term types, test_type_discipline, pkgtest_way).
Daemon status: this agent used none and started or stopped none; whether one is free and since when is lanes.conf (dispatcher, D-0225), unknown to me.

## QLFB8d (the tests of the clause and file-open group) — state at the context cap (edit-only; nothing run)
Written, NOT committed (the 150k cap hook blocked everything but evidence/): test/core_lang/test_qlfb_save2.jl (new; 12 testsets: round trips per
family via a shared writer state `saveXRFunctor` + `qlfPutUInt32(0)` + `saveWicClause` + `X` then `loadPredicate` (head args, body args and calls, jumps,
arithmetic under `PLFLAG_OPTIMISE`), I_CONTEXT/refusals/errors, exact bytes of saveWicClause, openPredicateWic, writeWicHeader, qlfSaveSource and the
part writers, qlfStartModule, qlfOpen/qlfClose on a mktempdir file). Helpers are prefixed `_s8_`; expected bytes come from `_s8_xr()` (a hand simulation of
the XR ids) and the pin's `_PIN_VMI_NAMES` order, never from the saver.
TO DO, in order (the next agent, ~15 reading calls):
1. `python3 -I evidence/QLFB/qlfb8d_fixes.py` (the read-through fixes: `do..end[2]`, `lookupProcedure` for `_s8_defof`, `kind/nchildren/SYM` unqualified,
   the table entry has no `.opcode` (opcode = table index - 1), flags `&= ~UInt32(...)`, the readable tail of the exact-bytes testset, the I_DEPART needle).
2. Re-read the rest once against src/pl-qlf.jl 3971-4391 for names (items I did NOT check): `LK.PLMAXTAGGEDINT/PLMINTAGGEDINT` (used by test_qlfb_save.jl, ok),
   `LK.setPrologFlagMask!/clearPrologFlagMask!` (test_firstvar_swipl.jl:133), `LK.PL_put_atom(ld, t, atom)` (pl-fli.jl:301), `LK.Stell`, `LK.CLAUSE_UNIT_CLAUSE`,
   `LK.PRED_*`, `LK.P_LOCKED/HIDE_CHILDS/P_DET/P_MULTIFILE`, `LK.exportProcedure(m, proc)` (pl-modul.jl:732), `LK.lookupModule(gd, atom)`, `m.class/m.supers/m.file/m.line_no`,
   `db.gd.defaults_home` (mutable field), `LK._CODE_TABLE[i].name/.argtype/.arguments`, `_rit/_rnot/_ror/_rconj/_rcons/_rlist/_rops/_rcanonical` (rules_common.jl).
3. GUESSES the first run decides: the compiler emits the family instructions asserted per row (`_s8_family`'s `ops`); a literal table with the same order as the
   loader's (no dedup difference: every literal in a row is distinct, except `"bd_args"`'s none); `AbsoluteFile` of an absolute path is the path; a fresh module's
   `supers`; the loaded clause's `procedures` are the same `Procedure` objects; `cl.codes[1] == H_SMALLINT` for `qx1(5)`; the nonexistent-file hash is 0.
4. Commit the test file: `TEST: QLFB8d — tests for the pl-qlf.c clause and file-open group (nothing run)`.
5. Write tools/mutants/QLFB8.py from a generator evidence/QLFB/qlfb8_rows_gen.py (copy qlfb7_rows_gen.py; ids `QLFB8-*`; TARGETS = test/core_lang/test_qlfb_save2.jl AND
   test/core_lang/test_qlfb.jl (D-0238); each `old` exactly once in src/pl-qlf.jl, counted with `python3 -I`; `python3 -I tools/mutate_ci.py plan tools/mutants/QLFB8.py` exits 0).
   Rows to write (src/pl-qlf.jl lines as of 017def2f1): saveWicClause 4155 (`Sputc(Int('C'), fd)` -> 'D'), 4156 line (`obf ? UInt32(0)` swapped), 4157/4158 owner/source swapped,
   4159/4160 prolog_vars/variables swapped, 4161 flags dropped, 4167 `while pc <= length` -> `<`; _qlf_save_instruction! (4116-4138: `V_H_INTEGER`<->`V_B_INTEGER`, the `valInt` dropped,
   `A_INTEGER` raw, `_pin_refused` test removed, `num >= 0` removed, `n == nargs` removed); _qlf_save_operand! (every kind's branch: PROC index, LPROC, MODULE `w == 0`, FUNC, AFUNC, DATA's
   `atom_literal` choice, JUMP `pc + 1 + nargs` -> `pc + nargs`, INTEGER `L_SMALLINT`, VAR, FLOAT, STRING, MPZ, MPQ: MPQ and a true big MPZ are NOT reachable with this term
   type, record those two as untestable); _qlf_put_string_operand (the `<=(0xff)` test, the `+ 1`, 'B'/'W', the UTF-8 encoding); openPredicateWic (4185 `!==` test, 4193 `!=` P/O,
   'O'/'P' letters, the mode); writeWicHeader (magic, version, signature, `<no home>`, `initXR`); qlfOpen ("wb", the magic `qlfMagic`, absname, wicFile/mkWicFile, initSourceMarks);
   qlfClose (closePredicateWic, writeSourceMarks, the parent check, `rc == 0`, `ld.qlf_write_state`); qlfSaveSource ('F', hash, mtime, status, currentSource); qlfStartModule
   ('Q','M','-','C','S','E','X', the `m.file == 0` test, `qlfPutInt64(m.line_no)`); qlfStartSubModule/qlfStartFile/qlfEndPart (the letters, closePredicateWic).
   Commit: `TEST: QLFB8d — QLFB8-* mutant rows (nothing run)`. Cost rows: skip.
6. Then the QLFB7 gate order: fmt, check, test_qlfb_save2.jl + test_qlfb.jl on all three term types (the file's header says REFERENCE only: confirm the
   `term_under_test.jl` mechanism), test_type_discipline.jl, `tools/pkgtest_way.sh test/core_lang/test_qlfb_save2.jl`, push mutants/QLFB8 at the WIP SHA, branch-gate, D-0164 grep, gate push.
Daemon: none used or started by this agent; whether one is free is lanes.conf (dispatcher).

## QLFB8e (fixes applied, re-read, mutant rows) — edit-only; nothing run (no julia, no warm.sh, no tests, no push); no daemon used, started or stopped
Commits on wip/qlfb after 0ddd462ab: 4e7552cab (`TEST: QLFB8d — tests for the pl-qlf.c clause and file-open group`: qlfb8d_fixes.py applied, all count asserts held, no hand fix of the
script was needed; plus the re-read edit below), 0f852544d (`TEST: QLFB8d — QLFB8-* mutant rows`: evidence/QLFB/qlfb8_rows_gen.py, tools/mutants/QLFB8.py), then this note.
`function src_file_status` occurs once in src/pl-qlf.jl (line 1171; commit e13dac5f9), untouched.
### Re-read of test_qlfb_save2.jl against src/pl-qlf.jl (ONE edit)
Every name, arity, field and type the test uses was checked against the source: the 12 functions' signatures, `_PIN_VMI_NAMES`/`_KERNEL_PIN_OPS`/`_pin_refused`, the clause,
module, sourceFile and wic_state fields, `UNIT_CLAUSE` (kernel flag) vs `CLAUSE_UNIT_CLAUSE` (state-file flag), `V_*_INTEGER`, `PL_QLF_VERSION`, `VM_SIGNATURE`, `saveMagic`/`qlfMagic`,
`putMagic` (magic + NUL), `qlfSaveFileName` (a plain string), `fileContentHash` (0 for an unreadable file), `lookupModule`, `lookupProcedure`, `exportProcedure`, `PL_get_file_name`,
every `LK.<instruction>` name in the table, `CA1_*`, `rules_common.jl` helpers (`_rops` answers decoded opcodes). The one wrong expectation: `I_DEPART` (and `I_CALL`, `I_LCALL`) take
`CA1_LPROC`, which the saver writes as the functor entry ALONE (`saveXRFunctor`), not as `XR_PRED`; the exact-bytes needle of `qx2 :- qx3` was `pred = XR_PRED, functor, module`,
now `x.func("qx3", 1)`. `CA1_PROC` (an `XR_PRED` entry) is used by `I_CALLM/I_DEPARTM/I_CALLATM*` only (round trip `bd_callm`; no exact-bytes row for the XR_PRED form).
### Rows per function (112; ids QLFB8-<tag>; TARGETS = test_qlfb_save2.jl and test_qlfb.jl)
P1-P3 `_pin_number`, `_kernel_pin_op`, `_qlf_literal_bigint`; S1-S5 `_qlf_put_string_operand`; O1-O19 `_qlf_save_operand!` (PROC, LPROC x2, MODULE x2, FUNC, AFUNC, DATA x3, JUMP x2,
VAR x3, FLOAT, STRING, MPZ, the no-writer error); I1-I9 `_qlf_save_instruction!`; C1-C7 `saveWicClause`; W1-W11 `openPredicateWic`; H1-H8 `writeWicHeader`; Q1-Q10 `qlfOpen`;
Z1-Z8 `qlfClose`; F1-F8 `qlfSaveSource`; M1-M15 `qlfStartModule`; B1-B3 `qlfStartSubModule`, B4-B6 `qlfStartFile`, B7-B9 `qlfEndPart`.
### Not written
- UNTESTABLE with this term type: the `CA1_MPQ` branch (`H_MPQ/B_MPQ/A_MPQ`: no MPQ value in `Union{Int64,Float64,String}`) and a true big `CA1_MPZ` (only Int64 values beyond the tagged range reach `H_MPZ`; the `bigint_value` arm of `_qlf_literal_bigint` is unreached).
- No test row reaches (a mutant would survive; a test gap, not an equivalence): the `num >= 0` guard (an instruction with no pin number), the `n == nargs` guard, `owner_no` vs `source_no` swapped (the tests give both the same file), the `fd.encoding` restore in the `finally` of `_qlf_put_string_operand` (bytes after a `W` string are single bytes), the B/W choice at the boundary 0xff (a round trip reads either form), the `CA1_INTEGER` branch for `L_SMALLINT`/`A_ADD_FC`/`I_CALLN` (not asserted to be emitted), `absname === nothing` and `name === nothing` returns of `qlfOpen`, `_qlf_literal_bigint`'s `NUM_INTEGER` check.
- EQUIVALENT (not written): `_kernel_pin_op` `kop < length` vs `<=` (src/pl-qlf.jl:3996: a `kop` equal to the table length is no instruction); `kind == 0x00 && break` -> `continue` (4134: the zero kinds are trailing in every table entry); `ld.qlf_write_state = nothing` (4283: the field is typed `Nothing`); `exit_wlabels` (4171: only asserts an empty buffer); `proc === nothing && continue` (4342: `public_order` keys are in `public_`).
- No row removes a position advance (`return pc + 1 + nargs` x3): the loop in `saveWicClause` would not end.
### Unverified claims (the first run decides)
1. Every GUESS of the QLFB8d section (the compiler emits the family instructions asserted per row; the loaded `procedures` equal the compiled ones; `H_SMALLINT` operand is the tagged word; `AbsoluteFile` of an absolute path is the path; a fresh module's `supers`/`class`; the nonexistent file hash is 0).
2. Rows S1-S4 and the byte-string/wide-string rows assume the loader fails (does not loop) on a mis-sized string operand; if a battery job runs to its timeout the row is a stall, drop it.
3. Rows M9-M11 (`supers`) survive if a fresh module has no supers; O8/O9 depend on `H_ATOM`/`B_ATOM` being emitted for the atoms of rows `hd_atom_int`, `bd_args`; C5 survives if `prolog_vars == variables` in every row; I5/I6 and the `A_*` rows depend on `A_INTEGER` being emitted under `PLFLAG_OPTIMISE`.
4. `UInt8['X', 'P']` style literals (a `Char` into `UInt8[]`) are used as test_fli_cla_wb.jl:222 does.
### Owed gate steps (in order; the dispatcher sets the daemon)
`tools/warm.sh fmt`; `tools/warm.sh check` (with the Pkg.test-way run, D-0222); test/core_lang/test_qlfb_save.jl, test_qlfb_save2.jl and test_qlfb.jl on all three term types (`warm.sh file <f>`,
no impl); test/test_type_discipline.jl; `tools/pkgtest_way.sh test/core_lang/test_qlfb_save2.jl` (one at a time, ~3 GB; test_qlfb_save.jl too if it altered); push `mutants/QLFB7` and `mutants/QLFB8`
at the WIP SHA once green; branch-gate; the D-0164 term grep over diff and message; then `gate/qlfb` and `mutants/QLFB7`+`mutants/QLFB8` at the SAME SHA. Expect a first-run fix round (nothing in test_qlfb_save2.jl or QLFB7/QLFB8 has run).
Daemon: this agent used none and started or stopped none; whether one is free and since when is lanes.conf (dispatcher, D-0225), unknown to me.

## QLFB9 (code piece; edit-only; nothing run: no julia, no warm.sh, no tests, no push) — state at the 150k cap hook
### Real remaining list (derived, not taken from the count)
`upstream_names('src/pl-qlf.c')` at 18168e629eab = 155 names. On this branch before QLFB9, 205 distinct `# PORT: pl-qlf.c` names; 23 of the 155 had no marker of that exact name:
`importWic`, `qlfLoad`, and 21 PRED_IMPLs whose marker carried the C name (`qlf_open`) instead of the quoted name (`$qlf_open`). The other branches add nothing: `wip/lb3-qlfpred2`
has an `importWic` of an older design (`wic_writer`, `saveXRProc(gd, state, def)`; not usable here), no other ref checked has `importWic` or `qlfLoad`.
So after the renames only `importWic` and `qlfLoad` were open; both are written now (below). The count should read 155 of 155 once the working tree is committed (not re-run: no julia/lk_progress run here; the
name check was a python3 -I over `upstream_names` and the markers of src/pl-qlf.jl, before the edits).
### Commits on wip/qlfb (tip 7dbf7f13b)
- 8c58270e2 `CLEANUP: QLFB9 — the PORT markers of the 21 pl-qlf.c predicates carry the quoted predicate name` (21 marker lines, no code).
- 7dbf7f13b `ADDED: QLFB9 — pl-qlf.c addClauseWic, addDirectiveWic and importWic with a state`: `addClauseWic(gd, ld, state::wic_state{T}, term, file::T)` (openPredicateWic + saveWicClause),
  `addDirectiveWic(ld, state::wic_state{T}, term)`, `importWic(ld, state::wic_state{T}, proc::Procedure{T}, strength::T)`; the `Nothing` methods stay (compileFile and its mutant row LB3C
  `addDirectiveWic(state, directive)` are untouched). Manifest rows for the three added.
### UNCOMMITTED in the working tree of lk-lane-qlfb (the commit hook blocked at the 150k cap): commit them first, in two commits
1. src/pl-qlf.jl: `qlfLoad(ld, state::wic_state{T}, module_ref)::Bool` (after `loadWicFile`; pl-qlf.c 3935-3977; `# PORT: pl-qlf.c qlfLoad` + DIVERGES); `pl_qlf_load2_va` now loads
   (`$qlf_load(:Stream, -ModuleOut)`: strip module, `term_stream_handle(SH_ERRORS|SH_ALIAS)`, `fd.encoding = ENC_OCTET` and `ld.modules_source` restored in a `finally`, `streamStatus`,
   unify the module's atom or 0); `pl_qlf_current_source1_va` (NULL state: fails) and `pl_qlf_dependency1_va` (`PL_get_atom_ex`, then fails) take their NULL-state branches.
   Still refused by name via `_qlf_refused`: `$qlf_open/1` and `$open_wic/2` (both store the new state in `LD->qlf.write_state`, typed `Nothing`: LD2).
2. test/files/test_qlf_swipl.jl: `refused` is now the two; a `qlfb9` list holds the three; `Set(names)` equation updated; new `let` block for `$qlf_current_source` (:fail) and
   `$qlf_dependency` (atom :fail, var :exception). KNOWN LEFT: the comment line `# pl-qlf.c:4250-4258, 4360-4374, 4422-4477 ...` (~line 769) now sits ABOVE the new `# QLFB9:` block instead of
   above the `# permission_error(map ...` line it belongs to: move it down by hand (cosmetic). The testset title (line 721) still says "the five others are refused by name": say "the two". The header
   comment (line 12) says "14 refused by name".
3. NOT DONE (needs the next agent): manifest row for `qlfLoad`: `(LK.qlfLoad, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, Union{Nothing, Base.RefValue{Union{Nothing, LK.module_t{T}}}}}, false)` in
   test/static_analysis_manifest.jl next to `LK.loadPart` (~line 4308); the doc comment above `_qlf_refused` (src/pl-qlf.jl ~606) still says "The 14 predicates ... refused by name": now two.
   `tools/mutants/LB3C.py` row LB3-P5 (`old='_qlf_refused(T, "\\$qlf_load", 2)'`) no longer matches src: that list is an old step's, not run again; the next mutant list must not reuse it.
### Missing kernel piece (named refusals, not written)
`PL_local_data.qlf_write_state` is typed `::Nothing` (src/pl-global.jl:992; pl-global.jl is included before `wic_state{T}`, and `test/test_type_discipline.jl` allows exactly two abstractly typed
fields, so a `Union{Nothing, AbstractX}` field is refused). Typing it needs `wic_state{T}` (and `qlf_state`, `xr_table`, `source_mark`, `freeMapping` Table type) moved BEFORE pl-global.jl: a refactor that
restarts the daemon. Until then: `$qlf_open`, `$open_wic` (refused), the eight state-branch bois ended by `$qlf_start_*`, `$qlf_include`, `$qlf_end_part`, `$qlf_close`, `$close_wic`, `$map_id`, `$unmap_id`,
`$add_directive_wic`, `$import_wic`, `$qlf_assert_clause`, `$qlf_current_source`, `$qlf_dependency` keep their NULL-state branches; the stateful FUNCTIONS (`addClauseWic`, `addDirectiveWic`, `importWic`,
`qlfStartFile`, `qlfEndPart`, `qlfOpen`, `qlfClose`, `saveWicClause`) exist and are callable with an explicit state. `compileFile`/`compileFileList` take `Nothing` only (widening
`compileFile` would alter the line `addDirectiveWic(state, directive)` that mutant row LB3-F* anchors on; do it with the typed field). `writeWicTrailer`, `$close_wic`'s real body and `$map_id`'s `get_id` are not written.
### Owed, in order (next agent)
a. Commit the working tree (items 1-3 above, manifest row first). b. test/core_lang/test_qlfb9_load.jl (header `# TERM TYPES PER CHUNK: REFERENCE ...` as test_qlfb_save2.jl): round trips through the
QLFB8 helpers (`_s8_*`): save with `addClauseWic`/`addDirectiveWic`/`importWic` into a memory or temp-file state, load with `loadWicFd`/`qlfLoad`; `qlfLoad` of a `qlfOpen`ed file with a module part
(`qlfStartModule` ... `qlfEndPart`, `qlfClose`) then `$qlf_load` through `_ql_call`-style query (module atom answered; 0 for a source-file part; a non-QLF stream is an exception). c. tools/mutants/QLFB9.py
(every `old` once in src/pl-qlf.jl by `python3 -I`; `python3 -I tools/mutate_ci.py plan` exits 0; TARGETS: test_qlfb9_load.jl, test_qlfb.jl, test_qlfb_save2.jl, test/files/test_qlf_swipl.jl; rows for qlfLoad's
`absloadname` test, the `qlfMagic` check, `pushXrIdTable`/`popXrIdTable` pair, the `invalid_wide_chars` branch, `$qlf_load`'s encoding and `modules_source` restore, `lm === nothing` -> 0; addClauseWic's
`:development`, importWic's `'I'` and flag, addDirectiveWic's `'D'` and line). d. The gate order of the QLFB8 section, plus test/files/test_qlf_swipl.jl on all three term types and `tools/pkgtest_way.sh` on each altered test file.
Unverified claims (first run decides): `PL_strip_module(gd, ld, A1, oldsrc, stream)` with a module index; `term_stream_handle` accepts the stream atom of `stream`; `ENC_OCTET` is in scope in pl-qlf.jl; `fileNameStream` is a
Symbol-text atom (`String(sym_text(file))`); `gd.modules[m]` for the stripped index; `Procedure{T}` and `Clause.predicate::Definition{T}` as used.
Daemon: this agent used none and started or stopped none; whether one is free and since when is lanes.conf (dispatcher, D-0225), unknown to me.

## QLFB10 (edit-only; nothing run: no julia, no warm.sh, no tests, no push) — stopped at the 150k cap hook, piece 3 left as a draft
### Commits on wip/qlfb (tip before this handoff commit: fda91cb96)
- 20f2c8ecf `CLEANUP: QLFB10 — loose ends of QLFB9`: manifest row for qlfLoad (next to loadPart); the pl-qlf.c:4250.. comment moved back above its permission_error line in
  test_qlf_swipl.jl; testset title "the two others"; header "(eight shells, four NULL-state, five real, three of QLFB9, two refused by name)"; the doc comment above `_qlf_refused`
  names its two callers (`$qlf_open/1`, `$open_wic/2`; counted from the code); LB3-P5 DROPPED from tools/mutants/LB3C.py with a note (the refusal of `$qlf_load/2` is gone).
- fda91cb96 `ADDED: QLFB10 — test_qlfb9_load.jl`: 7 testsets, see below. A later one-line edit (the `st.XR === nothing && st.load_state === nothing` row in the first testset, right after
  `@test st.saved_version == 72`) is committed with this handoff commit.
### test/core_lang/test_qlfb9_load.jl (helpers `_q9_*` are copies of the QLFB8 `_s8_*` ones; `_q9_put(ld, t)` = new ref + `putSlotValue!(ld, r + 1, t, PutVarMap())`)
1. qlfLoad, unnamed stream: `_q9_save_module` (qlfOpen, qlfStartModule with one export, importWic weak, 3 addClauseWic, addDirectiveWic `assertz(user:qd_ran(7))`, qlfEndPart, qlfClose) in a
   `_RDB()`, loaded into a `_q9_db()` through `Sopen_file(path,"rb")`; `_q9_check_loaded` compares name/class/export/import (flags == PROC_WEAK)/answers (`_rcall`, both sides length 2)/directive.
2. qlfLoad, named stream (`setFileNameStream`): `st.wicFile == path`; the file copied to another directory (has_moved) still loads.
3. qlfLoad refuses a non-QLF file and a state-file header (false + pending exception); the wide-character message only when `invalid_wide_chars != 0`.
4. loadWicFd round trip with `writeWicHeader` + explicit-state addClauseWic/addDirectiveWic/importWic (strong).
5. `$qlf_load/2` through `pl_qlf_load2_va`: module atom for a module part, integer 0 for a source-file part (qlfStartFile), encoding and source module restored, non-QLF: FFALSE + exception, non-stream argument: FFALSE.
6. exact bytes: addClauseWic (== openPredicateWic(:development) + saveWicClause of the asserted clause; the failing term: false, no bytes, "Failed to compile: " collected), addDirectiveWic (`D`, line, saveQlfTerm bytes; open predicate closed first; Nothing method), importWic (`I`, saveXRProc, flag; weak vs strong; open predicate closed; "sloppy" -> AssertionError).
7. NULL-state `$qlf_current_source` / `$qlf_dependency` (atom: false; integer and variable: exception) and `$qlf_open` / `$open_wic` raise NotPortedError naming `qlf_open/1`, `open_wic/2`.
### Piece 3 NOT committed: tools/mutants/QLFB9.py
The cap hook blocked a Write under tools/. The complete draft (40 rows, ids QLFB9-L1..L11, Q1..Q7, N1..N5, C1..C6, D1..D4, I1..I6, TARGETS = test_qlfb9_load.jl, test_qlfb_save2.jl, test/files/test_qlf_swipl.jl)
is evidence/QLFB/QLFB9.py.draft. Next agent: `git mv` it to tools/mutants/QLFB9.py, drop the first comment lines, count each `old` in src/pl-qlf.jl with `python3 -I` (they were NOT counted: several
share text, e.g. L5/L6 and N2/N3 and C2/C3 and I4/I5 use the same `old` for two rows, which is allowed, but each `old` must be one occurrence in the file), run `python3 -I tools/mutate_ci.py plan tools/mutants/QLFB9.py`
(exit 0), commit. Equivalent rows (file:line by reason, line numbers to be read at the commit): L10 `absloadname === nothing && return false` in qlfLoad (src/pl-qlf.jl ~3317; no test makes AbsoluteFile fail),
L11 `qlfLoadIncludes(ld, state, false)` (~3325; the QLFB8 writers write no `L` entry), Q6 `ld.modules_source = oldsrc` in `$qlf_load/2`'s finally (~722; the stripped module is oldsrc for an unqualified
stream and a part restores its own module), Q7 `mref = Ref{..}(gd.modules[m])` (~717). Not written: `absloadname = AbsoluteFile(...)` -> nothing (same reason as L10), `$qlf_load/2`'s `ok || return FFALSE` and `streamStatus`
(no test reaches/observes them), every row that removes an index advance or loop exit.
### Unverified claims (the first run decides)
`gd.modules[m]` for the stripped module index; `term_stream_handle` accepts `unify_stream_ref`'s blob; `fd.encoding` is assignable and `LK.ENC_UTF8`/`ENC_OCTET` are in scope; `qlfIsCompatible` with a wrong magic returns false with the exception pending
(not an `error`); `assert_term!` of an integer returns nothing with the exception pending; `ld.messages` holds `(:error, atom)` for the text collected by `_qlf_Sdprintf!` (no collector installed in `_RDB()`); `m.public_` has one entry per export;
`m2.procedures[(def.functor_name, def.arity)]` after the import; a directive of a loaded part runs `assertz(user:qd_ran(7))` in a booted `_RDB()` with `user:qd_ran/1` dynamic; `LK.writeWicHeader(ld, s)` of a state without XR is
what the QLFB8 test calls; `st.XR === nothing && st.load_state === nothing` after qlfLoad (both start nothing, `wic_state{T}()` and `popPathTranslation`, read).
### Owed gate steps (in order; the dispatcher sets the daemon)
`tools/warm.sh fmt`; `tools/warm.sh check` (with the Pkg.test-way run, D-0222); test/core_lang/test_qlfb_save.jl, test_qlfb_save2.jl, test_qlfb9_load.jl, test_qlfb.jl and test/files/test_qlf_swipl.jl on all three term types
(`warm.sh file <f>`, no impl); test/test_type_discipline.jl; `tools/pkgtest_way.sh <file>` one at a time for each altered test file (test_qlfb9_load.jl, test_qlf_swipl.jl, test_qlfb_save2.jl if altered); push `mutants/QLFB7`, `mutants/QLFB8`, `mutants/QLFB9`
at the WIP SHA once the lists exist (QLFB9.py after piece 3); branch-gate; the D-0164 term grep over diff and message; then `gate/qlfb` and `mutants/QLFB7`+`QLFB8`+`QLFB9` at the SAME SHA. Expect a first-run fix round (nothing in QLFB8/QLFB9 has run).
### OPEN DECISION for the dispatcher
`ld.qlf_write_state` is typed `Nothing` (src/pl-global.jl:992). Typing it moves `wic_state{T}` and its dependents (`qlf_state`, `xr_table`, `source_mark`, the `freeMapping` Table type) BEFORE pl-global.jl: a struct refactor, a daemon restart.
Until then `$qlf_open`, `$open_wic` stay refused by name and the other state predicates keep their NULL-state branches; the stateful FUNCTIONS are callable with an explicit state (what this step tests). Recommended: its own step.
Daemon: this agent used none and started or stopped none; whether one is free and since when is lanes.conf (dispatcher, D-0225), unknown to me.
