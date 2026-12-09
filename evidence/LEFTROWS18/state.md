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
- `grow_trail_ptr`: NO COUNTERPART (the trail is a Vector: `push!` grows it; `ensureGlobalSpace(0, ALLOW_GC)` then `tTop++`), MEMORY divergence; record only.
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
  platform (Windows/macOS), OS (exit, cancel, setitimer), debug output. `vfatalError` has a DIVERGES at pl-init.jl:1035. Not re-read.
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
