# THR-T13 handoff (state at the forced hand-back, 2026-12-06)

Worktree ~/code/lk-thr-t13, branch wip/thr-t13 (off wip/thr-t12). Edit-only: nothing was run in Julia, nothing pushed.

## Commits so far
- b77e1d449 ADDED: THR-T13 mutex predicate wrappers, PL_predicates_from_mutex, mutex_statistics/0
- 38f1637ce ADDED: THR-T13 generic get_prop_def and mutex_property/2
- (this file's commit, DOC:)

## Rows ported (src done)
- Row 1: `pl_mutex_{create1,create2,destroy1,lock1,trylock1,unlock1,unlock_all0}_va` and `PL_predicates_from_mutex` (src/pl-mutex.jl, end of file), the table registered in `_PRED_TABLES` and `_FOREIGN_VA` (src/pl-ext.jl) after tabling, before wrap. `mutex_statistics/0` (`pl_mutex_statistics0_va`) is in src/pl-thread.jl and `PL_predicates_from_thread` (its upstream file is pl-thread.c).
- Row 2: generic `get_prop_def(ld, t, expected::Symbol, plist::Tuple{Vararg{Symbol}})::Tuple{Int,Int}` in src/pl-thread.jl; `_queue_get_prop_def` is now a one-line caller of it. The locale twin (`_locale_get_prop_def`, src/os/pl-locale.jl) is untouched.
- Row 3: `mutex_property/2` (`pl_mutex_property2_va`, NDET) with `unify_mutex_owner`, `mutex_alias_property`, `mutex_status_property`, `mprop_list`, `_mprop_call`, `_next_mutex`, `advance_mstate` in src/pl-mutex.jl.
- Manifest rows added (static_analysis_manifest.jl, T12 block) and `PL_predicates_from_mutex` in `_MANIFEST_TX1_FREE`.

## Deviation (numbered; recommend keeping)
1. The brief's `foreign_state_pool` field in PL_local_data is NOT added. The retry state is an Int (`_mpenc`/`_mpdec`: x = mutex number, e = enumerate mutexes, ep = enumerate properties, p = property index), the `message_queue_property` precedent. STRUCT CHANGE: NO, so no daemon restart.
2. `mutex_statistics/0` lists only the kernel's L_* counting mutexes (gd.mutexes), swipl also lists module and source-file ones. The header (`Name`+55 blanks+`locked collisions`, then 76 dashes) is identical; a DIVERGES note is needed in the test and docs.

## Blocked on / already exists
- Blocked: atom GC `release_mutexref` (mutex handles in atoms); the thread handle blob (mutex_property owner of a thread without an alias prints its id).
- Already exists on main: nothing of these rows (capability_search zero for get_prop_def, foreign_state); queue twin now routed to the generic function.

## LEFT TO DO (a new agent)
1. Write test/core_lang/test_thr_t13_class_a_swipl.jl. A full draft is saved next to this file as `test_draft.jl.txt` (the cap hook stopped the Write under test/). Copy it to the test path and fix: first-run risks below. Header lines: `# TERM TYPES PER CHUNK: ALL — src/pl-mutex.jl, src/pl-thread.jl`, `# ORIGINAL: LK-ONLY ...`, `# allow-new-artifact: ...`.
2. pkgtest_costs line for the new file (8.0, a guess; find the file with the T12 line as the pattern).
3. docs/architecture.md section `## THR-T13` after `## THR-T12` (rows, the Int state, the DIVERGES of mutex_statistics, the locale twin).
4. pubscan: `bash ~/backups/lk-tools/pubscan.sh origin/main..HEAD x` in the worktree, require 0/0/0; wording grep on added lines and messages with the forbidden word list of the brief (thr_r4b_brief.md, the wording rule).
5. Commits TEST:/DOC: with the Co-Authored-By line; add and commit in separate calls.
6. Hand back with the SubagentHandback report.

## swipl 10.1.20 oracle (raw: ~/backups/lk-reports/_t13_q.pl, _t13_q.out)
- anonymous mutex: alias(_) fails, status(unlocked). Named a2: alias(a2), status(unlocked).
- locked twice by main: status(locked(main,2)); one unlock: locked(main,1); then unlocked.
- findall(P, mutex_property(a2,P), L): [alias(a2), status(unlocked)].
- mutex_property(M, alias(A)) over a1,a2,a3: a1-a1, a2-a2, a3-a3.
- errors: mutex_property(nosuch, alias(_)) and (nosuch, _): existence_error(mutex,nosuch), context system:mutex_property/2; (a2, foo(_)): domain_error(mutex_property, foo(_)); (a2, foo): domain_error(mutex_property, foo); (a2, 1): type_error(mutex_property, 1); (_, foo(_)): domain_error; (_, 1): type_error(mutex_property, 1); (1, alias(_)): type_error(mutex, 1); destroyed named mutex: existence_error(mutex, a4).
- mutex_unlock(nosuch2): existence_error(mutex, nosuch2); unlocking an unlocked mutex: permission_error(unlock, mutex, a2) with message 'not locked'; mutex_lock(1): type_error(mutex,1); mutex_create(1)/(f(x)): type_error(mutex, ...); mutex_create(a1) twice: permission_error(create, mutex, a1); mutex_destroy(nosuch3): existence_error(mutex, nosuch3). mutex_unlock_all then status: unlocked.

## First-run risks
- `PL_unify_functor` / `_PL_get_arg` argument order in `pl_mutex_property2_va`.
- The owner in status(locked(Owner,Count)): `main` or the thread alias from `unify_thread_id`; `thread_state.infos` indexing in `unify_mutex_owner`.
- `Scurout`/`Sfputs` are defined after pl-thread.jl, resolved at run time (mutex_statistics).
- Manifest signatures: `get_prop_def` for NTuple{4,Symbol} and NTuple{2,Symbol}; `_extension_sigs` row for the new table.
- Tests that count the dispatch tables or boot image entries.
- In the draft test: `LK.advance_mstate(gd.thread, 1, 0, 1, 1)` return shape and the exact field names (`a.mutex.locked`, `info.pl_tid`, `LK.REDO_INT`, `LK.FRG_REDO_MASK`, `LK.FRG_REDO_BITS`) are unchecked guesses; confirm against the T7/T12 test files and the src before keeping them.

## Mutants / TARGETS
TARGETS: the T13 file plus T12, T8, T7 (get_prop_def callers: message_queue_property) and any registration/boot test. Candidates: drop the `ep` handling in advance_mstate; give an anonymous mutex an alias; swap owner and count in status; `_next_mutex` not skipping destroyed mutexes; get_prop_def skipping the arity check; `mutex_property` not raising for an unknown mutex; unlock_all wrapper returning FFALSE.
