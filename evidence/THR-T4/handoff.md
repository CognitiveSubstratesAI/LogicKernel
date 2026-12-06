# THR-T4 handoff (row R9 of the thread block, the message queue table; edit-only, nothing run)

Worktree ~/code/lk-thr-t4, branch wip/thr-t4 (HEAD at start ff97b33b0 = wip/thr-t3 + merged wip/thr-qts). Decision R9 (b): upstream's `Table` with the `free_symbol` hook.
Struct changed: YES (daemon restart): `thread_state` (+`queue_table`, `queueTable_mutex`, `queue_refs`), `PL_local_data` (+`thread_messages`, the last field, one positional constructor site in src/pl-global.jl), new `AbstractMessageQueue`, `QueueFreeHook`, `QueueTable` in src/pl-incl.jl; `message_queue{T}` now `<: AbstractMessageQueue` (header line only).

## Ported (src/pl-thread.jl, end of file; markers `# PORT: pl-thread.c <name>`)
`queueTable` (as `gd.thread.queue_table`, made at the first queue with `newHTable(16, nothing, QueueFreeHook(refs))`), `queueTable_mutex` (the field), `message_queue_blob` + `queue_of_blob` (the `PL_get_blob` test), the `free_symbol` hook (`QueueFreeHook` -> `free_queue_symbol`), `unify_queue`, `unlocked_message_queue_create`, `get_message_queue_unlocked` (+ helper `_thread_message_queue`, the `have_tid` block), `get_message_queue`, `release_message_queue`; the queue half of `aliasThread!`'s taken-name test (wired in, src/pl-thread.jl).
Manifest rows (7, `must_not_allocate = false`), docs/architecture.md row THR-T4, test/pkgtest_costs.tsv line (2.0).

## Already existing
Used as they are, not rewritten: `message_queue`, `init_message_queue!`, `destroy_message_queue!`, `free_queue_symbol`, `queue_message!` (wip/thr-qts, merged); `newHTable`/`lookupHTable`/`addNewHTable`/`destroyHTable` (src/os/pl-table.jl); `aliasThread!`, `thread_table` (THR-T2). No marker for any R9 name on any ref before this step (`git log --all -S"PORT: pl-thread <name>"`: none; the j1 branch keeps `Dict`s, not taken).

## Blocked on
- `release_message_queue_ref` / GC of the blob: atom GC. `save_message_queue`, `load_message_queue`, `write_message_queue_ref`: the blob hooks are not slots of `PL_blob_t`.
- the thread's own queue (`init_message_queue(&ld->thread.messages, ...)`): thread create (R5) and `initPrologThreads` of the main thread (its record holds no local data): the tid branch of `get_message_queue_unlocked` answers `existence_error(thread, N)` until `thread_messages` is set. Pinned in the test as a known difference.
- `symbol_thread_handle`: the thread handle blob (a later row of R1); an atom is a queue id first, a thread alias second (through `thread_table`).
- deletion from the table (`message_queue_destroy`, R10), `markAtomsMessageQueues` (atom GC), destroying the table at cleanup (pl-thread.c:1069).
- `initMessageQueues`: the blob type is registered lazily by `lookupBlob` (rank = first use); registering it in the database constructor would move the ranks of the blob types registered later.

## Test
test/core_lang/test_thr_t4_class_a_swipl.jl, ALL term types, 8 testsets r01-r08. Error answers from swipl 10.1.20 (permission_error / type_error / existence_error of message_queue_create and thread_send_message, the thread alias clash); table and lock facts hand-written.

## First-run risks
1. `Table{Nothing, QueueFreeHook}`: a `const QueueTable` in src/pl-incl.jl over `Table` (defined above it); the hook is called by the table as `fs(n, v)` (src/os/pl-table.jl:462): check the argument types are `UInt64`.
2. `PL_local_data` positional constructor: one new trailing `nothing` (src/pl-global.jl); any other positional construction of `PL_local_data` would now fail (none found by grep).
3. `lookupHTable`/`NULL_VALUE`/`newHTable` are defined in src/os/pl-table.jl, included after src/pl-thread.jl: only used inside function definitions, so fine at runtime; JET order not checked.
4. `PL_unify_atomic(ld, t, blob term)` for `unify_queue` (upstream `PL_unify_atom`, which the kernel does not define as a function): a fresh variable binds to the blob's word through `_word_of!`; `queue_of_blob` reads the payload with `at.name[1:8]` as `_recref_bytes` does.
5. `PL_error` forms used: `(ld, "message_queue_create", 1, "", ERR_PERMISSION, action, type, obj)`, `(..., ERR_TYPE, atom, term)`, `(ld, ERR_EXISTENCE, atom, term)`; the test reads the formal part with `_formal`; an `instantiation_error` is an atom (`_formal_num` handles it).
6. r04 sets `i2.thread_data.thread_messages` on the record `alloc_thread` made: its `thread_data` must be a `PL_local_data{_P}`.
7. r08 `destroyHTable` runs the hook on every entry; `queue_message!` on a queue whose lock the test holds with `lock(q.mutex) do ... end`; `create_thread_message(ld, ref)` outside a foreign frame (the T2/T3 tests open none).
8. The message queue blob type registered lazily by `lookupBlob`: `_blob_term!` needs the registration (it throws when absent, `lookupBlob` registers it first).
9. Not run: fmt, `warm.sh check`, the file on three term types, `tools/pkgtest_way.sh`, test_type_discipline.jl, mutants (tools/mutants/THR-T4.py not written; TARGETS must list test_thr_t4, test_thr_t3, test_thr_t2, test_thr_t1, test/thread/test_message_queue_class_a_swipl.jl, test/thread/test_queue_timeout_class_a_swipl.jl, test_thread_exit_swipl.jl).
