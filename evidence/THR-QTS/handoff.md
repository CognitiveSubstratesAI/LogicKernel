# THR-QTS handoff (edit-only; nothing was run)

Branch wip/thr-qts off origin/main 6ef672048; commits ec28f4269 (src, manifest, architecture row) and the TEST commit after it.
Upstream: pl-thread.c and pl-index.c at the pin 18168e62 (read with `git show 18168e629eab:src/pl-thread.c`; the checkout in
~/dev-zone/swipl-devel is at another commit, line numbers differ). The thread line (wip/threads-j1, wip/thr-c1, wip/thr-sig1) was
only read, never rebased, merged or cherry-picked.

## Ported (src/pl-thread.jl, appended; src/pl-index.jl)
- The nine timespec helpers, each `# PORT: pl-thread.c <name>` with a DIVERGES naming the Float64 fold (a timespec is the Float64 of
  seconds; one comment block above them states it once): carry_timespec_nanos (identity), get_current_timespec (`WallTime()`),
  timespec_set_dbl, timespec_diff, timespec_add, timespec_sign, timespec_cmp, timespec_msecs (UInt32, `__WINDOWS__` branch upstream),
  timespec_add_double. Helper `_timespec_split` (ORIGINAL: the modf and the two C casts). Non-finite or huge input to set_dbl and
  add_double is kept as it is (the C cast is undefined there).
- `thread_message{T}` (the struct of pl-thread.c:4542), `create_thread_message(ld, msg)` (compileTermToHeap + getIndexOfTerm; never
  NULL), `free_thread_message!(msg)` (drops the record).
- `getIndexOfTerm(ld, t)` in src/pl-index.jl (pl-index.c:259; the key of a term reference over `_deref_loc` and `_index_key_loc`).
- Manifest rows (test/static_analysis_manifest.jl, all `must_not_allocate = false`), docs/architecture.md pl-thread row.
- Test: test/thread/test_queue_timeout_class_a_swipl.jl (`TERM TYPES PER CHUNK: ALL`), hand-written values (C helpers, swipl cannot
  be asked; the header says why).

## Already existing elsewhere (read, not taken)
wip/threads-j1 has no timespec struct: its code inlines `WallTime()` Float64 deadlines (src/pl-queue.jl:616, 759; src/pl-mutex.jl:296;
src/pl-thread.jl:2004), so the Float64 fold here matches it. j1 has `queue_message!` (pl-queue.jl:786), `wait_queue_message` (:827),
`thread_send_message` (:848), `destroy_message_queue!` (:265), the `message_queue{T}` struct (pl-incl.jl:2987) over ReentrantLock and
`Threads.Condition`, with the messages as `record{T}` in a Vector (no `thread_message` list). create_thread_message there is
`PL_record(ld, msgterm)`; this piece keeps upstream's struct and calls compileTermToHeap.

## Blocked on the thread core (written down, not invented)
- free_queue_symbol (pl-thread.c:5559): the value is a `message_queue*` and the body is `destroy_message_queue(q); PL_free(q)`; main has
  no `message_queue` struct, no `destroy_message_queue`, no queue table with a `free_symbol` hook (`queueTable`, a pl-table `Table`
  of the database).
- queue_message (4600): reads and writes `queue->{max_size,size,head,tail,sequence_next,waiting,waiting_var,wait_for_drain,destroyed,
  cond_var}`; needs `dispatch_cond_wait` / `cv_timedwait` (4841, 4896), the wait types `QUEUE_WAIT_DRAIN`, the `CV_*` and `MSG_WAIT_*`
  codes, `cv_signal`/`cv_broadcast` and `is_signalled_unblocked`.
- wait_queue_message (5349): needs queue_message, `PL_handle_signals` (thread-signal side) and the queue term for the existence error.
- The five J functions of the map's row 1 (cv_timedwait, dispatch_cond_wait, get_message_queue, get_message_queue_unlocked,
  release_message_queue) need the same core plus the queue table and `L_THREAD` use on the queue lookup.
Design question for the dispatcher: the message_queue struct and its waits are the design of the thread line (ReentrantLock +
Condition, a `Timer` for the timed wait); a faithful struct (head/tail linked list of `thread_message`) differs from j1's Vector. The
next piece needs a ruling on which one main takes.

## First-run risks
- `_timespec_split` returns a tuple and the manifest rows say `false` for allocation; AllocCheck may flag `get_current_timespec`
  (WallTime's Ref) and nothing else.
- `Int64 % UInt32` in timespec_msecs wraps as intended; `_deref_loc(ld, -(t+1))` as pl-fli.jl:233 does it.
- `thread_message{T}` is a new struct in pl-thread.jl (a changed struct restarts the warm daemon); `record{T}` is declared in pl-incl.jl.
- Test rows that depend on the record's `code`: f(x) vs f(y) differing codes, f(x) twice equal; a term type that stores atoms outside
  the code would fail the first (then compare `values`, do not change the port). getIndexOfTerm of an atom: nonzero for all three types
  (`isAtomW(w)` returns the word); a compound returns the functor word.
- docs/port_inventory.md generated rows (marker counts of pl-thread.jl, pl-index.jl) need `julia --project=. tools/port_check.jl
  --write-inventory`; not hand-edited.
- No mutants file written (`tools/mutants/` row and TARGETS are for the gate step: TARGETS must list this test and any file that reaches
  pl-thread.jl and pl-index.jl's getIndexOfTerm).

## First-run order
tools/warm.sh fmt; tools/warm.sh check; tools/warm.sh file test/thread/test_queue_timeout_class_a_swipl.jl on the three term types
(LOGICKERNEL_TERM=reference|alt|alt_interned); test/test_type_discipline.jl; JET via test/test_static_analysis.jl (the manifest);
port_check --write-inventory; tools/pkgtest_way.sh test/thread/test_queue_timeout_class_a_swipl.jl.
