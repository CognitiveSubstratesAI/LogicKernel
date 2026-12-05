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

## Piece 2 (THR-QMQ, audit ruling D-1268 (1)): the queue as upstream has it
Commits cd31c691f (src, manifest, architecture row) and 23324e482 (test). Upstream's linked list (head/tail of `thread_message`), NOT j1's
Vector of records; j1 (src/pl-queue.jl, src/pl-incl.jl:2987) was read, nothing taken from it. All in src/pl-thread.jl, appended.
Ported, each `# PORT: pl-thread.c <name>` (`as <julia name>` where it differs):
- `message_queue{T}` (pl-thread.h:187): head, tail, sequence_next, id (`Union{Nothing,T}`), size, max_size, waiting, waiting_var,
  wait_for_drain, anonymous/initialized/destroyed/type, mutex (ReentrantLock), cond_var, drain_var (`nothing` unless max_size != 0),
  gc_mutex. Zero-state constructor `message_queue{T}()` (ORIGINAL) then `init_message_queue!(q, max_size)`.
- constants QTYPE_THREAD/QTYPE_QUEUE, QUEUE_WAIT_READ/DRAIN (Int, not an @enum), MSG_WAIT_INTR/TIMEOUT/DESTROYED, CV_READY/MAYBE/
  TIMEDOUT/INTR, RETRY_BLOCK (Float64 sentinel -1.0).
- `queue_message!`, `wait_queue_message`, `get_message!` (needed: the mid-queue unlink; the scan, the key skip, the `seen` sequence
  check, unify + foreignWakeup, unlink under gc_mutex, drain signal), `destroy_message_queue!`, `free_queue_symbol`.
- `cv_timedwait` (POSIX branch, a Timer + `wait(cond)`; the `fired` flag counts a Timer wake as timed out), `dispatch_cond_wait`,
  `cv_signal`, `cv_broadcast`, `cv_destroy` (no-op). One DIVERGES block states the synchronisation fold (lock/condition/timespec as
  Float64 / `Union{Nothing,Float64}` deadlines / Int results); each function's marker names it.
- Manifest rows (test/static_analysis_manifest.jl, `must_not_allocate = false`), docs/architecture.md pl-thread row.
- Test: test/thread/test_message_queue_class_a_swipl.jl (`TERM TYPES PER CHUNK: ALL`, single-threaded; swipl cannot be asked for
  internals, said in the header). Also fixed the older test's helper: `_qt_engine` returned the first term reference, the file indexes
  `t + i`; it returns `t - 1` now (a term reference r is the slot r + 1).
Left for the next piece (outside the brief): `destroy_thread_message_queue`, `peek_message`, `sizeof_message_queue`, `thread_send_message`, the
thread_get_message predicates, `process_deadline_options` (j1 has a Float64 form), `unify_queue`, `unlocked_message_queue_create`.

## Blocked on the thread core (stubs named in src/pl-thread.jl; nothing invented beyond them)
- `is_signalled_unblocked(ld)` is THR-T1's (src/pl-inline.jl, `is_signalled(ld) && ld.critical == 0`), no stub here. Used by cv_timedwait, queue_message!, get_message!.
- `_set_thread_alert!(ld, queue, wait)` and `_clear_thread_alert!(ld)`: no-ops standing for `LD->thread.alert.obj.queue/type`
  (alert_channel is not in PL_local_data on main), so `alertThread` could not find a waiting thread.
- The queue table (`queueTable`, a pl-table with a `free_symbol` hook, `queueTable_mutex`): `free_queue_symbol` exists, nothing registers
  it. `get_message_queue`, `get_message_queue_unlocked`, `release_message_queue`, `unlocked_message_queue_create`, `unify_queue` need
  the table and the `L_THREAD`-held lookup.
- `PL_handle_signals` exists (a signal-side stand-in); with no signal source a wait never returns `CV_INTR` here.
- A wait that needs a second thread (a notifier on another OS thread, `alertThread` interrupting a wait) is the thread core's test.

## First-run risks (piece 2)
- `Threads.Condition` over a `ReentrantLock`: `notify` and `wait` need the lock held by the calling task; every call site holds
  `queue.mutex`. The test takes it with `lock(q.mutex) do ... end`.
- `cv_timedwait`'s closure over `cond`, `fired` and the Timer allocates; the manifest row says `false`. JET may flag the
  `Union{Nothing,Float64}` arguments or `queue.drain_var::Threads.Condition`; the type assertion is the upstream invariant (drain_var is
  made when max_size != 0 and `wait_for_drain` / the drain branch only run then).
- `get_message!` assumes `PL_open_foreign_frame` returns the id the other `PL_*_foreign_frame` calls take (pl-wam.jl:551-580) and that
  `PL_recorded` fills a fresh `PL_new_term_ref`. `ld.exception_term` is an Int (0: none).
- `PL_error(ld, ERR_EXISTENCE, mk_sym(T, :message_queue), qterm)` in `wait_queue_message`: tested with `ld2.exception_term != 0` only.
- Test timings: three rows wait real time (0.05 s deadline, 0.01 s retry slices, a 0.05 s notifier task). The deadline row asserts
  `time() - t0 >= 0.04` (the timespec fold is Float64 of the wall clock; a clock step could break it).
- `message_queue{T}()` is an external constructor with `where`; `id::Union{Nothing,T}`.
- Test: the term-ref indexes (`_mq_ref`: `PL_new_term_ref` then slot `r + 1`) and `LK._PL_get_arg(ld, 1, r, x)` are read from the source,
  never run. If `_mq_engine`'s frame is not enough room for ~30 refs, the first row fails at `PL_new_term_ref`.

## First-run risks (piece 1)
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
tools/warm.sh fmt; tools/warm.sh check; tools/warm.sh file test/thread/test_queue_timeout_class_a_swipl.jl AND test/thread/test_message_queue_class_a_swipl.jl, each on the three
term types (LOGICKERNEL_TERM=reference|alt|alt_interned); test/test_type_discipline.jl; JET via test/test_static_analysis.jl (the manifest);
port_check --write-inventory; tools/pkgtest_way.sh on each of the two thread test files, one at a time.
Mutants (gate step): TARGETS list both thread test files and every file that reaches the queue code (pl-thread.jl, pl-index.jl getIndexOfTerm).
