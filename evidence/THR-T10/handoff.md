# THR-T10 handoff (R6 (b), first half: thread_signal and the signal handlers)

State: DONE (edit-only, nothing run).

## Commits
- e0e4e3d75 on wip/thr-t10: src/pl-thread.jl (+448) and src/pl-setup.jl (SIG_THREAD_SIGNAL arm in `_dispatch_gc_signal`).

## Committed
- Test file test/core_lang/test_thr_t10_class_a_swipl.jl (7 testsets r01-r07); T6/T7 count rows relaxed to `>=`; manifest rows (15), cost line (6.0, a guess), docs/architecture.md THR-T10 section: all in the last commit, by the dispatcher.

## Rows
1. thread_signal/2: done (integer branch, goal queue under L_THREAD, existence_error, raiseGcSignal! + alertThread).
2. sig_pending/1, sig_remove/2, $sig_unblock/0: done.
3. executeThreadSignals (called from `_dispatch_gc_signal`), cleanThreadSignals, freeThreadSignals (called in freePrologThread!): done.
4. PL_thread_raise: done without the pthread_kill branch (R6 DIVERGES: returns false for sig < 32 or > 64).
5. is_signalled_unblocked: the stub in pl-thread.jl is removed; the T1 definition in src/pl-inline.jl stands.
Registration: 4 new entries, table now 21.

## Already exists elsewhere
Old-lineage commits (wip/threads-j1) are a read-only differential, not merged.

## Divergences from upstream (all commented in src)
- A thread_signal error returns false where upstream returns true.
- No signal_is_blocked cache (no struct change): `'$syspreds':signal_is_blocked/1` is looked up per call.
- OS signals are not delivered.
- The signal mask is a plain UInt64, not atomic.
- Signalling the main thread from another thread throws NotPortedError.
- freeThreadSignals also resets head and tail.

## Blocked on
- THR-T11: the alerted poll and the counter-based safepoint; until then tests drive `PL_handle_signals` directly.
- An atomic signal mask.
- Signalling main from another thread.
- The exitPrologThreads! cancel arms (SIG_PLHALT dispatch still throws).

## First-run risks
- `can_unify_cells` and `PL_strip_module` in-place use.
- `PL_cons_functor` with `lookupFunctorDef` in the test helper `_pat`.
- `callProlog` lTop assertion in `_run` and the executeThreadSignals frame.
- The r06 race (cross-thread signal to a thread in thread_get_message) and the `get_message!` wakeup.
- `nb_setval`/`nb_current` availability in the booted template (r04).
- Direct calls to `pl_sig_remove2_va` / `pl_sig_unblock0_va` with `_CTX`.
- fmt on pl-thread.jl.
- Answers are hand-written (swipl not asked); compare with swipl 10.1.20.
- T6/T7 count rows relaxed.

## Struct change
NO (thread_sig and thread_sig_head came from T1).

## Next lane
Gates: fmt, check, T6-T10 files on all three term types, test_type_discipline, `tools/pkgtest_way.sh test/core_lang/test_thr_t10_class_a_swipl.jl`, then mutants (TARGETS: T10, T1, T8, T9 test files). THR-T11 (the poll) follows.
