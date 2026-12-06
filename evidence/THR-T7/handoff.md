# THR-T7 handoff (R10 second half; edit-only, nothing run)

Worktree ~/code/lk-thr-t7, branch wip/thr-t7 (base 24bb6b037, THR-T6). Struct changed: NO (no daemon restart).

## Ported (src/pl-thread.jl, before `PL_predicates_from_thread`; markers `# PORT: pl-thread.c <name>`)
is_message_queue (pl_is_message_queue1_va), message_queue_property (pl_message_queue_property2_va, with message_queue_{alias,size,max_size,waiting}_property, qprop_list, get_prop_def as `_queue_get_prop_def`, advance_qstate), message_queue_set (pl_message_queue_set2_va). `PL_predicates_from_thread` lists 14 entries. Manifest rows after the THR-T6 rows, cost line, architecture row THR-T7, test test/core_lang/test_thr_t7_class_a_swipl.jl (9 testsets r01-r09).

## Already existing (not rewritten)
queue struct, `get_message_queue`, `release_message_queue`, `unify_queue`, `queue_of_blob`, the queue table (THR-QTS/T4/T6), `PL_get_size_ex`. The j1 line (wip/threads-j1 pl-queue.jl:850-1087 and the UPSTREAM squashes 123492d24, 1a473d0fb) holds the same three rows: read-only differential, not the source.

## Blocked on
The thread's own queue (R5): message_queue_property(main, _), message_queue_set(main, _) answer existence_error(thread, main) where swipl answers from the main thread's queue (also `message_queue_set(1, max_size(1))` true in swipl). Thread handle blob, atom GC.

## First-run risks
1. The property state is an `Int` (`_qpenc`), not a foreign state; the table is read by `_next_queue` over `queue_refs` (creation order); `findfirst(r -> r === q0, ...)` finds the number of a bound queue.
2. test `_all` drives the redo by hand: `rc >> FRG_REDO_BITS` as the REDO context and `PL_rewind_foreign_frame` between answers; if the rewind also drops the term refs the redo needs, move the refs before `PL_open_foreign_frame` (they are).
3. r07 uses `@async` and `timedwait` (0.3 s negative, 20 s positive bound); the waiter holds `q.mutex` until `wait` releases it.
4. `PL_unify_functor(ld, property, mk_sym(T, name), 1)` follows the locale twin; `PL_get_name_arity` of an integer is `nothing` (type_error branch).
5. message_queue_set creates `drain_var` when a queue made unbounded gets a bound (DIVERGES comment).
6. Not run: fmt, `warm.sh check`, three term types, tools/pkgtest_way.sh, test_type_discipline.jl.

## Left for the dispatcher
tools/mutants/THR-T7.py not written (TARGETS: test_thr_t7, t6, t5, t4, t3, t2, t1, test/thread/test_message_queue_class_a_swipl.jl, test/thread/test_queue_timeout_class_a_swipl.jl).
