# THR-A26: the pl-thread.c wait-area group (edit-only, nothing run, no daemon used or held)

Worktree ~/code/lk-lane-thra3, branch wip/thra3. Pin 18168e629eab, pl-thread.c 6225-6668. Agent 1 hit the context cap after piece 1 (the structs);
the code of piece 2 and the test/mutant piece are NOT written. The next agent starts at "PIECE 2" below with the design already decided.

## STATE
- Commit 2a511fbeb (on top of eb38c2ab8) = PIECE 1, DONE: the data. src/pl-incl.jl: `P_WAITED_FOR` (FLAG64(30)), `M_WAITED_FOR` (0x20000), `thread_dcell` (ld::AbstractLocalData,
  next, prev), `thread_wait_area` (mutex::ReentrantLock, cond::Threads.Condition over it, w_head, w_tail; zero-arg constructor), `module_t.wait::Union{Nothing,thread_wait_area}`
  (LAST field, plus a 19-argument convenience constructor that passes `nothing`, so src/pl-modul.jl:239 is unchanged), `@enum twf_type::Int8 TWF_DB TWF_MODULE TWF_PREDICATE`,
  `thread_wait_channel{T}` (type, signalled::Bool, flags::UInt32, generation::gen_t, obj::Union{Nothing,module_t{T},definition{T}}; mutable; zero constructor),
  `module_cell{T}` (module_, prev), `thread_wait_for{T}` (channels::Vector, signalled, registered, updating; zero constructor).
  src/pl-global.jl: `PL_local_data.thread_waiting_for::Union{Nothing,thread_wait_for{T}}` appended LAST, `nothing` in `_bare_local_data`'s constructor call.
  This is a STRUCT CHANGE (PL_local_data, module_t): the warm daemon restarts when this is first run. The commit message was made with `git add` and `git commit` in one call (the brief says two: do it in two).
- Nothing else is written. src/pl-thread.jl is UNCHANGED (the cv_timedwait edit below was blocked by the cap before it ran).

## CHECKED (capability search + refs)
`workflows/capability_search.sh wait_area waiting_for alert_cv thread_wait` (run from ~/code/CognitiveSubstratesAI): no hit. In the lane: no `wait_area|waiting_for|thread_wait` in src/pl-thread.jl, pl-incl.jl,
pl-proc.jl (only the TWF_ASSERT/TWF_RETRACT constants of pl-incl.jl:1250 and their uses in pl-proc.jl:735-821). wip/thr-q1 and wip/threads-j1 `src/pl-thread.jl`: no `wait_area|waiting_for|thread_wait\b|TWF_|thread_update|signal_waiting`: NOTHING to reuse, all is new.
`alert_cv`/ALERT_LOCK_CV (`LD->signal.alert_cv`, pl-global.h:535) is NOT used by this group (only by thread_wait_signal/alertThread, pl-thread.c 1851-1969): NOT added. `LD->thread.wait` does not exist upstream: the field is `LD->thread.waiting_for` (pl-global.h:882).
Hook note: a recursive grep over src/ is blocked by pre-bash.sh; grep named files (src/pl-thread.jl src/pl-incl.jl) instead; `head`/`cut` on CODEMAP rows is blocked too.

## PIECE 2 (next agent): code in src/pl-thread.jl, new section "THR-A26" AFTER the THR-A25 section (which ends with `pl_thread_local_predicate_size3_va`, just before `# PORT: pl-thread.c BeginPredDefs as PL_predicates_from_thread`)
### 2a. First edit (one line): `cv_timedwait` (src/pl-thread.jl ~1141) takes `queue::message_queue{T}`; change to `queue::Union{Nothing, message_queue{T}}` (upstream passes NULL for thread_wait/2; `queue` is read only by DEBUG output) and extend the comment above it.
Its manifest row (test/static_analysis_manifest.jl ~3046, `Tuple{LD, LK.message_queue{T}, Threads.Condition, ...}`) stays valid; ADD a row with `Nothing` in the queue slot.
### 2b. The functions (every one: `# PORT: pl-thread.c <name>` marker + C line range; PREDs named by the QUOTED predicate: `# PORT: pl-thread.c thread_wait as pl_thread_wait2_va`, `# PORT: pl-thread.c thread_update as pl_thread_update2_va`; NOT in PL_predicates_from_thread, as A25).
Idioms found (use these exactly; all verified by reading the sources):
- `gd = _query_gd(ld)`; PRED args `A1 = PL__t0`, `A2 = PL__t0 + 1`; return `FTRUE`/`FFALSE`; module of a term: `ok, mi = PL_strip_module(gd, ld, A2, 0, options)` (m = 0: context module) -> `gd.modules[mi]` (module_t); `lookupModule(gd, atom)`.
- Options: `PL_scan_options(ld, options, 0, "thread_wait_options", specs)` returns `Vector{Union{Nothing,Bool,Int,Float64,T}}` or nothing; specs `(PL_option_t(:db, OPT_BOOL), PL_option_t(:wait_preds, OPT_TERM), PL_option_t(:modified, OPT_TERM), PL_option_t(:retry_every, OPT_DOUBLE), PL_option_t(:module, OPT_ATOM))`; OPT_TERM value is an `Int` term_t; db default -1 (`db == true` is `vals[1] === true`), retry_every default 1.0, module atom `T`. thread_update_options: `(PL_option_t(:notify, OPT_ATOM), PL_option_t(:module, OPT_ATOM))`; compare atoms by `sym_key(a) == sym_key(mk_sym(T, :broadcast))`.
- Deadline: `ok, dlop, _ = process_deadline_options(ld, options, false)` (want_retry=false = upstream's NULL rs); dlop is `Union{Nothing,Float64}`; the retry slice `retry = timespec_set_dbl(retry_every)` (returns a Float64).
- Wait: `cv_timedwait(ld, nothing, wa.cond, dlop, retry)` returns `CV_READY/CV_MAYBE/CV_TIMEDOUT/CV_INTR` (consts at pl-thread.jl ~1019); the caller holds `wa.mutex` (cond's own lock). `cv_signal`, `cv_broadcast` (notify with the lock held), `cv_destroy` exist. `PL_handle_signals(ld)::Int` (>= 0 continue).
- Goal: `callProlog(gd, ld, 0, A1, PL_Q_PASS_EXCEPTION)::Bool` (module 0 = NULL); `PL_exception(ld, 0) != 0`. Mark/Undo: `m = Mark(ld)`, `Undo!(ld, m)` (pl-inline.jl:1041, 1185) for `Mark(fli_context->mark)`/`Undo(fli_context->mark)`; DIVERGES note: a local mark, as src/pl-tabling.jl:2140 does.
- Locks: `PL_LOCK(gd, L_MISC)` / `PL_UNLOCK(gd, L_MISC)` (no-op while `gd.thread_enabled` is false); `lock(wa.mutex)`/`unlock` in try/finally (ReentrantLock: the C recursive relock cases work).
- Errors: `PL_error(ld, "thread_wait", 2, "in transaction", ERR_PERMISSION, mk_sym(T,:thread), mk_sym(T,:wait), A1)`; `PL_permission_error(op,type,culprit)` has no Julia function: use `PL_error(ld, "", 0, "", ERR_PERMISSION, mk_sym(T,:thread_wait), mk_sym(T,:external_procedure) | mk_sym(T,:thread_local), head)`;
  `PL_uninstantiation_error(modified)` = `PL_error(ld, "", 0, "", ERR_UNINSTANTIATION, 0, modified)`; `PL_domain_error(ld, "notify_option", ex)` (ex made with `PL_new_term_ref(ld)` + `PL_put_atom(ld, ex, notify)`).
- Lists/terms: `PL_get_list_ex(ld, tail, head, tail)`, `PL_unify_list_ex(ld, tail, head, tail)`, `PL_unify_nil(ld, t)`, `PL_copy_term_ref(ld, t)`, `PL_new_term_ref(ld)`, `PL_is_functor(ld, head, mk_sym(T,:-), 1)` (and `:+`), `_PL_get_arg(ld, 1, head, head)`, `PL_is_variable(ld, t)`.
- Predicate lookup: `name, arity, m2 = get_functor(gd, ld, head, m.index, 0, GF_NAMEARITY)` (arity -1: error raised, return false; m2 is a module INDEX; `m != m2` -> permission error external_procedure); `proc = lookupBodyProcedure(gd, name, arity, m)::Procedure{T}` (never nothing: the `else return false` arm is unreachable, say so); `getProcDefinition(proc)` is `proc.definition` (pl-comp.jl:3493 note); `(def.flags & P_THREAD_LOCAL) != 0`.
- unify_modified: `unify_definition(gd, ld, ctx::module_t, head, def, 0, GP_HIDESYSTEM | GP_NAMEARITY)`; `contextModule(environment_frame)` is `gd.modules[contextModule(gd, ld, ld.environment_frame)]`.
- Frame guard: `ld.transaction.generation != 0` (gen_t) is `LD->transaction.generation`; thread id `ld.thread_info.pl_tid`.
Function list with the DECIDED translation:
1. `new_wait_area()` = `thread_wait_area()`; `free_wait_area(wa)` = `cv_destroy(wa.cond)` (mutex delete: nothing); `free_thread_wait(ld)`: if `ld.thread_waiting_for !== nothing` set it nothing and `empty!` its channels (discardBuffer).
2. `ensure_wait_area_module(gd, m)::Bool`: `m.wait === nothing` -> make `wa = new_wait_area()`, then check-and-set under `PL_LOCK(gd, L_MISC)` (DIVERGES: not a compare-and-swap: an `@atomic` field would break the deepcopy of gd_template.jl; the loser calls `free_wait_area`). Returns true (PL_no_memory has no branch).
3. `ensure_waiting_for(ld)::Bool`: `ld.thread_waiting_for === nothing` -> `thread_wait_for{T}()`.
4. `register_waiting(gd, m, ld)`: `c = twf.registered`; if nothing make `thread_dcell(ld, nothing, nothing)`, link at the tail of `m.wait` under `PL_LOCK(gd, L_MISC)`, store in `twf.registered`; return c. `unregister_waiting(gd, m, ld)`: unlink under L_MISC, `twf.registered = nothing` first (upstream order), `free` is nothing.
5. `add_wch(ld, wch)`: `wch.signalled = false`, push a COPY (new `thread_wait_channel{T}` with the same fields; `addBuffer` copies) onto `twf.channels`; true. `add_wait_for_module(ld, m)`: channel type TWF_MODULE, obj m, generation `m.last_modified`, `m.flags |= M_WAITED_FOR`.
6. `thread_wait_preds(gd, ld, m, preds)`: as C 6330-6372: flags `TWF_ASSERT|TWF_RETRACT`; `-(X)` clears TWF_ASSERT, `+(X)` clears TWF_RETRACT, then `get_functor`...; `wch.generation` = the DEFINITION's last_modified: the definition has NO `last_modified` field in this kernel (pl-proc.jl:548 `setLastModifiedPredicate!` raises the MODULE's `last_modified` only: DIVERGES, use `gd.modules[def.module_].last_modified` through ONE helper `_wait_def_last_modified(gd, def)`; consequence: `unify_modified` reports every waited predicate of a module whose any predicate changed; PIN IT IN A TEST with a comment; the real fix is a `definition.last_modified` field, pl-proc.jl, a later step). `def.flags |= P_WAITED_FOR`.
7. `unify_modified(gd, ld, t)`: as C 6385-6408.
8. `wait_filter_satisfied(ld)`: read `twf.signalled`, clear it, return the old value.
9. `signal_waiting_thread(gd, ld_target, wch)::Int`: C 6571-6622; `m = gd.modules[def.module_]` for TWF_PREDICATE; compare `ch.obj === def` / `=== m`; `(ch.flags & wch.flags) != 0`; the `default: assert(0)` arms are `error(...)`; `twf.signalled = true` when done. The caller of c.ld asserts the type: `c.ld::PL_local_data{T}`.
10. `updating(ld, m)`: walk `twf.updating` chain, `mc.module_ === m`.
11. `signal_waiting_threads(ld, m, wch)::Int`: `lock_ = twf === nothing || twf.registered === nothing`; `updating` -> 0; lock `m.wait.mutex` if lock_; loop `c = wa.w_head ... c.next`; `done != 0 && cv_broadcast(wa.cond)`; unlock in finally.
12. `wakeupThreadsModule(ld, m, wflags=0)` and `wakeupThreads(ld, def, wflags)` (pl-thread.h:477-503 macros; marker `# PORT: pl-thread.h wakeupThreadsModule`): `m.wait !== nothing && m.wait.w_head !== nothing` -> a channel TWF_MODULE/TWF_PREDICATE with obj and flags, `signal_waiting_threads`. NOT wired into `setLastModifiedPredicate!` (pl-proc.jl, the producer): without it thread_wait wakes by thread_update/2 and by the retry slice (CV_MAYBE re-runs the goal every `retry_every` s). List this as OWED.
13. `thread_wait/2` (`pl_thread_wait2_va`, C 6446-6531): order as upstream: strip module, process_deadline_options(want_retry=false), scan options, `mname` -> lookupModule, `modified` must be unbound (uninstantiation error) then `Mark`, transaction check, ensure_waiting_for + ensure_wait_area_module, `registered !== nothing` -> "recursive call" permission error, `wait_preds`, `db == true || isempty(channels)` -> add_wait_for_module, `twf.signalled = false`, lock, loop (C 6495-6529: `ign_filter` starts true; `(ign_filter || wait_filter_satisfied(ld))` guards the `rc = (modified==0 || unify_modified) && callProlog` and the `|| PL_exception(ld,0) != 0` break; `Undo!` if modified; `register_waiting`; `ign_filter = false`; cv_timedwait; CV_INTR: `PL_handle_signals(ld) >= 0` continue else rc=false break; CV_TIMEDOUT rc=false break; CV_MAYBE `ign_filter = true` then continue; CV_READY continue), unlock in finally, then `unregister_waiting` and `empty!(twf.channels)` on every path (the `goto out` of a failed `thread_wait_preds` too: use a `proceed` flag, no @goto across try). DIVERGES: DEBUG output omitted; the Mark is local.
14. `thread_update/2` (`pl_thread_update2_va`, C 6663-6710): `lock_` is read BEFORE ensure_waiting_for; strip module, scan options, notify must be `broadcast` or `signal` else domain_error(notify_option, Notify); mname; ensure_*; `wakeupThreadsModule(ld, module, 0)`; lock if lock_; push a `module_cell{T}(module, twf.updating)`, `callProlog`, pop in a `finally` (DIVERGES: upstream has no unwind; a Julia exception must not leave the cell); `rc` -> `cv_broadcast`/`cv_signal(wa.cond)`; unlock in finally.
No blocking piece is refused: the wait is real (`cv_timedwait` over `Threads.Condition`). No NotPortedError is needed for this group; if the thread-id/alert side is wanted later it is `alert_cv`'s.
### 2c. Manifest (test/static_analysis_manifest.jl, after the THR-A25 rows, ~line 1055): one row per function with its arg-type tuple (`GD`, `LD`, `T` aliases as the A25 rows use; `LK.pl_thread_wait2_va, Tuple{LD, Int, Int, LK.control_t{T}}`), the new `cv_timedwait` row with `Nothing`, and ONE row `(Base.Enums._enum_hash, Tuple{LK.twf_type, UInt64}, false)` next to the other `_enum_hash` rows (~line 6532-6539). The constructors (`thread_wait_area()`, `thread_wait_for{T}()`, `thread_wait_channel{T}()`) may need rows too if check names them.

## PIECE 3: test + mutants (after piece 2 is committed)
- test/core_lang/test_thra26_swipl.jl, header `# TERM TYPES PER CHUNK: REFERENCE ...` copied from test/core_lang/test_thra24_swipl.jl; a testset per function. Ideas: new_wait_area/free_wait_area (fields, cv_destroy); ensure_* (idempotent, module.wait made once, ld.thread_waiting_for made once); register/unregister (head/tail/next/prev of a 3-thread chain, double register returns the same cell, unregister of head/middle/tail); add_wch copies (signalled reset, later mutation of the argument not seen); add_wait_for_module sets M_WAITED_FOR; thread_wait_preds (`[a/1, +b/2, -c/0]` flags 3/1... masks, P_WAITED_FOR set, an external `m2:p/1` permission error, a thread_local predicate permission error); unify_modified (pin the module-level generation divergence with a comment); signal_waiting_thread (channel types, flag masks, a transaction-ld returns 0, done sets twf.signalled); updating; signal_waiting_threads (lock arm with `registered`); thread_wait/2 end to end through the engine: success at once, `timeout(0.2)` fails on a false goal, `modified(M)` bound to the changed predicate list, `thread_update/2` from a second task wakes a waiter (expected values from swipl where it can be queried: `swipl -g ... -t halt`; else hand-written with a comment); error terms (in transaction, recursive call, notify domain error, modified not unbound).
- tools/mutants/THRA26.py (every `old` once in src/pl-thread.jl: count with python3 -I; unique ids; `python3 -I tools/mutate_ci.py plan tools/mutants/THRA26.py` exit 0; <= 256 rows); TARGETS list the new test AND every test that reaches the mutated code (test_thra24_swipl.jl/test_thra25 if they call cv_timedwait/PL_LOCK paths; the message-queue tests call `cv_timedwait`: test_mutex/queue files for the `Union{Nothing,...}` edit).
- Cost rows 3.0 for the new test in test/pkgtest_costs.tsv and test/unit_costs.tsv as THR-A24 did; wire the test file into the runner list the way test_thra24_swipl.jl is.

## RISKS / UNVERIFIED (nothing was run)
- `module_t{T}(...)` 19-argument convenience constructor beside the default 20-argument one: a method-overwrite or ambiguity would show at load; pl-modul.jl:239 is the only caller. Adding `wait` last keeps the default constructor's order.
- deepcopy of a database (gd_template.jl) with a module whose `wait` holds a `ReentrantLock` and registered cells (ld): fine when no thread waits; a template taken while a thread waits would deep-copy the waiter's local data (should not happen).
- `thread_wait_channel.obj::Union{Nothing,module_t{T},definition{T}}`: `module_t{T}` is defined above and `definition{T}` earlier: order is right in pl-incl.jl by construction, load is unverified.
- The definition has no last_modified (above): the one behavioural difference to upstream; a definition-level generation needs a `definition` field and pl-proc.jl changes.
- `PL_scan_options` returns a Union-typed vector: the `::Bool`/`::Int`/`::T` asserts of piece 2 are unverified.
- A struct change (PL_local_data, module_t): the warm daemon restarts on the first run; the precompile/sysimage may need a rebuild.

## GATE STEPS OWED (all of them: nothing run so far)
fmt (`tools/warm.sh fmt`); `tools/warm.sh check`; the new test file on all three term types (`warm.sh file <f>`); test/test_type_discipline.jl; `tools/pkgtest_way.sh test/core_lang/test_thra26_swipl.jl` (one at a time); push `mutants/THRA26` at the WIP SHA once the list exists; branch-gate-free per D-1127 (check + per-file + scans); term-scan grep (`the D-0164 term list`) over diff and message; then `gate/<step>` and `mutants/THRA26` at the SAME SHA. No daemon was used or held by this agent.

## THR-A27 STATE (piece 2 DONE: the code; nothing run, no julia, no daemon used or held)
Commits on wip/thra3 (on top of 2c99e130d), each with its manifest rows:
- c2064cf46 `cv_timedwait` takes `queue::Union{Nothing, message_queue{T}}` (comment extended) + manifest row with `Nothing`.
- fe4e4fa94 section "THR-A26" of src/pl-thread.jl (before `# PORT: ... BeginPredDefs as PL_predicates_from_thread`): new_wait_area, free_wait_area, free_thread_wait,
  ensure_wait_area_module (check-and-set under L_MISC, DIVERGES), ensure_waiting_for, register_waiting, unregister_waiting, add_wch (pushes a copy), add_wait_for_module,
  `_wait_def_last_modified` (ORIGINAL helper: the module's generation, DIVERGES), thread_wait_preds, unify_modified, wait_filter_satisfied. Manifest rows + `_enum_hash` for `twf_type`.
- ac4140c6a signal_waiting_thread(gd, ld, wch), updating(ld, m), signal_waiting_threads(ld, m, wch), wakeupThreadsModule(ld, m, wflags), wakeupThreads(gd, ld, def, wflags).
- a2584c129 `thread_wait_options`, `pl_thread_wait2_va`, `thread_update_options`, `pl_thread_update2_va`; BOTH REGISTERED in `PL_predicates_from_thread` with
  `PL_FA_VARARGS | PL_FA_TRANSPARENT` (upstream `META`, pl-thread.c:8893-8894) and the table's DIVERGES/docstring extended. (The A26 handoff said "not in the table"; the A27 brief said register: registered.)
Signatures differ from the design above only here: `thread_wait_preds(gd, ld, m, preds)`, `signal_waiting_thread(gd, ld, wch)` (gd for `gd.modules[def.module_]`), `wakeupThreadsModule(ld, m, wflags=UInt32(0))`
(the manifest names the 3-argument form), `wakeupThreads(gd, ld, def, wflags)`, `updating(ld, m)`, `unify_modified(gd, ld, t)`, `register_waiting/unregister_waiting(gd, m, ld)`.

### Risk spots (nothing was loaded: the first run may show any of these)
1. `PL_scan_options` result types: `vals[k]::Int/Float64/T` asserts, `vals[1] === true`; `OPT_BOOL` for `db` assumed to give `nothing` when absent.
2. `thread_wait_preds` copies upstream's loop: `PL_get_list_ex` returns false on a non-list AFTER raising the type error and the function answers `true`; thread_wait then goes on with the
   exception pending (callProlog may assert on a pending exception: a test with `wait_preds(foo)` shows it; if it asserts, that is a faithful-port finding, report it, do not hide it).
3. Registration: the table now holds two more `PL_extension`s; anything that counts the thread predicates (CODEMAP, a test of `PL_predicates_from_thread`, `_extension_sigs` row at manifest ~4930) may need a number changed.
4. `get_functor(gd, ld, head, m.index, 0, GF_NAMEARITY)` returns the module INDEX as 3rd value: compared with `m.index`; `gd.modules[mi]` for the strip result likewise (as the handoff said; unverified).
5. `Mark(ld)`/`Undo!(ld, mk::mark)` with a local mark inside a `PL_FA_VARARGS` foreign frame: `Undo!` after `callProlog` may need the foreign frame's term references to be below the mark (term refs made after `Mark`: `unify_modified` makes `head`/`tail`).
6. `signal_waiting_threads` locks `m.wait.mutex` only when this thread is not registered (as C); the cond's lock IS that mutex, so `cv_broadcast`'s `notify(cond; all=true)` needs the lock held: with `lock_` false the thread is inside its own `thread_wait` loop holding it (registered implies it holds `wa.mutex` of its OWN module; if it updates a DIFFERENT module `m`, `lock_` is false and `m.wait.mutex` is NOT held: `notify` on a `Threads.Condition` then throws "concurrency violation"). Same in `thread_update` with `lock_` false. Upstream has the same shape (pthread allows an unlocked broadcast). If the test shows the error: take `m.wait.mutex` when `!islocked-by-this-task` (`lock(m.wait.mutex)` is reentrant, so simply always locking is safe) and name it a DIVERGES.
7. `ensure_wait_area_module` L_MISC check-and-set; `register_waiting` links under L_MISC but `signal_waiting_threads` walks `w_head` under `wa.mutex` only (as C).
8. The definition-level generation: `unify_modified` reports ALL waited predicates of a module once any predicate of the module changes. A test must PIN this with a comment (`thread_wait/2 modified(M)`), the swipl answer being the single changed predicate.

### OWED
- THR-A28: test file test/core_lang/test_thra26_swipl.jl (ideas in PIECE 3 above, plus the risk spots 2 and 6 as tests), tools/mutants/THRA26.py (every `old` once in src/pl-thread.jl; TARGETS: the new test, the test files that call `cv_timedwait`
  (message-queue tests, thra24/25) and any that read `PL_predicates_from_thread`), cost rows 3.0 in test/pkgtest_costs.tsv and test/unit_costs.tsv, runner-list wiring as test_thra24_swipl.jl.
- The producer side: `setLastModifiedPredicate!` (src/pl-proc.jl:548) must call `wakeupThreads`/`wakeupThreadsModule` (upstream pl-proc.c does); and a `definition.last_modified` field (then `_wait_def_last_modified` becomes `def.last_modified`).
- Gates (all of them, nothing run): fmt, `tools/warm.sh check` (includes the Pkg.test-way run; first run restarts the daemon: struct changes in PL_local_data and module_t), the new test on all three term types, test/test_type_discipline.jl,
  `tools/pkgtest_way.sh <file>` one at a time, push `mutants/THRA26` at the WIP SHA, term-scan grep, then `gate/<step>` and `mutants/THRA26` at the SAME SHA.
- Daemon: none held by this agent (lanes.conf is the dispatcher's).

## THR-A28 STATE (agent a8aac58, forced hand-back at 152k context, nothing run)

Done: swipl 10.1.20 probe of the wait/update arms, evidence/THR-A26/probe_wait.pl and probe_wait.out
(cases w01-w32, u01-u15, e01-e05, g01-g03; each case run in its own process with a 20 s limit).
NOT done: test/core_lang/test_thra26_swipl.jl, the two cost rows, tools/mutants/THRA26.py, the final handoff block.

Design settled for the test file (next agent writes it, one piece per agent):
- Header `# TERM TYPES PER CHUNK: REFERENCE ...`, helpers copied from test_thra24_swipl.jl
  (`_CTX`, `_call(ld, f, args...)`, direct `f(ld, t0, n, _CTX)` calls; goals resolve through callProlog in an unbooted gd,
  where true/fail/atom/1/thread_peek_message/2/thread_send_message/2/message_queue_create/1 are built-in).
- thread_wait/2 on an already-true goal with each option; short timeouts everywhere; concurrency by @async on one thread,
  bounded timedwait polling, second engine PL_local_data{_P}(gd) with ld2.GD = gd and an open foreign frame
  (TLD_set_LD writes task_local_storage()[PL_ldata]).
- Module-level generation divergence pinned in a test: `_wait_def_last_modified(gd, def)` returns the module's last_modified,
  so unify_modified reports ALL waited predicates of a module once any one changes; upstream reports only the changed
  definition (per-definition last_modified). Checklist line owed in the final handoff block.
- Nested thread_wait inside thread_update hangs in swipl (probe rc=124); not tested; the Julia ReentrantLock would not hang (known difference).
- thread_local in wait_preds: 10.1.20 has no such permission error (w29), so hand-write from the C with a comment why.
Unverified (to list in the final block): wait_preds(foo) pending exception path; PL_scan_options result type asserts; exact
formal/context of Julia errors for w14/w15/w24/w26 and the 'in transaction' / 'recursive call' messages; the unlocked notify
raising ConcurrencyViolationError when a registered signaller updates another module without that module's lock;
the second-engine @async setup; Mark/Undo! inside a varargs foreign frame.
Producer side (setLastModifiedPredicate! calling wakeupThreads) is OWED, so predicate-channel-only waiters are tested only through a direct wakeupThreads call.
Mutant file: format of tools/mutants/THRA24.py; TARGETS = new test + every older test reaching cv_timedwait/PL_LOCK paths this step
changed (check with git grep -l over named test files); each `old` once in src/pl-thread.jl (python3 -I); no row that can hang.
Gate steps owed: fmt; check with the Pkg.test-way run; the test on all three term types; type_discipline; pkgtest_way; mutants push;
term-scan grep; gate/ push at the same SHA (the first run restarts the daemon: struct change).
No daemon used or held.

## THR-A28 PIECE 3a STATE (test file written, nothing run, no daemon used or held)
test/core_lang/test_thra26_swipl.jl (testsets r01-r09b, r10, r10b, r10c, r11, r12 x2 (broadcast, signal), r12b, r12c, r12d) and the cost rows (pkgtest_costs.tsv, unit_costs.tsv) are committed. NOT written: tools/mutants/THRA26.py (next piece), the checklist line for the module-level generation divergence.
Known differences named in the test header: nested thread_wait/thread_update hang in swipl (w28, u12-u14, not tested); thread_local wait_preds (w29) hand-written from the C; module-level generation pinned in r05 and r12d; w07/w31 pending-error rows guarded (r10c); throw(oops) goals not tested (w17, u10).
Unverified (the first run shows them): goals `true/fail/thread_peek_message/2` as built-ins of an unbooted gd; `lookupBodyProcedure(gd, name, arity, m)` argument order; `TLD_set_LD` inside an `@async` task and whether a task shares its parent's slot; second engine `PL_local_data{_P}(gd)` with `ld2.GD = gd`; the formal of the errors w14/w15/w24/w26 and uninstantiation (as the probe); r09b (registered caller on ANOTHER module: expects count 1, may throw ConcurrencyViolationError: a finding, fix = always take m.wait.mutex); that `callProlog` survives a pending exception (r10c); the exact existence_error of an undefined procedure and of an unbound goal; `PL_scan_options` accepting an integer for OPT_DOUBLE (timeout(0) is an integer, retry_every/timeout elsewhere floats); the timing bounds (>= 0.09 s, 0.19 s, 0.29 s).
