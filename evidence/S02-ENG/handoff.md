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

## S02-ENG2 (pieces done: 2 of 3; the agent was cut at the 150k hook before the mutant list)
- Piece 1 = 93f11554c DOC: DIVERGES row on the cut branch of pl_mutex_property2_va (free_mstate, audit D-1461 item 2) and the sizeof_thread row now names
  `sizeStackP(&ld->stacks.argument)` and `ld->tabling.node_pool->size`. The repo keeps DIVERGES rows as `# DIVERGES` comments in src (no table file): done. Comment-only.
- Piece 2 = 701b5a90b TEST: NEW test/core_lang/test_s02_eng_swipl.jl (7 testsets r01-r07, patterned on test_thr_t13_class_a_swipl.jl: booted `_RDB()`, direct calls of the
  `pl_*_va` functions, engine goals `X-between(1,3,X)`, `fail`, `throw(oops)`, `engine_fetch(X)`, `catch(engine_next(H,_),error(X,_),true)` with H shared by ONE PutVarMap).
  Registration: files are DISCOVERED (test/runtests.jl); one cost row added to test/pkgtest_costs.tsv. NOTHING WAS RUN. Two assertions were added AFTER that commit
  (r03 `th.interactor_thread === nothing`, r04 the third argument of the existence_error is a blob), committed with this handoff.
  Doubtful, to read at the first run: `LK.is_blob` on the term types (used on `lk_answer` results), `th.info.thread_data.stacks_limit == 1_000_000` for `stack_limit(8000000)`
  (THIS line's bytes/8 rule, not C), between/3 answering PL_S_LAST at 3, catch/3 exiting deterministically (r05 self-destroy asserts NOMORE), `_msg` reading the context message
  as an atom, permission_error(create, engine, eng) from aliasThread!, r06's nested engine (`engine_next` of another engine's blob inside an engine).
- Piece 3 NOT DONE: tools/mutants/S02ENG.py. The next agent writes it. FORMAT: copy tools/mutants/THRA24.py (header, `M(n, what, old, new, targets)`, `_ROWS`, `MUTANTS = [...]`, TARGETS list; check mutate_ci.py plan for the names it needs, e.g. ALLOC_TARGETS).
  TARGETS: test/core_lang/test_s02_eng_swipl.jl, test/core_lang/test_thra24_swipl.jl; rows in src/pl-error.jl (PL_existence_error3) also name test/core_lang/test_sortlist_swipl.jl and test/core_lang/test_dict_preds_swipl.jl (callers of PL_existence_error3: pl-list.jl:285, pl-dict.jl:947,1103); no other test file runs the statistics keys or the seven predicates.
  PLANNED ROWS (about 50, each killed by the testset named; every `old` must be counted once, use the trailing C comments or the next line to make it unique):
  create (pl_engine_create3_va, r02): `limit = min(stack ÷ 8,` -> `stack ÷ 4`; `if stack != 0` -> `== 0`; `new.stacks_limit = limit` dropped; `info.is_engine = true` -> false; `th.flags |= TH_IS_INTERACTOR` -> `|= zero(th.flags)`;
  `engines_created += 1` -> `+= 2` and `+= 0`; the alias type `mk_sym(T, :engine)` -> `:thread`; the alias-branch `destroy_interactor!(gd, th, false, false)` dropped (context lines: it is followed by `return FFALSE` + `end` + `end` + the `if !_unify_handle_id`); the uninstantiation test `PL_exception(ld, 0) == 0` -> `!= 0`;
  `_PL_get_arg(new, 1, t, argv) &&` -> `2`; drop `| PL_Q_EXT_STATUS`; `PL_set_engine(me)                           # PL_set_engine(me, NULL)` dropped (followed by `else` at 4 spaces; destroy_interactor! has the same text with `;`); `mk_sym(T, :call)` -> `:ignore` (r03 fail goal).
  is_engine: `get_interactor(..., false)` -> `true`; `!== nothing` -> `=== nothing`.
  destroy (r05): `th.info === ld.thread_info` -> `!==`; `"destroy", "engine", A1)` -> `"resume"`; `th === nothing && return FFALSE` (in pl_engine_destroy1_va) -> `return FTRUE`.
  nolock (r03/r04): `&& th.interactor_package !== nothing` guard `&&` -> `||`; `th.interactor_query == 0` -> `!= 0`; `(th.flags & TH_INTERACTOR_NOMORE) != 0` -> `== 0`; `th.flags &= ~TH_INTERACTOR_NOMORE` dropped; `PL_existence_error(ld, "engine", ref)` -> `"thread"`;
  `th.interactor_package = PL_record(ld, package)` dropped; TRUE branch `r = PL_record(eld, th.interactor_argv)` -> `th.interactor_argv + 1` (use `if rc == PL_S_TRUE\n        r = ...` as context); LAST `th.flags |= TH_INTERACTOR_NOMORE` -> `|= TH_INTERACTOR_DONE`; FALSE branch `th.interactor_query = 0` dropped, `done_interactor!` dropped, `return false` -> `return true`;
  EXCEPTION branch `&& PL_raise_exception(ld, ex)` -> `&& true`, and its `suspend_interactor` dropped; final `&& PL_unify(ld, term, t)` -> `&& true`; final `suspend_interactor(me, th)` dropped (22 spaces before the comment; the EXCEPTION one has 18).
  post_answer (r03/r06): `th === nothing && return false` -> `return true`; `"resume", ref)` -> `"post_to"`; `th.interactor_thread = nothing` dropped; `unlock(mutex)` of interactor_post_answer dropped.
  next/post/fetch: engine_next2 `A1, nothing, A2` -> `A1, nothing, A1`; post2 `th.interactor_package === nothing` -> `!==`, `PL_record(ld, A2)` -> `A1`, `"post_to", "engine", A1) ? FTRUE` -> `"resume"`, `_lock_interactor!(ld, th, "post_to", A1)` -> `"resume"`, its `unlock(mutex)` (the one after the permission_error line) dropped; post3 `A1, A2, A3)` -> `A1, nothing, A3)`;
  fetch1: `if info.is_engine` -> `!info.is_engine`; `th.interactor_package !== nothing        # if ( th->interactor.package )` -> `===`; `th.interactor_package = nothing         # th->interactor.package = 0` dropped; `:delivery` -> `:delivered`; `_unify_handle_id(ld, exv + 1, info) &&` -> `true &&`; the message text -> "Use engine_post/2";
  `_unify_handle_id`: `info.alias !== nothing ? info.alias::T : th.symbol::T` -> `th.symbol::T`; `_lock_interactor!`: `PL_permission_error(ld, op, "engine", ref)` -> `"thread"`; (the `islocked(m) && m.locked_by === current_task()` test and `return false` must NOT be mutated: the mutant would call the running query again: a hang risk);
  swi_statistics (src/pl-prims.jl): `ts.engines_created - ts.engines_finished` -> `+`; `_query_gd(ld).thread.engines_created` -> `engines_finished`; src/pl-error.jl: `swi, pred, arity, msg)` -> `swi, "", 0, "")` and `obj, in\n    )` -> `in, obj` (targets add the sort and dict files);
  registration: `PL_extension("engine_post", 3, pl_engine_post3_va, PL_FA_VARARGS)` arity 3 -> 2 (r01 counts one of each), `engine_fetch` flags -> 0.
  NOT MUTATED, to name in the list header: `copy_debug_mode!(eld, me)` (both engines have equal debug modes: equivalent), `th.flags |= TH_INTERACTOR_DONE` in the NOMORE branch (done_interactor! set it already: equivalent), `destroy_interactor!(gd, th, false, true)` last argument (the mutex object is dropped right after: equivalent), the `catch` + `rethrow()` of PL_next_solution and the default (unknown code) branch (no row reaches them), `PL_resource_error` no-memory branch, `PL_erase`, the `islocked`/`locked_by` test of `_lock_interactor!` (hang risk), `th.interactor_thread = thread_symbol(ld)` (not read), the destroy `_lock_interactor!` op string (a refusal there needs engine A to destroy engine B while the task holds B's lock: not in the rows).
  Then: `python3 -I tools/mutate_ci.py plan tools/mutants/S02ENG.py` must exit 0; write your own row checker in the scratchpad (old counted once in its file, new != old, ids unique, <= 256).
- Gate owes (in addition to the list above): the per-file run of test_s02_eng_swipl.jl on all three term types FIRST (nothing of it has run: expect to fix expected values), then pkgtest_way.sh on it; test_type_discipline; `mutants/S02ENG` push at the WIP SHA once the list exists.

## S02-ENG3 (piece 3 of 3: the mutant list; commit 45743b572)
- tools/mutants/S02ENG.py: 77 rows (ids ENG-M1..ENG-M77); `python3 -I tools/mutate_ci.py plan tools/mutants/S02ENG.py` exit 0; own checker (python -I): every `old` occurs
  exactly once in its file, new != old, ids unique, <= 256. Files: src/pl-thread.jl 73 rows, src/pl-prims.jl 2 (engines, engines_created), src/pl-error.jl 2 (PL_existence_error3).
  Nothing was run (edit-only); the verdicts come from the battery.
- TARGETS (list): test_s02_eng_swipl.jl, test_thra24_swipl.jl, test_sys_swipl.jl, test_sortlist_swipl.jl, test_dict_preds_swipl.jl. Engine rows: the first two; statistics rows: the
  engine test and test_sys_swipl.jl (the only other file that reads the keys; it checks types only, so those rows depend on r07); PL_existence_error3 rows: engine, thra24, sort, dict.
- Blind rows (named in the list header, no mutant): copy_debug_mode!; `th.flags |= TH_INTERACTOR_DONE` in the NOMORE branch (equivalent); the last argument of
  `destroy_interactor!(gd, th, false, true)` (equivalent); the catch/rethrow, the default (unknown code) branch and the yield branch of nolock (not reached); PL_resource_error,
  PL_erase, `th.interactor_thread = thread_symbol(ld)`; the whole `islocked`/`locked_by`/`lock(m)` test of `_lock_interactor!` (a mutant would run the engine's running query again
  or wait on its own lock); the op string "destroy" of the lock in engine_destroy; the predicate name and arity in engine_fetch's error context (the test reads the message only).
- To read at the first battery: M16 (no PL_Q_EXT_STATUS) and M18 (ignore/1 for call/1) assume r03 sees the change; M2 (inverted stack test) gives the engine limit 0, which may end as a
  Julia error instead of a failed assert (still a kill). The PL_existence_error3 rows survive unless the sort/dict tests read the existence_error/3 formal.
- PUSH LINE (only together with the gate branch, at the same SHA): `git push origin HEAD:refs/heads/mutants/S02ENG`. The gate owes the first per-file run of test_s02_eng_swipl.jl
  (three term types; expect to fix expected values: the doubtful list above), then pkgtest_way.sh on it, test_type_discipline, fmt, check.
