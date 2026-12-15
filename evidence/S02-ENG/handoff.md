# S02-ENG handoff (branch wip/s02-thread)

names written: 7 of 7 (code commit 550b240ca; edit-only, nothing run). Tests and mutants: NOT written yet (next piece, a new agent).

## Written (src/pl-thread.jl, block "S02-ENG" before attachConsole)
`$engine_create` (pl_engine_create3_va), engine_destroy (pl_engine_destroy1_va), engine_next (pl_engine_next2_va), engine_post/2 and /3
(pl_engine_post2_va, pl_engine_post3_va: ONE C name, two markers `engine_post as ...`, the same shape as thread_get_message), engine_fetch
(pl_engine_fetch1_va), interactor_post_answer, interactor_post_answer_nolock. All registered in PL_predicates_from_thread (PL_FA_VARARGS),
plus is_engine/1 (its function was on the tip, unregistered). `$engine_create` mirrors C: PL_create_engine(ld, attrs) -> is_engine -> create_thread_handle
(which makes the engine mutex) -> TH_IS_INTERACTOR -> engines_created -> aliasThread! -> id -> record goal -> PL_set_engine(new) ... PL_open_query -> PL_set_engine(me).
Other edits: thread_state.engines_created (pl-incl.jl, constructor gets one more 0), statistics engines/engines_created read it (pl-prims.jl swi_statistics),
PL_existence_error3 takes optional pred/arity/msg (pl-error.jl, manifest row for the 7-arg method), manifest rows (10), r2_owners rows for $engine_create/3,
engine_next/2, is_engine/1 deleted.
Helpers (ORIGINAL, no PORT marker): `_unify_handle_id(ld, id, info)` and `_lock_interactor!(ld, th, op, ref)`.

## Decisions taken (audit D-1461 item 2)
- D1: `_lock_interactor!`: `islocked(m) && m.locked_by === current_task()` -> permission_error(op, engine, Ref), else `lock(m)` (waits, as upstream). op = destroy / post_to / resume.
  engine_destroy keeps upstream's first test `th.info === ld.thread_info` -> permission_error(destroy,...) BEFORE the lock. Unlock by try/finally (interactor_post_answer, engine_post/2), by `destroy_interactor!(..., unlock=true)` for engine_destroy.
- D2: PL_thread_attach_engine/initialise_thread run NO `$thread_init` goals on this line (the same as thread_create): stated in the block DIVERGES (3), not a refusal.
- free_mstate: NOT done here: DIVERGES row on the cut branch of pl_mutex_property2_va (pl-mutex.jl:861) is still owed (not part of the 7; no marker text written).
- sizeof_thread: argument stack and tabling node pool stay out; the DIVERGES row naming that is NOT yet written (owed).

## Doubtful points (for the gate)
1. `unify_thread_id` of this line answers alias else INTEGER id (no blob); for engines the handle must be unified (get_interactor wants a blob or an alias), so
   `_unify_handle_id` (C's body over create_thread_handle; name = info.alias else th.symbol) is used in `$engine_create` and engine_fetch's error. Not changed globally (thread_self etc.).
2. copy_local_data! of the tip does NOT copy the standard streams (comment there: "left to the file step"): an engine goal that writes may find no user_output. Tests must not write.
3. `new.stacks_limit = limit` set after PL_create_engine (copy_local_data! does not copy it; PL_thread_attr.stack_limit is bytes, ld.stacks_limit positions).
4. interactor_post_answer_nolock: a Julia error from PL_next_solution suspends the engine and rethrows (ORIGINAL guard); the default (unknown code) branch suspends first, then raises in the caller (named in the DIVERGES). The yield branch is written faithfully with PL_yielded(eld, q); engine_yield/1 itself is not on the tip, so rc==256 cannot occur yet.
5. `me = ld` (the passed calling engine) where C reads LD; suspend_interactor(me, th) re-sets the task slot to ld.
6. `m.locked_by` is a field of ReentrantLock (1.13.4 base/lock.jl:50), read plainly as base does; if a gate shows it moved, replace by a flag.
7. Marker text: `# PORT: pl-thread.c interactor_post_answer` is a prefix of `...interactor_post_answer_nolock`, and `engine_post as` appears twice (two arities): the same shapes the carriers/thread_get_message have.
8. thread_state positional constructor: only src/pl-incl.jl; grep of test/ found no other caller (not searched under test/*/ deeper than the names thread_state{).

## Owed (next agent, in order; D3: tests and mutants are TWO more commits)
- Test commit: new file test/core_lang/test_s02eng_swipl.jl (style of test_thra24_swipl.jl: it builds engines/handles by hand; read it) on three term types: $engine_create (answer/alias/stack_limit/uninstantiation error/second alias taken),
  engine_next sequence TRUE/LAST/FALSE/exception, engine_post/2 + engine_fetch + permission post_to on a second post, engine_post/3, engine_destroy (and destroy on itself: permission_error destroy),
  nested resume -> permission_error(resume), statistics(engines_created/engines). Expected values: what the C source fixes (no swipl oracle here), comment why. No output from engine goals (doubtful 2).
  Add the file to test/runtests list if the layout needs it (check how test_thra24_swipl.jl is listed).
- Mutant commit: tools/mutants/<new list>.py (<=256 rows, unique ids, new != old, `old` once in its target, TARGETS = every file that runs the mutated code: the new file, test_thra24_swipl.jl (done_interactor!, destroy_interactor!, get_interactor), any test of statistics); `python3 -I tools/mutate_ci.py plan <file>` exit 0.
- free_mstate DIVERGES row on pl_mutex_property2_va; sizeof_thread DIVERGES row (argument stack, tabling node pool out).
- Gate owes: fmt, check (with the Pkg.test way run), per-file runs on three term types of every changed test file, test/test_type_discipline.jl, tools/pkgtest_way.sh <file> one at a time, THR-A18 daemon first; test_statistics-type files for the engines/engines_created change; any test that calls PL_existence_error3 (sort/4) and swi_statistics; docs regenerate (port_inventory, r2_owners).
