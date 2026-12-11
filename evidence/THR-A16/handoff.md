# THR-A16: test file, mutants and cost row of THR-A15 (edit-only, nothing run)

Worktree ~/code/lk-lane-thra3, branch wip/thra3. No Julia, no push, no daemon, lanes.conf untouched.
Commits over af01f606e: b973deb2f (TEST: test file), d478e4532 (ADDED: mutants, cost row, wording fix in the A15 handoff),
then this handoff (DOC:).

## What was written
- test/core_lang/test_thr_a15_swipl.jl: nine testsets r01-r09 (record members; ThError and round_pages; ldata_in_use;
  forThreadLocalDataUnsuspended with the caller, RESERVED, in_exit_hooks, EXITED and freed records; predicate references and
  def_ref; _record_size and sizeof_message_queue (19, 88); write_message_queue_ref (0x1, 0x2, 0xc); release_message_queue_ref!
  (live, destroyed, twice, named atom); save_message_queue (silent with report_error off; "ERROR: ..." text on user_error in the
  boot session, queue 11 = 0xb) and load_message_queue). Header via lk_term_type, ALL term types.
  Swipl was queried for the shape of a queue blob's text (`<message_queue>(0x...)`, 10.1.20); the numbers are the port's queue
  numbers, hand-written. Stream text read through `s.bufp` (checked: put_byte writes mem[bufp] then bufp += 1, bufp starts at 1).
- tools/mutants/THR-A15.py: 47 rows, each `old` counted exactly once (python3 -I), TARGETS = new test + t2, t3, t4, t7, a3, a7.
- test/pkgtest_costs.tsv: row `core_lang/test_thr_a15_swipl.jl 2.0` (Edit tool, sorted position).

## Static re-read of df6cf0fbc (no slip found)
- where-binding: no one-line `f(...)::R where {T} = ...` in the new code (def_ref and the others are multi-line `function`).
- 13-argument outer constructor vs the default 19-argument one: different arities, no clash; the 13-arg one calls the 19-arg inner.
  Only two construction sites (initPrologThreads!, alloc_thread) exist, both with 13 arguments.
- Callees: PL_thread_self(ld) (pl-thread.jl:306), _thread_ld(ld, info), _query_gd, PL_warningX(gd, ld, String),
  PL_new_atom_nchars(ld, Int, AbstractVector{UInt8}), Sfputs(String, IOSTREAM) (pl-stream.jl:1213), deleteHTable(ht, key),
  definition_ref{T}, ld.predicate_references::Vector{definition_ref{T}}: all agree in arity and types.
- Code lines over 92 columns are only trailing-comment lines (as elsewhere in the file); fmt decides.
- Upstream release_message_queue_ref text re-read at 18168e62:5491-5510: the port matches (destroy, `!q->destroyed` delete, free).

## For the gate agent
- fmt may rewrap the test (long testset titles are string literals, left alone) and the mutant olds are plain text over src: if
  fmt rewraps a src line a mutant uses, re-fit that `old` (count check script: str.count of every old in its file).
- Risk spots of the unrun test: r05 builds definitions through `LK.lookupProcedure(sym, 0, LK.MODULE_user(gd))` and
  `pushPredicateAccessObj!(ld, gd, def)` on a bare `PL_global_data` (as index_testlib.jl does); r09 sets `report_error`, a
  bootsession and an IOBuffer on user_error of a bare engine (as test_autoload_trap.jl does on a booted one) and sleeps 0.2 s in
  `warning`; r04 sets `ld2.GD = gd` on thread 2's local data. A failure there is a test setup slip, not a port bug, until shown.
- pubscan 08e7f43a3..HEAD flags one term-scan line: commit af01f606e's handoff quoted the scan words. The tip (d478e4532) has
  the line reworded and the scan over af01f606e..HEAD is clean (0 hits). Squash/fold the two when the branch is landed, or accept.

## Dedup note (for the dispatcher)
The A15 handoff's list of functions already on the replay refs (thread_join, pthread_join_interruptible, thread_detach,
PL_thread_raise, thread_signal and the signal helpers, start_thread, pl_thread_create, make_thread_options, the local-definition
functions, engine_*, interactor_*, thread_wait*, gc_*, the thread property and statistics predicates, thread_blob and the handle
functions) is for the dispatcher to merge. Nothing of it is recoded here. Still on no ref (later pieces): write/release/save/load
thread handle, free_local_data and friends, resizeThreadMax, free_prolog_thread, reinit_threads_after_fork, cleanupThreads, the
atom-GC marks, the `access`-block statistics, msg_statistics, the mutex wrappers, affinity and C-stack helpers (full list in the
A15 handoff).

## Daemon state
No daemon used; lanes.conf not touched (dispatcher only).
