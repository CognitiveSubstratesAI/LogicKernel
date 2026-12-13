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
  run (`tools/pkgtest_way.sh` per changed test file), the mutants push (`mutants/QLFB` at the WIP SHA once the list exists), branch-gate, the term-scan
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
1. src/pl-qlf.jl: `const PATH_ISDIR = 0x1` is a UInt8 but `pushPathTranslation(..., flags::Int)` and the test pass it directly (MethodError): change to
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
