# Design note: the 7 BLOCKED engine predicates of PICK S02, free_mstate, sizeof_local_definitions

Draft only, no code written. Tip = wip/s02-thread. Carriers: 583e2d20b (group 2 of the TH1 engines port: `$engine_create`, engine_destroy,
engine_post/2, engine_fetch) and 2a0d5d74d (group 3: engine_next, engine_post/3, interactor_post_answer, interactor_post_answer_nolock).
Both are written over main's old model (`_create_engine`, `_destroy_engine!`, `th.running`, `thread_symbol(gd, ld)`, `copy_debug_mode`,
`gd.thread.engines_created`); the tip's THR-A24 block (src/pl-thread.jl, header "(3) LEFT TO OTHER LINES") holds the engine as an interactor.
These are therefore NEW BODIES over the tip's functions, with the carriers as the guide for argument handling, errors and DIVERGES text.

## What the tip already has (do not write again)
`get_interactor(gd, ld, t, warn)`, `pl_is_engine1_va`, `make_engine_options` (a tuple, unscanned), `YIELD_ENGINE_YIELD`, `thread_symbol(ld)`,
`activate_interactor(th)`, `suspend_interactor(me, th)`, `PL_create_engine(ldmain, attrs)`, `PL_destroy_engine(e)`, `destroy_interactor!(gd, th, gc, unlock)`,
`done_interactor!(gd, th)`, `copy_debug_mode!(to, from)`, `copy_local_data!(ldnew, ldmain, attr)`, `PL_thread_attach_engine`, `create_thread_handle(gd, info)`,
`unify_thread_id`, `aliasThread!`, `PL_scan_options`, `PL_existence_error3`, `PL_record`/`PL_recorded`/`PL_erase`, `thread_handle.interactor_*`
(`query`, `argv`, `package`, `mutex`, `thread`), `gd.thread.engines_finished`.

## What the tip lacks (small, needed by the predicates)
1. `gd.thread.engines_created` (field of the thread state; `statistics(engines_created, _)` returns 0 today, src/pl-prims.jl:4813/4904).
2. `th.running` does not exist on the tip and is not wanted: the tip's model is `interactor_mutex` (a `ReentrantLock`, upstream `simpleMutex`).
   Decision D1 (below).
3. The thread-handle blob's `interactor_mutex` is created nowhere yet (no `$engine_create`): created in `$engine_create` (`simpleMutexInit`).
4. The registration of the seven in `PL_predicates_from_thread` (src/pl-ext.jl; the carrier 2a0d5d74d added 2 PRED rows) plus the owner rows.

## Per predicate (carrier body = guide; tip functions it calls)
- `$engine_create/3` (pl-thread.c:4097-4170). Guide: `pl_engine_create` of 583e2d20b (option handling, the stack limit in words `min(bytes/8, typemax>>8)`,
  alias, the goal record made in the caller's `ld` and read in the engine's, `PL_open_query(... PL_Q_CATCH_EXCEPTION|PL_Q_ALLOW_YIELD|PL_Q_EXT_STATUS ...)`).
  Tip calls: `PL_scan_options(ld, A3, 0, "engine_option", make_engine_options)`, `PL_thread_attr` (`stack_limit`, `alias` NOT passed: upstream
  aliases via `aliasThread!` after the handle), `PL_create_engine(ldmain, attrs)` (replaces `_create_engine`; it runs `PL_thread_attach_engine`
  and restores the creator), then `info.is_engine = true`, `create_thread_handle(gd, info)`, `th.flags |= TH_IS_INTERACTOR`, `th.interactor_mutex = ReentrantLock()`,
  `gd.thread.engines_created += 1`, `aliasThread!`, `unify_thread_id`, on failure `destroy_interactor!(gd, th, false, false)`, then `PL_set_engine`
  to the engine's data to build the query exactly as the carrier does (`WITH_LD(new)`), `PL_set_engine` back. Not in the carrier: `copy_debug_mode!`
  is done at post time, not here.
- `engine_destroy/1` (:4233-4247). Guide: `pl_engine_destroy`. Tip calls: `get_interactor(gd, ld, A1, true)`, the lock step of D1,
  `destroy_interactor!(gd, th, false, true)` (its `unlock` argument is the `engine_destroy` path: it unlocks what the predicate locked). The
  carrier's `th.running`/`th.info === ld.thread_info` refusal becomes the nested-lock test of D1 (permission_error(destroy, engine, E)).
- `engine_post/2` (:4437-4461). Guide: `pl_engine_post2`. Tip calls: `get_interactor`, the mutex lock of D1, `PL_record(ld, A2)` into `th.interactor_package`,
  unlock; `permission_error(post_to, engine, E)` when a package is already there.
- `engine_fetch/1` (:4473-4502). Guide: `pl_engine_fetch` (no tip function replaces it; `thread_symbol(ld)` is not used: it reads
  `symbol_thread_handle(gd, ld.thread_info.symbol)`; `PL_existence_error3(... "engine_fetch", 1, "Use engine_post/2,3")` on a miss). Needs nothing new.
- `engine_next/2` and `engine_post/3` (:4428-4433, :4465-4470). Guide: carrier 2a0d5d74d (`pl_engine_next`, `pl_engine_post3`: one line each over
  `interactor_post_answer`). No change.
- `interactor_post_answer/5` (:4402-4423). Guide: carrier's `interactor_post_answer`. Tip calls: `get_interactor`, the mutex lock of D1, `th.interactor_thread =
  thread_symbol(ld)` (NOT `thread_symbol(gd, ld)`), `interactor_post_answer_nolock`, `th.interactor_thread = nothing`, unlock.
- `interactor_post_answer_nolock/6` (:4293-4389). Guide: carrier's body for the five result branches (TRUE, LAST, FALSE, EXCEPTION, yield/default) and the
  `post_to` permission check. Tip calls replacing the carrier's inline lines: `activate_interactor(th)` (sets the engine's `has_tid` and
  `TLD_set_LD`) instead of `info.has_tid = true`; `copy_debug_mode!(eld, ld)`; `PL_next_solution(gd, eld, q)`; `PL_record(eld, th.interactor_argv)`;
  `done_interactor!(gd, th)` (replaces carrier `done_interactor!` + `PL_close_query`; it expects the engine to be current, so call it between
  `activate_interactor` and `suspend_interactor`, as upstream does); `suspend_interactor(me, th)` instead of `info.has_tid = false`. `me` is the caller's
  current engine (`PL_current_engine()` before `activate_interactor`). The yield branch: the tip has `PL_yielded` (picked in 4673d922c) so the
  carrier's `NotPortedError` for `rc == YIELD_ENGINE_YIELD` can be replaced by upstream's `suspend_interactor` + `PL_yielded(...)` handling; whether `engine_yield/1`
  itself exists on the tip must be read before (not checked in this piece): if not, keep the carrier's named refusal.

## Decisions needed
- D1 (one decision for all of engine_destroy, engine_post/2, interactor_post_answer): upstream locks `th->interactor.mutex` and WAITS when another thread runs the
  engine; on one thread that wait is a deadlock when the engine calls itself or its caller. Take: faithful `lock` when another task holds it; when the CURRENT task
  holds it (`islocked(m) && m.locked_by === current_task()` before `lock`) raise the carrier's permission_error (destroy / post_to / resume), a named DIVERGES (TH1),
  as both carriers do with `th.running`. The alternative (keep a `running` Bool beside the mutex) adds a field the tip does not have.
- D2: `$engine_create` goes with `thread_init_goals!`/the `$thread_init` hook and the thread events of the new engine (carrier says owner TH1 event table): the tip's
  `PL_thread_attach_engine` already runs `initialise_thread`; confirm it runs the init goals before the predicate is registered, else the carrier's named refusal of the init goals stays.
- D3: tests. The carriers' tests are in test/core_lang/test_engines_swipl.jl + tools/mutants/TH1E.py (not on the tip). Take both files from the carriers as one piece
  (tp rows for system_thread_id/size are already covered here by THR-A3 r12/r12b): they need all seven predicates and `engine_yield/1`'s VM yield rows fail until
  the VM step. Plan this as its own agent step (about 1 piece = $engine_create+destroy+post2+fetch, 1 piece = next/post3/post_answer(+nolock)).

## free_mstate (e9904302c / bab5de200)
The carrier is `free_mstate!(pool::foreign_state_pool{mutex_prop_enum{T}}, idx)` of a pool-state `mutex_property/2`. The tip's `pl_mutex_property2_va` (src/pl-mutex.jl:819)
keeps its retry state as an Int (`_mpenc`) and says "no foreign state to free" (:815). Decision needed: (A) port the pool-state version of `mutex_property/2` first
(about the size of one agent step: `mutex_prop_enum`, `foreign_state_pool`, the 4-arg retry), then pick `free_mstate!`; or (B) record `free_mstate` as DIVERGES (representation:
the Int state needs no free) with the marker on `pl_mutex_property2_va`'s cut branch (src/pl-mutex.jl:861, the line "free_mstate(state): nothing is held" already names it), as was done
for `unalloc_mutex_symbol` in 40b02037e. Recommendation: B, same as the earlier pick (no dead function).

## sizeof_local_definitions
RESOLVED in 7be3d69fe, no decision: the handoff's reason was wrong. THR-T14's `definition_chain` IS upstream's `DefinitionChain` (pl-thread.c:8182 walks
`ld->thread.local_definitions` and `getProcDefinitionForThread`), both on the tip; THR-TL1's vector is not needed for the size.
