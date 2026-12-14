# THREAD5 handoff (steps B and C done; edit-only, nothing run, nothing pushed)

Worktree /home/shivaji1012/code/lk-lane-s02, branch wip/s02-thread. Start 7df5e2eb2. Tip before this handoff commit: 60be18eb2 (the handoff is the next commit on top).
No Julia run, no daemon touched (daemon free: not known to this agent), nothing pushed, lanes.conf and the channel untouched.

## B. Mutex lanes: all 14 SHAs taken, in the order of the lane's own clock (one order swap, see below)
| lane SHA | new SHA | note |
|---|---|---|
| MUTEX1 1fb6ec62e | f47f7dd69 | conflict src/pl-mutex.jl (initMutexes: both sides kept, `MutexFreeHook{T}` as main's, `initMutexRef(gd.atoms)` call added; comment of main kept) |
| MUTEX1 f64bfec61 | 66a4f56ba | clean |
| MUTEX1 7aeab913d | e22ee1f21 | clean (test file) |
| MUTEX1 6b9f2b017 | 8de4b285e | clean (MUTEX1.py, 63 rows) |
| MUTEX1 7279d4e7e | a3ecdb46b | clean after the order swap |
| MUTEX3 bc18644c4 4d869b641 e4847e460 | (3 commits, b7e3c63a4 last) | clean; `initMutexRef(atoms)` in setupProlog before initDBRef (the C position of D-1447) |
| MUTEX4 0b93bf6f5 | conflict src/pl-zip.jl (file-header comment: both sides kept) | initMessageQueues(atoms) and initZip!(atoms) in setupProlog, rank move taken |
| MUTEX4 a9414646c f51c44523 69c537e78 fbcf96487 525972437 | clean | test_clause_ref_swipl.jl follows the new ranks; MUTEX3.py olds follow |
Order swap: the brief's order put 7279d4e7e (edits test_mutex1.jl and MUTEX1.py) before 6b9f2b017/7aeab913d (create them); picked as 7aeab913d, 6b9f2b017, 7279d4e7e.
Fix commit b493d5872: MUTEX4 defined `const thread_blob` a second time (src/pl-thread.jl; main's THR-A23 definition beside thread_handle stays, rule: first-picked definition wins); initMessageQueues points at it; MUTEX4.py row "thread-flags-nocopy" matches the single definition.
Duplicate checks run by script/grep: `# PORT:` definitions of mutex_blob, message_queue_blob, zipper_blob, initMessageQueues, initZip!, initMutexRef, write/release/save/load_mutexref: one each; no manifest row listed twice; no `MutexFreeHook(` (unparameterised) caller left.
Generated files: none of the picks touched docs/port_inventory.md, docs/r2_owners.tsv or test/*costs.tsv (regeneration stays owed at gating).

### D-1447 (j) checks
- `lock_children`: defined once (src/pl-trie.jl:3805), no caller outside pl-trie.jl, takes `(tr, nid)` as before: no `ld` first argument on this branch.
- `idg_set_*`: `idg_set_add(ld, set, p, lingering, pool)` takes `ld`; `idg_set_delete/clear/free_lingering/contains/size/next` do not; every caller in src/pl-tabling.jl and in test/core_lang/test_tabling_{idg,tb6rows,tb7_wb}*.jl matches (checked by eye over `git grep`).
- `xos_access_state`: no match anywhere in the tree (no pl-uxnt.jl on this branch, no src/pl-bf.jl, pl-main.jl or pl-rsort.jl): nothing to dedupe here.
- `outOfCore` of allocgap2: not touched by the picks.

### Struct fields added by B and C
- `PL_blob_t` (src/SWI-Prolog.jl, MUTEX1): `release`, `write`, `save`, `load`, each `Union{Nothing, Function}`; convenience constructor `PL_blob_t(flags::UInt32, name::String)` (hooks `nothing`), the 3 other full-field callers (pl-atom.jl, pl-fli.jl, tests) use the 2-argument form.
- C added none. (THREAD3's list stands: thread_state.mutex_table, mutex_refs, Definition.local_, PL_local_data.thread_local_definitions, T14 structs.)

### Constants of test/db/test_boot_image_swipl.jl (not edited; main's `_BI_KERNEL_MISSING_FOREIGN = 132` kept)
The picks edit no test constant. Constants that a registration of this stack can move, listed for the gate:
- `_BI_KERNEL_MISSING_FOREIGN = 132` (line 291): moves with the 9 names THREAD4 added to PL_predicates_from_thread (is_thread, set_thread, thread_setconcurrency, thread_affinity, $thread_sigwait, $debug_thread_class, debug_reset_from_class, $thread_local_clause_count, $thread_local_predicate_size): the first run prints the PIN line; MUTEX1/3/4 register no predicate.
- `_BI_H12_SWIPL = (3242, 192, 0, 0)` (line 419): swipl's own answer; unaffected.
- The atom `zipper` (MUTEX4, made by initZip! after the 1066 built-ins) shifts every later dynamic atom index by 1: the only absolute atom counts are in test/core_lang/test_atom_table.jl (lines 90, 93, 94, 333, 414: 1066 / 1067, on a table made by `do_init_atoms!` alone, and a range at 414 `1066 + 50 <= total <= statistics_atoms`): unaffected; test_gd_template.jl and test_constant_words.jl read `atoms.highest` relatively. No atom-count constant found that needs a new value; the gate run decides.

## C. th1-clean 74f44b05d (NOT merged; 66 `# PORT:` lines in src/ of its commit; model clash: its thread_info is Union{Nothing,...}, main's ld.thread_info is always set)
Counts: 47 names already have a `# PORT:` marker on the branch (44 by C name, 3 under their `$` names); 6 were written now (commit 60be18eb2); 13 owed. 47 + 6 + 13 = 66.

Written now, by hand on main's model (all unregistered, manifest rows added, no test file yet):
| C name | Julia name | lines | note |
|---|---|---|---|
| is_engine | pl_is_engine1_va (src/pl-thread.jl) | 7 | over main's get_interactor(gd, ld, t, false) |
| make_engine_options | make_engine_options | 6 | option table tuple, no scanner use yet |
| YIELD_ENGINE_YIELD | YIELD_ENGINE_YIELD | 1 | const 256 |
| thread_symbol | thread_symbol(ld) | 11 | info.symbol is a word on main: `_blob_term!`; result Union{Nothing,T} |
| PL_get_thread_id_ex | PL_get_thread_id_ex(ld, t) | 4 | over main's get_thread(ld, t, true) |
| PL_can_yield | PL_can_yield (src/pl-wam.jl) | 4 | beside PL_current_query |

Already on the branch (marker by C name): thread_status as PL_THREAD_UNUSED, THREAD_STATUS_INVALID, TH_IS_INTERACTOR, PL_thread_info_t, thread_handle, thread as thread_state, event_callback, can_yield (pl_can_yield0_va), thread_blob, initMessageQueues, symbol_thread_handle, create_thread_handle, unify_thread_id, aliasThread, unalias_thread, get_interactor, copy_local_data, PL_create_engine, PL_thread_attach_engine, freePrologThread, PL_thread_destroy_engine, destroy_interactor, done_interactor, copy_debug_mode, get_prop_def, get_thread, symbol_alias, PL_thread_self, PL_unify_thread_id, PL_get_thread_alias, unify_thread_status, the nine thread_*_property names, system_thread_id, thread_class_property, advance_state, thread_property. `$gc_wait`, `$gc_clear`, `$gc_stop` are on the branch under their `$` names (pl_gc_wait1_va, pl_gc_clear1_va, pl_gc_stop0_va), so th1's gc_wait/gc_clear/gc_stop need nothing.

OWED (13 names, why):
| C name | lines in th1-clean | reason |
|---|---|---|
| register_event_function (pl-event.c) | ~20 | needs `gd.event_hook.functions::Vector{event_function}` (a field of `event_hooks{T}`, its constructor) and the `event_callback.function_` index read by the dispatcher: model change in pl-global.jl/pl-event.jl |
| PL_thread_at_exit | 16 | calls register_event_function |
| engine_create (pl_engine_create) | 60 | engine start, `_create_engine`, `thread_init_goals!`: Union-model code |
| engine_destroy | 29 | as above |
| engine_post (post2, post3) | 22 + 9 | needs interactor_post_answer |
| engine_fetch | 31 | engine state machine |
| engine_next | 7 | needs interactor_post_answer and yield |
| interactor_post_answer, interactor_post_answer_nolock | 26 + 83 | needs the yield result path (PL_yielded, QueryFrame.yield_term) |
| PL_yielded | 8 | needs a `yield_term` field in the query frame; main's frame has no yield field (decision 1) |
| sizeof_thread, thread_size_property | 28 + 10 | need sizeStackP of the four stacks, sizeof_message_queue, sizeof_local_definitions: no code yet on the branch (tprop_list entry `size` fails, see pl-thread.jl tprop_list comment) |
The helper `thread_init_goals!` (th1's `PL_thread_attach_engine as thread_init_goals`, 11 lines, the call of `$thread_init`) has a marker for its C name on the branch (another body) and is left with engine_create.
Registration of is_engine and the other engine predicates in PL_predicates_from_thread is owed with engine_create.

## Failures still open / owed (steps D-F of THREAD4's list, none touched here)
- Nothing here was run: fmt, check (with the Pkg.test-way run), the three term types for test_mutex1/3/4 and test_clause_ref_swipl.jl and the manifest rows of C, test_type_discipline.jl. test_mutex3.jl/test_mutex4.jl assert ranks of the whole chain: the first run decides (stream < zipper < trie < clause < record < thread < message_queue < mutex).
- Mutant plan check (`mutate_ci.py plan`) of MUTEX1 (63 rows), MUTEX3 (7 + olds follow), MUTEX4 (13 rows): owed (step D). MUTEX3.py rows with a changed old line after MUTEX4's insertion were already adapted by the lane (a9414646c).
- No test file for the six C names; mutants for them owed.
- NotPortedError occurrences in src/ (git grep, count of lines): 149 (pl-thread.jl 13, pl-zip.jl 14, pl-file.jl 14, the rest below 10 per file).
- Regeneration owed at gating: docs/port_inventory.md, docs/architecture.md blocks, test/*costs.tsv, docs/r2_owners.tsv generation.
- Words of the brief's banned list: scan of the added lines of B and C and of my messages found none; the lanes' own commit messages contain "change"/"unchanged" (not touched, they are the lanes').
