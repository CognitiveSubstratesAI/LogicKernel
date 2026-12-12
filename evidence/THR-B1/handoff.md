# THR-B1 handoff (pl-thread.c create/join/detach/signals + safepoint, T8-T11 replayed onto main 6852d28f6)

Edit-only, nothing run, nothing pushed. Agent 1 stopped at the 150k cap during T9 TEST; agent 2 (E3) committed T9 TEST, T10 UPSTREAM, T10 TEST, T11 UPSTREAM, T11 TEST.
Worktree ~/code/lk-lane-thrb1, branch wip/thrb1. Spec: ~/code/lk-channel-tool/evidence/PLAN_E/opus_steps.md section E2.

## Commits on wip/thrb1 (over main 6852d28f6)
- a6371c704 T8 UPSTREAM: src/pl-thread.jl (make_thread_options, set_thread_completion, destroy_thread_message_queue!,
  freePrologThread!, start_thread, pl_thread_create3_va, entry 15), src/pl-incl.jl (PL_thread_info{T} + tid/goal/module_/
  return_value/in_exit_hooks, 11-arg outer ctor; thread_state{T} + main_messages), src/pl-ext.jl (meta `0?+`), 5 manifest rows.
  Folded ec9539b24 (dollar escaped in start_thread's docstring). docs/architecture.md kept at main's (main regenerated it
  without any THR-T sections; the generator is the gate's).
- 0e188342f T8 TEST: test_thr_t8_class_a_swipl.jl (+ fbfd75bea's blob hunk), T6 r07/r08 main-queue rows, cost line 8.0.
- fc2b7e91e T9 UPSTREAM: unify_thread_status, pthread_join_interruptible, pl_thread_join2_va, pl_thread_detach1_va,
  exitPrologThreads! (finished arm), registered join/detach; PL_thread_info{T} + joining_by; 5 manifest rows. Folded 14c3efde1
  (Symbol("true")/Symbol("false")) and, from the review, upstream's "already joined" message on the existence error
  (pl-thread.c:2980). (The chain was rebuilt once to fold ec9539b24 into T8: old SHAs cd1c761ec/c9d69ef7f/68dc6c55f are gone.)
- efb2c17c5 T9 TEST (agent 2): final T8/T9 test files from gate/wip-thr-t18f, T9 cost line 6.0, this handoff added.
- a41787b69 T10 UPSTREAM: e0e4e3d75 + b5ab8a8ee's 15 manifest rows; folded 940972adc (freeThreadSignals `goal` local,
  thread_signal/2 "+0" in pl-ext.jl's meta table after thread_create, pl-ext.c:410 order). Conflicts: the
  is_signalled_unblocked stub hunk (main already removed it: kept main), the registration tail (Blue layout, no trailing comma).
  Reviewed vs C (18168e629eab): thread_signal 3644, sig_pending 3765, sig_remove 3791, $sig_unblock 3897,
  executeThreadSignals 3944, PL_thread_raise 1907: matches apart from the DIVERGES lines in the code.
- 05178fd7f T10 TEST: final test_thr_t10 from gate/wip-thr-t18f, cost line 6.0 (T6/T7 rows were already `>=` on main).
- 9fc6cded4 DOC: this handoff after T10.
- 4d409de87 T11 UPSTREAM: 652e470ae (INFERENCE_SAFEPOINT_MASK + inference_safepoint after pendingSignal, before the choice
  points; counter tests at the call after setGenerationFrame (dc_inf) and at the CHP_JUMP retry (dj_inf)) + b0418bdfa's
  pl-thread.jl block comment + 1 manifest row. Main's other increment sites (the inline `$` foreign call ~l.1008, the
  b_throw_unwind/b_throw_resume box exits) carry no test, as on the chain. The DIVERGES comment's pointer now names this file.
- d843fcab5 T11 TEST: final test_thr_t11 from gate/wip-thr-t18f (c5c4c42ab, 56e85f093, 6d63417b1), cost line 6.0.
  56e85f093's src half (GLOBAL_LD, mutex_unlock_all, initialise_thread, QueueFreeHook{T}) is already on main.

## T11 note (cited by src/pl-wam.jl's inference_safepoint DIVERGES)
Another task raises ALERT_SIGNAL with a plain read-modify-write of `ld.alerted` (raiseGcSignal!); upstream's raiseSignal is a CAS
loop, so the owner's own `alerted &= ~..` can overwrite the bit. sig_pending keeps the pending bit, and inference_safepoint re-arms
ALERT_SIGNAL when a signal is pending, so a lost bit is back within 2^14 inferences. Making `alerted` an atomic field changes every
access site of it: a design call still open (dispatcher/user), not part of THR-B1.

## LEFT (in order)
6. Rows b1-b17 (spec table E2): a new file test/core_lang/test_thr_b1_swipl.jl (`TERM TYPES PER CHUNK: ALL`,
   `# allow-new-artifact:` line, cost line, testsets inside, swipl 10.1.20 answers from the spec; ids pinned by shape).
   b5 expects context(thread_join/2,'Cannot join self') (Julia passes "thread_join", 2: matches); b9's existence error
   comes from get_thread (record freed), context system:thread_join/2; b17 can only test the finished arm (RUNNING arm
   is blocked: no exit_requested / SIG_PLHALT, T10 handoff).
7. Mutant lists: tools/mutants/THR-T8..T11.py from the chain (git show wip/thr-t11 or gate/wip-thr-t18f) re-fitted
   (each `old` exactly once against this branch), plus b5/b6 message mutations and the safepoint constant (0x3fff -> 0x3ffe).
   TARGETS (D-0238): T6, T7, T8, T9, T10, T11, b1 test files, T1 file, and every VM test file that runs calls (safepoint).
8. DOC commit: this file finalised.

## Review findings so far (C at 18168e629eab)
- set_thread_completion: matches (Julia strips into `inner`; C overwrites `ex`: same for every EXCEPT_THREAD_EXIT ball).
- start_thread: `$thread_init/0` only when visible (DIVERGES, commented); printMessage failure is not followed by
  PL_clear_exception (C does): small gap, note for the gate.
- pl_thread_create: matches the C order; c_stack/affinity read not applied (DIVERGES R5 (a)); no thread handle blob.
- thread_join: extra "Cannot join the main thread" when `tid === nothing` (DIVERGES, commented; upstream waits).
- exitPrologThreads: C joins only when the CAS FAILS (`!CAS && pthread_join`): Julia copies that as is.

## Gate order (dispatcher's)
Risk for the first CI run: 940972adc also moved pins in test/core_lang/test_bootpred_swipl.jl, test_sys_swipl.jl and
test/db/test_boot_image_swipl.jl for the whole T1-T18 chain (with_mutex is T12's, missing_foreign 187 -> 155 counts all
pieces); only the pieces up to T11 are here, so those pins were NOT copied. If one of them moves (e.g. thread_signal/2 now a
meta predicate, four new foreign predicates), read the new value from that run and pin it, not the chain's number.
fmt (pl-incl.jl outer ctor line and the test files will reflow; recount mutant olds after fmt), check (incl. Pkg.test-way),
the T6-T11 + b1 files on all three term types, test/test_type_discipline.jl, `tools/pkgtest_way.sh` per changed test file
one at a time, push mutants/THR-B1 at the WIP SHA, branch-gate, term-scan grep, gate/thr-b1 + mutants/THR-B1 at one SHA.
JET on the VM function and AllocCheck on inference_safepoint; alloc bench (hot-path mask test) needs the dispatcher's go.

## Daemon-restart note
STRUCT CHANGE: PL_thread_info{T} (T8: 5 fields, T9: joining_by) and thread_state{T} (main_messages): the warm daemon
restarts by itself on the first run. No daemon was used or touched by this agent; lanes.conf untouched.
