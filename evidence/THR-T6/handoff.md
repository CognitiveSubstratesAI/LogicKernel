# THR-T6 handoff (R10 first half; edit-only, nothing run)

Worktree ~/code/lk-thr-t6, branch wip/thr-t6 (base 84d1e3dd6). Struct changed: NO.

## Ported (src/pl-thread.jl, end of file; markers `# PORT: pl-thread.c <name>`)
thread_send_message (+ pl_thread_send_message2_va, 3_va), thread_get_message (+ get_message1_va (own queue), 2_va, 3_va), peek_message (+ pl_thread_peek_message1_va (own queue), 2_va), message_queue_create (create1_va, create2_va with `message_queue_options`), message_queue_destroy (pl_message_queue_destroy1_va: deleteHTable under queueTable_mutex, destroyed under gc_mutex, wake waiters, release). `PL_predicates_from_thread` moved to the end of the file and now lists 11 entries. src/os/pl-option.jl: the OPT_SIZE branch of `get_optval` (OPT_INF with inf = typemax(Int)). Manifest rows (src/ names in test/static_analysis_manifest.jl after the THR-T5 rows), cost line, test file test/core_lang/test_thr_t6_class_a_swipl.jl (10 testsets r01-r10; swipl 10.1.20 answers in its header).

## Already existing (not rewritten)
queue struct, queue_message!, wait_queue_message, get_message!, destroy_message_queue!, cv_*, get_message_queue(_unlocked), release_message_queue, unlocked_message_queue_create (THR-QTS/T4); process_deadline_options (T5). Other refs hold the same rows under a UPSTREAM squash (wip/threads-j1 line, e2072cd25 etc.): read-only differential, not the source.

## Blocked on
The thread's own queue (R5 thread create): `ld.thread_messages` is nothing for the main thread. thread_peek_message/1 then fails (an empty queue), thread_get_message/1 raises existence_error(message_queue, main) (DIVERGES in `_own_queue`); thread_send_message(main, _) and message_queue_destroy(main) raise existence_error(thread, main) (T4's known difference). Atom GC (PL_unregister_atom) left out.

## Left for the next step
message_queue_property/2, message_queue_set/2, is_message_queue/1 (second half of R10). docs/architecture.md row THR-T6 NOT yet written (add after the THR-T5 row: functions, DIVERGES above, blocked on above, rows = the test file). tools/mutants/THR-T6.py not written (TARGETS: test_thr_t6, t5, t4, t3, t2, t1, test/thread/test_message_queue_class_a_swipl.jl, test/thread/test_queue_timeout_class_a_swipl.jl, files calling PL_scan_options).

## Known fix before first run
test r06: the unlock after get_message! is removed (done by the dispatcher).

## First-run risks
1. `_call` builds consecutive refs with PL_new_term_refs and copies with PL_put_term/putSlotValue!; `foreign_context{_P}(LK.FRG_FIRST_CALL, UInt(0), nothing)` as in test_attvar_store.jl.
2. r10 reads `e.name`, `e.arity`, `e.flags` of `PL_extension`: check the field names (grep `struct PL_extension`).
3. peek_message leaves its foreign frame open (as upstream).
4. timeout(0)/timeout(0.01) waits go through cv_timedwait/dispatch_cond_wait (ld alert fields, THR-QTS) with an engine built by PL_local_data(gd) only.
5. r09: `PL_is_inf` on the atom `inf` for the OPT_INF row; if it does not accept the atom, drop that row.
6. Not run: fmt, `warm.sh check`, three term types, tools/pkgtest_way.sh, test_type_discipline.jl; avoid-list grep on added lines and pubscan not yet done.
