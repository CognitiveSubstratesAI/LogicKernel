# WAM2 handoff (edit-only; worktree ~/code/lk-lane-wam2, branch wip/wam2 from 6852d28f65f2f4cd2a2890f22004389d76a6f6ae)

State at the forced hand-back (context cap 150k): NOTHING COMMITTED. The cap hook blocked the first `git commit`.
`src/pl-wam.jl` and `test/static_analysis_manifest.jl` carry the first piece, STAGED (`git add` done), uncommitted.
Next agent: `git commit` them first (message below), then continue with the pieces below.

## Piece 1 (staged, uncommitted): pl-wam.c
- `PL_can_yield(ld)` in src/pl-wam.jl before `PL_query_engine`; `print_unhandled_exception(ld, qid, ex)` before `PL_next_solution`
  (uses `classify_exception`, `handles_unwind`, `_query_gd(ld).halt_cleaning != CLN_NORMAL`, `printMessage(ld, :error, _message_term(ld, :unhandled_exception, ex))`).
- Manifest: `_manifest_wam2(::Type{T})` (rows PL_can_yield `Tuple{LD}`, print_unhandled_exception `Tuple{LD, Int, Int}`, both false) placed before
  `const _DISPATCH_MANIFEST_TUPLE`, and `_manifest_wam2(_M1/_M2/_M3)...` appended at the tuple's end. Add rows here for every later piece.
- Commit message: "ADDED: PL_can_yield and print_unhandled_exception (pl-wam.c) [WIP, unrun]" + 5-10 lines + the trailer
  `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`.

## Skipped in pl-wam.c (reasons verified)
- `PL_query_data`, `PL_set_query_data`, `protect_var`: already marked on wip/wam1 (src/pl-wam.jl:3613, :3590, :2885).
- `getProcDefinitionForThread`: needs `LocalDefinitions` / `def->impl.local.local` (thread-local predicates, THR-TL1); the base has no such struct (grep of src for LocalDefinitions, localDefinition, impl_local: none).

## Piece 2 (designed, not written): pl-setup.c in src/pl-setup.jl
- `$set_prolog_stack`: already ported (`pl_set_prolog_stack4_va`, pl-setup.jl:1020). Skip.
- `handleSigInt`: `#ifndef __unix__` (Windows only; pl-setup.jl:254 already says so). Skip.
- `PL_sigaction(sig, act, old)`: define `mutable struct pl_sigaction_t{T}` (sa_cfunction::Int, sa_predicate::Union{Nothing,Procedure{T}}, sa_flags::Int) above it;
  needs `const SIG_USER_OFFSET = SIG_PROLOG_OFFSET + 8` (`# PORT: pl-incl.h SIG_USER_OFFSET`, VSIG_MAX = 8; SIG_TRACE_GC is +7, not yet defined).
  Take `handlers::Vector{sig_handler{T}}` (as `prepareSignal!`), return Int (sig, -1 EINVAL, -2 EBUSY; errno has no twin, DIVERGES). Copy the C as is:
  `sig == 0` searches `SIG_USER_OFFSET..MAXSIGNAL` for `sh.flags == 0`; upstream's `if (!sh)` can never hold after the loop (sh is set), so -2 is unreachable: copy and say so.
  Body (C lines 1182-1241): `old` memset then handler/predicate/flags; `act` and `act != old`: `active` when `(sa_flags&PLSIG_THROW) || sa_predicate` (EINVAL when both THROW and predicate, or a cfunction) else when
  `sa_cfunction != 0 && (!PREPARED || sa_cfunction != sh.saved_handler)`; active: set handler/predicate/flags `(sh.flags & ~PLSIG_USERFLAGS)|act.sa_flags`, `prepareSignal!(handlers, sig, act.sa_flags)`; else `unprepareSignal!`, handler 0, predicate nothing, flags 0.
  `PL_signal` is `_signal_install!` (pl-setup.jl:643): leave it.
- `emptyStack(s::gc_stack_policy)`: sets `s.gced_size = 0` (top = base is each stack's own twin in `emptyStacks!`, pl-setup.jl:141). Optionally call it for local/global/trail policies in `emptyStacks!` (behaviour change; gced_size is 0 at creation).
- `gcPolicy(ld, s::gc_stack_policy, policy::Int)`: `s.gc = (s === ld.gc.global_policy || s === ld.gc.trail_policy)`; if gc: `small = SMALLSTACK; factor = 3; policy = policy` else `small = 0; factor = 0; policy = 0` (types: src/pl-incl.jl:3816, `ld_gc` in src/pl-global.jl:589; both defined before pl-setup.jl).

## Piece 3 (designed, not written): pl-trace.c in src/pl-trace.jl
- `restoreStandardStreams`: skip, the callee `restoreStandardStream` (os/pl-file.c:404) has no twin in src (grep: none); also `#ifdef O_INTERRUPT`.
- `enlargeMinFreeStacks(ld, l, g, t)::boolex_t`: `gd = _query_gd(ld)`; `gd.stacks_params[1|2|3].min_free` are in WORDS (pl-global.jl:126), upstream's args are bytes (`8*1024*SIZEOF_WORD`; the Julia constant is `sizeof(word)`): take bytes and divide by `sizeof(word)`, or take words and say so. Copy the upstream slip: the trail test compares with `l` but assigns `t`. Return `shiftTightStacks!(ld)` (src/pl-gcdriver.jl:350, `boolex_t`). Do NOT wire it into `debugmode` (pl-trace.jl:605: its comment names it deferred; wiring calls `clear_unused_stack` and changes state): say so in DIVERGES.
- `pl_spy(ld, p)` / `pl_nospy(ld, p)` (FRG `$spy/1`, `$nospy/1`, META, pl-ext.c:143-144): model on `pl_abolish1` (pl-proc.jl:2642: `gd = _query_gd(ld)`). `get_procedure(gd, ld, p, GP_FIND)` (pl-proc.jl:1722; `GP_FIND|GP_EXISTENCE_ERROR` for nospy) returns the Procedure or nothing; `def = proc.definition`; `SPY_ME` flag (pl-incl.jl:297) on `def.flags`; message `printMessage(ld, :informational, _message_term(ld, :spy, p))` / `:nospy`; spy ends `debugmode(ld, true, nothing, DBG_ALL)`. Mark UNREGISTERED in the DIVERGES (pl-ext.jl `foreigns` table is the boot-image pin step's, as `pl_can_yield0_va`); the pl-ext.jl entries would change the system predicate count.

## Piece 4: tests, mutants, cost rows
- Test file: new `test/core_lang/test_wam2_swipl.jl`; model `test/core_lang/test_thread_exit_swipl.jl` (header `# ORIGINAL:` line, `TERM TYPES PER CHUNK: ALL — ... src/pl-wam.jl, src/pl-setup.jl, src/pl-trace.jl`, `include(joinpath(@__DIR__, "..", "term_under_test.jl"))`, `const LK = LogicKernel`, `include(joinpath(@__DIR__, "rules_common.jl"))`). `_RDB_unbooted()` gives `db.ld`/`db.gd`; build a ball with `LK.PL_new_term_ref(ld)` + `LK.putSlotValue!(ld, ref, term, LK.PutVarMap())` (see `_te_run`).
  - PL_can_yield: false with no query; true after `PL_open_query(gd, ld, nothing, flags | PL_Q_ALLOW_YIELD, proc, args)`; false for flags without it; false after `PL_close_query`. Swipl: `'$can_yield'` answers `no` at its toplevel (queried on the pin, swipl 10.1.20).
  - print_unhandled_exception: false for an `unwind(abort)` ball, for `unwind(thread_exit(_))` under a query opened with PL_Q_EXCEPT_THREAD_EXIT, for `unwind(halt(_))` with PL_Q_EXCEPT_HALT or `gd.halt_cleaning != CLN_NORMAL`; true and a message pushed on `ld.messages` (the unbooted printMessage fallback, `_qlf_pl_write!`) for `error(foo,_)`. (Check the ball shapes in `classify_exception_cells`, src/pl-fli.jl:613.)
  - PL_sigaction: EINVAL for sig 65 and for THROW with a predicate; sig 0 picks the first free slot at/after SIG_USER_OFFSET; `old` reports; deactivating resets; gcPolicy/emptyStack/enlargeMinFreeStacks direct value rows.
- Mutants: `tools/mutants/WAM2.py`, model `tools/mutants/THREAD-EXIT.py` (dict(id, file, targets, old, new), each `old` exactly once). TARGETS: every test file that runs the mutated code (D-0238): `test_wam2_swipl.jl` plus `test_halt_swipl.jl`/`test_thread_exit_swipl.jl` for anything touching `handles_unwind`.
- Cost rows: `core_lang/test_wam2_swipl.jl 3.0` in `test/pkgtest_costs.tsv` and `test/unit_costs.tsv` (sorted position; flag the guess in the commit message).

## Gate steps left (a later Julia step): `tools/warm.sh fmt`, `check`, the new test file on all three term types, `test/test_type_discipline.jl`, `tools/pkgtest_way.sh test/core_lang/test_wam2_swipl.jl`, the mutants push, D-0164-term grep.
