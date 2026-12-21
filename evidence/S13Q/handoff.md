# S13Q handoff (worktree lk-lane-rg1, branch wip/s13q)

Nothing was run: no Julia, no warm.sh, no run_tests.sh (one daemon, busy). Every row below is UNVERIFIED on the kernel.

## Rows written (one commit each)

1. QLFB-FX2 (5e0286b0b). Test: test/core_lang/test_qlfb.jl, inside the testset
   "pushPathTranslation / qlfFixSourcePath / ...", after the `c = ...` rows (has_moved false state).
   Raw name of PATH_MAX-1 bytes, not moved: expects the atom of the raw text, no new record; a name of
   PATH_MAX bytes expects ErrorException. Why it fails against the mutant: the mutant (tools/mutants/QLFB.py
   QLFB-FX2, `if startswith(raw, ls.save_dir)`) enters the first arm with save_dir == "" and load_dir == "",
   so src/pl-qlf.jl:1892 measures 0+1+raw+1 > PATH_MAX, one byte tighter than the else arm at :1897
   (raw+1 > PATH_MAX); PATH_MAX-1 bytes raises "Path name too long". C side: pl-qlf.c:1810 and :1815.
   canonicalisePath does not refuse that length (src/os/pl-os.jl:539-560: no cut at PATH_MAX; utf8_path_lwr at
   :310-321 lets a PATH_MAX-1 byte name of one-byte characters through). List text: `equivalent` removed,
   id carries the ruling.
2. QLFB5-E1 (0a6db1d53). Test: test/core_lang/test_qlfb_save2.jl, new testset before the existing qlfSaveSource
   testset: a file holding "a" is saved by qlfSaveSource; the hash bytes are `_s8_i64(reinterpret(Int64,
   0xaf63dc4c8601ec8c))` (the published FNV-1a 64 vector of "a", as test_qlf2_classa.jl:271). The mutant writes
   Int64(0) (src/pl-qlf.jl:3182) so the bytes differ. List: test_qlfb_save2.jl added to the row's targets,
   `equivalent` removed.
3. QLFB5-E2 (69bc142db). Test: test/core_lang/test_qlfb.jl, new testset after "qlfLoadFileHash":
   atomFileContentHash of an existing file (the FNV vector), of a missing file (0) and of a blob
   (`LK.mk_blob(_R, UInt64(7), :stream, -1)`, expects 0). Against the mutant (the `is_blob` line removed,
   src/pl-qlf.jl:3174) `sym_text` of a blob raises (src/term_interface.jl:196), so the test errors.
   The row's TARGETS already hold test_qlfb.jl. `equivalent` removed, id carries the ruling.
4. A9-M92 (bcbc30306). Test: test/core_lang/test_thr_a9_swipl.jl, new testset after "THR-A9 put_frame_message":
   the local stack is filled (`ld.lTop = ld.lMax`, `ld.stacks_limit = lMax + local_spare + the other stacks`,
   the limit formula of growStacks! at src/pl-gc.jl:194-196, as test_local_stack.jl:386-392 does for
   PL_new_term_ref) so PL_new_term_refs(ld, 4) returns 0 (src/pl-fli.jl:37-39); the call must answer `false`
   and the overflow is pending (`ld.exception_term != 0 && ld.outofstack === :local`). The mutant
   (`av == 0 && return false` removed, src/pl-trace.jl:1214) goes on with reference 0 and answers true or
   raises. No src edit was needed. List text: "NOT equivalent, D-1586", `equivalent` removed.
   UNVERIFIED assumption: outOfStack! (src/pl-alloc.jl:502) works on the `_hand` engine without an open query
   (the local_stack row did it on a fresh engine); the number of words `want` (lMax + 4 + local_def_spare)
   exceeds the limit only if local_def_spare >= local_spare (both LOCAL_SPARE at start).

## Row NOT written: TL18-M4 (tools/mutants/THR-T18.py) — next piece, no commit yet

swipl's answer (read from the pin and measured with the pinned binary ~/.local/swipl-pin1-18168e62/bin/swipl):
- pl-thread.c:8132-8151 localiseDefinition: `*local = *def` copies the flags, so the instance has P_TRANSACT.
- pl-proc.c:4095-4130 `$set_predicate_attribute`: `def = proc->definition` is the SHARED definition, so
  `transact false` clears P_TRANSACT on the shared definition only; the already existing instance keeps it.
  The port does the same (src/pl-proc.jl:1906ff uses proc.definition; src/pl-thread.jl:7194 copies the flags).
- pl-inline.h:804-816 setGenerationFrame(fr): a frame whose predicate has P_TRANSACT inside a transaction gets
  the transaction generation, else the global one. The frame is first set at departure with the SHARED
  definition (no P_TRANSACT now: global generation); S_THREAD_LOCAL (pl-vmi.c:3535-3543) / the S_VIRGIN arm
  (pl-vmi.c:3378-3382, src/pl-wam.jl:7931-7934) re-set it with the instance (P_TRANSACT: transaction generation).
  An assert inside the transaction creates its clause in the transaction generation
  (pl-proc.c:1473-1478, on the instance), so only the re-set frame sees it.
- Measured with the pin (LC_ALL=C): thread_local tl18/1; call it once (creates the instance);
  `'$set_predicate_attribute'(user:tl18/1, transact, false)`; `transaction((assertz(tl18(1)), findall(X, tl18(X), L)))`
  gives L = [1]; after the transaction [1].
  The port with the mutant (setGenerationFrame dropped) keeps the departure generation (global): the clause of the
  transaction generation is not visible, L = [] (expected; not run).
- Planned row: test/db/test_thread_local_off_swipl.jl (in THR-T18's TARGETS): add a case "tl36" to `_TLO_CASES` (after
  tl35, line ~241):
  `thread_local(tl36/1), findall(X0, tl36(X0), _), '$set_predicate_attribute'(tl36(_), transact, false), transaction((assertz(tl36(1)), findall(X, tl36(X), R)))`
  and the oracle line to `_TLO_SWIPL` (end of the vector):
  `"t_tl36 c[116,95,116,108,51,54]/1(c[91,124,93]/2(i1,nil))"` (by analogy with the tl32 line; confirm it with the
  driver of that file: `_tlo_swipl_lines`, the check was started and blocked by the context cap). Check that no
  length assertion on `_TLO_CASES`/`_TLO_SWIPL` exists further down in the file (lines 330ff were not read).
- THR-T18.py: the TL18-M4 id text ("expected survivor outside a transaction") must say: equivalent only while the
  shared definition and its instance agree on P_TRANSACT (D-1585); KILL row tl36 of test_thread_local_off_swipl.jl.
  No `equivalent` field exists on that row, so only the id text is edited; keep the `old` strings byte-exact.
- If the port's answer differs from [1] on the unmutated code, record it as a porting finding (do not fix src).

## Not verified (everything)

No test was run on any term type; every new assertion is read from the code and swipl's source/pin only.
Formatting (Blue, 92 columns) was not run; the new code lines were kept short, the comment lines are long as the
neighbouring ones are. The ids of the list rows QLFB-FX2, QLFB5-E1, QLFB5-E2 and A9-M92 were edited (text only):
if a verdict ledger keys on the full id string, re-key it.

## Daemon

This agent used none and started none; lanes.conf untouched; nothing pushed.
