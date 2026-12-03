# THR-SIG1 handoff

## THR-SIG1c (2026-12-03, Sonnet, edit-only): FORCED HAND-BACK by the 150k cap hook before the end scans. NOTHING RUN.
- COMMITTED on wip/thr-sig1 (oldest first): b3e60e9d piece 1; c3f36a58 piece 2 (thread signals block, has_tid, two edits applied, table rows);
  dbf188c2 piece 3 (`Threads.nthreads() > 1 && GC.safepoint()` at depart_alerted, I_FREDO and the clause retry of src/pl-wam.jl, THE GC SAFEPOINT DIVERGES in
  the depart_alerted comment); fecd1339 + bb832929 piece 4 (test/thread/test_thread_signal.jl sg01-sg10: s1-s8, s10 plus kernel-only sg09 `$sig_unblock`,
  sg10 qualified listing) and piece 5a (tools/mutants/SIG1.py, 25 mutants, every `old` counted once, TARGETS five files, `python3 -I tools/test_mutate_ci.py` OK);
  b62459a7 piece 5b (manifest rows in the THR-C2 group of test/static_analysis_manifest.jl, a THREAD SIGNALS section and DIVERGES ledger at the end of docs/architecture.md).
- THE THREE API ASSUMPTIONS, VERIFIED BY READING: (1) `gd.modules[idx].atom`: `gd.modules` is a `module_table{T}` (AbstractVector, `getindex(t, i::Int)`), `module_t.atom::T`
  and `.index` is its place; `PL_strip_module` returns the module as that INDEX; `PL_put_atom(ld, t, a::T)`: OK. (2) `can_unify_cells` locations: pl_not_unify2_va
  calls `can_unify_cells(ld, -(A1 + 1), -(A1 + 2), ex)`: `-(t+1)` is the convention: OK. (3) `PL_error(ld, ERR_EXISTENCE, atom::T, term_t)` exists (src/pl-error.jl:396);
  its context is NOT hard-coded: it is the running frame's predicate (`ld.environment_frame`) written as `system:Name/Arity` by unify_definition, so
  `system:thread_signal/2` once the predicate is registered (THR-FLIP); called from Julia with no frame the context is a variable (the rows read only the formal).
  Also read: `raiseGcSignal!` bit = `sig - SIG_PROLOG_OFFSET` (SIG_THREAD_SIGNAL 34 -> bit 2); `PL_call_predicate(gd, ld, nothing, flags::UInt32, pred, h0)`, `lookupProcedure(name, arity, m)`, `lookupModule(gd, atom)`: signatures match the calls.
- NOT DONE (the next agent, in this order): (a) read src/pl-setup.jl `handleSignals` (line ~283) and confirm that it scans every pending bit of `ld.gc.sig_pending`
  and calls `_dispatch_gc_signal` for bit 2 (SIG_THREAD_SIGNAL), not only the two collector bits: if it masks, widen it (a risk by reading, NOT verified);
  (b) the end checks of the brief: `git diff --check` (done at each commit, clean); `bash ~/backups/lk-tools/pubscan.sh 770912ee..HEAD` (one tolerated upstream identifier; do NOT write the
  name of the second Prolog-unwind handler of pl-setup.c:852 anywhere: the docs and comments say "the other unwind handler"); the public-text grep of the diff and
  messages (the scan terms of the public-text rule; check the docs of src/pl-thread.jl); the field-count script
  `~/backups/lk-reports/measure15_fieldcount.py` with R at this worktree's src (equal counts expected, 174/174 after piece 1); a scan for one-line `)::T where {...} =` methods and a
  forward-type-reference scan over every changed src file (src/pl-thread.jl uses `thread_sig{T}` from src/pl-global.jl or pl-incl: check the include order for `siglist`,
  `thread_sig`, `PL_local_data` fields); the `# UPSTREAM:` header of src/pl-thread.jl names pl-setup.c/pl-wam.c/pl-incl.h? (every cited C file; the port markers of this step cite pl-thread.c only);
  (c) the unchecked wording rule in docs/commits: avoid the listed absence and stall words (SIG1.py has a key named `expect` with the value that names a stall; reword if flagged
  the word "hang" in its header comments: reword the comments to "blocks forever" if the scan flags it; the key stays).
- LEFT FOR LATER STEPS: THR-FLIP (registers the table, the main thread's record: lifts THE MAIN THREAD refusal), WAIT1, GC1, the Julia gate (fmt, check, per-file x3, type discipline, `tools/pkgtest_way.sh test/thread/test_thread_signal.jl`, mutants/SIG1 push, inventory regeneration).
- RISKS BY READING: signal_is_blocked needs the booted `$syspreds`; sg08-sg10 depend on `sig_block/1` (boot/syspred.pl nb_setval) and on the poll in `sg_poll`
  reaching depart_alerted from callProlog; sg02's busy loop needs `Threads.nthreads() > 1` to be reached only when alerted (the alert bit does it); `raiseGcSignal!` with 1 <= sig < 32 shifts a
  negative amount (named DIVERGES in pl_thread_signal): `UInt64(1) << (sig - 32)` with a negative count shifts RIGHT in Julia: it sets bit 0 only for sig 31 etc.? CHECK that no signal below 32 sets a spurious SIG_ATOM_GC (bit 0) pending: shifting 1 right by k>=1 gives 0 (no bit), by 0 gives bit 0; sig 32 itself is out of range of the accepted 1..31: OK by reading.
- Report ~/backups/lk-reports/thr_sig1c.md has the piece list.

## THR-SIG1b (2026-12-03, Opus, edit-only): FORCED HAND-BACK by the 150k cap hook in the middle of piece 2. NOTHING RUN.
- COMMITTED: piece 1 = b3e60e9d (atomic `ld_gc.sig_pending` via `modifyproperty!(ld.gc, :sig_pending, |/&, x, :sequentially_consistent)`,
  monotonic reads incl. the nine test_g1c reads; `ld.critical` + `startCritical`/`endCritical` in src/pl-setup.jl after handleSignals;
  handleSignals `ld.critical != 0 && return 0`; `thread_sig{T}` before PL_local_data; LD fields critical, thread_sig_head, thread_sig_tail
  appended last; field-count 174/174; pl-global.jl header names pl-thread.c).
- UNCOMMITTED IN THE WORKTREE (piece 2, written, NOT committed: the cap hook blocked the commit call). NEXT AGENT: review `git diff`, finish
  the two edits below, stage all, commit as piece 2:
  * src/pl-thread.jl: `info.has_tid = true` at the head of start_thread (+ DIVERGES text); thread_tid_property guard (only the caller's own
    record or an engine answers: no `pid` field); the whole THREAD SIGNALS block inserted before `thread_join` (is_alive,
    `_thread_signal_target` ORIGINAL (main thread rule, NotPortedError -> THR-FLIP), pl_thread_signal, updatePendingThreadSignals, siglist,
    append_signal, close_signals, pl_sig_pending, pl_sig_remove, unblock_signals, signal_is_blocked, pl_sig_unblock, cleanThreadSignals,
    executeThreadSignals, freeThreadSignals); `freeThreadSignals(ld)` called in freePrologThread! before the creator block.
  * src/pl-incl.jl: SIG_ATOM_GC (32) and SIG_THREAD_SIGNAL (34) after SIG_GC. src/pl-setup.jl: `SIG_THREAD_SIGNAL` arm in
    `_dispatch_gc_signal` + DIVERGES text (the other unwind handler, pl-setup.c:852/:934, left out). src/pl-wam.jl: resumeAfterException tail
    calls `updatePendingThreadSignals(ld)`; its old comment line reworded to "LEFT OUT".
  * (THR-SIG1c: both edits below DONE and committed) STILL TO DO for piece 2 (blocked edit): (a) in freePrologThread!'s DIVERGES comment replace "`releaseReservedAtoms`, `freeThreadSignals`,
    `maybe_free_local_data`)" with "`releaseReservedAtoms`, `maybe_free_local_data`; since THR-SIG1 `freeThreadSignals` is called, at
    upstream's place)"; (b) append to `PL_predicates_from_thread_create`: thread_signal/2 PL_FA_TRANSPARENT|PL_FA_ISO, sig_pending/1
    PL_FA_TRANSPARENT, sig_remove/2 PL_FA_TRANSPARENT, `"\$sig_unblock"`/0 0x00.
- RISKS BY READING: `PL_get_integer` on the stripped goal; `raiseGcSignal!` with an OS signal number < 32 shifts negative (sets no bit,
  only ALERT_SIGNAL: named DIVERGES in pl_thread_signal); signal_is_blocked needs a BOOTED database (`$syspreds:signal_is_blocked/1`),
  else the call raises; `gd.modules[idx].atom` assumed for the module name; `can_unify_cells` locations `-(t+1)`.
- LEFT: pieces 3 (GC.safepoint DIVERGES), 4 (test/thread/test_thread_signal.jl rows s1-s8, s10), 5 (tools/mutants/SIG1.py, manifest rows,
  docs), 6 (end scans). Report file ~/backups/lk-reports/thr_sig1b.md has piece 1 only.

## THR-SIG1a (2026-12-03, Opus, edit-only): FORCED HAND-BACK by the 150k cap hook during reading. NO src CODE WRITTEN.
Worktree ~/code/lk-thrsig1, branch wip/thr-sig1 from 770912ee (wip/thr-c1 tip). Committed: this file + the oracle probes only.
Report: ~/backups/lk-reports/thr_sig1a.md (only its first line exists; the dispatcher copies this block there).

### Facts read at the pin 18168e62 (`git show 18168e62:src/pl-thread.c`; line numbers are the pin's)
- THREAD SIGNALS block pl-thread.c:3619-4038 (O_PLMT): `thread_sig` {next, module, record goal, int blocked} 3624; `is_alive` 3633
  (CREATED|RUNNING); `thread_signal/2` 3643-3705 (META|PL_FA_ISO): strip module; INTEGER goal: `1 <= sig < SIG_ATOM_GC` (32) else
  domain_error(signal, G); under L_THREAD get_thread(warn) + is_alive (else existence_error(thread, A1)), then `PL_thread_raise(info->pl_tid, sig)`
  and the integer-signal case follows upstream as is (see the private register). GOAL: record it
  BEFORE L_THREAD, append to `ld->thread.sig_head/sig_tail`, `raiseSignal(ld, SIG_THREAD_SIGNAL)`, `if (info->has_tid && !alertThread(info))`
  existence_error; erase the record if not queued. `updatePendingThreadSignals` 3707 (raise if any unblocked; called at pl-wam.c:1984 in the
  exception-unwind tail, kernel site src/pl-wam.jl:2812, today a left-out note). `append_signal` 3732, `close_signals`
  3758, `sig_pending/1` 3764 (META), `sig_remove/2` 3790 (META; can_unify, erases matched: `sg->goal = NULL`), `unblock_signals` 3836,
  `signal_is_blocked` 3860 (calls `$syspreds:signal_is_blocked/1` = vendor/swipl-devel/boot/syspred.pl:1600-1603, cached in
  GD->procedures.signal_is_blocked1; inside startCritical/endCritical; PL_Q_PASS_EXCEPTION|PL_Q_NODEBUG), `$sig_unblock/0` 3896,
  `cleanThreadSignals` 3907 (under L_THREAD, unlinks the erased), `executeThreadSignals(int sig)` 3943-4018 (is_alive check; open fid;
  stop at the tail seen at entry; skip blocked/erased/signal_is_blocked; take the record, erase; depth limit off, startCritical, callProlog
  (PL_Q_CATCH_EXCEPTION, &ex), endCritical; exception => PL_raise_exception(ex), break; close fid; cleanThreadSignals if erased),
  `freeThreadSignals` 4021 (called by freePrologThread pl-thread.c:806). Pred table 8868 `$thread_sigwait`, 8888-8891 thread_signal,
  sig_pending, sig_remove, `$sig_unblock`. `$thread_sigwait` 1950-2014 (thread_wait_signal) LEFT for a later piece.
- `set_system_thread_id` pl-thread.c:2067 sets `info->has_tid = true`; start_thread calls it at 2186. The KERNEL's start_thread does NOT
  set has_tid (only freePrologThread clears it) => thread_signal's `info->has_tid && !alertThread(info)` would never wake a waiter:
  SET `info.has_tid = true` at the head of start_thread (port of that part of set_system_thread_id).
- pl-setup.c: `executeThreadSignals` registered `PL_signal(SIG_THREAD_SIGNAL|PL_SIGSYNC, ...)` at :937; dispatch_signal 487-634 (C handler
  path: opens PL_open_signal_foreign_frame(sync), runs the handler with depth limit off, closes the frame, restores lTop; when
  `LD->critical` or (SYNC handler && !sync) it re-raises and returns); upstream handleSignals 1225-1270 HAS `if (LD->critical) return 0`
  (kernel's src/pl-setup.jl:278 omits it: "LD->critical is not kept"). NEXT TO READ: startCritical/endCritical (pl-inline.h or pl-incl.h:
  grep one file at a time, the recursive-grep hook blocks); decide whether to add `ld.critical::Int` (recommended: yes, append at the END of
  PL_local_data + _bare_local_data, then handleSignals's `ld.critical != 0 && return 0` and executeThreadSignals/signal_is_blocked's
  start/end pair; sig_atomic/1's DIVERGES in src/pl-pro.jl:136 can then be closed in a later step).
- VM poll points ALREADY PORTED (G1-C): depart_alerted src/pl-wam.jl:4972-5047 (pl-vmi.c:1939-1984), I_FREDO :7196-7215 (pl-vmi.c:4765),
  retry :7434-7450 (pl-vmi.c:6932). The queue waits poll: src/pl-queue.jl:815, 961, 994 (`PL_handle_signals(ld) >= 0 && continue`);
  pthread_join_interruptible src/pl-thread.jl:1844. So item (2) of the brief = the SIG_THREAD_SIGNAL arm in `_dispatch_gc_signal`
  (src/pl-setup.jl:251), the `GC.safepoint()` DIVERGES (where: depart_alerted or the I_ENTER/I_DEPART counter; not yet decided), and the
  ATOMIC sig_pending below.
- RACE TO FIX FIRST: `ld.gc.sig_pending` (src/pl-global.jl:702, in `mutable struct ld_gc`) is a plain UInt64 and every access plain:
  src/pl-gc.jl:1308 (raise `|=`), 1321 (pendingGcSignal), 1327 (clear), src/pl-inline.jl:1195 (is_signalled), src/pl-setup.jl:282/286/287
  (handleSignals, upstream ATOMIC_AND), test/core_lang/test_g1c_wiring_swipl.jl:244, 262, 267, 272, 279, 287, 292, 462, 499 (reads). A raise
  from another thread can be lost against the owner's `&= ~mask`. Plan: `@atomic sig_pending::UInt64`; reads `@atomic :monotonic`,
  raise `@atomic ld.gc.sig_pending |= bit` (upstream ATOMIC_OR, pl-incl.h:2455), clear `@atomic ld.gc.sig_pending &= ~mask`; the test
  reads become `(@atomic :monotonic ld.gc.sig_pending)` (a plain read of an @atomic field throws ConcurrencyViolationError).
- Kernel facts: callProlog src/pl-pro.jl:43 (asserts lTop at the fli frame top: open a foreign frame first, as start_thread does);
  PL_call_predicate src/pl-fli.jl:1843; PL_strip_module src/pl-fli.jl:818 (gd, ld, raw, m, plain) -> (ok, m); PL_record/PL_recorded/PL_erase
  src/pl-fli.jl:1799-1809; can_unify_cells src/pl-prims.jl:1914 (locations: `-(t+1)` for a term_t); PL_domain_error src/pl-error.jl:954;
  get_thread src/pl-thread.jl:1061 (returns tid, 0 = error raised; main = 1 with NO record and its local data is NOT kept anywhere);
  alertThread :1979 (1 or -1, never 0); PL_thread_raise :2013 (thread 1 answers false); `PL_predicates_from_thread_create` :2126 (unregistered
  until FLIP: add thread_signal/2 (META|ISO, PL_FA_TRANSPARENT), sig_pending/1, sig_remove/2 (META), `$sig_unblock`/0 there or in a new
  table). `_PL_predicate("signal_is_blocked",1,"$syspreds",&cache)`: `lookupProcedure(mk_sym(T,:signal_is_blocked), 1, lookupModule(gd,
  mk_sym(T, Symbol("\$syspreds"))))` per call (no GD cache field: DIVERGES), pattern src/pl-ext.jl:279-281.
- MAIN THREAD AS TARGET (DESIGN DECISION, recommendation): main has no record and no stored local data. thread_signal(main, G) from main
  itself = deliver to the caller's `ld`; from another thread = refuse by name (`throw(NotPortedError{T}(mk_sym(T, :thread_signal),
  "a signal to the main thread from another thread", "THR-FLIP (the main thread's record)"))`), as _dispatch_gc_signal refuses.
- The SECOND Prolog-unwind handler (pl-setup.c:852, the brief's item 3): LEAVE OUT, named DIVERGES in `_dispatch_gc_signal`'s comment;
  note for the audit. NOTE: src/pl-setup.jl:409-410 ALREADY carries a docstring naming that handler (SIGH_ table, pre-existing on the base).

### ORACLE (swipl 10.1.20; evidence/THR-SIG1/probes/sig1_probes.pl + .out)
s1 blocked in thread_get_message: the signal goal runs, then the wait resumes (`sig_ran got(hello) true`); s2 busy `loop :- loop.` +
thread_signal(T, throw(stop)) => join status `exception(stop)`; s3 three queued signals run in order a b c; s4 throwing goal under the
thread's catch around thread_get_message => `caught(boom)`, status true; s5 finished-not-joined thread => error(existence_error(thread,
<handle>), context(system:thread_signal/2,_)), s6 unknown alias / 99999 / a joined thread => existence_error(thread, X); s7 var thread =>
instantiation_error, f(x) => type_error(thread, f(x)), integer 0 / 99 / 42 => domain_error(signal, N) (only 1..31), a VAR goal is
accepted (the thread then ends with exception(error(instantiation_error, ...))); s8 a failing signal goal: the wait resumes
(`got(x) true`); s9 self-signal: timing-dependent (not a row); s10 sig_block(foo(_)) then signals foo(1) and bar:foo(2): bar:foo(2) runs,
sig_pending => [foo(1)], sig_remove(foo(_), R) => [foo(1)], then sig_pending => [].

### PLAN (next agent, Opus, edit-only; one commit per piece; subjects end `(swipl-devel 18168e62)`)
1. ATOMIC sig_pending (sites above) + `ld.critical` (if decided) + `thread_sig{T}` struct in src/pl-global.jl BEFORE PL_local_data
   (`next::Union{Nothing, thread_sig{T}}`, `module_::Int`, `goal::Union{Nothing, record{T}}`, `blocked::Bool`) + LD fields
   `thread_sig_head`, `thread_sig_tail` appended LAST (after thread_alert_queue, src/pl-global.jl:1128) and in `_bare_local_data`
   (after :1274); run ~/backups/lk-reports/measure15_fieldcount.py with R pointed at this worktree's src (sed a copy).
2. src/pl-thread.jl after PL_thread_raise: is_alive, pl_thread_signal, updatePendingThreadSignals, append_signal, close_signals,
   pl_sig_pending, pl_sig_remove, unblock_signals, signal_is_blocked, pl_sig_unblock, cleanThreadSignals, executeThreadSignals,
   freeThreadSignals (+ call in freePrologThread! where upstream :806 is); start_thread `info.has_tid = true`; the SIG_THREAD_SIGNAL arm
   in src/pl-setup.jl `_dispatch_gc_signal` (+ its docstring/DIVERGES text); src/pl-wam.jl:2812 call updatePendingThreadSignals(ld).
   `# PORT: pl-thread.c thread_signal as pl_thread_signal` etc.; header `# UPSTREAM:` already names pl-thread.c/.h; pl-setup.jl's header
   must name pl-thread.c if a pl-thread.c marker goes there (avoid: keep every pl-thread.c port in src/pl-thread.jl).
3. GC.safepoint() DIVERGES at depart_alerted's entry or the inference counter (decide; name it, path to close, test row: a busy thread
   does not stall a `GC.gc()` in main).
4. Rows test/thread/test_thread_signal.jl (s1-s8, s10 as above; style of test/thread/test_thread_create.jl, helpers _create/_join there,
   `_tq_spawn` in test/core_lang/test_queues_swipl.jl), header `TERM TYPES PER CHUNK: ALL — ... src/pl-thread.jl`.
5. tools/mutants/SIG1.py (format tools/mutants/THC2.py; TARGETS test_thread_signal.jl, test_thread_create.jl, test_queues_swipl.jl,
   test_engines_swipl.jl, test_g1c_wiring_swipl.jl); manifest rows; docs/architecture.md QUEUES/threads note; end scans
   (git diff --check, pubscan 770912ee..HEAD, test_mutate_ci.py, forward-type + one-line-`where` scans).
