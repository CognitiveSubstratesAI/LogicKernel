# PICK S02 handoff (branch wip/s02-thread, 16 names of STACKPLAN278 column 3 = S02)

Names now on the stack tip: 8 of 16 (register_event_function, PL_thread_at_exit, unalloc_mutex_symbol, halt_grace_time, PL_yielded,
sizeof_thread, thread_size_property, sizeof_local_definitions). Left: the 7 engine predicates (BLOCKED, design in design_engine_predicates.md) and free_mstate (decision B recommended there).
Edit-only: nothing run (no fmt, check, per-file, pkgtest_way).

## Picked (commit on the tip)
- 8ad4b26af (cherry-pick -x of 657aede89, partial): register_event_function, PL_thread_at_exit, the event_function struct, the
  C-function branch of call_event_list, event_hooks.functions. Conflict in pl-thread.jl / manifest / architecture.md: the old-model
  hunk of 657aede89 (`_create_engine`, `_destroy_engine!`, `thread_init_goals!`) was DROPPED, only the PL_thread_at_exit block and its
  manifest row kept; architecture.md kept the tip's line.
- 40b02037e: marker `# PORT: pl-mutex.c unalloc_mutex_symbol as MutexFreeHook` (+ DIVERGES line, text of b29b696ef) on the tip's existing
  `MutexFreeHook` call method (body already on the tip, only the marker was missing).
- 178a45e2c: halt_grace_time (function text of eca954914, wip/measure-20) + manifest row. NOT taken from that commit: its exitPrologThreads
  rewrite (needs gd.thread.sem_canceled, EXIT_REQ_PROCESS, thread_exit_requested, PL_thread_raise(gd, i, sig); the tip has
  PL_thread_raise(ld, tid, sig)). The tip's exitPrologThreads! still does not call halt_grace_time.
- 4673d922c: PL_yielded design = f147fbaf2's: queryFrame field `yield_term` (after `exception`), `q.yield_term = 0` in PL_open_query, one more
  positional 0 in the pool constructor (src/pl-gc.jl, the only `queryFrame{T}(` call), manifest row. The tip had PL_can_yield already.
  GATE OWES a look at any other positional queryFrame constructor in test/ (grep found none).

## Piece 2 (this agent)
- 04cc3170b: sizeof_thread + thread_size_property over the tip's PL_thread_info (info is always a record; main keeps no local data, `ld` counts when it
  is main's own), `_thread_prop_call` fn 10 switched, manifest rows. The carriers' test file test_engines_swipl.jl is NOT on the tip (it needs the engine
  predicates), so the rows went into test/core_lang/test_thr_a3_class_a_swipl.jl (r12 size answer, r12b white-box sums with spares set apart, r13 enumeration
  now lists main:size and w7:size, w7 has 8 answers) and the mutants into tools/mutants/THR-A3.py (M34 reworded, M34b, M91-M103; TARGETS_A3 = the one file
  that calls thread_property; plan exit 0, every `old` once, checked with a script outside the repo). M21's `old` had to be lengthened (it matched the new code twice).
- 7be3d69fe: sizeof_local_definitions (the handoff's reason below was wrong: the tip's THR-T14 definition_chain IS upstream's chain, and getProcDefinitionForThread and
  sizeof_predicate are on the tip); sizeof_thread now counts the message queue (`sizeof_message_queue` over `_thread_queue`) and the local definitions. Only the argument
  stack and the tabling pool stay out. NO MUTANT ROW for those two terms: a row needs a localised predicate and a queued message (use the THR-T14 / THR-T8 builders); gate owes it.
- Design note for the 8 left: evidence/PICK-S02/design_engine_predicates.md.

## BLOCKED (11 names; sizeof_thread, thread_size_property and sizeof_local_definitions are resolved above)
- `$engine_create`, engine_destroy, engine_post (/2 and /3), engine_fetch, engine_next, interactor_post_answer,
  interactor_post_answer_nolock (carriers 583e2d20b, 2a0d5d74d; lineages 9367a4084/0b474a07c on measure-20): the bodies are written
  over main's old model (`_create_engine`, `_destroy_engine!`, `th.running`, `gd.thread.engines_created`, `thread_init_goals!`,
  `thread_symbol(gd, ld)`, `copy_debug_mode`, `destroy_interactor!(gd, th, gc)`), which the tip's THR-A24 replaced with
  PL_create_engine, PL_destroy_engine, activate_interactor/suspend_interactor, `interactor_mutex`, `thread_symbol(ld)`, `copy_debug_mode!`,
  `destroy_interactor!`/`done_interactor!`. A pick would duplicate thread_symbol, YIELD_ENGINE_YIELD, copy_debug_mode and make a second
  engine model. The tip's own note (pl-thread.jl, THR-A24 header (3)) says the engine predicates are "left to other lines". Needs a
  design decision (take: write the predicates over PL_create_engine/activate_interactor with the picks' bodies as the guide; not a pick).
  The old `make_engine_options` is already on the tip.
- free_mstate (e9904302c / bab5de200): the carrying body is `free_mstate!(pool::foreign_state_pool{mutex_prop_enum{T}}, idx)` of a
  pool-state `mutex_property/2`; the tip's pl_mutex_property2_va keeps its retry state as an Int (`_mpenc`) and has no pool state, so the
  function would be dead code behind a rewritten property predicate. Needs: the pool-state version of pl_mutex_property2_va (decision).
- sizeof_local_definitions (89c120798, THR-TL1 squashed commit of 40 files): needs `sizeof_predicate` and a `thread_local_definitions` VECTOR;
  the tip has THR-T14's `definition_chain` there. Not extractable without TL1. (SUPERSEDED: done in 7be3d69fe.)
- sizeof_thread, thread_size_property (190bc022e / 91ac65b3e): body uses `info.thread_data`, `_size_stack` (on the tip, pl-prims.jl:4659),
  `sizeof(PL_thread_info{T})`, PL_unify_int64; it leaves out message queue and local definitions (DIVERGES) which the tip's tprop_list
  comment says it wants (so entry 10 `size` stays `false` in `_thread_prop_call`). Doable as a next piece: take sizeof_thread and
  thread_size_property from 190bc022e, switch `_thread_prop_call` fn 10 to it, add the manifest rows and the test rows of
  test/core_lang/test_engines_swipl.jl (101+108 lines, mutants TH1E.py) - the tests need `unify_thread_status` return_value part, which the
  tip already has (`return_value` in pl-incl.jl:4094).

## Doubtful / notes
- `# PORT: pl-prims.c pl_statistics_ld` is a duplicate key on the tip (2 in src/pl-prims.jl, already at 3fb2f7f7c); origin/main has 14 duplicate keys, the tip 15.
- No mutant or test file touched; no mutant list to check.

## Gate owes
Piece 2: per-file run of test/core_lang/test_thr_a3_class_a_swipl.jl on all three term types (unrun; r12b asserts `==` sums: a field I assumed mutable is `global_spare`, `local_spare`,
`trail_spare` of PL_local_data, pl-global.jl:919-923); the Julia `sizeof` of the two mutable structs is taken as the carrier does; mutant rows for the queue/local-definition terms; THR-A3.py battery.
fmt, check (including Pkg.test way), per-file runs of the changed test files on three term types (none changed; test/foreign/test_query.jl
and any test that builds a queryFrame are the ones to run for 4673d922c), test_type_discipline, pkgtest_way, regenerate (port_inventory,
r2_owners, unit/pkgtest costs), tree-filter before gate push. The event picks: test/ has a file for pl-event; run it on three term types.
