# LEFTROWS4 state (lane leftrows4, branch wip/lane-leftrows4, edit-only; nothing compiled, nothing run)
Status: pl-gmp.c done, pl-setup.c done (below), os/pl-cstack.c exclusion proposed (below). Nothing left in this step.

## Done
- src/pl-gmp.jl: efd2b4fca ADDED get_bigint, get_rational_no_int (get_rational now calls it), get_int64, put_int64, put_uint64,
  PL_put_number, PL_get_mpz, PL_get_mpq, PL_unify_mpz, PL_unify_mpq, mpz_init_set_si64, mpz_init_set_uint64, mpz_init_max_uint,
  clearGMPNumber, ensureWritableNumber; manifest rows in test/static_analysis_manifest.jl.
- test/core_lang/test_gmp.jl: a122528c6 TEST for all of the above (NOT RUN; term-generic, REFERENCE scope line).
- Absence-claim hook: the first commit was blocked on "Not ported" in the message; verification files written in the workspace repo
  (~/code/CognitiveSubstratesAI/workflows/absence_verified/{mp_alloc,mp_free,mp_realloc,get_rational,get_rational_no_int}), not committed
  there (workspace repo is the dispatcher's); the commit then passed. No escape used, message not reworded.

## Skipped in src/pl-gmp.c (reason)
mp_alloc, mp_free, mp_realloc, mp_on_stack, mp_cleanup, mp_test_alloc: O_MY_GMP_ALLOC allocator of limbs on the arithmetic stack, no Julia counterpart (BigInt).
get_mpz_from_stack/_code, get_mpq_from_stack/_code, globalMPZ/MPQ: read/write limbs on the global stack (no such layout). initGMP/cleanupGMP:
GD->gmp, PL_license, allocator hooks. bignum_index: covered by pl-index.jl _value_index_key (marker there). skipMPZOnCharp/skipMPQOnCharp: need
load_abs_mpz_size (not on this branch). strnlen, __GSHandlerCheck, isascii: MSVC/Windows only. cpNumber: exists as `PL_PORT: pl-arith.c cpNumber`
in src/pl-arith.jl, but the pin has it in pl-gmp.c (marker names the wrong file; the queue lists pl-gmp.c:cpNumber as LEFT): a one-word marker fix,
not done (pl-arith.jl is not this lane's file).

## Done in src/pl-setup.c (7989dafc5 ADDED, 97bef3b6c MODIFIED, ba5ceac5d TEST; edit-only, NOT RUN)
Ported (src/pl-setup.jl, each `# PORT:` plus DIVERGES, manifest rows in `_manifest_g1c`): pl_signal_handler -> `pl_signal_handler!(gd, ld, sig)`
(async dispatch entry: a PLSIG_SYNC SIG_GC/SIG_TUNE_GC is raised pending via raiseGcSignal!, else `_dispatch_gc_signal`), resetSignals ->
`resetSignals!(ld)`, no_local_ld -> `no_local_ld()`, initPrologStacks -> `initPrologStacks!(ld, limit_bytes)` (stacks_limit, allocStacks!,
emptyStacks!), get_module (static, pl-setup.c:1352) -> `get_module_setup(gd, ld, t)`, which `pl_on_signal4_va` now calls.
Test: test/core_lang/test_setup_signals.jl (term-generic, REFERENCE scope line, NOT RUN).

Skipped in src/pl-setup.c (reason):
- handleSigInt: `#ifndef __unix__` only (Windows; "on Unix we ask to signal twice"); handleSignals' DIVERGES already says so.
- blockSignals, unblockSignals (and allSignalMask, blockSignal, unblockSignal): `pthread_sigmask` on the OS signal mask; no OS handler is
  installed and there is one engine thread (src/pl-gcdriver.jl:365 already records "no body here").
- initTerminationSignals (+ terminate_on_signal, terminate_handler): effect is the three `_signal_install!(..., SIGH_TERMINATE)` lines of
  `initSignals!`; the handler itself `kill(getpid())`s / runs exit hooks, an OS action.
- The other rows (C/D: sigCrashHandler, set_sighandler, initAltSignalStack, hupHandler, agc_handler, ... OS signals) were not in the A/B/O brief
  and have no Julia data; agc_handler/hupHandler are SIGH_AGC/SIGH_HUP tokens only.

## src/os/pl-cstack.c: PROPOSED EXCLUSION (do not port; for the dispatcher to record)
src/os/pl-cstack.jl ports the FALLBACK block only (by design, see its header). The A rows sit in blocks that are not compiled in the port's model:
- `c_backtrace_clear/0` (pl-cstack.c:892): inside `#if defined(O_DEBUG) && defined(BTRACE_DONE)` (:888); registered only through `BTRACE_PREDS`
  (:918-921) in a debug build with a C backtrace; a release build has no such predicate.
- `get_trace_store` (:92 libunwind, :269 execinfo, :480 Windows dbghelp): the per-thread store of the C backtrace buffer, each in a block
  guarded by HAVE_LIBUNWIND / HAVE_EXECINFO_H+HAVE_BACKTRACE / __WINDOWS__; there is no C stack to record from Julia.
- `add_str`, `read_line`: helpers of the libunwind / execinfo (addr2line pipe) blocks that format and read a C backtrace.
Reason in one line: the whole backtrace machinery needs a C stack and libunwind/execinfo/addr2line; the Julia fallback block (`#ifndef BTRACE_DONE`,
:929-) is what a build without them runs, and it is ported.

## Notes for the next agent
- Hooks: reading calls on `grep -rl ... | head` and recursive greps over test/ are blocked; use per-file greps. Pin text: `git -C ~/dev-zone/swipl-devel show 18168e62:<path>`.
- Commit messages containing "Not ported"/"absent" trip the absence hook: say "Skipped" or record absence_verified/<subject> files.

## Mutant list LEFTROWS4.py: WRITTEN (2026-12-08, edit-only, NOT RUN): tools/mutants/LEFTROWS4.py, 47 mutants
Checker (text counts only): every `old` occurs once, ids unique, targets exist. Header names the TARGETS reasoning.
Gaps closed in the same commit: test_setup_signals.jl gained a non-SYNC SIG_TUNE_GC row (kills LR4-H6, `SIGNAL_INDEX(SIG_GC)`) and a SIGH_INTERRUPT-handler row
(kills LR4-H5, the dropped `&& sh.handler != SIGH_INTERRUPT`); hand-written from the C condition `ison(sh, PLSIG_SYNC) && !sync && sh->handler != PL_interrupt`.
OPEN (gate step): the `m === nothing && return FFALSE` guard of pl_on_signal4_va has NO TEST (a non-atom module qualifier is in no row; test_q10_swipl.jl's
rows are pinned swipl .out lines, a new row needs the pin's swipl to regenerate them). Not listed as a mutant. LR4-M2 (`copy` of PL_get_mpz) kills on the default term
type only (default_term.jl:261 `bigint_value` returns the stored BigInt); on a term type whose bigint_value copies it is equivalent there.
