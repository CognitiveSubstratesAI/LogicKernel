# THR-A17: free list of local data and the access block's "in use" scans (edit-only, nothing run)

Worktree ~/code/lk-lane-thra3, branch wip/thra3. No Julia, no push, no daemon, lanes.conf untouched.
Commits over 6a656b13d: 4cac494ed (UPSTREAM: code), 29b107303 (TEST: test file, 46 mutants, cost row), then this handoff (DOC:).
pubscan 6a656b13d..29b107303 (thra17): all four counters 0 (clean).

## Dedup
gapscan (python3 -I NEXT9/gapscan.py gaps src/pl-thread.c, defs.pkl of 11:27 today, all refs) lists 76 gap names; `git grep -w` over
wip/lane-thrk1 wip/threads-j1 wip/thr-sig1 wip/thr-t18 wip/thr-sup1b wip/stacka backup/thr-t15-pre-squash HEAD found none of the nine
as code. Mentions only: `maybe_free_local_data` in comments (threads-j1, thr-sig1: freePrologThread's call list), and
`pl_kvs_in_use` as a comment in wip/lane-thrk1:src/os/pl-table.jl, where `_htable_kvs_in_use(kvs) = false` is the stub ("TH1 replaces
this body"): at the merge that stub should call `pl_kvs_in_use(gd, kvs)` (it has no database argument there; dispatcher's call).
Duplicates skipped: none of the group. Skipped for a stated reason:
- write_thread_handle, release_thread_handle, save_thread, load_thread: need `thread_handle` (flags TH_IS_INTERACTOR, engine_id, info), which
  wip/threads-j1 and wip/thr-sig1 define (src/pl-global.jl) and this branch does not; writing them here would define the type twice.
- cgc_thread_stats: needs `cgc_stats` (a new struct). activate_interactor/suspend_interactor: inlined in wip/threads-j1 (`info.has_tid`).
- recursiveMutex*/SimpleMutex wrappers: upstream chains counting_mutex through `next`/`prev`; this branch's counting_mutex has no chain
  (DIVERGES 3 at src/pl-incl.jl) and `gd.mutexes` is a fixed table; the non-RECURSIVE_MUTEXES variants are not compiled on Linux.

## What was written
Nine functions of pl-thread.c at 18168e629eab (`# PORT:` markers, `# DIVERGES:` lines) in src/pl-thread.jl, section "THR-A17" just before
`PL_predicates_from_thread`, plus one ORIGINAL helper:
- free_local_data (nothing to release), clean_ld_free_list! (684-696), maybe_free_local_data! (698-715): the static `ld_free_list` is
  `gd.thread.ld_free_list`, a `Vector{AbstractLocalData}`, newest first; L_THREAD taken by PL_LOCK/PL_UNLOCK around the push.
- pl_kvs_in_use, pl_atom_table_in_use, pl_atom_bucket_in_use, pl_atom_buckets_in_use (a Vector, no NULL end), predicates_in_use
  (`nothing` = NULL while `halt_cleaning == CLN_DATA`), pl_functor_table_in_use (caller's record excluded through PL_thread_self(ld)).
- `_access_word(x)` = `UInt64(objectid(x))`: the identity word the record holds for a pointer.
Fields: src/pl-incl.jl: PL_thread_info{T} has five more members after `task`: access_kvs::Union{Nothing,KVS}, access_atom_table::UInt64,
access_atom_bucket::UInt64, access_predicate::Union{Nothing,Definition{T}}, access_functor_table::UInt64 (identity words: the atom table and
functor table types are defined after pl-incl.jl); the 13-argument outer constructor fills them with their zero. `thread_state` has one
more `const ld_free_list` field (its one construction site, the inner constructor, is updated). NO new struct and NO PL_global_data field;
the thread_state field is the "cannot be written otherwise" case (upstream's file-level static; lint_globals refuses module state).
The single engine sets none of the access members (acquire_* are plain reads), so on the live path every scan answers false/empty: the
tests set the members by hand. Say so at the gate: the scans are real but not yet fed.
Manifest: 10 rows after `load_message_queue` (THR-A17 comment). Test: test/core_lang/test_thr_a17_swipl.jl r01-r08, all term types.
Mutants: tools/mutants/THR-A17.py, 46 rows, each `old` once (python3 -I count and ~/backups/lk-reports/mutchk.py: 0 bad, union == TARGETS);
TARGETS = new test + t2, t3, t4, t7, a3, a7. Cost row `core_lang/test_thr_a17_swipl.jl 2.0` (Edit tool).

## Static re-read (no Julia was run)
- where-binding: every new function with `where {T}` is a multi-line `function` (predicates_in_use); `_access_word(x)::UInt64 = ...` has
  no `where`.
- Constructor arities: the default constructor has 24 arguments, the outer one 13: no clash; the body passes 24 (13 + 6 + 5, checked by
  counting). Only initPrologThreads! and alloc_thread construct (13 arguments); `git grep "PL_thread_info{[A-Za-z_]*}("` finds no other.
- Callees: ldata_in_use(gd, ld), PL_LOCK/PL_UNLOCK(gd, id::Int) (L_THREAD is an Int const), PL_thread_self(ld::PL_local_data)::Int,
  _query_gd(ld), holdsLock(gd, id) (used in the test), CLN_DATA const, `halt_cleaning::Int`, definition `Definition{T} = definition{T}`
  (pl-incl.jl:1226, before PL_thread_info), KVS (pl-incl.jl:2873), atom_table (pl-atom.jl:2231) and functor_table (pl-funct.jl:551):
  all included before pl-thread.jl (LogicKernel.jl:32,36,51).
- Test setup that could slip: `LK.KVS(0, false, 0, nothing, nothing, LK.symbol[])` (field order of pl-incl.jl:2873), `LK.atom_table(0,
  Union{Nothing, LK.atom}[])` and `LK.functor_table(0, Union{Nothing, LK.functorDef}[])` (the constructors used at pl-atom.jl:2284 and
  pl-funct.jl:571), `gd.atoms.table` / `gd.functors.table`, `gd.halt_cleaning = LK.CLN_*` (a non-const Int field), and r08's
  `_engine_of(gd, i3)` (thread 3's local data with GD set; PL_thread_self(ld3) == 3 relies on alloc_thread setting `thread_info`, as
  THR-A15 r04 does for thread 2). A failure there is a test slip until shown otherwise.
- Test lines over 92 columns: a few `@test` lines and long comments; fmt decides (the gate agent runs `tools/warm.sh fmt`; if it
  rewraps a src line a mutant uses, re-fit that `old`).
- Commit note: the pre-commit hook requires the index to equal the working tree, so the test, the mutants and the cost row are ONE commit.

## For the gate agent
fmt, check, test_thr_a17 on three term types, test_type_discipline.jl, `tools/pkgtest_way.sh test/core_lang/test_thr_a17_swipl.jl`,
and the t2/t3/t4/t7/a3/a7 files (they build PL_thread_info and thread_state). Daemon state: none used; lanes.conf not touched.

## Left to a later piece (still on no ref)
thread-handle hooks (after the `thread_handle` type of wip/threads-j1 lands), free_prolog_thread, reinit_threads_after_fork, PL_cleanup_fork,
cleanupThreads, resizeThreadMax, discard_thread, dummy_handler, the GC-thread family (gc_thread, thread_gc_loop, start_thread_gc_thread, GCmain,
GCthread, gc_sig_request, signalGCThread*, isSignalledGCThread, cancelGCThread, gc_running), cgc_thread_stats, msg_statistics,
the mutex wrappers (need the counting_mutex chain), set_affinity, stack_avail, require_c_stack, clear_low_c_stack, markAtoms*MessageQueue*
(no atom GC), the procps and CPU-time helpers, PL_destroy_engine, Windows code.
