# THR-A15: pl-thread.c fields and twelve functions that exist on no other ref (edit-only, nothing run)

Worktree ~/code/lk-lane-thra3, branch wip/thra3. No Julia, no push, no daemon, lanes.conf untouched. Code commit: df6cf0fbc
(over 08e7f43a3). This agent hit the 150k context cap after the first piece: test file and mutants are the NEXT agent's.

## Dedup result (what exists where; NOT recoded)
Searched with `git grep 'PORT: pl-thread.c'` over backup/thr-t15-pre-squash, wip/threads-j1, wip/thr-sig1, wip/lane-thrk1,
wip/lane-thrreplay, wip/lane-thrrest1, wip/thr-t18, wip/thr-sup1b, wip/thr-c1, wip/thr-tl1, wip/lane-threadR4, wip/thread-exit,
wip/stacka (lk-lane-sl1r), wip/thr-k1-clean2, wip/thread-prop, wip/thra, HEAD: 207 names (list in the agent scratchpad have.txt).
- On the replay refs (backup/thr-t15-pre-squash 17 hits, wip/lane-thrk1, wip/thr-sig1, wip/threads-j1, wip/thr-t18, wip/thr-sup1b):
  thread_join (pl_thread_join2_va), pthread_join_interruptible, thread_detach, PL_thread_raise, thread_signal, executeThreadSignals,
  cleanThreadSignals, freeThreadSignals, updatePendingThreadSignals, append_signal, siglist, close_signals, sig_pending, sig_remove,
  unblock_signals, signal_is_blocked, sig_unblock, mutex_statistics, exitPrologThreads, freePrologThread, start_thread,
  pl_thread_create, make_thread_options, set_thread_completion, destroy_thread_message_queue, the local-definition functions
  (new_ldef_vector, registerLocalDefinition, ..., cleanupLocalDefinitions), engine_*, interactor_*, thread_wait*, gc_*, the thread
  property/statistics predicates, thread_blob, create_thread_handle, symbol_thread_handle, thread_symbol.
  So the design's order (detach, join, signal, create) is already coded there: the dispatcher compares/merges, nothing here.
- On wip/stacka: only one thread hit (not in the list above). wip/thr-k1 lines: 3 hits.
- On NO ref (pl-thread.c at 18168e629eab), taken in this piece (12 functions):
  ThError, round_pages, ldata_in_use, forThreadLocalDataUnsuspended, init_predicate_references, free_predicate_references, def_ref,
  sizeof_message_queue, write_message_queue_ref, release_message_queue_ref (`release_message_queue_ref!`), save_message_queue,
  load_message_queue; plus ORIGINAL helpers `_mqref_serial(gd, a)` (queue number of a queue blob, 0 if none) and `_record_size(r)`
  (length(code) + 8*length(values); record has no `size`).
- Still on no ref, left for a later piece: write_thread_handle, release_thread_handle, save_thread, load_thread (need a thread_handle
  type, which the replay lines make), free_local_data / clean_ld_free_list / maybe_free_local_data / ld_free_list (C memory),
  resizeThreadMax (DIVERGES already noted at alloc_thread), free_prolog_thread, reinit_threads_after_fork, cleanupThreads,
  PL_cleanup_fork, gc_thread/thread_gc_loop/start_thread_gc_thread, markAtomsMessageQueue(s)/markAtomsThreadMessageQueue (the kernel
  has no atom GC and markAtomsRecord is only mentioned in a comment, pl-rec.jl), cgc_thread_stats (no cgc_stats), pl_kvs_in_use,
  pl_atom_table_in_use, pl_atom_bucket(s)_in_use, predicates_in_use, pl_functor_table_in_use (need the `access` block of the record),
  msg_statistics (O_QUEUE_STATS only), the recursiveMutex*/SimpleMutex* wrappers, Windows code, SyncUserCPU/SyncSystemCPU/procps,
  set_affinity, stack_avail, require_c_stack, clear_low_c_stack, destroyDefinition, forall.

## What was edited (commit df6cf0fbc)
- src/pl-incl.jl: new `mutable struct PL_thread_final_statistics (cputime::Float64, inferences::UInt64)`; `PL_thread_info{T}` has six
  more fields after `return_value`: in_exit_hooks::Bool, joined_by_creator::Bool, joining_by::Int, symbol::UInt64,
  statistics::PL_thread_final_statistics, task::Union{Nothing,Task} (ORIGINAL; the join DIVERGES: `wait(task)` in 250 ms slices with
  PL_handle_signals). A 13-argument outer constructor `PL_thread_info{T}(...)` fills them with false,false,0,0,stats(0.0,0),nothing so
  initPrologThreads! and alloc_thread (src/pl-thread.jl) are unchanged. The (3) "left to later steps" comment was shortened.
- src/pl-thread.jl: the section "THR-A15" just before `PL_predicates_from_thread` (the twelve functions + two helpers).
  forThreadLocalDataUnsuspended(ld, func, ctx): calls `func(tld, ctx)` for each running thread but the caller's (or one with
  in_exit_hooks); data via `_thread_ld`; `scan_lock` has no member (DIVERGES). ldata_in_use(gd, ld) reads `info.thread_data`
  (upstream `access.ldata`). release_message_queue_ref!(ld, aref): destroy_message_queue!, deleteHTable from the queue table (under
  queueTable_mutex) when not destroyed, then `queue_refs[serial] = nothing`. save_message_queue warns through PL_warningX and answers
  false; load_message_queue returns PL_new_atom_nchars "<saved-message-queue-ref>"; write_message_queue_ref writes
  `<message_queue>(0x<serial hex>)` with Sfputs. sizeof_message_queue = sum of 32 + `_record_size` over the messages (gc_mutex).
- test/static_analysis_manifest.jl: 14 rows after `set_os_thread_name` (forThreadLocalDataUnsuspended uses
  `typeof(LK.debug_thread_class)` and ctx `Symbol` as callback). No row for the outer constructor (constructors have none elsewhere).

## TO DO (next agent, piece 2: test + mutants), nothing of it is written
1. test/core_lang/test_thr_a15_swipl.jl, header like test_thr_t4_class_a_swipl.jl (ORIGINAL: LK-ONLY line, `allow-new-artifact`
   line, `# TERM TYPES PER CHUNK: ALL — src/pl-incl.jl, src/pl-thread.jl`, `include(term_under_test.jl)`, `_P = lk_term_type(...)`,
   `_gd_ld()` = PL_global_data{_P}() + PL_local_data{_P}(gd) + `ld.GD = gd`). Rows, hand-derived (no swipl query possible):
   - PL_thread_info defaults: `info = LK.alloc_thread(gd)`: !in_exit_hooks, !joined_by_creator, joining_by==0, symbol==0, statistics
     cputime==0.0 && inferences==0, task===nothing; initPrologThreads!(gd) record 1 the same; fields settable.
   - ThError(2) == "No such file or directory" (ENOENT, Linux); round_pages(0)==0, round_pages(1)==Sys.pagesize(),
     round_pages(Sys.pagesize())==Sys.pagesize(), round_pages(Sys.pagesize()+1)==2*Sys.pagesize().
   - ldata_in_use: alloc_thread(gd) -> info.thread_data is in use (true); an unrelated `LK.PL_local_data{_P}(gd)` false; after
     free_thread_info(gd, info) the data is not in use.
   - forThreadLocalDataUnsuspended: two alloc_thread records, set status = LK.PL_THREAD_RUNNING on one, in_exit_hooks=true on the
     other, a third RESERVED (not visited); caller `ld` (record 1 via ld.thread_info; PL_thread_self(ld)==1) is not visited;
     callback pushes into a Vector, ctx the Vector. Visited set == the two data objects, in id order.
   - init/free_predicate_references!: push `LK.definition_ref{_P}` entries (see test of pushPredicateAccessObj! in the A-tests, or
     construct `LK.definition_ref{_P}(def, gen)` with a Definition from the database), then `empty` -> length 0; def_ref(refs, 1) ===
     refs[1], def_ref(refs, 2) the second.
   - _record_size: `LK.record{_P}(1, 0, UInt8[1,2,3], _P[a, b])` -> 3 + 16 == 19; with empty vectors 0.
   - sizeof_message_queue: new queue `q = LK.unlocked_message_queue_create(ld, t, 0)` (as THR-T4 r01), empty -> 0; link two
     `LK.thread_message{_P}(nothing, rec, UInt64(0), UInt64(0))` by hand (q.head/q.tail/next): records of sizes 19 and 5 -> 32+19+32+5 == 88;
     a message whose `message === nothing` counts 32.
   - write_message_queue_ref: anonymous queue (variable term) -> `a = LK.PL_get_atom(ld, t)`; stream `buf = zeros(UInt8, 64)`,
     `s = LK.Sopen_string(buf, 64, "w")`; call; the text is `buf[1:s.bufp-1]` (check s.bufp semantic on a test of Sopen_string "w"
     before relying on it, or use Sopenmem with Ref buffers) == "<message_queue>(0x1)" for the first queue (serial 1), "(0x" * "a" for
     serial 10 is optional. Returns true.
   - release_message_queue_ref!: anonymous queue: returns true; q.initialized == false, ts.queue_refs[1] === nothing,
     lookupHTable(ts.queue_table, sym_key(a)) == 0, queue_of_blob(gd, a) === nothing; a queue already `destroyed = true` (set by hand)
     is not deleted from the table (lookupHTable still 1) but its slot is cleared; a non-queue atom -> true and nothing changes.
   - save_message_queue: false; a pending warning is not an exception: `LK.PL_exception(ld, 0) == 0`; to see the message capture
     it as in the tests of `warning` (look at how test_thr_*/test_init tests call `LK.warning`; `report_error` flag may need to be
     false in a fresh database: then no output). load_message_queue(ld, nothing) == the atom with text "<saved-message-queue-ref>".
2. tools/mutants/THR-A15.py in the shape of tools/mutants/THR-A11.py (header, TARGETS = the new test file PLUS every file that
   exercises the mutated code: test_thr_t2_class_a_swipl.jl (alloc_thread, PL_thread_info), test_thr_t4_class_a_swipl.jl (queues,
   blob), test_thr_t7_class_a_swipl.jl, test_thr_a3_class_a_swipl.jl (thread status), test_thr_a7 (set_os_thread_name), D-0238).
   Each `old` exactly once in its file: check with `python3 -I` count script (str.count per old). Candidate rows: `32` in
   sizeof_message_queue (-> 16), `8 *` in _record_size, `~(psize - 1)` (-> `(psize - 1)`), `+ psize - 1`, `info.thread_data === ld`,
   `i != me`, `info.status == PL_THREAD_RUNNING || info.in_exit_hooks` (|| -> &&), `!qq.destroyed` (drop the `!`),
   `ts.queue_refs[serial] = nothing` (delete), `destroy_message_queue!(qq)` (delete), `return false` in save via PL_warningX,
   `"<saved-message-queue-ref>"`, `"<message_queue>(0x"`, `base=16`, the constructor defaults `false, false, 0, UInt64(0)`.
3. Run nothing locally (no Julia): the gate agent runs `tools/warm.sh fmt` (may rewrap my code: signature layout follows
   the file's `function f(\n    args\n)::R where {T}` shape), check, the new test on three term types, test_type_discipline.jl,
   tools/pkgtest_way.sh on the new test. Note `PL_thread_info{T}(13 args)` outer constructor: confirm it does not clash with the
   default 19-argument constructor under `check` (JET), and that `Sfputs(::String, ::IOSTREAM)` is the method used by
   write_message_queue_ref (src/os/pl-stream.jl:1213).
4. Doc/handoff: write the THR-A15 tail of this file when the test and mutants are committed (commit prefixes TEST: / ADDED:).

## Risks to read first
- `IOSTREAM` and `definition_ref` are used in signatures at definition time: pl-stream.jl is included before pl-thread.jl
  (src/LogicKernel.jl:29 vs :51) and `definition_ref` is defined in pl-incl.jl:2296: fine by reading, unrun.
- `forThreadLocalDataUnsuspended(...)::Nothing where {T, F, C}`: multi-line `function` form, no one-line `where` method.
- The word-level style: the banned words of the pre-push scan are absent from the new text (checked by reading).

## Daemon state
No daemon used or free by me; lanes.conf not touched (dispatcher only).
