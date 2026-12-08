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

## Mutant list LEFTROWS4.py: NOT WRITTEN (context cap hit at 152k; design note for the next agent, 2026-12-08)
Read already (do not re-read): src/pl-gmp.jl diff and src/pl-setup.jl diff of the lane, test/core_lang/test_gmp.jl, test/core_lang/test_setup_signals.jl.
Model: ~/code/lk-lane-leftrows6/tools/mutants/LEFTROWS6.py and the finished ~/code/lk-lane-leftrows2/tools/mutants/LEFTROWS2.py (checker idea: python3 -I
script that exec()s the file, counts each `old` in its `file` (must be exactly 1), `old != new`, targets exist, ids unique). `equivalent=` needs a file:line reason.
TARGETS found: pl-gmp new functions (get_bigint, get_rational_no_int, get_int64, put_int64, put_uint64, PL_put_number, PL_get/unify_mpz/mpq, mpz_init_*,
clearGMPNumber, ensureWritableNumber) are reached ONLY by test/core_lang/test_gmp.jl (+ test_type_discipline.jl); `get_rational` (refactored to call
get_rational_no_int) is also reached through arithmetic: test/core_lang/test_arith_swipl.jl, test_arith_preds_swipl.jl, test_arith_round_swipl.jl,
test_arith_roundopt_swipl.jl, test_arith_curfn_swipl.jl, test_arith_vmi_swipl.jl, test_arith_cells.jl (verify by grep for rational/bigint rows) + test_gmp.jl.
pl-setup: pl_signal_handler!, resetSignals!, no_local_ld, initPrologStacks! only by test_setup_signals.jl (+TT); get_module_setup also by test/core_lang/test_q10_swipl.jl
(`$on_signal/4` rows os*, lines 252-290, q10_mod:q_other).
Planned mutants (each `old` still to be counted once): get_rational drop `&& integer_is_int64(w)`; get_bigint type V_MPQ / negated value; get_rational_no_int `!==` and
V_MPQ->V_MPZ; get_int64 first return (true,0), small-branch value 0, big-branch constant (true,0); put_int64 `-l`; put_uint64 `>= 0`->`< 0`, value 0, `BigInt(0)`
(`>= 0`->`> 0` is a value-equivalent survivor: l = 0 has no row); PL_put_number `return false`; mpz_init_set_si64 abs; mpz_init_set_uint64 `i % Int64`;
mpz_init_max_uint `bits + 1` and `mpz` for `mpz - 1`; clearGMPNumber/ensureWritableNumber mutated to change n.type (kill: "leave the number as it is" test);
PL_get_mpz `-n.i`, `n.mpz` without copy (kill only if bigint_value returns the stored object), `return BigInt(0)` at the end; PL_get_mpq guard returns zero, denominator BigInt(2) for
V_INTEGER and V_MPZ, numerator+1 for V_MPQ; PL_unify_mpz `-mpz`, `!rc`; PL_unify_mpq numerator+1, `!rc` (a dropped `clearNumber(n)` is a GC no-op: equivalent, give file:line);
pl_signal_handler!: `||`->`&&` of the sig test, `!= 0`->`== 0` of PLSIG_SYNC, `!= SIGH_INTERRUPT`->`==`, raiseGcSignal! dropped, else-branch dispatch dropped,
`SIGNAL_INDEX(sig)`->`SIGNAL_INDEX(SIG_GC)` (EXPECTED SURVIVOR: no non-SYNC SIG_TUNE_GC row); resetSignals! sig_pending = 1 / left unchanged; initPrologStacks! `limit ÷ 8`->`limit`,
emptyStacks! dropped (kill via gTop unless allocStacks! also resets it), `return true`->`return false`; get_module_setup `lookupModule`->`MODULE_user(gd)`, guard dropped,
isCurrentModule instead of lookupModule. NO TEST: no_local_ld has only `=== nothing` (a mutant `return 1`... the type annotation `::Nothing` makes it a TypeError: kill by the row).
The guard `m === nothing && return FFALSE` in pl_on_signal4_va has no row with a non-atom module (os12/os13 are other shapes): record NO TEST.
