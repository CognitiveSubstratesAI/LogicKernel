# KILL4 handoff (wip/kill4-s04e, base 75d8d7e38; sources read at the battery tip 5c510e521)

Edit-only: list files tools/mutants/<LIST>.py. No Julia run. Every `old` counted with `python3 -I` against
`git show 5c510e521:<file>` (count must be 1; `new` differs from `old`). tools/mutants and src are identical between
75d8d7e38 and 5c510e521 (the diff between them is evidence/ and test/ only).

## Repaired rows (sha, old count before -> after, intent)

- eb242f0a1 THRA23 A23-M50: 0 -> 1. discard_thread: the join `wait(info.task::Task)` becomes `nothing` (fmt had added `::Task`).
- eb242f0a1 THRA24 A24-M31, M33, M34: 0 -> 1 each. PL_create_engine / PL_destroy_engine: the re-attach line is `_set_engine(current)` now
  (was `PL_set_engine`); M31 and M34 drop it, M33 drops the destroy (`rc = true`). Intent kept.
- eb242f0a1 THRA24 A24-M41: 0 -> 1. destroy_interactor!: the `PL_destroy_engine(info.thread_data::Union{Nothing, PL_local_data{T}})` line is dropped
  (the source now carries the `::Union` annotation).
- 25f3830a5 QLFB7-A3: 0 -> 1. putAtom ignores the identifier map: the source reads `idm = state.idMap` first; the whole block is dropped.
- 25f3830a5 QLFB7-F1: 0 -> 1. saveXRFunctor never refers back: `savedXRConstant(...) && return nothing` becomes `false && ...`; the next line is `idm = state.idMap`.
- 1dadb4075 S02ENG ENG-M17: 0 -> 1. create: the creator's engine is not made current again: `_set_engine(me)` line (was PL_set_engine) becomes `nothing`.
- 1dadb4075 S02ENG ENG-M72..M77 (NO VERDICT): old count was 1 already (the text matched); the rows did not load or run.
  Reading: src/pl-ext.jl `_va_leaf` calls every `_FOREIGN_VA` entry with the (ld, t0, ac, ctx) convention; `registerBuiltins!`
  (pl-ext.jl) with the VARARGS bit missing gets the supervisor `I_FCALLDET<arity>` (src/pl-supervisor.jl createForeignSupervisor!), which
  calls `_fcall_det(i, ...)` over `_FOREIGN_DET` (= `foreigns`, a different, shorter table) with the entry's index in `_FOREIGN_VA`:
  a switch of dispatch table, not a flag mutation (and `@assert 1 <= i <= length(_FOREIGN_DET)`). M72 (engine_post/3 as arity 2)
  registers engine_post/2 twice and trips `@assert def.flags == defflags "... is not a new procedure"` in registerBuiltins! at every setup.
  New rows: each entry registered with arity + 1 (engine_post/3 -> 4, engine_fetch/1 -> 2, engine_next/2 -> 3, engine_destroy/1 -> 2,
  is_engine/1 -> 2, $engine_create/3 -> 4): a fresh procedure, the module loads, test r01 (`count(==(want), names) == 1`) and the
  behaviour testsets miss the original entry. Reason also in the header of tools/mutants/S02ENG.py. Not verified by a run:
  the first load of these six is the next battery's job; if one still gives NO VERDICT, the cause is a name clash with a boot-file predicate
  of that name/arity (none seen by reading the entry names).
- e9771059f MUTEX1 release-text-prefix, -gc, -owner-self, -owner-serial, -newline, -decimal-ptr: 0 -> 1 each. The warning text of
  release_mutexref is a `string(a, b, c)` call now (the rows were written for `*`). RL_TEXT is the three-line argument list;
  prefix/gc/newline keep their replacements; owner-self swaps `m.owner` for `PL_thread_self(ld)`, owner-serial for `serial`,
  decimal-ptr hands `serial` to string in place of `_mutexref_ptr(serial)`.

## TIMEOUT rows (read only, nothing edited). Common finding: each mutant removes the one thing that ends a loop, in the test's own
## path, so a smaller TARGETS set does not help (the same test file reaches it) and a longer per-mutant limit cannot give a verdict.
## The right record is the row field `expect` with the value the header of tools/mutate_drive.py names for a mutant that must time out
## (the verdict is then a catch, in that tool's words), plus the one-line argument below.

- TR1-M42 (THR-REST1, thread_wait_signal: `ld.gc.sig_pending &= ~mask` -> `|= 0`): the outer `while ld.gc.sig_pending != 0` (src/pl-thread.jl,
  thread_wait_signal) never sees the bit cleared. For SIG_THREAD_SIGNAL it dispatches `_dispatch_gc_signal` -> `executeThreadSignals`
  (src/pl-setup.jl:239; it drains the signal queue, it does not clear the pending bit; handleSignals does), no exception, so the loop
  runs again on an empty queue for ever. Reached by r09a/r09b of test_thr_rest1_class_a_swipl.jl (thread_signal(W, true) while W sits in
  `$thread_sigwait/1`; the test then waits on `_ended(info)`). The row's own kill (`!pendingGcSignal` of the Prolog-signal case, line 531)
  comes after it in the file and is never reached. Record: `expect` = the time-out value, argument as above.
- A7-M32 (THR-A7, prolog_choice_attribute: `ch = ld.choices[ch].parent` -> `ch = ch` in the `do ... while` that skips debug choice points,
  src/pl-trace.jl:708): `(ch != 0 && type == CHP_DEBUG) || break` never leaves while `ch` is a CHP_DEBUG choice point. The test's
  parent loop (test_thr_a7_class_a_swipl.jl:353-359) holds the pair `(h.dbg, h.clause)`, a CHP_DEBUG choice: the call spins for ever.
  The earlier pair `(h.clause, h.top)` already fails (the answer is the choice itself) but the file does not end. Record: `expect` time-out
  value with that argument. Option if a plain kill is wanted: a second row whose `new` also breaks out (the first pair then kills it).
- A19-M41 (THR-A19, get_cpuset: `!is_acyclic_cells(...)` -> `is_acyclic_cells(...)`) and A19-M45 (`n += 1` -> `n += 0`): in
  get_cpuset (src/pl-thread.jl) the test `n - 1 == 100 && !is_acyclic_cells(...)` is the ONLY exit for a cyclic affinity list (the
  `while PL_get_list_ex` loop walks the cycle). M41: the condition is false for a cyclic list, so the walk never ends. M45: `n - 1` is -1,
  the condition is never true. The loop body adds only to a BitSet of CPU numbers (no memory growth), so it is a pure spin. Reached by
  the cyclic-list case of r05 in test_thr_a19_swipl.jl. Record: `expect` time-out value for both (an exit of the walk is exactly what
  the original guard is for, so the time-out IS the kill); not EQUIVALENT.
- A18-M54 (THR-A18, pl_gc_wait1_va: `(req & the stop-request bit of ts.gc_requests) != 0` -> `== 0`): with the stop request set, the first `if` is skipped, the
  AGC and CGC tests fail, the `else continue` re-reads `ts.gc_requests` (still the stop bit, never cleared by this function) and
  spins: a busy loop with lock/unlock, no `wait`, because `req != 0`. With `req == 0` (after a wake) the mutant returns the stop atom
  at once instead. r07 of test_thr_a18_swipl.jl raises the stop request and calls `$gc_wait`. Record: `expect` time-out value.
  Smaller TARGETS do not remove it: the nine files other than test_thr_a18_swipl.jl never raise the request, they only add run time.

## LB4B2-E6 (baseline-red row; NO VERDICT, run 50608384170 cancelled)
Row: src/pl-error.jl printMessage, `PL_Q_PASS_EXCEPTION` -> `PL_Q_CATCH_EXCEPTION`; its own id says "SURVIVOR CANDIDATE" and its `targets`
are the list's 146 files (the same set as E1..E5, which did get verdicts). Reading, not log (the baseline log does not exist: the job was
cancelled): (1) a killed mutant stops at its first failing target, but a SURVIVING one must run all 146 files, and the E6 job's limit is
timeout-minutes 45 (.github/workflows/mutation.yml:174, 100 only for TB5-E8/E9); the boot-template build makes each file cost seconds, so 146
files exceed 45 min; (2) the Baseline job runs the union of targets (153 files) in one job under timeout-minutes 100 (line 99), which a cold
run of 153 files can also pass. Either gives "Baseline cancelled" and a verdict without a file. Only the effect of E6 is a message_hook that raises
(the kill row named in the id is test_exceptions_swipl.jl). Right record: narrow E6's `targets` to the files that run a raising hook or a
print_message/2 error path (test/foreign/test_exceptions_swipl.jl, test/db/test_boot_messages_swipl.jl, test/compile/test_compiler_warnings_swipl.jl,
test/files/test_load_swipl.jl: D-0238 wants EVERY file exercising the mutated code, so the dispatcher confirms by `git grep -lw message_hook test/`
before narrowing), and if it then survives declare it with the reason; or give the row its own matrix job limit as TB5-E8 has. The list's
global TARGETS (153) should be split too, or the Baseline job gets timeout-minutes 100 headroom checked against the measured run time of the
other LB4B2 shards. I did not edit LB4B2.py.

## Not touched / notes
- THRA23 survivor A23-M23, QLFB7-X2 (reach unknown): out of scope here.
- Daemon: this lane used none (edit-only).
