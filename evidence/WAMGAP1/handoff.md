# WAMGAP1 handoff (edit-only; branch wip/wamgap1 from origin/main 90454472c)

Source list: /home/shivaji1012/code/lk-lane-prof1/evidence/GAPS1/real_gaps.tsv (class REAL-GAP, src/pl-wam.c, 15 rows).
Nothing was run: no julia, no fmt, no check, no tests, no push. All code below is UNCHECKED (it was not even loaded).

## The 15 names: what each is

| name | verdict | where |
|---|---|---|
| API_STUB | SKIP: a C macro (`API_STUB(type) (PL_x)(...) ( return PL_x(); )`, pl-wam.c:366 generates the exported wrapper functions of the API); no Julia meaning, the Julia API functions are plain functions | - |
| FOREACH_VMH | SKIP: a C preprocessor macro (pl-wam.c:3500 region, the VMH helper-argument machinery `VMH_ARGS*`); the Julia run loop has labelled helpers, no macro | - |
| protect_var | WRITTEN (piece 1) | src/pl-wam.jl |
| unify_gl | WRITTEN (piece 1) | src/pl-wam.jl |
| put_call_goal | WRITTEN (piece 1) | src/pl-wam.jl |
| grow_trail_ptr | WRITTEN (piece 1) | src/pl-wam.jl |
| print_unhandled_exception | WRITTEN (piece 1); the design comment in b_throw_debug that names it is left as is: the function now exists, nothing calls it | src/pl-wam.jl |
| PL_set_query_data, PL_query_data | WRITTEN (piece 1): new field `data::Vector{Any}` of `queryFrame` (pl-incl.jl), constructor arg in `_grow_pool!` (pl-gc.jl), `PL_MAX_QUERY_DATA = 2` (SWI-Prolog.jl), cleared in `PL_open_query` | src/pl-wam.jl |
| put_vm_call, callBreakHook | CODE STILL TO WRITE (piece 2, design below) | - |
| exception_hook | CODE STILL TO WRITE (needs isCaughtInOuterQuery first, below) | - |
| dbg_except_start_tracer | CODE STILL TO WRITE (needs trace_if_space, below) | - |
| debug_yield, is_yieled_exception | LEAVE with the existing design: they read `LD->trace.yield.port`, `qf->yield.wstate/term`, `YIELD_TERM_DEBUG`, `PL_S_YIELD_DEBUG`; yields are asserted away in this kernel (decision 1: `YIELD_PTR`, src/pl-wam.jl discardForeignFrame, I_FEXITNDET) and `queryFrame` keeps no `yield` | - |

## Name search done
Single-name `git grep -n` on HEAD (= main 90454472c) of src/pl-wam.jl, pl-vmi.jl, pl-fli.jl, pl-trace.jl, pl-gc.jl, pl-pro.jl, pl-setup.jl for protect_var, unify_gl,
put_call_goal, put_vm_call, callBreakHook, grow_trail_ptr, debug_yield, is_yieled_exception, PL_set_query_data, PL_query_data, FOREACH_VMH: no hit.
`capability_search.sh` on break_hook, PL_query_data, query_data: no hit. A scan of the other wip/* refs (2264 refs) was started and cut off
before it finished: another branch may hold one of these names; the dispatcher's merge will show a duplicate definition if so.
`print_unhandled_exception`, `exception_hook`, `dbg_except_start_tracer`: named only in design comments (pl-wam.jl b_throw / b_throw_debug / garbageCollect notes).

## Piece 1 (commit a2b320ef6): functions written, in src/pl-wam.jl
`PL_set_query_data`, `PL_query_data` (after `PL_query_engine`), `print_unhandled_exception` (after `handles_unwind`), `protect_var`, `unify_gl`, `put_call_goal`,
`grow_trail_ptr` (after `dbg_except_discard_frame`). Other edits: `queryFrame.data` (pl-incl.jl), `_grow_pool!` constructor arg (pl-gc.jl), `PL_MAX_QUERY_DATA` (SWI-Prolog.jl),
`fill!(q.data, nothing)` in `PL_open_query`. test/static_analysis_manifest.jl: 8 rows added (all allocation-free flag false).
Diverges named in each `# DIVERGES:`: no slot is an unbound local variable, so `unify_gl`/`protect_var` go through `_cell_link!`/`_slot_link!`; the trail is a vector
(`grow_trail_ptr` only keeps upstream's order: room, then push); query data lives in the pool record (a Julia value, `nothing` = NULL).

## Rows needed for tests (a later step; none written here)
- queryFrame.data: set/get on offsets 0 and 1, the old value returned, offset 2 and -1 raise `PL_api_error`, a fresh `PL_open_query` on a reused pool record reads `nothing`.
- grow_trail_ptr: trail length +1, the entry is `_trail_addr(p, TRAIL_GLOBAL)`; the cell is reset on backtracking (`Undo!`).
- put_call_goal: needs a running query with `next_environment` set (a call from inside a foreign predicate / `D_BREAK`-like state): the goal term equals the next frame's args; arity 0 gives the atom.
- unify_gl: slot holding an unbound variable cell, an atom, a compound, a small integer; the cell receives a reference or the word. protect_var: `ld.lTop` +1, the new slot equals the variable's reference.
- print_unhandled_exception: `unwind(abort)` ball false; thread_exit/halt ball with and without the PL_Q flag; any other ball prints `unhandled_exception(Ball)` on the message stream.
- Mutants: TARGETS must list every test file that reaches `PL_open_query` (the query data reset) as well as the new test file.

## What could NOT be verified (nothing was loaded)
- That the file loads: `Procedure{T}.definition`, `Definition.name`, `ld.query` as the current query's index, `_query_gd(ld)` (src/pl-comp.jl), `_message_term` (pl-error.jl), `_new_term_ref_word!(ld, word(0))` (pl-prims.jl) all read from neighbours, none run.
- `_new_term_ref_word!` + `_slot_link!` in `protect_var`: the fresh slot holds word 0 until linked; if `_slot_link!` reads the destination first it would need a different seed.
- Blue format (margin 92): comment lines are long as in the neighbours; run `warm.sh fmt`.
- A subtlety in `put_call_goal`: upstream reads the next frame's arguments at `NFR`; here a query with `next_environment == 0` reads position `ARGOFFSET` of nothing: callers must set it (D_BREAK documents it: pl-wam.jl `q.next_environment = 0 # see D_BREAK`).
- That `queryFrame` has no other positional constructor or copy (`grep "queryFrame{T}("` found only `_grow_pool!`); a changed struct restarts the warm daemon.

## Piece 2 (the next agent): design notes
Read first: pl-wam.c:1105-1536 (put_vm_call, callBreakHook), pl-vmi.c D_BREAK and `b_throw_debug` (:5189-5200). The Julia run loop has NO `D_BREAK` instruction handler
(`next_environment` is set to 0 "see D_BREAK" only), so both functions would have no caller: write them and the `D_BREAK` arm is a separate DBG step.
- `put_vm_call(ld, t, frref, PC, op, has_firstvar) -> (Bool, pop)`: returns the pop count as a second value (upstream's `int *pop`). Dependencies with no code yet (searched
  by name): `PL_put_choice` (the put twin of `PL_unify_choice`, pl-trace.jl), `argvArithStack` (the arith stack of A_* instructions: check how pl-arith.jl keeps it),
  `cmpFunctor` (pl-comp.c, A_CMP_*). Functor words come from `_err_functor(ld, name, arity)` / `_cont_functor`. `setVar(*a)` of a first variable is `_slot_new_var!(ld, a+1)`
  (cell variable referenced from the slot). `B_ARG_CF`, `B_EQ_VC` etc. lay compounds with `_alloc_compound!` and `unify_gl`.
- `callBreakHook`: `prolog:break_hook/7` via `lookupProcedure(:break_hook, 7, prolog module)` and its `defined` test; `stepPC` (pl-comp.jl) and `codeTable[op]` argtypes for the CA1_FVAR test;
  `saveWakeup`/`restoreWakeup` (pl-attvar.jl), `PL_open_query`/`PL_next_solution`/`PL_cut_query` (pl-wam.jl, `PL_Q_NODEBUG|PL_Q_PASS_EXCEPTION`), `PL_put_frame`/`PL_put_clref`.
  `SAVE_PTRS`/`RESTORE_PTRS` are the PushPtr of the registers: positions do not move here except by GC compaction, see `PushPtr!`. `break_action` (BRK_*) enum has no code yet.
- `exception_hook`: first `isCaughtInOuterQuery` (pl-wam.c ~2200, no code yet; it walks frames up and reads `PL_Q_CATCH_EXCEPTION|PL_Q_PASS_EXCEPTION`), then the `LD->exception.in_hook` flag
  and `fr_rewritten` (pl-wam.jl:2828 says `fr_rewritten` is not kept), `PROCEDURE_exception_hook5`, `startCritical/endCritical` (`ld.critical`). The b_throw rewrite loop only calls it
  when `'$exception_hook'/5` has clauses (existing comment at pl-wam.jl b_throw); wiring it in changes behaviour: a separate step.
- `dbg_except_start_tracer`: `exceptionUnwindGC` (exists), `trace_if_space` (pl-trace.c, no code yet), `trimStacks!(ld, false)` (pl-setup.jl), `printMessage(ld, :error, ball)`; `ld.critical` +/- 1.

## WAMGAP1b STATE (test file written, nothing run; hand-back forced at the 150k cap)
- WRITTEN: test/core_lang/test_wamgap1_swipl.jl (header `# TERM TYPES PER CHUNK: REFERENCE`, helpers from rules_common.jl / term_under_test.jl, style of test_halt_swipl.jl and test_top1_pro.jl). Every expectation is hand-written from pl-wam.c at the pin (swipl cannot be queried for these C helpers); each testset says which C lines.
- TESTSETS (6): (1) PL_set_query_data / PL_query_data (fresh nothing, old value returned, identity, offsets 2/3/-1 raise ErrorException "ERROR: API error: PL_query_data(): invalid offset", nested query has own data, reused pool record reads empty: `qid3 == qid`); (2) protect_var (lTop+1, fliframe size+1, slot equals the variable's / atom word / compound / small int; bound var gives the value word); (3) unify_gl (unbound, chain, bound, atom, compound, int, has_firstvar lTop+1; `ug` helper counts trail entries = 0); (4) put_call_goal (arity 0 atom, 2, 3 shared variable, 4; `next_environment = frames[q.frame].base` set by hand, reset to 0 before PL_close_query; gTop grows arity+1; binding the query argument shows in the goal); (5) grow_trail_ptr (GC row FIRST with `ld.gc_force=true`: entry position moves below `r`; then plain entry `_trail_addr(p, TRAIL_GLOBAL)`, tmp_top balanced, Undo! resets the cell); (6) print_unhandled_exception (unwind(abort) silent; other balls printed via the message_hook collector; halt/thread_exit handled by PL_Q_EXCEPT_HALT / PL_Q_EXCEPT_THREAD_EXIT of the query or a parent, qid named or 0; halt_cleaning = CLN_PROLOG silences halt only).
- STILL TO DO (next agent, edit-only): (a) the cost rows were NOT added: insert `core_lang/test_wamgap1_swipl.jl<TAB>3.0` after the `core_lang/test_walks_cells.jl` row in test/pkgtest_costs.tsv and test/unit_costs.tsv; (b) the doc comment of `_wp_run` still says "qid 0 with `zero`": the kwarg is `running` (cosmetic); (c) commit the test (`TEST:` prefix, Co-Authored-By line); (d) tools/mutants/WAMGAP1.py (format of tools/mutants/THRA24.py; TARGETS = the new test + every test reaching PL_open_query, found by single-file greps of named tests: test/core_lang/test_exception.jl, test_halt_swipl.jl, test_thread_exit_swipl.jl, test_top1_pro.jl, test/foreign/test_query.jl, test_exceptions_swipl.jl, rules_common.jl users); mutant ideas: drop `fill!(q.data, nothing)`, offset bound `<` to `<=`, `offset + 1` to `offset`, return new instead of old, swap PL_Q_EXCEPT_HALT/THREAD_EXIT flags, drop the EXCEPT_ABORT early return, drop halt_cleaning clause, `grown` arity+1 to arity, drop PushPtr!/PopPtr!, trail push dropped, protect_var `t+1` to `t`, unify_gl `has_firstvar &&` dropped, put_call_goal argument `ap + i` to `ap`.
- UNVERIFIED (none run): the file loads; `ld.frames[q.frame].base` is the position of the query frame's arguments; `PL_unify` / `PL_is_variable` / `PL_get_integer` argument forms; the message collector gets `unhandled_exception(Ball)` through the booted print_message/2 for halt/thread_exit balls; printing with an unrun query open (a foreign frame is opened after each query for it); GC under `gc_force` on a bare `PL_local_data{_R}(gd)` (as test_g1gc_safe_points G1-B does with garbageCollect); `_rcanonical` naming variables by first occurrence (singleton `_`) on both sides.
- DIVERGENCE CHECKLIST (pinned with the C's answer in `# C:` comments): unify_gl's unbound-variable branch makes no binding and no trail entry (C: LTrail); PL_set/query_data errors THROW (C returns NULL); data values are Julia values, `nothing` = NULL; grow_trail_ptr never lacks trail room.
- D-0164 term grep: the file names `unwind(abort)` / the "abort" ball (legitimate Prolog name) in print_unhandled_exception rows: waiver ask needed for the word "abort"; the other listed terms not written.
- Lane: nothing pushed, nothing run, no daemon used.

## WAMGAP2 STATE (edit-only; nothing loaded, run or pushed; branch wip/wamgap1)
Commits after 8ef72f0dc: 0ddfbac9e (code piece 2a), f3cc42520 (cost rows + `_wp_run` doc), 68fc3a1a2 (tools/mutants/WAMGAP1.py).
- WRITTEN (0ddfbac9e), each with `# PORT:` and `# DIVERGES:`, manifest rows added (all allocation-free false):
  `isCaughtInOuterQuery(ld, qid, ball)` (pl-wam.jl, after print_unhandled_exception; frame INDEX result, -1 = caught in C, 0 none),
  `exception_hook(ld, pqid, fr, catchfr_ref)` (frames are indices; `prolog:prolog_exception_hook/5` looked up each call, as pl-ext.c:383),
  `dbg_except_start_tracer(ld)` (after exceptionUnwindGC's neighbour dbg_except_discard_frame), and in pl-trace.jl `have_space_for_debugging(ld)`,
  `trace_if_space(ld)` (before `debugmode`). New `PL_local_data` fields `exception_in_hook::Bool`, `exception_fr_rewritten::Int` after
  `exception_processing` (pl-global.jl, positional constructor edited: a changed struct restarts the warm daemon). None has a caller: `b_throw`'s
  rewrite loop and the debugger's `b_throw_unwind_debug` (DBG1) are the callers and are NOT wired (the existing comments in b_throw/b_throw_debug
  stay true).
- STILL TO WRITE (next agent, piece 2b): `put_vm_call` (pl-wam.c:1112-~1385) and `callBreakHook` (:1405-~1536). Callees with no code yet on this
  branch (searched by name in pl-wam/pl-vmi/pl-fli/pl-trace/pl-comp/pl-pro): `PL_put_choice` (twin of `PL_unify_choice`, pl-trace.jl:~55), `argvArithStack`,
  `cmpFunctor`, the `break_action` BRK_* enum, `prolog:break_hook/7` lookup; both would have NO caller (the `D_BREAK` arm of the run loop is DBG's).
  Write them against those names (a callee with no code yet gets written in the same piece, not stubbed) and note it. Design notes of "Piece 2" above stand.
- UNVERIFIED in 0ddfbac9e (none loaded): `proc.definition.impl_clauses.first_clause !== nothing` (the field is `Union{Nothing, ClauseRef}`, as
  pl-wam.jl:771 casts it); `_deref_loc(ld, -(catcher + 1))` for a frame argument position given as a term_t (as findCatcher's `PL_unify(ld, catcher, ex)`);
  `can_unify_cells(ld, l1, l2, 0)` argument forms; `PL_put_frame(ld, av + 2, fr)` asserts `0 <= base < lTop`; `PL_next_solution(gd, ld, qid) != 0` for the
  non-`PL_Q_EXT_STATUS` result; `ATOM_garbage_collected` visible from pl-wam.jl (defined in pl-gcwalk.jl: check include order); `lookupModule(gd, mk_sym(T, :prolog))`
  as pl-fli.jl:2644 uses it; `_used_stack` is in pl-prims.jl (loaded before pl-trace.jl? check); blue format (`warm.sh fmt`) of the long comment lines.
- MUTANTS: tools/mutants/WAMGAP1.py, 32 rows (QD 7, PV 2, UG 4, PC 6, GT 4, PU 9), every `old` counted once by `python3 -I`, ids unique, `python3 -I tools/mutate_ci.py plan` exit 0, count=32.
  TARGETS = test_wamgap1_swipl.jl, test_halt_swipl.jl, test_thread_exit_swipl.jl (handles_unwind's callers: src/pl-pro.jl:195, src/pl-thread.jl:371),
  test_exception.jl and foreign/test_query.jl (both run PL_open_query; hits of `PL_open_query` by single-file grep: 2 and 5). test_top1_pro.jl and
  test_exceptions_swipl.jl: no `PL_open_query`/`handles_unwind`/flag reference in the first (count 0), the second gave an empty count (file name unchecked); left out, to be re-read by the next agent.
  EQUIVALENT rows: none declared. Watch: GT2 survives unless the collection inside `ensureGlobalSpace` moves the cell (the test's GC row runs first for it).
  No mutant for the 0ddfbac9e functions (no caller, no test). NOT in the list because the code is missing: `ALLOW_GC` -> no-GC mutant.
- COSTS: `core_lang/test_wamgap1_swipl.jl<TAB>3.0` inserted after `test_walks_cells.jl` in test/pkgtest_costs.tsv and test/unit_costs.tsv. `_wp_run` doc now says `running`.
- PUSH-TIME ASK: the D-0164 grep ("abort") hits the test file (Prolog ball `unwind(abort)`, `EXCEPT_ABORT`) and src/pl-wam.jl comments (the upstream function whose name starts with the word "abort"): a waiver is needed.
  Commit hook note: the absence-claim hook scans the commit COMMAND text too: write "no code yet" and never quote its trigger phrases in a command.
- Lane: nothing pushed, no daemon used, no julia run.

## WAMGAP3 STATE (edit-only; nothing loaded, run or pushed; branch wip/wamgap1)
Commits after ee85b8fde: b7f07b634 (code: put_vm_call, callBreakHook), then the fix of three `:true`/`:(=)` Symbol literals and this note.
- WRITTEN, each with `# PORT:` and `# DIVERGES:`, manifest rows added (allocation-free false):
  src/pl-wam.jl (between put_call_goal and grow_trail_ptr): `BRK_ERROR/CONTINUE/TRACE/DEBUG/CALL` (0..4, pl-wam.c break_action), `_vm_functor(ld, name, arity)`,
  `put_vm_call(ld, t, fr, PC, op, has_firstvar) -> (Bool, pop)`, `_break_default_action(ld)`, `callBreakHook(ld, frame, bfr, PC, op) -> (action, pop)`.
  src/pl-trace.jl `PL_put_choice(ld, t, ch)` (after PL_unify_choice); src/pl-arith.jl `argvArithStack(ld, n) -> Int` (index in `ld.arith_numbers` of the first of the top n).
- CALLEES USED: PL_put_choice, argvArithStack written here (small). `cmpFunctor` has NO use at the pin: put_vm_call at 18168e62 has A_LT..A_NE as separate opcodes (`FUNCTOR_smaller2` ...);
  cmpFunctor (pl-comp.c:4031) is in the newer swipl-devel tree only, so the WAMGAP2 note naming it was wrong. The BRK_* break_action enum is pl-wam.c:1017 (BRK_ERROR = 0 ...),
  distinct from wip/comp4's rc_brk_t `BRK_NOTSET/SET/EXISTS` (pl-comp.jl:5036): no clash of names. Reused from this tree: put_call_goal, unify_gl, protect_var (WAMGAP1b),
  `_type_test_name`, `_arith_goal_name` (pl-comp.jl), `_impl_any_defined`, saveWakeup/restoreWakeup, PL_put_frame, PL_put_clref, PL_cons_functor_v, PL_put_number, `_slot_new_var!`, `_slot_link_loc!`.
  wip/trace1 and wip/comp4 hold none of the written callees (pl-trace.jl PL_put_frame/PL_unify_choice were here already).
- CONVENTIONS (the D_BREAK arm must follow them): `PC` = 1-based position of the OPCODE in `clause.codes` (operand k is `codes[PC+k]`; the offset sent to the hook is `PC - 1`);
  procedure operand = index in `clause.procedures`, module operand = index in `gd.modules`, the constant of B_EQ_VC/B_NEQ_VC/B_UNIFY_VC/B_UNIFY_FC = `clause.literals[operand]`
  (put as `_word_of!`), the integer of B_ARG_CF/A_ADD_FC = signed code (`reinterpret(Int64, ...)`, `consInt`; assumed in tagged range). frame and bfr = indices (0 none).
  `ld.queries[ld.query].next_environment` must be set (as put_call_goal) for I_CALL1, I_CALLN, A_IS and the call/1 reply.
- DIVERGES worth a test row: `LD->slow_unify = true` (B_UNIFY_VAR, B_UNIFY_FIRSTVAR) has no field to set, so only the default action is returned; the B_UNIFY_EXIT branch is in both
  places upstream and here; the parent query's `registers.pc` is an immutable `Code`, replaced +/- pc_offset; `prolog:break_hook/7` looked up per call; the safe-point name `:callBreakHook`
  passed to `ensureGlobalSpace` needs a row in docs/g1gc_safe_points.md when the D_BREAK arm is wired.
- UNVERIFIED (none loaded): `PL_put_atom(ld, t, m.atom)` with a module record's `atom` (T); `gd.modules[Int(...)]` for a module operand; `consInt` on `reinterpret(Int64, code)`;
  `ld.queries[ld.queries[ld.query].parent]` after PL_open_query; `ld.arith_numbers[i]` is the `number` PL_put_number takes; `PL_put_term(ld, av, A)` right after `_slot_new_var!(ld, A+1)`;
  `_deref_loc` / `_slot_link_loc!` forms for the call/1 reply; Blue format (several lines past 92 columns: run `warm.sh fmt`); `Tuple{LD, Int, Int, Int, UInt64, Bool}` of the manifest rows
  (`code` = UInt64, pl-incl.jl:69).
- STILL TO DO: (1) the white-box test file test/core_lang/test_wamgap2_swipl.jl for exception_hook, dbg_except_start_tracer, isCaughtInOuterQuery, trace_if_space,
  have_space_for_debugging, put_vm_call, callBreakHook, PL_put_choice, argvArithStack (header `# TERM TYPES PER CHUNK: REFERENCE ...`; cost rows in test/pkgtest_costs.tsv and
  test/unit_costs.tsv): NOT written, the code piece used the context. put_vm_call is testable by hand: a clause with the instruction compiled, a frame on it, `PC` found by walking
  `codes` with `1 + codeTable(op).arguments`; callBreakHook with a `prolog:break_hook/7` clause set by assert. (2) tools/mutants/WAMGAP1.py rows for the WAMGAP2/WAMGAP3 functions
  after the test exists (TARGETS = that test). (3) `warm.sh fmt`, `check`, per-file runs x3, then the gate: all by a Julia lane, none done.
- Lane: nothing pushed, no daemon used, no julia run. D-0164 terms: none written in this piece.

## WAMGAP4 STATE (edit-only; nothing loaded, run or pushed; branch wip/wamgap1; forced hand-back at the 150k cap)
Commits after 384734e9c: a5db3490f (FIXED: put_vm_call I_ENTER gives `:-`, plus the two swipl probes under evidence/WAMGAP1/), then one WIP commit with test/core_lang/test_wamgap2_swipl.jl and this block.
- PROBES (swipl 10.1.20, `$break_at/3` + `prolog:break_hook/7`; evidence/WAMGAP1/probe_wamgap4_goals.pl/.out, probe_wamgap4_actions.pl/.out): the Goal per opcode family
  (I_CALLM `call(lists:append([],[],A))`, I_CALL1 `call(true)`, I_CALLN `call(call(true,1))`, I_FAIL `call(fail)`, type tests `call(atom(a))`, A_LT.. `call(1<2)`, `=<` `>` `>=` `=:=` `=\=`,
  A_IS `call(A is 2)`, A_ADD_FC `call(A is 1+3)`, B_UNIFY_FV `call(A=1)`, B_EQ_VV `call(a==a)`, B_NEQ_VC `call(b\==a)`, I_CUT `!`, I_ENTER `:-`, I_EXIT `exit`); B_UNIFY_EXIT in the hook
  gave `call(448=439)` (put_call_goal(=/2) on the next frame's raw arguments, debug false): callBreakHook's own branch, as ported.
  FOUND: ATOM_prove is `:-`: the code said `prove`, fixed in a5db3490f. Actions: continue goes on; call(G) replaces the instruction; call(fail) fails the clause; a failing hook = default
  action; a throwing hook raises its ball; `debug` sets the debug flag; an invalid answer (bogus / unbound / 42 / call(1,2)) prints `prolog:break_hook/7: invalid action` and swipl then STARTS THE TRACER
  (debug_on_error of PL_warning, not default_action; the port's PL_warningX only prints: DIVERGES, pinned in the test). A `trace` answer also enters the tracer (needs a tty).
  No swipl result for the I_CALLATM/I_DEPARTATM rows; hand-written from the C.
- WRITTEN: test/core_lang/test_wamgap2_swipl.jl (header `# TERM TYPES PER CHUNK: REFERENCE`), 11 testsets: put_vm_call calls / type tests+comparisons+B_ARG_CF / arithmetic (pops 2,1,0) /
  B_UNIFY_EXIT by debug flag + assert(0) opcode; PL_put_choice + argvArithStack; BRK numbering; callBreakHook default action, answers (continue/trace/debug/fail/throw/invalid), received
  arguments (PC-1, frame integer, `none`, debug flag), call(Goal) replies (pop count, B_UNIFY_EXIT, clause reference atom), B_UNIFY_VAR/FIRSTVAR default action, parent PC restored.
  Fixture: `_wg2_open` = hand-built clause `h(A1..An) :- g(..)` with codes replaced by `I_ENTER, op, operands, I_EXIT` (PC = 2), an UNRUN query on it, `frames[q.frame].clause` set, `next_environment = base`.
- CLEAN-UP STILL OWED in the test file (written, not fixed, at the cap): (1) the has_firstvar row is muddled: measure `ld.lTop` around the put call inside `_wg2_put` and assert
  delta(true) - delta(false) == 1; (2) the A_IS row binds the argument through a `|>` lambda: return `a = PL_new_term_refs` from `_wg2_open` as `s.a` and use `LK.PL_unify_atom(ld, s.a + 0, _rs("z"))`
  (also in the type-test binding row, as test_wamgap1_swipl does with `r.args + k`), expecting `call(z is 5)`; (3) the I_FAIL/I_TRUE row's `ld.gTop - g0 >= 2` is meaningless (g0 before the fixture): measure
  `dg` around the put call and assert 2; (4) delete two stray comment lines in "what the hook receives" ("the debug flag is `true` ... ask for a hook") and the garbled first comment of "call(Goal) replies";
  (5) the PL_put_choice row opens `PL_open_query(..., true, 0)`: use `args = LK.PL_new_term_refs(ld, 0)` as `_wq_open` does; (6) check every `LK.<name>` used exists (I_*, B_*, A_*, H_VOID, V_INTEGER,
  VAROFFSET, ARGOFFSET, lookupModule, PL_clear_exception, QueryFromQid): not grepped.
- NOT DONE: (a) cost rows `core_lang/test_wamgap2_swipl.jl<TAB>6.0` in test/pkgtest_costs.tsv and test/unit_costs.tsv (after the test_wamgap1_swipl.jl row); (b) the WAMGAP4 mutant rows in tools/mutants/WAMGAP1.py
  (TARGETS gets the new file; ideas: `PC - 1` -> `PC` (hook offset), `:-` -> `prove`, I_CALLM/I_CALLATM module operand order, `pop` 2 -> 1 for A_LT.., `argvArithStack` `+1` dropped, `_break_default_action`
  order of the exception / debugging tests swapped, B_UNIFY_VAR early return dropped, the restoring `pc - pc_offset` -> `+`, BRK_TRACE/BRK_DEBUG constants swapped, the `debug` atom compared as `trace`,
  A_ADD_FC operand index, B_UNIFY_FC clean flag, B_EQ_VV/B_NEQ_VV functor swapped, PL_put_choice `none` -> integer; the FIRST `pc + pc_offset` is equivalent (the hook cannot read the parent's PC);
  each `old` once in src/pl-wam.jl / pl-trace.jl / pl-arith.jl via `python3 -I`, keep the 256-row cap, no endless loop); (c) the final form of this block.
  Julia step needed: `warm.sh fmt`, `check`, the file on all three term types, `tools/pkgtest_way.sh test/core_lang/test_wamgap2_swipl.jl`, then the gate.
- UNVERIFIED (nothing run): the file loads; `ld.frames[q.frame].clause = pr.definition.impl_clauses.first_clause`; `gd.modules[m.index] === m` (first test row); the hook's `PL_open_query` while an unrun
  query is the running one; `PL_put_choice(ld, t, q.choice)` assertion `0 <= base < lTop`; the `.pc` field of `registers_pc`; `exception_term = 1` as a pending exception for the default action;
  the 6-argument `LK.compileClause` for the prolog module; `_rcanonical` of singleton variables on both sides.
- D-0164 term hits: none in the diff (grepped the added probe files: 0); none written in the test header. No "abort" written.
- Daemon: none used; lane wamgap1 holds nothing running.

## WAMGAP5 DONE (edit-only; nothing loaded, run or pushed; branch wip/wamgap1)
Commits after 06b06c08d: 5d141b624 (test clean-up), 00a1e9be5 (cost rows), 40e00e28b (B_UNIFY_VF row), 1fc11fbfa (mutant rows; its subject says 77 rows, the count is 76), then this block.
- test/core_lang/test_wamgap2_swipl.jl: the six WAMGAP4 clean-ups done. (1) `_wg2_put` returns `dl`, `dg` measured around the put call; the has_firstvar row asserts `r1.dl - r0.dl == 1` (true minus false) and equal text.
  (2) `_wg2_open` returns `a` (the argument term references); the type-test and A_IS binding rows use `LK.PL_unify_atom(ld, s.a + 0, _rs("z"))` (A_IS expects `call(z is 5)`). (3) I_FAIL/I_TRUE asserts `r.dg == 2`.
  (4) two stray comments removed, the call(Goal) first comment rewritten. (5) PL_put_choice row: `args = LK.PL_new_term_refs(ld, 0)` passed to PL_open_query. (6) EVERY `LK.<name>` the file uses was checked against its definition
  (opcodes `^const NAME = code(` in src/pl-vmi.jl; VAROFFSET/ARGOFFSET/argFrameP pl-incl.jl; V_INTEGER pl-incl.jl enum; lookupModule pl-modul.jl; lookupProcedure pl-proc.jl; assertDefinition! pl-proc.jl; compileClause pl-comp.jl (the 6-argument method exists);
  PL_open_query/PL_close_query/PL_open_foreign_frame/PL_discard_foreign_frame/BRK_*/put_vm_call/callBreakHook pl-wam.jl; PL_new_term_ref(s)/PL_unify/PL_unify_atom/PL_put_integer/PL_clear_exception pl-fli.jl; PL_put_clref pl-dbref.jl; QueryFromQid/putSlotValue!/PutVarMap pl-inline.jl;
  _number_alloc!/argvArithStack pl-arith.jl; PL_put_choice pl-trace.jl; CL_END pl-incl.jl; PL_Q_NORMAL SWI-Prolog.jl): all exist, no name was wrong. `LK.PL_put_integer` is no longer used by the file.
- FOUND and fixed in the test (not in src): the B_UNIFY_VF row had the SECOND operand fresh; pl-vmi.jl lists CA1_FVAR first for both VF and FV (the compiler swaps the operands), put_vm_call frees operand 1 for both, so the row now expects `=(_, 1)` like FV.
- Costs: `core_lang/test_wamgap2_swipl.jl<TAB>6.0` after the wamgap1 row in test/pkgtest_costs.tsv and test/unit_costs.tsv.
- tools/mutants/WAMGAP1.py: +76 rows (108 total), ids WAMGAP1-VM1..44 (put_vm_call), BA1..5 (default action, BRK numbers), CB1..22 (callBreakHook), PCH1..3 (PL_put_choice), AS1..2 (argvArithStack); constants W2, TR, AR; TARGETS widened to W2.
  Targets are W2 only: none of these functions has a caller outside it (grep of src/*.jl). `python3 -I tools/mutate_ci.py plan` exits 0 (count 108), every `old` once in its file, ids unique, no loop rows.
  EQUIVALENT: CB22 only. The handoff's "first `pc + pc_offset` is equivalent" does NOT hold for that single edit: dropping or negating it leaves the restoring `-`, so the parent PC ends at pc0 - 2*pc_offset, which the parent-PC rows catch (row CB20); what is unobservable is the SIZE of pc_offset (CB22).
  Known weak spots (may survive, read, do not auto-accept): CB9 (PL_Q_PASS_EXCEPTION), CB16; the `pc_offset != 0` -> has_firstvar plumbing of callBreakHook has no row (the hook's foreign frame is closed, lTop shows nothing).
- Wording: this repo says only "no swipl result for the I_CALLATM/I_DEPARTATM rows; hand-written from the C". An earlier wording for that row group was in the test header (06b06c08d) and in this file; both are removed in the working tree, but the history of 06b06c08d still holds it: the dispatcher decides before any push whether the branch needs a rewrite (a new branch name, never a force push).
- Julia step needed: `warm.sh fmt` (the mutant `old` strings that touch long lines may need a re-fit afterwards, the python check re-run), `warm.sh check`, `warm.sh file test/core_lang/test_wamgap2_swipl.jl` on all three term types, `test/test_type_discipline.jl`, `tools/pkgtest_way.sh test/core_lang/test_wamgap2_swipl.jl`, push `mutants/WAMGAP1` and `gate/...` at the same SHA, the D-0164 waiver for the word "abort" (the test file's `unwind(abort)` rows, src/pl-wam.jl).
- UNVERIFIED (nothing run): all of the WAMGAP4 UNVERIFIED list; the new `s.a + 0` identity with the frame's argument cell (A_IS and type-test binding rows); `dl` of the has_firstvar rows (the protect_var reference must be the only lTop growth around the put call; `PL_new_term_ref` of `t` is before the measure); `dg == 2` for I_FAIL/I_TRUE; the mutants' kills (each row names its testset, none was run).
- D-0164 term grep over the diff 202366c80..HEAD of the touched files (test_wamgap2_swipl.jl, WAMGAP1.py, handoff.md, the cost files): only "abort" (legitimate Prolog ball / EXCEPT_ABORT in the WAMGAP1 test, PU1 row, handoff) and the removed wording noted above, in 06b06c08d's history; none of the other listed terms.
- Daemon: none used; lane wamgap1 holds nothing running.
