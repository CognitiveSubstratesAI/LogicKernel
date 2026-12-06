# THR-T11 handoff (R6 (b), second half: the signal poll sites and the counter-based safepoint)

State: DONE for rows 1-4 (edit-only, nothing run). Branch wip/thr-t11 off wip/thr-t10.

## Commits
- 652e470ae src/pl-wam.jl: `INFERENCE_SAFEPOINT_MASK`, `inference_safepoint(ld)`, the counter test at two inference increments.
- the next commit: test file, manifest row, cost line, architecture section, a stale comment in src/pl-thread.jl (its comment said the poll was THR-T11's), this handoff.

## Row 1: the poll sites (upstream pl-vmi.c at 18168e62 -> src/pl-wam.jl at this branch)
Upstream's `handleSignals`/`PL_handle_signals` callers inside the VM, and ours, all four exist:
1. `depart_alerted`, `is_signalled()` GC-POINT (pl-vmi.c:1959-1984) -> src/pl-wam.jl `@label depart_alerted`, the `if is_signalled(ld)` block (about :4660 after this edit). Reached through the test `ld.alerted & (ALERT_SIGNAL|ALERT_DEPTHLIMIT|ALERT_INFERENCELIMIT|ALERT_UNDO)` at `depart_or_retry_continue`. Exists; serves the signal, then the undo goals and the limits.
2. `I_FREDO` (pl-vmi.c:4765-4773) -> src/pl-wam.jl `@label I_FREDO`, `if ld.alerted != 0 && is_signalled(ld)`. Exists.
3. The clause retry of `b_failed`, CHP_CLAUSE arm (pl-vmi.c:6932-6939) -> src/pl-wam.jl, the `if ld.alerted != 0 ... is_signalled(ld) ... handleSignals(ld)` block after `UMODE = uread`. Exists (keeps `chp` fields in locals around the call).
4. `CHECK_INTERRUPT` in `I_USERCALL0`'s metacall (pl-vmi.c:5559-5575) -> src/pl-wam.jl `i_metacall_common`, `if mc_cl isa boolex_t`, `PL_handle_signals(ld) >= 0`. Exists.
Not polling sites upstream: `I_ENTER`/`i_enter_alerted`, `I_EXIT`, `I_EXITFACT` read `alerted` for the wakeup, buffers and the debugger only; ours matches (wakeup only).
The non-VM callers (`pl-thread.jl` waits at :1249/:1832/:1869/:2779, `pl-comp.jl` assert retry) exist from earlier steps.

## Row 2: nothing to wire
No poll site was missing; `thread_signal/2` raises `ALERT_SIGNAL` (`raiseGcSignal!`), which `depart_alerted` tests. The only edit is the cadence below. The T10 comment that called the poll THR-T11's is corrected.

## Row 3: the safepoint (the edit)
- src/pl-wam.jl, `depart_or_retry_continue` (the call, after `setGenerationFrame`): `dc_inf = ld.statistics.inferences + 1`, store, `(dc_inf & INFERENCE_SAFEPOINT_MASK) == 0 && inference_safepoint(ld)`, then the existing `alerted` test. Same at the retried jump of `b_failed` (CHP_JUMP, variable `dj_inf`). One mask and one compare on the common path, no new field read (the counter was read for the increment), no allocation.
- `inference_safepoint` (`@noinline`, cold): `Threads.nthreads() > 1 && GC.safepoint()`; then `is_signalled(ld) && (ld.alerted |= ALERT_SIGNAL)` (re-arm: the plain `|=` of another thread can be overwritten by the owner's `&=`; a lost bit is back within 2^14 inferences).
- DIVERGES from the brief: the thread count is read in the cold arm (`Threads.nthreads()`), not stored at thread start: no field, so NO struct change.
- Not covered: a loop that retries only through `I_FREDO` (`between(1, inf, X), fail`) never increments the counter (upstream's I_FREDO does not count an inference either). Adding the test there needs a decision about counting.

## Row 4: is_signalled_unblocked readers (checked against pl-thread.c:4614, 4876, 4883, 5081)
`cv_timedwait` (ETIMEDOUT and 0 cases), `queue_message!` (drain wait, CV_INTR) and `get_message!` (CV_INTR) all read `is_signalled_unblocked(ld)` = `is_signalled && critical == 0` as upstream does; the Windows branch (4826) is not built. No reader was wrong; nothing changed.

## Blocked on: needs a design call (engine core)
- An atomic `alerted` (the `@atomic` field declaration makes every plain access of `ld.alerted` an error: dozens of sites in pl-wam.jl, pl-gc.jl, pl-attvar.jl, pl-undo.jl, pl-setup.jl). Until then the re-arm in the cold arm covers the lost bit, and a non-atomic read in the loop relies on the compiler not hoisting the load across the calls in the machine loop.
- Counting an inference at `I_FREDO` for the safepoint.

## Test
test/core_lang/test_thr_t11_class_a_swipl.jl (header `TERM TYPES PER CHUNK: ALL`), 4 testsets: r01 a signal reaches a thread running an endless call loop (goal runs, its throw unwinds to catch/3, join true); r02 a signal wakes a thread blocked in thread_get_message; r03 the counter arm (white-box: the lost bit is re-armed only across a multiple of 2^14, not between); r04 critical region holds the handler while the safepoint re-arms the bit. Answers hand-written (swipl not asked).

## First-run risks
- r03/r04: `callProlog` or a compile step may call `handleSignals`/`updateAlerted` itself, so the negative stage (`!_peek(ld, "t11_heal")`, signal stays queued) could fail; if so the check is wrong, not the engine: compare with `compileGoalClause`'s `is_signalled_unblocked` test (src/pl-comp.jl).
- r01/r02: a signal goal that throws inside `executeThreadSignals` (exception through `callProlog` with `PL_Q_PASS_EXCEPTION`, T10 r05 shows -1 and a pending exception): the throw must reach the thread goal's `catch/3` from `depart_alerted` (`@goto b_throw` with `CL = nothing`).
- `_radd!` with `_rv` variables in `_gd_ld` (clauses added to the booted template's copy).
- `ld.statistics.inferences` is set by hand before `_run`; `callProlog` must not reset it.
- JET: `dc_inf`/`dj_inf` are new locals in the huge VM function after `@goto` labels (the pattern of `da_depth`).
- The manifest row `inference_safepoint` is `must_not_allocate=false`; `Threads.nthreads()` and `GC.safepoint()` in an AllocCheck run.
- fmt on pl-wam.jl, pl-thread.jl comment edit.

## Struct change
NO.

## For the next lane (all the dispatcher's, none run here)
- Bench check, 30+ interleaved runs, median+IQR; allocations must not rise (the hot path got one AND and one compare at two sites).
- JET on the changed entry (the VM function), AllocCheck on `inference_safepoint`.
- Gates: fmt, check, T10 and T11 test files on all three term types, test_type_discipline, `tools/pkgtest_way.sh test/core_lang/test_thr_t11_class_a_swipl.jl`, then mutants. TARGETS: the T11 file and the T10, T8, T1 files, and every VM test file that runs calls (the counter sits in the machine loop). Mutants to write: drop the mask test; mask 0x3ffe; drop the re-arm line; drop the CHP_JUMP site (needs a test that crosses 2^14 through a retried jump: not in this file; add one if the mutant survives).
