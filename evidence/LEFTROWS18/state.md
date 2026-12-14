# LEFTROWS18 state (lane leftrows18, wip/lane-leftrows18, base 17e4395c7, edit-only; nothing compiled, nothing run)

Class C triage of ~/backups/lk-reports/progress_main/PORT_QUEUE.md for pl-wam.c, pl-trace.c, pl-atom.c, pl-gmp.c, pl-init.c, pl-fli.c,
pl-write.c, pl-funct.c, pl-pro.c, pl-list.c, pl-text.c, pl-file.c. Pin 18168e62. 125 C rows (pl-list.c and pl-text.c have none).
Method: (a) `# PORT:` markers read from src/*.jl src/os/*.jl (no recursive grep); (b) every ~/code/lk-lane-*/evidence/*/state.md grepped by name;
(c) the C read for the rows nobody had claimed. Piece 1 hit the 150k cap after the pl-wam.c piece and before the pl-trace.c port:
pieces 2 (pl-trace.c port), 3 (test file + mutants) are for new agents.

## Done (commit 584636579, ADDED, manifest rows `# LEFTROWS18` after `dbg_except_discard_frame`, src/pl-wam.jl)
PORTED (benign: frames / choice points / the local stack are pool records with positions, so the "VM internals" token is not a blocker):
- `PL_open_signal_foreign_frame(ld, sync::Bool)::Int` (after PL_open_foreign_frame; pushFliFrame! at lTop+margin, `no_free_before = -1` DIVERGES).
- `PL_query_arguments(ld, qid)::Int` (after PL_query_engine; `argFrameP(frames[queries[qf].frame].base, 0)`, PL_api_error for an invalid qid).
- `loffset(p::Int) = p` (markers for pl-wam.c AND pl-trace.c; a position is the offset from lBase), `chp_chars(gd, ld, ch)::String`.
- `findStartChoice(ld, fr, ch)::Int`, `isCaughtInOuterQuery(gd, ld, qid, ball)::Int` (frame handle = position, -1, or 0; catcher tried with
  `can_unify_cells`), `dbgRedoFrame(ld, fr, cht)::Int`, `dbg_except_unwind_ltop(ld)` (all four UNCALLED: DBG1 owns their callers, as exceptionUnwindGC).
- Marker lines only: `# PORT: pl-wam.c __do_undo as Undo!` and `do_undo as Undo!` (src/pl-inline.jl above Undo!), `# PORT: pl-wam.c raiseSignal as raiseGcSignal!` (src/pl-gc.jl).
NOT YET WRITTEN: test/core_lang/test_leftrows18.jl, tools/mutants/LEFTROWS18.py (see "Next pieces").

## Triage, row by row (benign / struct-missing / design / platform / debug / ALREADY)
### pl-wam.c (21 rows)
- ALREADY ported: `__do_undo`, `do_undo` (Undo!), `raiseSignal` (raiseGcSignal!, GC signals only), `setContextModule__` (marker `setContextModule as setContextModule!`, pl-wam.jl:2778; the `__` form is the inline body).
- BENIGN, ported now: PL_open_signal_foreign_frame, PL_query_arguments, findStartChoice, isCaughtInOuterQuery, dbgRedoFrame, dbg_except_unwind_ltop, chp_chars, loffset.
- STRUCT-MISSING: `exception_hook` (no `gd.procedures_exception_hook5`, no `ld.exception_in_hook`, `ld.exception_fr_rewritten`; also startCritical/endCritical): its callers are DBG1 and
  the kernel's `b_throw` says "not entered". `callBreakHook`, `put_vm_call`, `put_call_goal` (the `prolog:break_hook/7` machinery: needs `codeTable`
  argtype strings, `PL_put_clref`, `stepPC`, `registers.pc` of the parent query, `LD->slow_unify`): DESIGN (DBG1, debugger code; no instruction decoder on the Julia side). `unify_gl`, `protect_var`: NOT APPLICABLE
  (a slot is never a local variable, CLAMISC1 ruling, pl-fli.jl:127), only put_vm_call/put_call_goal call them.
- `debug_yield`: DESIGN/STRUCT (needs `LD->trace.yield.port`, `qf->yield.wstate/term`, `YIELD_TERM_DEBUG`, `PL_S_YIELD_DEBUG`; yield is a thread-resumable feature DBG1/YIELD owner).
- `grow_trail_ptr`: no Julia twin (the trail is a Vector: `push!` grows it; `ensureGlobalSpace(0, ALLOW_GC)` then `tTop++`), MEMORY divergence; record only.
- `DbgPrintInstruction`: DEBUG-ONLY (`#ifdef O_DEBUG`, MSG_VMI). `FOREACH_VMH`: a macro, no function (the VMH table).
### pl-trace.c (20 rows) -- C read only for PL_put_choice, valid_choice, clear_skip, PL_get_trace_context, exitFromDebugger, canUnifyTermWithGoal (first lines), alternatives (declaration only)
- BENIGN, TO PORT in piece 2 (src/pl-trace.jl, pool records): `PL_put_choice(ld, t, ch)` (copy of PL_unify_choice at pl-trace.jl:~47 with PL_put_intptr/PL_put_atom `none`);
  `valid_choice(ld, ch)` (`0 <= type <= CHP_DEBUG` and `onStack(local, ch->frame)` = the frame index names a live pool record / `0 <= base < lMax`);
  `clear_skip(ld, port, frame, action)` (`debugstatus_skiplevel == levelFrame(frame)`, `clear(frame, FR_SKIPPED)`, `SKIP_VERY_DEEP`; CALL_PORT/CUT_PORT/UNIFY_PORT constants: CALL_PORT is
  pl-trace.jl:718, check the other two there).
- NEEDS READING before deciding (not read): `alternatives` (prints with Sfprintf: probably benign over the pools), `frameAtLevel`, `keep_searching`, `listGoal`, `saveGoal`
  (tracer UI: `LD->trace.find`/`ld.debugstatus_*`, check which fields exist), `put_frame_port`, `put_frame_message`, `PL_get_trace_context` (needs put_frame_message + `ld.query.registers_pc`), `writeFrameGoal`,
  `canUnifyTermWithGoal` (`find_data`: `LD->trace.find` absent in pl-global.jl? check), `process_trace_action`, `traceAction`, `traceInterception`, `tracePort`.
- DESIGN (DBG1 owns the tracer, pl-trace.jl header "The debugger itself is deferred (DBG1)"): tracePort, traceAction, traceInterception, process_trace_action, writeFrameGoal (reads user input / `LD->trace.*`).
- `loffset` (pl-trace.c): ALREADY with this lane's marker. `exitFromDebugger`: PLATFORM/THREAD (`O_PLMT` thread exit request + `PL_halt`): record only. `interruptHandler`: OS (`getpid`, `O_PLMT`, signal handler `sigaction`): record only.
### pl-atom.c (16 rows): all CLAIMED by LEFTROWS10 (state.md) or already ported
- ALREADY: add_type_units, bump_atom_references, claimAtomSlot, del_type_live, register_atom, sub_size (markers in src/pl-atom.jl:2382-2533).
- SKIPPED with reasons (LEFTROWS10 state.md:61-70): atom GC (markAtom, unmarkAtoms, invalidateAtom, destroyAtom, collectAtoms), unregister_atom (GD->atoms.gc_active, LD->atoms.unregistering, considerAGC absent),
  reserveAtomSlots (owner ATOM1), findAtomSelf (O_DEBUG), PL_unregister_blob_type (waits for the atom-GC step), atom_generator / atom_generator_create_key (readline completion state, pthread key).
### pl-gmp.c (19 rows)
- ALREADY (markers pl-gmp.jl:713-835): PL_get_mpq, PL_get_mpz, PL_unify_mpq, PL_unify_mpz, clearGMPNumber, ensureWritableNumber, mpz_init_max_uint, mpz_init_set_si64, mpz_init_set_uint64; cpNumber (marker pl-arith.jl:80).
- SKIPPED (LEFTROWS4 state.md:15, "no such layout"): get_mpz_from_stack, get_mpq_from_stack, globalMPZ, globalMPQ, initGMP, cleanupGMP. NOT claimed anywhere, my reading by name: `get_mpz_from_code`,
  `get_mpq_from_code` (read limbs from VM code: no `Code` limb layout for bignums on the Julia side: DESIGN/STRUCT), `isascii` (a fallback `#define` under a platform `#if`: PLATFORM, not applicable). The C of those three was NOT read.
### pl-init.c (13 rows): all CLAIMED by LEFTROWS10 (state.md:30-34: platform/exit/signals, "class C")
- abort_sig, cleanupPaths, fatalNoResources, findHome, findHomeFromFramework, initDefaults, initPaths, printCrashContext, searchHome, set_cleanup_timeout, setupGNUEmacsInferiorMode, vfatalError, vsysError:
  platform (Windows/macOS), OS (exit, the SIGABRT call, setitimer), debug output. `vfatalError` has a DIVERGES at pl-init.jl:1035. Not re-read.
### pl-fli.c (12 rows): all CLAIMED by LEFTROWS8 (state.md:40-41, 114, 122, 131-134) or already ported
- ALREADY: PL_free_term_ref, PL_new_nil_ref, in_foreign_frame, resolveModule (markers pl-fli.jl:2697-2740). Documented absent: bArgVar, globalizeTermRef (no local variables, pl-fli.jl:127),
  linkVal, linkValG, linkValNoG (`_slot_link_loc!`, `_cell_link!`), in_foreign_argv, in_query_arguments (O_VALIDATE_API gate, owner FLI1), input_on_stream (poll/select on an fd; only PL_dispatch calls it).
### pl-write.c (2), pl-funct.c (1), pl-pro.c (2), pl-file.c (6)
- pl-write: mpz_get_str_ex (= `string(::BigInt)`), var_name_ptr (= varName): ALREADY documented (pl-write.jl:29-30, LEFTROWS12).
- pl-funct: pl_current_functor ALREADY (marker pl-funct.jl:774, `pl_current_functor_va`).
- pl-pro: check_data, unmark_data: SKIPPED by LEFTROWS12 (state.md:97, 117): debug heap checks over the GC mark bits (VM internals).
- pl-file: isConsoleStream (Windows-only), poll (WSAPoll), setCloseOnExec (fcntl), set_system_IO (dup2), wait_for_input (select), shareStandardStream (threads TH1): all SKIPPED by LEFTROWS11 (state.md:22-26).

## Counts (125 C rows)
ALREADY ported or documented by another lane/marker: 41 (atom 6, gmp 10, fli 4 + 7 documented, write 2, funct 1, wam 4: __do_undo, do_undo, raiseSignal, setContextModule__ -- rough: counted per list above).
Ported by this lane: 8 functions + 3 marker lines (pl-wam.c). To port next (benign, pl-trace.c): 3 certain (PL_put_choice, valid_choice, clear_skip), others after reading.
Struct-missing / design (DBG1 or yield): ~14 (exception_hook, callBreakHook, put_vm_call, put_call_goal, debug_yield, get_mpz/mpq_from_code, tracer UI rows).
Platform: ~14 (pl-init Windows/macOS/OS rows, pl-file 5, isascii, exitFromDebugger, interruptHandler). Debug-only: DbgPrintInstruction, FOREACH_VMH (macro), chp_chars callers.
Claimed-and-skipped atom GC / FLI-owner rows (LEFTROWS10, LEFTROWS8, LEFTROWS4, LEFTROWS12, LEFTROWS11): the rest.
The exact per-category numbers are NOT recomputed: next agent counts from the lists above.

## Next pieces
2. src/pl-trace.jl: port PL_put_choice, valid_choice, clear_skip; read `alternatives`, `PL_get_trace_context`, `put_frame_port`, `put_frame_message`, `frameAtLevel`, `keep_searching`, `listGoal`, `saveGoal`
   (C at `git -C ~/dev-zone/swipl-devel show 18168e62:src/pl-trace.c`) and decide each; manifest rows `# LEFTROWS18`; commit.
3. test/core_lang/test_leftrows18.jl (term-generic, `lk_term_type`, `include(joinpath(@__DIR__, "..", "term_under_test.jl"))` as test_leftrows16.jl): rows for the eight pl-wam functions
   (PL_open_signal_foreign_frame sync true/false: lTop/fli_context/mark; the async refusal when MAXARITY positions are not free; findStartChoice: CHP_JUMP of a non-foreign frame skipped, foreign accepted, chain ends 0;
   isCaughtInOuterQuery: needs two nested queries with PL_Q_PASS_EXCEPTION and a catch/3 frame: build with PL_open_query as the existing exception tests; dbgRedoFrame in system mode, FR_INBOX set/not;
   chp_chars text per choice_type; PL_query_arguments of an open query = argFrameP(frame base, 0), invalid qid raises). Expected values from the C (comment per row); NOT RUN.
   tools/mutants/LEFTROWS18.py modelled on tools/mutants/LEFTROWS11.py; TARGETS: the new test file, plus any file exercising `Undo!` is irrelevant (marker lines only: no mutant).
4. Rows likely to fail first (nothing run): (i) `ATOM_garbage_collected` compared with `_deref_loc`'s word `w` (`w == ATOM_garbage_collected`: check the word is the builtin atom word for the term type);
   (ii) `PL_open_signal_foreign_frame`: `pushFliFrame!` asserts the newest live fli frame is below `lTop + margin` (true with margin >= 0); `growLocalSpace(...) != BOOLEX_TRUE`;
   (iii) `dbg_except_unwind_ltop`: `lowerLTop!` asserts no live record at/above the OLD lTop (fine) but also drops frames above e_top: the test must not keep a frame handle above it;
   (iv) `chp_chars` uses `_autoload_predicate_name(gd, def)` (module prefix `m:` unless user/user-system).
5. Gate step list: `tools/warm.sh fmt` (aligned manifest comments), `check` (Pkg.test-way), `warm.sh file` on all three term types for the new test file, test/test_type_discipline.jl, `warm.sh inventory`
   (new functions), then mutants/LEFTROWS18 + gate at the same SHA. No struct touched; no predicate registered; boot pin untouched.

## Daemon
This lane never started one (edit-only). Whether a daemon is free: not known to this lane (lanes.conf is the dispatcher's).

## Piece 2 (agent 2, commit 2011a17c6 ADDED, src/pl-trace.jl + manifest rows in test/static_analysis_manifest.jl after `suspendTrace`)
PORTED (nothing run): `PL_put_choice(ld,t,ch)`, `valid_choice(ld,ch)::Bool`, `clear_skip(ld,port,frame,action)::Int`,
`put_frame_port(ld,t,frame,flags,PC::Union{Nothing,Code{T}})`, `put_frame_message(ld,t,frame,bfr,PC,flags)`; new consts PORT_MASK 0x1ff, WFG_BACKTRACE 0x4000,
WFG_CHOICE 0x8000, FUNCTOR_redo1/cut_call1/cut_exit1/exception1/frame4 (`builtin_functor`; all five exist in src/ATOMS at the pin). PC offset = `PC.pc - 1` (0 when
PC nothing/pc 0, predicate foreign, or frame.clause nothing). Block sits before `# PORT: pl-trace.c initTracer`, PL_put_choice after PL_unify_choice.
DECISIONS for the other pl-trace.c rows (C read at 18168e62):
- canUnifyTermWithGoal, keep_searching: STRUCT-MISSING (`LD->trace.find`, `find_data`, no `ld.trace`); would need a struct change. frameAtLevel, saveGoal:
  need PL_get_context/PL_step_context (pl-backtrace/pl-trace.c:~1700, no code yet) and Sdout/`PL_record_az`; listGoal: `$prolog_list_goal` call with Scurout rebound to Sdout. DBG1.
- alternatives, writeFrameGoal: tracer UI (Suser_error rebinding, `printMessage(debug,..)`, `debugger_write_options`, `pl_write_term3`, saveWakeup/gc_status): DBG1.
- PL_get_trace_context: STRUCT-MISSING (`LD->trace.yield.port`, `LD->query->registers.pc`). process_trace_action: STRUCT-MISSING (`debugstatus.retryFrame`,
  PL_TRACE_ACTION_*, PL_warning). traceInterception (calls prolog_trace_interception/4 in user, PL_open_query + put_frame_port), traceAction (reads user input), tracePort: DBG1.
- pl-gmp.c get_mpz_from_code / get_mpq_from_code / isascii: C NOT read (no budget). Still to decide (step 3 of the brief).

## NOT DONE: step 2 (test file + mutants) -- the agent hit the 150k cap while writing the test file; NOTHING of it is on disk.
Design to write test/core_lang/test_leftrows18.jl (term-generic, as test_leftrows16.jl/test_leftrows12.jl: `include(joinpath(@__DIR__,"..","term_under_test.jl"))`,
`_L18 = lk_term_type(Union{Int64,Float64,String})`; engine = `ld = LK.PL_local_data{T}(LK.PL_global_data{T}()); gd = LK._query_gd(ld); LK.ensureLocalSpace(ld, 20000)` as test12;
reading terms: `lk_answer(ld, ref)` + a `kind/child/nchildren` encoder like `_l12_enc` in test_leftrows12.jl; term refs: `PL_new_term_refs` + `LK.putSlotValue!(ld, r+1, x)`):
- record helper `_l18_frame!(ld, def; parent=0, level=1, clause=nothing)`: `fr=LK.pushFrame!(ld, ld.lTop)`; set predicate, parent, level=UInt32, flags=LK.FR_MAGIC, clause,
  programPointer=ld.null_code; `ld.lTop = f.base + LK.SIZEOF_LOCALFRAME + def.arity`. Definition: `LK.lookupProcedure(lk_sym(T,:name), arity, LK.MODULE_user(gd)).definition`.
  Choice: `LK.newChoice(ld, LK.CHP_CLAUSE, fr)`. A foreign def: `def.flags |= LK.P_FOREIGN`. A real clause for PC: `f.clause = gd.clauses_top_cref`, `pc = LK.Code(gd.clauses_top_clause, 5)` (offset 4).
- rows: loffset identity; PL_open_signal_foreign_frame (sync: fid == lTop0, ld.fli_context==fr, size 0, parent==old context, lTop==lTop0+SIZEOF_FLIFRAME; async: fid == lTop0+MAXARITY;
  async refused (0, nothing changed) when `ld.lTop = ld.lMax - 10`; use `LK.fliFrameOfFid`); PL_query_arguments (load `lr18_q(1).` with `LK.load_file!(gd, ld, path)`, open a query as
  test12:346 `PL_open_query(gd, ld, nothing, LK.PL_Q_NORMAL, proc, a)`: result == `qid + LK.QF_FRAME + LK.SIZEOF_LOCALFRAME`; `qid+1` and a cut qid: `@test_throws ErrorException`,
  PL_api_error is `error("ERROR: API error: ...")`); chp_chars (text "Choice at #CHBASE for frame #FRBASE (lr18_p/2), type JUMP|CLAUSE|TOP|CATCH|DEBUG", pl-wam.c:2624);
  findStartChoice (c1 CLAUSE fr1, c2 JUMP fr1 newest -> from c2 gives c1; a newer frame's choice skipped; only a JUMP -> 0; foreign frame keeps its JUMP; choice older than the frame or 0 -> 0);
  dbgRedoFrame (user def: `flags |= TRACE_ME; &= ~HIDE_CHILDS` -> fr itself, FR_INBOX untouched; hidden child (`&= ~TRACE_ME`) of a HIDE_CHILDS parent with parent 0 -> the parent, FR_INBOX set,
  second call 0; `LK.setAccessLevel!(ld, LK.ACCESS_LEVEL_SYSTEM)` -> fr itself, no flag); dbg_except_unwind_ltop (a: frame then choice, `ld.environment_frame=fr`, `ld.lTop += 20`, open an fli frame above:
  lTop == choice.base+SIZEOF_CHOICE, frame.clause === nothing, fli_context back to the old one; b: choice then frame (arity 2): lTop == `LK.argFrameP(frame.base, 2)`);
  PL_put_choice (integer == choices[ch].base; 0 -> none; equals PL_unify_choice's); valid_choice (true for each type; `newChoice(ld,CHP_TOP,0)` false; `ld.lTop = frame.base` false; index nchoices+1 and 0 false);
  clear_skip (arm: `frame.flags |= FR_SKIPPED; ld.debugstatus_skiplevel = UInt(5)` with level 5: EXIT/FAIL/REDO/EXCEPTION/NO_PORT clear both and return the action; CALL/UNIFY/CUT_CALL/CUT_EXIT/CUT_PORT leave them;
  another level leaves them); put_frame_port (atoms none/call/exit/fail/unify/backtrace/choice; extra bit 0x20000 ignored; redo/cut_call/cut_exit(4) with pc, redo(0) without PC, foreign, or no clause;
  EXCEPTION_PORT with `ld.exception_pending = ref of lr18_ball` -> exception(lr18_ball); mask 0x20 -> false); put_frame_message ("frame(FB,CB,call,4)", bfr 0 -> none, no PC -> [], foreign -> foreign, bad port -> false);
  isCaughtInOuterQuery (single query: PL_Q_NORMAL -> 0, CATCH_EXCEPTION -> -1, PASS_EXCEPTION -> -1; nested: outer query CATCH_EXCEPTION, a synthetic catch/3 frame (`gd.procedures_catch3.definition`,
  parent = `ld.queries[oq].frame`, catcher slot `LK.putSlotValue!(ld, LK.argFrameP(f.base,1)+1, x)`), `ld.environment_frame = cfr`, a new fli frame, then the inner query with PASS_EXCEPTION:
  unifying catcher -> `frames[cfr].base`; non-unifying -> -1; ball unbound-binding unchanged). The nested row is the likeliest to need a fix; keep it in its own testset.
Then tools/mutants/LEFTROWS18.py modelled on tools/mutants/LEFTROWS11.py (`old` exactly once; TARGETS = test/core_lang/test_leftrows18.jl; verify with the chk2.py script in the brief), stage
test + mutant in one commit. Mutant ideas: chp_chars type text swaps; findStartChoice `== CHP_JUMP` flip / `P_FOREIGN` flip; clear_skip port mask drop UNIFY_PORT / `==` -> `!=` on level;
valid_choice frame test; put_frame_port pc-1 -> pc, foreign test; put_frame_message `[]` branch; PL_open_signal_foreign_frame margin sync/async swap; dbg_except_unwind_ltop `<` flip, fli loop drop;
isCaughtInOuterQuery `-1` -> 0, `fr == 0 && break` drop.
Also still open: manifest rows done for the five pl-trace functions; `warm.sh inventory` and the gate steps of "Next pieces" item 5 are the gate's. Daemon: this lane never started one.

## Piece 3 (agent 3: test file, mutants, pl-gmp.c decisions; edit-only, nothing run)
- b953dad17 TEST: test/core_lang/test_leftrows18.jl (term-generic, 20 testsets) for all 8 pl-wam.c functions + loffset and the five pl-trace.c functions.
  The nested-query isCaughtInOuterQuery row is its own testset ("a catch/3 frame of an outer query ... through a nested query"); it also holds a precondition
  guard `gd.procedures_catch3.definition !== gd.procedures_dc_call_prolog0.definition` (catch3 is `$c_call_prolog/0` until initBuildIns!; if the guard fails the
  fresh `PL_global_data{T}()` has no built-ins registered and the row needs `LK.setupProlog(T)` instead).
  SAME COMMIT, a FIX in src/pl-wam.jl: dbgRedoFrame called `isDebugFrame(ld, fr, REDO_PORT)`: REDO_PORT is `0x008` = a UInt16 and isDebugFrame takes `port::Int`, a MethodError
  on every call. Now `Int(REDO_PORT)`. The test passes `Int(LK.X_PORT)` everywhere for the same reason (NO/CALL/EXIT/... ports are UInt16, WFG_* UInt32; put_frame_port,
  put_frame_message and clear_skip take `Int`).
- 92dba7559 ADDED: tools/mutants/LEFTROWS18.py, 76 mutants (S1-S9 signal frame, Q1-Q3 PL_query_arguments, L1 loffset, C1-C6 chp_chars, F1-F6 findStartChoice, I1-I9
  isCaughtInOuterQuery, D1-D5 dbgRedoFrame, U1-U5 dbg_except_unwind_ltop, PC1-2, V1-4, K1-8, P1-11, M1-7). chk2.py: every `old` once, no duplicate id. TARGETS = the one
  new test file: a non-recursive grep of test/ and every test/* directory for the twelve function names finds no other file (D-0238). Three equivalent flips are
  listed in the header (not mutants). V1/F6 mutants die by a BoundsError, not a failed @test (the testset errors: still a kill).
- Rows most likely to fail on first run (the gate reads them by name): (1) the nested isCaughtInOuterQuery row (synthetic catch/3 frame, `putSlotValue!` at
  `argFrameP(cb,1)+1`, then PL_open_query with `ld.environment_frame = cfr`: asserts `fliframes[fli_context].base > frames[env].base`); (2) the sync-grow row
  (`ld.lTop = ld.lMax - 10` then growLocalSpace: if growth refuses, the row is wrong, not the port); (3) `_l18_def` writes `def.flags` (assumed a plain mutable UInt64
  field); (4) chp_chars with a module-prefixed predicate (`lr18_m:lr18_r/3`: needs `isUserSystemPredicate` false for a fresh module's predicate); (5) PL_query_arguments
  reads the argument back through `lk_answer(ld, r)`: expects "7" through `_slot_link!`.

## pl-gmp.c rows decided (C read at 18168e62: pl-gmp.c:684, :696, :388)
- `get_mpz_from_code(pc, mpz)` / `get_mpq_from_code(pc, mpq)`: `pc = code_get_indirect(pc, &m, &data); get_mpz_from_stack(data, mpz); return pc`. Callers: pl-vmi.c:3879/3895
  (A_MPZ/A_MPQ), pl-qlf.c:3077/3089 (loading a .qlf). SKIPPED, STRUCT/DESIGN: the kernel's code holds no limbs: an `H_MPZ/H_MPQ/A_MPZ/A_MPQ/B_MPZ` operand is an index into
  `Code.literals` (pl-comp.jl:1362-1368), so there is no indirect block for `code_get_indirect` to skip and the number is read as `literals[op]` at the VMI. A port would be a
  function with no twin for its one job (skipping the block); .qlf is not read by the kernel. Same reason as LEFTROWS4's get_mpz_from_stack / get_mpq_from_stack.
- `isascii(int c)`: under `#ifdef __WINDOWS__` only ("missing from gmp.lib"), `c >= 0 && c < 128`. SKIPPED, PLATFORM (Julia has `isascii`).
- This closes the class C rows of pl-gmp.c: none remain open.

## Gate step list (for the dispatcher, unchanged from "Next pieces" item 5 plus)
`tools/warm.sh fmt`, `check` (Pkg.test-way), `warm.sh file test/core_lang/test_leftrows18.jl` on all three term types, `tools/pkgtest_way.sh test/core_lang/test_leftrows18.jl`,
test/test_type_discipline.jl, `warm.sh inventory`, push mutants/LEFTROWS18 + gate at the same SHA. The mutant `old` strings that carry a trailing comment:
S7 (`# lTop = (LocalFrame)(fr+1)`), PC1 (`# ch >= lBase && ch < lTop`), F3 (`# continue`): if `fmt` rewrites any, chk2.py will show count 0.
Daemon: this lane never started one.
