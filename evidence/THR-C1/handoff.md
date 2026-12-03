# THR-C1 handoff

## THR-C1f (2026-12-02, Sonnet, edit-only, no Julia run) — READ THIS FIRST
DONE: steps 6, 7, 8 of THR-C1e's LEFT list (4 commits on wip/thr-c1; `git log -5`).
- tools/mutants/QUEUES.py: 248 rows (was 226). 69 stale `old` strings RE-FITTED in place (chunks dddfa907: rows 10-164, 0a811124: rows 167-220); DELETED 184, 185, 210, 211
  (the `d == 1` const/tern rows of send/3 and get/3: that argument no longer exists; the header says so); Q172 re-fitted (`&&` -> `||` of queue_message!'s max_size test) instead of deleted.
  send/3 rows 177-183 and get/3 rows 203-209 now: option offset +3, `!ok`, `ok &&`, `deadline` -> `Inf`, `retry` -> `0.0`, message offset +2, tern. 26 NEW rows QUEUES-W1..W26
  (cond wait loop: final, timedout, deadline-past shortcut, the two conditions; the notifies; waiter counts; sequence-id rescan; destroyed re-checks; woken-waiter errors; deadline arithmetic; message_queue_set/destroy wakes; waiting(0)).
  TARGETS: every src/pl-queue.jl row = test_queues_swipl.jl + test_thread_create.jl (T); the union adds nothing else. Header: deleted rows, SURVIVE BY DESIGN
  (broadcast-vs-signal, `api_timeout = deadline`, retry constants 0.25 and 60.0, the CV_INTR return before SIG1), BLOCKS-FOREVER ROWS.
  16 rows declare `expect="hang", site="cv_timedwait"` (163, 167, 168, 170, 172, 180, 196, 199, 206, W1, W2, W3, W4, W13, W14, W17): a mutant that never times out, or a send to an
  unbounded queue that waits for a drain, blocks forever instead of failing a row. If the stack dump at the cut does not show `cv_timedwait` the verdict is the blocking TIMEOUT: the dispatcher decides
  (the site string is a guess from reading; the wait frame is in cv_timedwait's `wait(cond)`). Verdicts: NOT RUN. Checked: python3 -I count script (every `old` once), `python3 -I tools/test_mutate_ci.py` OK.
- docs/architecture.md QUEUES: TIMED-WAIT, BLOCKING-REFUSED, WAITING-ZERO are closed (real behaviour); named and open: ENUM-ORDER, TIMER-BROADCAST, DESTROYED-FRAME, WAKE-LATER (signal/exit/cancel wake: THR-SIG1, THR-C2). Status line updated; the 248.
  docs/r2_owners.tsv has no queue refusal rows any more (the diff against fafe85ad shows the two deleted).
- Scans: `git diff --check` clean; pubscan fafe85ad..HEAD (before this commit): private ids 0, wording 0, 3 scan-term lines, none of them mine: THC1.py (tolerated), one identifier in src/pl-thread.jl (tolerated),
  one prose line of this file in bdc59651 (reworded in the working file; the history keeps it).
  No one-line `)::T where {..} =` method and no forward type reference in src/pl-global.jl, pl-incl.jl, pl-queue.jl, pl-thread.jl (struct field types, the two const tables: every name defined above its use).
FINDINGS by reading (nothing run):
 (a) qr10 sends to an engine by ALIAS (`thread_send_message(qr10e, x)`): get_message_queue (src/pl-queue.jl:165-215) takes the atom branch: `symbol_thread_handle` is nil for a plain atom (blobs only), so `id = name`;
     no queue of that name; `gd.thread.thread_table[alias]` (aliasThread! stores it, called by engine_create/4 at src/pl-thread.jl:719) gives the serial, `handles[serial].engine_id` the tid;
     `_thread_slot_valid` holds (the engine's info is made with status PL_THREAD_RUNNING, src/pl-thread.jl:552); `_thread_queue(gd, tid)` is the engine's queue. The reader `thread_get_message(E, x)` with the engine BLOB goes the other
     branch (`symbol_thread_handle` -> `th.info !== nothing` -> `tid = th.engine_id`): same tid, same queue. So an engine alias resolves; both sides reach the same queue IF `engine_id` is `info.pl_tid` (create_thread_handle sets it from the info: read, not run).
 (b) qw07/qw09 contexts: `thread_get_message` (destroyed) and `wait_queue_message` (destroyed) call `PL_error(ld, ERR_EXISTENCE, mk_sym(T, :message_queue), queue/qterm)` with no pred string: `_PL_error_open` takes
     `caller = ld.frames[ld.environment_frame].predicate` (src/pl-error.jl:80) and `_PL_error_close!` builds `Name/Arity` of that definition (the caller branch, line 109): the context is the running foreign predicate,
     `thread_get_message/3` or `thread_send_message/3` (system hidden, as upstream's GP_HIDESYSTEM does) = swipl's answer, PROVIDED the waiter's environment_frame is its foreign call frame when the wait ends (the wait opens and discards
     its own foreign frame but does not touch environment_frame; qe18's pinned `context(message_queue_create/1, _)` shows the mechanism works for a foreign predicate). The error object is the queue term as given (alias atom or blob), as swipl's.
 (c) pl_sleep yields: `sleep/1` (src/pl-sys.jl:84) calls `Pause` -> Julia `sleep(t)` (src/os/pl-os.jl:133, a Timer on the scheduler), `sleep(0)` calls `yield()`; the main task's `wait(cond)` in cv_timedwait also yields. So a Timer and the other tasks run
     while the main task sleeps or waits. No code change.
LEFT: THR-C2 (exit/cancel wake a waiter), SIG1, TL1 (reload_generation move, bench), FLIP, the Julia gate (warm.sh fmt+check, test files on three term types, test/test_type_discipline.jl, tools/pkgtest_way.sh one file at a time, mutants/THR-C1 push at the WIP SHA once TARGETS exist, the pubscan, gate/ push).

## THR-C1e (2026-12-02, Sonnet, edit-only; forced hand-back at the 150k cap) — READ THIS FIRST
DONE: step 5 (tests). Commits 32b992de (qr01-qr12, qw01-qw04, ns1 timeout(0.1), tc01 comment), a62ca131 (qw05-qw07), and a commit with
qw08/qw09 (21 wait rows in all; check `git log -3`: if that commit is missing the test file is staged, commit it).
DESIGN CHANGE vs qr_oracle.pl: `thread_create/3` is NOT a Prolog predicate before THR-FLIP (PL_predicates_from_thread_create is outside
_PRED_TABLES), so the rows cannot call after/3. The kernel test creates the releaser/waiter threads UP FRONT from Julia (`_tq_spawn`:
pl_thread_create, alias(Name)+detached(true), goal = the atom Name; `_tq_kernel(...; threads=...)` sets ld.GD). Each thread blocks on `go`
in its own queue; the row sends `go`, takes T0, waits; `w_end` checks >= 0.25 s and `done(Id,_)` in main's queue (timeout 5). Queues are
NAMED (alias). qw05-qw09 use signals(30) (retry slice 30 s) + `prompt` (< 5 s): only a notify can wake them (kills dropped/misdirected
notify mutants). The program (`_TQ_WAIT_PROGRAM` in test/core_lang/test_queues_swipl.jl) was run in swipl 10.1.20 with the threads made by
thread_create/3: all 21 answers = the expected lines (scratchpad driver: .../scratchpad/c1e/prog.pl + run_swi.pl; if the scratchpad is gone,
rebuild: `main` creates the 19 threads rel_*/wt_* with alias(G), detached(true), then prints each t_<id>). Never run on the kernel.
RISKS by reading: the kernel's `thread_get_message(main,..)` from the main Julia task blocks in `wait(cond)`: needs the Timer/other tasks to run
(sleep in pl_sleep must yield); qr10 sends to the engine by ALIAS (engine_create/4 alias(qr10e)): assumes get_message_queue resolves an engine alias
(qe17/qe18 only register one); the context of qw07/qw09 errors (thread_get_message/3, thread_send_message/3) is what swipl gives, the kernel's
wait_queue_message / thread_get_message use PL_error with the pred's own context: check.
LEFT: (6) tools/mutants/QUEUES.py re-fit: 69 of 226 `old` strings no longer occur exactly once (python3 -I count script: load the file with exec, count
each `old` in its `file`). Plan worked out, NOT applied:
 - refit in place (new `old`): Q10 `unlocked_message_queue_create(ld, PL__t0, 0) !== nothing`; Q11 `return rval ? FTRUE : FFALSE`; Q18 `ERR_TYPE,
   mk_sym(T, :variable), A1) ? FTRUE : FFALSE`; Q19/20 `return q === nothing ? FFALSE : FTRUE`; Q30/31 `q === nothing || lock(q.mutex)`; Q48 `q === nothing
   || return q`; Q64 `        if q !== nothing\n            q.destroyed || return q`; Q66 `live ? FTRUE : FFALSE`; Q77 `return q.max_size > 0 && PL_unify_integer`
   (+ new row for q.waiting > 0); Q89 `state.next += 1`; Q100/101 the 3 lines from `release_message_queue(q)  # FIXME` through `rc == -1 && return FFALSE`;
   Q120 `if mx !== nothing`; Q121 `if mx > omax &&` -> `<`; Q122 the end of pl_message_queue_set2_va (`release_message_queue(q)\n    return rc ? FTRUE : FFALSE\nend\n\n# ── SENDING`);
   Q123 `rc = PL_type_error(ld, "compound", A2)`; Q144-146 `d === nothing && return (false` (new `d !== nothing &&`, `||`, and the `if k == ...timeout` != row);
   Q151 `if sigb !== nothing`; Q157/159 `dlo < now && return (false, Inf, 0.0)`; Q161/162 `        if tmo > 0.0\n`; Q163 `if dlop == Inf || timeout < dlop`; Q164 `retry = sigb ? 0.0 : RETRY_BLOCK`;
   Q167-171 the full line `    if queue.max_size > 0 && length(queue.messages) >= queue.max_size\n        queue.wait_for_drain += 1` (negate / drop each half / `>= 0` / `>`);
   Q173 `elseif rc == CV_TIMEDOUT\n                queue.wait_for_drain -= 1` (`!=`), Q174 drop the decrement before `return MSG_WAIT_TIMEOUT`;
   Q175/176 `thread_send_message(ld, PL__t0, PL__t0 + 1, Inf, 0.0) ? FTRUE : FFALSE`; Q177-183 send3 (`PL__t0 + 2` -> 3, `ok ||` negations, `deadline, retry)` -> `Inf, retry)`, retry -> 0.0, `+ 1` -> `+ 2`, tern);
   Q187 `return raiseStackOverflow(ld, GLOBAL_OVERFLOW) ? 1 : 0` (swap); Q188/193 `rc = PL_unify(ld, msg, tmp)\n            if rc\n` / `            if rc\n                deleteat!`; Q194 `elseif ld.exception_term != 0\n                PL_close_foreign_frame(ld, fid)\n                return 0`;
   Q195/196 `if queue.destroyed\n            PL_discard_foreign_frame(ld, fid)\n            return MSG_WAIT_DESTROYED` (negate / `if false`); Q197-199 thread_get_message (`q === nothing && return false\n\n        rc = try`, `get_message!(ld, q, msg, deadline, retry)` -> `Inf`); Q200/201 get2 `thread_get_message(ld, PL__t0, PL__t0 + 1, Inf, 0.0)`; Q203-209 get3 as send3;
   Q216/220 peek1 `rc = peek_message(ld, q, PL__t0)\n    unlock(q.mutex)\n    return rc ? FTRUE : FFALSE`, peek2 `rc = peek_message(ld, q, PL__t0 + 1)\n    release_message_queue(q)\n    return rc ? FTRUE : FFALSE`.
   DELETE dead ids: 172, 184, 185, 210, 211 if they still do not occur once.
 - NEW rows (ids QUEUES-W1..): cv_timedwait `            final = true\n` -> false; `timedout = WallTime() >= api_timeout` -> `timedout = false`; `final && return CV_TIMEDOUT` -> `||`;
   `timedout = true                                 # rc = pthread_cond_timedwait` -> false (the deadline-past shortcut); dispatch_cond_wait swap `queue.cond_var : queue.drain_var`;
   queue_message! drop `notify(queue.cond_var)                      # cv_signal`; get_message! drop `notify(queue.drain_var)             # cv_signal`, `queue.wait_for_drain > 0             # Queue drained` -> `> 1`;
   `queue.waiting += 1\n        queue.waiting_var += isvar` -> `+= 2`; drop the two decrements at the loop end and the one before `return MSG_WAIT_TIMEOUT` in get_message!;
   `if queue.sequence_ids[i] < seen` -> `>`; queue_message! `if queue.destroyed\n                queue.wait_for_drain -= 1\n                return MSG_WAIT_DESTROYED` -> `if false`;
   wait_queue_message `qterm != 0 && PL_error(...)` -> `nothing`; thread_get_message `return PL_error(ld, ERR_EXISTENCE, mk_sym(T, :message_queue), queue)\n        elseif rc == MSG_WAIT_TIMEOUT` -> `return false`;
   process_deadline_options `dlop = now                                  # scan once` -> `dlop = Inf`; `timeout = now + tmo` -> `now - tmo`;
   message_queue_set `notify(q.drain_var)`-line / destroy `notify(q.cond_var; all = true)` / `notify(q.drain_var; all = true)` drops (killed by qw07-qw09).
   Not kept (survive by design, say so in the header): broadcast-vs-signal choice (`waiting > 1`), `api_timeout = deadline` (no upper bound on a wait), `retry` constants.
 - TARGETS: every src/pl-queue.jl row: T = ["test/core_lang/test_queues_swipl.jl", "test/thread/test_thread_create.jl"] (D-0238); keep TA/TR; the union TARGETS adds test_thread_create.jl.
   Update the header comment (refusal rows qr01-qr12 are now wait rows; `Verdicts: not yet run`). Then `python3 -I tools/test_mutate_ci.py`; QUEUES-H2's `old` still matches once.
 (7) docs/architecture.md QUEUES ledger: QUEUES-TIMED-WAIT, QUEUES-BLOCKING-REFUSED, QUEUES-WAITING-ZERO become real behaviour; still named: QUEUES-ENUM-ORDER; a waiter is not unblocked
   by thread_signal/exit until THR-SIG1/THR-C2; DIVERGES: the Timer broadcast (spurious wakes), the destroyed-path frame discard, named queues in the rows. Generated blocks are not hand-edited.
 (8) end checks: `git diff --check`; `bash ~/backups/lk-tools/pubscan.sh fafe85ad..HEAD` (one tolerated scan line: the identifier named in the brief);
   `python3 -I tools/test_mutate_ci.py`; scan for one-line `)::T where {...} =` methods and forward type references in every changed src file.
After: THR-C2 exit/cancel, SIG1, TL1 (reload_generation move, bench), FLIP, the Julia gate (warm.sh check, test files on three term types, test_type_discipline.jl, pkgtest_way.sh one file at a time).

## THR-C1d (2026-12-02, Opus, edit-only) — READ THIS FIRST
Piece 3 code is COMMITTED (never run): 9586ac3b struct (mutex, cond_var, drain_var, waiting, waiting_var, wait_for_drain,
sequence_next, sequence_ids); cf19650e cv_timedwait (Timer broadcast at the slice end; retry 0.0 = NULL 0.25 s, RETRY_BLOCK -1.0 = 60 s)
+ dispatch_cond_wait + MSG_WAIT_*/CV_*/QUEUE_WAIT_*; a932a949 get_message_queue returns LOCKED (get_message_queue_unlocked under
L_THREAD), release_message_queue, destroy (unlock/delete-if-same under L_THREAD/relock/re-check), create under L_THREAD, set signals
drain_var, waiting(N) real; cac0f299 process_deadline_options -> (ok, deadline, retry), queue_message!, wait_queue_message,
get_message! -> Int codes, thread_send/get_message(.., deadline::Float64, retry::Float64), the two NotPortedError refusals and their
TH1 lines of docs/r2_owners.tsv gone (test_r2_status floor 111 -> 109, derived); d10ab6ba destroy_thread_message_queue in
freePrologThread! under L_THREAD (TH1E-Q10 old re-fitted). Manifest rows added for every new function.
LEFT in this piece: (5) test rows qr01-qr12 / ns1 / waiting(N) / tc01 4x50; (6) QUEUES.py re-fit + new rows; (7) architecture.md ledger.
(5) IS DESIGNED, NOT APPLIED (the cap hook blocked the edit): evidence/THR-C1/qr_oracle.pl holds the 16 rows (qr01-qr12 each released
by a second thread `after(0.3, Send/Drain, Id)` + `waited(T0, W)` >= 0.25 s; qw01 waiting(N); qw02 send to a full queue timeout(0.1);
qw03 get timeout(0.1); qw04 destroy wakes the waiter with existence_error) and swipl 10.1.20's answers (run 2026-12-02, run the file:
`~/.local/bin/swipl -q evidence/THR-C1/qr_oracle.pl`): qr01,03,04,05,08,10,11 r(waited,true); qr02 r(waited,true,[a]); qr06,07,09,12
r(waited,true,[b]); qw01 r(1,true,none); qw02 r(timedout,waited,[a]); qw03 r(timedout,waited); qw04 destroyed. Apply in
test/core_lang/test_queues_swipl.jl: replace the block from `# REFUSED by name, owner TH1` up to the testset `with a deadline the same
waits FAIL at once` with `_TQ_WAIT_HELPERS` (after/3, waited/2; drain/2 is in _TQ_PRELUDE), `_TQ_WAITS` (id, body) and the expected
`"t_$id " * _tq_c("t_$id", _tq_c("r", _tq_a("waited"), _tq_a("true"), ...))` lines (qw01's 1 is "i1"), all 16 in ONE kernel file,
`@test line in kl`. Rename that next testset (no longer "FAIL at once"), ns1 timeout(30) -> timeout(0.1) with `time() - t0 >= 0.1`.
Then tc01 of test/thread/test_thread_create.jl (4 x 50 sends), QUEUES.py (old strings changed in src/pl-queue.jl: every
get_message_queue/destroy/set/send/get/peek body; count each `old` once with python3 -I), docs/architecture.md QUEUES ledger.
Report file ~/backups/lk-reports/thr_c1d.md lacks the last lines (hook): commits 9586ac3b cf19650e a932a949 cac0f299 d10ab6ba 99a96037.
RISKS by reading: freePrologThread! now takes L_THREAD: a caller already holding it raises (countingMutexLock is not reentrant);
PL_error under L_THREAD in get_message_queue_unlocked/unlocked_message_queue_create as upstream.

## THR-C1c (2026-12-02, Opus, edit-only; forced hand-back at the 150k cap) — READ THIS FIRST
Committed: 286d30fa tools/mutants/THC1.py (25 mutants; each `old` counted once with python3 -I; `python3 -I tools/test_mutate_ci.py`
25 OK) + rows: tc12 (alloc_thread/set_thread_completion/free_thread_info wait for a held L_THREAD), tc02 counts threads_created/
finished (+5), tc03 takes the alias again after the join. Drop-the-lock mutants are whole regions (`_nolock(_A1/_F3/_C5)`).
PIECE 3 NOT STARTED in the tree (nothing uncommitted). The design, worked out from pl-thread.c at 18168e62 (lines cited), for the next agent:
1. src/pl-incl.jl `message_queue{T}` (line ~2940): append LAST `const mutex::ReentrantLock`, `const cond_var::Threads.Condition`,
   `const drain_var::Threads.Condition` (both on `mutex`), `waiting::Int`, `waiting_var::Int`, `wait_for_drain::Int`,
   `sequence_next::UInt64`, `sequence_ids::Vector{UInt64}` (parallel to `messages`); rewrite the DIVERGES comment above it
   (gc_mutex left out: no atom GC; drain_var always made; `key` left out). Positional sites: ONLY src/pl-queue.jl:49
   (init_message_queue, a one-line `=` method: make it a `function` body with `mutex = ReentrantLock()`) and :137 (_thread_queue).
   gd_template deep-copies `message_queues` (ReentrantLock already deep-copied in `mutexes`: fine).
2. Julia 1.13.4 `wait(::GenericCondition)` has NO timeout (base/condition.jl:136). cv_timedwait (pl-thread.c:4841): slice =
   retry (default 0.25 s, RETRY_BLOCK 60 s, signals(F) F s); api = min(now+slice, deadline); if api <= now: timed out without
   waiting (pthread with a past abstime); else `Timer(api-now) do _; lock(cond); notify(cond; all=true); unlock end`, `wait(cond)`,
   `close(timer)`; timed out iff `WallTime() >= api`: then `is_signalled(ld)` -> CV_INTR, api == deadline -> CV_TIMEDOUT, else
   CV_MAYBE; woken: is_signalled -> CV_INTR else CV_READY (pl-thread.h:346-349: READY 0, MAYBE 1, TIMEDOUT 2, INTR 3). The timer's
   broadcast is a named DIVERGES (spurious wakes; waiters rescan). `is_signalled_unblocked` = `is_signalled(ld)` (pl-inline.jl:1195;
   no blocked mask until THR-SIG1). MSG_WAIT_INTR -1, TIMEOUT -2, DESTROYED -3 (pl-thread.c:4522).
3. queue_message! (4600-4671), get_message! (4963-5112, with `seen`/sequence_ids skip, waiting/waiting_var counts, cv_signal of
   drain_var on a take when wait_for_drain), dispatch_cond_wait (4896; the alert fields left out: THR-SIG1), wait_queue_message (5349),
   thread_send_message (5388), thread_get_message loop (6140-6175: release, INTR -> PL_handle_signals >= 0 continue, DESTROYED ->
   existence_error(message_queue, Q), TIMEOUT false), thread_get_message/1 + peek/1 lock the own queue (5431-5463; `_thread_queue`
   needs L_THREAD around it: the Dict), peek/2 + set (signal drain when mx > omax) + destroy (5795-5830: broadcast both) release.
   process_deadline_options (5280-5343) returns `(rc, deadline::Float64 (Inf none), retry::Float64)`: tmo 0 -> deadline = now
   ("scan once"), tmo > 0 -> min(now+tmo, dlo); manifest row test/static_analysis_manifest.jl:3075 changes with it (and :3077 get_message!).
4. get_message_queue returns the queue LOCKED (5698-5730); split the body into get_message_queue_unlocked (under L_THREAD) + the
   blob path; the Julia blob path reads the Dict: take L_THREAD around it (named). release_message_queue (5738): unlock, then
   destroy_message_queue! when destroyed && no waiters && not QTYPE_THREAD. LOCK ORDER: get takes L_THREAD then q.mutex, so
   message_queue_destroy must NOT take L_THREAD while holding q.mutex (upstream uses queueTable_mutex): unlock q, delete! under
   L_THREAD, relock, re-check `destroyed` (existence error if a second destroyer won) — a named DIVERGES. L_THREAD is NOT reentrant
   (countingMutexLock errors on a relock): PL_error under L_THREAD must not reach a thread lock (upstream does the same; RISK).
   message_queue_create/1,2 take L_THREAD around unlocked_message_queue_create (5752); the property enumeration snapshot under L_THREAD.
5. freePrologThread! (src/pl-thread.jl:615) `delete!(gd.thread_queues, ...)`: port destroy_thread_message_queue (5180: lock,
   destroyed = true, broadcast while waiters, `yield()` between rounds: named) then delete! under L_THREAD.
6. waiting property: `q.waiting > 0 && PL_unify_integer(ld, prop, q.waiting)` (5903).
7. Tests: test/core_lang/test_queues_swipl.jl qr01-qr12 (lines 762-796, NotPortedError rows) must become rows where the wait runs in a
   Task and is released by a send/get from another Task (check it has NOT ended after ~0.3 s first); ns1 (line 808, timeout(30)) ->
   timeout(0.1) and elapsed >= 0.1; qo02/qo33 (timeout(0.01)) and qo03/qo35 (deadline in the past) pins stay. Oracle ~/.local/bin/swipl
   for the waiting(N) row. docs/architecture.md QUEUES ledger: QUEUES-TIMED-WAIT, QUEUES-BLOCKING-REFUSED, QUEUES-WAITING-ZERO become
   real; QUEUES-ENUM-ORDER stays. tools/mutants/QUEUES.py: re-fit `old`s of changed lines, add wait/notify/max_size rows.
Left after piece 3: THR-C2 exit/cancel, SIG1, TL1 (incl. reload_generation move with a bench), FLIP, the Julia gate (warm.sh check,
both new/changed test files on three term types, test_type_discipline.jl, pkgtest_way.sh one file at a time).

## THR-C1b (2026-12-02, Opus, edit-only; hand-back at ~110k context) — READ THIS FIRST
Commits on wip/thr-c1: 8417c6c0 piece 2 (as below), bbf1b4f8 FIXED locks, a1c9a89b manifest rows, 8ad9cd0b test file.
The seven checks (by reading):
a. OK: PL_unify_integer(ld, t, i::Int) -> Bool (src/pl-fli.jl:1641).
b. OK: ERR_TYPE/ERR_EXISTENCE -> pl-error.jl:404, ERR_PERMISSION -> :699, ERR_UNINSTANTIATION -> :451.
c. OK: every return of callProlog ends in PL_reset_term_refs (pl-fli.jl:116), which recomputes the frame size from lTop.
d. OK: '$thread_init'/0 is boot/toplevel.pl:281 at the pin; the engines' ti01-ti07 rows run it in system (test_engines_swipl.jl:607).
e. OK: equivalent to pl-thread.c:2463-2467.
f. FIXED bbf1b4f8: _create_engine takes its slot under L_THREAD.
g. Upstream does NOT lock the thread_property walk or get_thread's alias read (pl-thread.c:2603, 3470). It locks aliasThread
   (1404), thread_debug_mode_property (3259), thread_size_property (3330): taken in bbf1b4f8. create_thread_handle now pushes
   gd.thread.handles under L_THREAD (named DIVERGES), so aliasThread! makes the handle BEFORE it locks (the lock is NOT
   reentrant: countingMutexLock errors on a relock, pl-thread.jl:376). RISK: Julia Dict/Vector reads (alias table, infos)
   racing a write stay lock-free as at the pin: a THR-LS item.
Test rows (test/thread/test_thread_create.jl, tc01-tc11, oracle values in its header; raw probe outputs in
~/backups/lk-reports/thr_c1b/probes.out, d2.out, q1.out). tc01 (4 threads x 50 sends to main's queue) NEEDS piece 3's queue
lock: src/pl-queue.jl keeps no mutex (line 15-18), and the runners use 4 Julia threads.
NEXT (in order, a new agent each as context allows):
1. tools/mutants/THC1.py (format of tools/mutants/LS1.py; each `old` once; TARGETS test/thread/test_thread_create.jl,
   test/core_lang/test_engines_swipl.jl, test/thread/test_lock_sites.jl, test/thread/test_th1b_locks.jl); candidates: the
   status branches of set_thread_completion, the `info.detached` / `joining_by` / self tests of pl_thread_join, the alias
   check, the `rc` of start_thread's `$thread_init` call, free_thread_info's unalias, pl_is_thread's `!= 0`, the L_THREAD
   lines added in bbf1b4f8 (a dropped lock is visible only to a stress row: add one or record it as not killable here).
   `python3 -I tools/test_mutate_ci.py`.
2. Piece 3: the queue mutex and condition-variable waits in src/pl-queue.jl (queue_message / get_message with a deadline,
   pl-thread.c), replacing the NotPortedError refusals; `queue_max_size` of thread_create; rows; mutants.
3. The Julia gate: warm.sh check, the new file on all three term types, test_type_discipline.jl, pkgtest_way.sh on the file.
Unchanged by design: gd.ld_table stays (stream registry); gd.reload_generation -> LD is THR-TL1 or C1c with a bench.

## THR-C1a (2026-12-02; forced hand-back at the 150k cap)

Worktree ~/code/lk-thrc1, branch wip/thr-c1, base fafe85ad (wip/measure-10). Edit-only: nothing run, nothing pushed.

## Committed
- 1dcf2bc2 piece 1: PL_local_data gains thread_seq_id, thread_exit_requested, thread_creator, thread_creator_seq_id,
  thread_child_cputime, thread_child_inferences (appended last; _bare_local_data fills them). PL_thread_info gains goal,
  module_ (Int module index), joining_by, joined_by_creator, task (Union{Nothing,Task}, the pthread_t), appended last;
  the one positional site (_create_engine, src/pl-thread.jl:544) passes them. No other PL_thread_info{T}( or
  positional PL_local_data{T}( site exists in src/ or test/ (checked by grep).

## UNCOMMITTED in the working tree (piece 2, written, NOT committed: the cap hook blocked further Bash)
src/pl-thread.jl, appended at the end (section "THREADS: thread_create/3 ..."):
alloc_thread, free_thread_info, make_thread_options, set_thread_completion, start_thread, pl_thread_create,
pthread_join_interruptible, pl_thread_join, pl_thread_detach, pl_is_thread, pl_thread_setconcurrency,
PL_predicates_from_thread_create (NOT added to _PRED_TABLES: registration waits for THR-FLIP so single-thread
behaviour stays as it is; rows call the functions directly).
NEXT AGENT, first: `git -C ~/code/lk-thrc1 diff src/pl-thread.jl` and review, then commit it
(subject `UPSTREAM: pl-thread.c alloc_thread/start_thread/pl_thread_create/thread_join/thread_detach (swipl-devel 18168e62)`).
Open checks on that code (by reading, not yet done):
1. PL_unify_integer(ld, t, i) signature (src/pl-fli.jl:1638) as used in pl_thread_setconcurrency.
2. PL_error overload forms used: ERR_TYPE/ERR_EXISTENCE (ld,pred,arity,msg,id,a::T,term) pl-error.jl:406;
   ERR_PERMISSION (…,action::T,type::T,obj) :701; ERR_UNINSTANTIATION (…,argn::Int,term) :453.
3. callProlog's lTop assertion (src/pl-pro.jl:47) in start_thread: a foreign frame is opened first; confirm the
   second callProlog after the first leaves lTop at the frame top.
4. `$thread_init`/0 must exist in system (thread_init_goals! assumes it).
5. thread_create's id check: upstream `!(PL_get_atom(id,&idname) && idname == alias)`; mine also fails when alias is
   nothing (same result: idname == NULL_ATOM never holds for an atom).
6. Concurrency: engines' _create_engine pushes gd.thread.infos WITHOUT L_THREAD; alloc_thread pushes under it. A
   thread creating an engine while another creates a thread races on the Vector: put _create_engine's push under
   L_THREAD (small edit) before the stress rows.
7. thread_property/2 and the alias table are read without L_THREAD (pre-existing engines code).

## Left (in order)
- piece 2 commit (above) + manifest rows in test/static_analysis_manifest.jl for every new function (11 functions).
- rows test/thread/test_thread_create.jl (none written): N threads x K sends to one queue (each message once; needs piece 3
  for blocking get, or use timeout(0) polling), join statuses true/false/exception(E)/exited(T), alias uniqueness
  (permission_error(create,thread,A) "Alias name already taken"), thread_self in the child, detach then join ->
  permission_error(join,thread,Id) 'Cannot join detached thread', join self (main) -> 'Cannot join self'
  (probe values: evidence/DISPATCH/thr_probes.md rows g, h; query ~/.local/bin/swipl for each status term).
- mutants tools/mutants/THC1.py (TARGETS: test_thread_create.jl, test_engines_swipl.jl, test_lock_sites.jl, test_th1b_locks.jl).
- piece 3: real condition-variable waits in src/pl-queue.jl (queue_message / get_message_queue with timeout), replacing the
  single-thread NotPortedError refusals; queue_max_size option of thread_create (read and left out now).
- NOT DONE by design call (report to dispatcher): gd.ld_table is NOT a thread table: it is the wrapped-stream local-data
  registry (src/os/pl-stream.jl:237-273, pl-file.c wrappedIO); upstream's GD->thread.threads[] is gd.thread.infos already.
  Retiring ld_table means wrappedIO holding the LD directly: a stream step, not THR-C1. gd.reload_generation -> LD:
  ~20 read sites on the clause-visibility hot path (pl-index.jl, pl-inline.jl, pl-proc.jl, pl-supervisor.jl) under audit
  D-0416 item 3: own step (needs the bench), left for THR-C1b or THR-TL1.
- Divergences named in code: ids never reused (no free list, shared with engines); free_thread_info of a never-started
  thread skips the exit events; c_stack/affinity/queue_max_size read and left out; goal not meta-qualified (module is
  contextModule of the calling frame); inherit_from(main) from another thread uses the caller's LD; join of main from a
  child raises permission_error; thread_setconcurrency unifies 0; joined_by_creator adds no child statistics.
- The ~/backups/lk-reports/thr_c1a.md report holds only the start line (the cap hook blocks writes outside /evidence/).
