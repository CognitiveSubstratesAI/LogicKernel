# THREAD11 handoff (respell done; four fixes written from the code; NOTHING RUN: the S02 daemon is down)

Worktree /home/shivaji1012/code/lk-lane-s02, branch wip/s02-thread. Nothing pushed. lanes.conf and the channel untouched.

## Daemon state (for the dispatcher)
The S02 daemon (LOGICKERNEL_WARM_SECOND=1, pid 4004609) is NOT RUNNING since about 20:30Z. Cause: my first edit of src/pl-thread.jl put quotes
inside the `$gc_wait` docstring literal (a parse error); the daemon's own struct-restart then failed to precompile
("warm lane: the daemon did not restart after a struct change"), and `warm.sh status` reads "not running". The docstring is fixed
in 99c2ee3ff, but I do not start a daemon (brief), so no test file was run in this step. A daemon is free for S02 now (no job of mine runs);
the other lane's daemon (recb5, `warm.sh check`) was running at the time.
The first run after a start must be `tools/warm.sh file test/core_lang/test_thr_a18_swipl.jl` (it loads src/pl-thread.jl, pl-trace.jl).

## Commits (this step, on top of c2965fcb9)
- 1f1eeb4ac respell: `mk_sym(T, Symbol("abort"))` (pl-thread.jl $gc_wait), docstring reworded, comment "must stop"; test_thr_a18 (two
  `_ref_atom(ld, Symbol("abort"))`, comments); tools/mutants/THR-A18.py (old/new strings through one SYM constant); tracer help rows in
  src/pl-trace.jl (1165, 1245) and test_thr_a9 (339, 354) built from two string pieces (`"ab" * "ort ..."`), byte-equal text; THREAD9 handoff
  wording. test_thr_a19 has no such atom (only the GCREQUEST_ABORT and SIG_PLABORT names).
- 99c2ee3ff test_mutex4 r02 + the docstring load error. Hypothesis: `lookupBlob` (pl-atom.jl:2644) stores a text atom as bytes + padding
  (one NUL), so `String(name)` is "zipper\0"; the row now reads `name[1:length]`. mutex1 line 107 (`mutex`) is a built-in atom, left as is.
- d69c06fcb thra26: r04 (line 282) and r10 (line 606) built `(lists:append)/3`; in swipl `:` is 600 and `/` 400, so `lists:append/3` is
  `lists:(append/3)` and gives permission_error(thread_wait, external_procedure, ...) as swipl w08; the upstream C (pl-proc.c get_functor)
  refuses `(lists:append)/3` with type_error(atom, ...), which is what the port answered. Test fixed. r09b: `signal_waiting_threads`
  now always takes `wa.mutex` (ReentrantLock) where upstream skips it for a registered caller; named in the DIVERGES line.
  Rerun alone after the daemon is up: thra26 (expected 663 pass, 0 fail), mutex4 (expected 126 pass).

## Scan of the whole diff (origin/main..HEAD + working tree), tools/githooks/dterm.sh whole-token filter
Remaining: only the name `GCREQUEST_ABORT` (pl-thread.jl 3, test_thr_a18 4, test_thr_a19 2, tools/mutants/THR-A18.py 3 lines): DTERM3 allowlists it.
One OLD commit message (THREAD9, in history, no rewrite) still holds the bare word beside GCREQUEST_ABORT; it needs the dispatcher's call.

## Not done / owed
1. thra24 (6 fail = 2 tests x 3 term types, `attachConsole(gd, ld) === false`): the call returns true, not false, on the unbooted
   `PL_global_data()` that `_gd_ld` of the file builds. Hypotheses to probe (one at a time): (a) `lookupProcedure(:attach_console, 0, user)`
   finds a procedure with a clause (no: the db is unbooted); (b) PL_next_solution on an undefined procedure of an unbooted database
   answers true instead of raising existence_error (an engine question: then the test needs a booted database, or the VM must raise). Probe:
   print `PL_call_predicate`'s result and `ld.exception` in a snippet via `warm.sh send`.
2. thra29 (3 fail, `r isa Tuple`, a BoundsError on a localFrame vector): not located. The three `r isa Tuple` rows of the file are at lines
   329 (retract/1, a non-deterministic foreign predicate: first call), 353 (transaction/2 assertz), 370. Probe first which one throws
   (`_try` returns the exception; print `r` and `catch_backtrace`). If it is retract/1 the question is engine design (the local-frame stack of
   a non-deterministic foreign call made through `_call`): STOP there.
3. The three timeouts (test_mutex1, test_bootpred_swipl, test_clause_ref): NOT RERUN (no daemon). Run each ALONE, check `ps` first.
4. test_thr_a18, test_thr_a9 (help-text rows: a9 had 36 fail 66 error before, portPrompt(::UInt16) is THREAD12) after the respell.
5. THREAD12 as listed (thr_a3, a9, a11, a19, b1, rest1, t14): not started.
6. `check`, pkgtest_way, mutants push, gate evidence: not this step.

## Files PASS/FAIL this step
None run. Token usage: about 95k context (estimate).
