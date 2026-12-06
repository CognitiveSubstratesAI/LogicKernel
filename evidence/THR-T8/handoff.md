# THR-T8 handoff (R5 (a) first half; edit-only, nothing run)

Worktree ~/code/lk-thr-t8, branch wip/thr-t8. Commits: c423946af (piece 1 plumbing), d80952357 (piece 2: rows a-e), b3cd68bf0 (T6/T7 test fixes), then the commit that carries this file (T8 test, in the same commit if the hook allowed it).

## Rows done (src/pl-thread.jl, section before `PL_predicates_from_thread`; src/pl-ext.jl one meta row)
(a) `copy_local_data!` makes the thread's own queue (`attr.max_queue_size`), header comment updated.
(b) `make_thread_options`, `set_thread_completion(gd, ld, info, rc, ex)`.
(c) `destroy_thread_message_queue!`, `freePrologThread!(gd, ld)`.
(d) `start_thread(gd, info)` (Task body; `$thread_init/0` only when `visibleProcedure` finds it).
(e) `pl_thread_create3_va` registered as entry 15 (`PL_FA_VARARGS | PL_FA_TRANSPARENT | PL_FA_ISO`); `("thread_create", 3, "0?+")` added to the meta-predicate list in src/pl-ext.jl (upstream pl-ext.c:409).
Struct change: yes (piece 1: PL_thread_info members, thread_state.main_messages). Daemon restarts by itself.

## Tests
- T6 r07/r08 and the T6/T7 headers changed (main has a queue: send true, destroy permission_error(destroy, message_queue, main), get answers the message).
- NEW test/core_lang/test_thr_t8_class_a_swipl.jl (6 testsets r01-r06; booted `_RDB()`, types from rules_common `_R`; swipl 10.1.20 answers for the option errors are in its header; nothing prints in a thread, no join, waits with `timedwait` on the task). NOT RUN.

## Left for the next step
Done by the dispatcher in the last commit: manifest rows (5), pkgtest_costs line (8.0, a guess), the docs/architecture.md THR-T8 section, the wording grep and the pubscan check.
Gates are the next lane's: fmt, check, the T6/T7/T8 files on all three term types, test_type_discipline, `tools/pkgtest_way.sh test/core_lang/test_thr_t8_class_a_swipl.jl`, then tools/mutants/THR-T8.py.

## First-run risks
1. `Threads.@spawn` tasks start with empty task-local storage (not inherited): `initialise_thread` sets the slot; if a Julia version shares it, the spawner's slot would be overwritten (the T8 r02 `GET_LD(gd) === ld` row watches this).
2. `$thread_init/0` defined by the boot text may need streams the new local data does not have: if r02 fails inside the thread, comment out that call first (the `visibleProcedure` guard is in `start_thread`).
3. `callProlog`'s assertion on `ld.lTop` in the new local data (a fresh frame is opened first).
4. `PL_get_bool` of `debug(false)`, OPT_TERM values as term refs, `message_queue_property(main, size(X))` (first-call context) and the 11-argument outer constructor of `PL_thread_info{T}` (T2 tests) are unrun.
5. `start_thread` holds L_THREAD while `destroy_thread_message_queue!` yields (upstream holds it too).
6. src/pl-ext.jl line with the meta row may need `warm.sh fmt` to reflow.

## Report fields
Blocked: thread events (PLEV_THREAD_START/EXIT, at_exit hook), stack free/atom GC parts of freePrologThread, copyStandardStreams, set_affinity/c_stack (R5 (a)), join/detach/exit (THR-T9). Daemon: none touched.
