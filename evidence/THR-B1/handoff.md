# THR-B1 handoff (pl-thread.c create/join/detach/signals + safepoint, T8-T11 replayed onto main 6852d28f6)

Edit-only, nothing run, nothing pushed. Agent 1 stopped at the 150k context cap (forced hand-back) in the middle of piece T9 TEST.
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

## UNCOMMITTED STATE IN THE WORKTREE (next agent: start here)
Piece T9 TEST was being applied when the cap hit:
- staged: test/core_lang/test_thr_t8_class_a_swipl.jl (c2d7cc993's `>= 15` row), test/pkgtest_costs.tsv (T9 line 6.0).
- UNMERGED: test/core_lang/test_thr_t9_class_a_swipl.jl (fbfd75bea applied over c2d7cc993 with a format conflict).
Resolution decided: take the FINAL versions of the four test files from gate/wip-thr-t18f (verified: the only later
commits touching them are fixes 0726e2c05, c5c4c42ab, 56e85f093, fbfd75bea, 4b754be25 and the Blue pass 6d63417b1; no T12+
content). So: `git checkout gate/wip-thr-t18f -- test/core_lang/test_thr_t8_class_a_swipl.jl test/core_lang/test_thr_t9_class_a_swipl.jl`,
`git add`, commit T9 TEST (also: delete this file from the index first if the hook refuses, then re-add with the DOC commit).

## LEFT (in order)
1. T9 TEST commit (above).
2. T10 UPSTREAM: patch `git diff e0e4e3d75^ e0e4e3d75` (src/pl-thread.jl, src/pl-setup.jl) + manifest rows of b5ab8a8ee
   (16 lines) with `git apply -3`; fold 940972adc: freeThreadSignals `goal = sg.goal` local (JET) and
   `("thread_signal", 2, "+0")` in the meta list of src/pl-ext.jl. Expect a conflict at the PL_predicates_from_thread tail
   (keep main's Blue layout, no trailing comma). Review vs C: thread_signal 3644, sig_pending 3765, sig_remove 3791,
   $sig_unblock 3897, executeThreadSignals 3944, PL_thread_raise 1907. Docstrings: escape every `$` (`$sig_unblock`).
3. T10 TEST: final test_thr_t10 from gate/wip-thr-t18f + b5ab8a8ee's T6/T7 count rows (`>=`) + cost line 6.0.
4. T11 UPSTREAM: 652e470ae (src/pl-wam.jl: INFERENCE_SAFEPOINT_MASK, inference_safepoint, counter tests at
   depart_or_retry_continue and the CHP_JUMP retry) + b0418bdfa's 4-line src/pl-thread.jl comment + its 2 manifest lines.
   pl-wam.jl moved a lot on main (+745 lines since the chain base): re-find the sites by the `dc_inf`/`dj_inf` context.
5. T11 TEST: final test_thr_t11 from gate/wip-thr-t18f, cost line.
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
fmt (pl-incl.jl outer ctor line and the test files will reflow; recount mutant olds after fmt), check (incl. Pkg.test-way),
the T6-T11 + b1 files on all three term types, test/test_type_discipline.jl, `tools/pkgtest_way.sh` per changed test file
one at a time, push mutants/THR-B1 at the WIP SHA, branch-gate, term-scan grep, gate/thr-b1 + mutants/THR-B1 at one SHA.
JET on the VM function and AllocCheck on inference_safepoint; alloc bench (hot-path mask test) needs the dispatcher's go.

## Daemon-restart note
STRUCT CHANGE: PL_thread_info{T} (T8: 5 fields, T9: joining_by) and thread_state{T} (main_messages): the warm daemon
restarts by itself on the first run. No daemon was used or touched by this agent; lanes.conf untouched.
