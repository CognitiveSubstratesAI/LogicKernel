# THR-T3 handoff (row R2 of the thread block; edit-only, nothing run)

Worktree ~/code/lk-thr-t3, branch wip/thr-t3 (off wip/thr-t2 32811d443). Struct changed: NO (new struct `PL_thread_attr`, `PL_engine_special` only; no field of an existing struct).

## Ported (src/pl-thread.jl, src/SWI-Prolog.jl)
`GLOBAL_LD`, `TLD_set_LD`, `GET_LD(gd)` (slot over task storage), `PL_thread_self()` (no-argument form over the slot), `PL_current_engine`, `set_system_thread_id`, `detach_engine!`,
`PL_set_engine`, `_PL_switch_engine`, `_PL_reset_engine`, `initialise_thread`, `copy_local_data!`, `PL_thread_attach_engine`, `PL_thread_destroy_engine`;
SWI-Prolog.h: `PL_thread_attr`, `PL_THREAD_*` flags, `PL_engine_special`, `PL_ENGINE_*` codes. Manifest rows (13), cost line, architecture row THR-T3.

## Already existing
`PL_thread_self(ld)` (THR-T2, wip/thr-t2 src/pl-thread.jl): the row 1 of the brief; THR-T3 adds only the no-argument form. `alloc_thread`, `free_thread_info`, `aliasThread!` (THR-T2) are used as they are.
No marker for any other row on any ref (`git log --all -S"PORT: pl-thread <name>"`: none); `PL_ldata`/`GLOBAL_LD` exist only on wip/threads-j1 (shape copied, the per-`PL_next_solution` bind not).

## Blocked on
- the `$thread_init/0` call at the end of attach: a `GD->procedures` slot for it (struct change) and boot loaded;
- `free_prolog_thread`/`freePrologThread` (thread exit, R5): destroy releases the record with `free_thread_info`;
- `copyStandardStreams`, locale, encoding, flag table copy, tabling pool, message queue, predicate references (parts of `copy_local_data`): the new local data has no standard streams until then.
- not coded (wrappers, next piece): `PL_create_engine`, `PL_destroy_engine`.

## Test
test/core_lang/test_thr_t3_class_a_swipl.jl (in core_lang like T1/T2; the brief named test/), ALL term types, 9 testsets r01-r09, hand-written values.

## First-run risks
1. `GLOBAL_LD` reads `current_task().storage` as `IdDict{Any,Any}` (j1's shape); if Julia 1.13.4 types it otherwise the cast fails: use `Base.get_task_tls`/`task_local_storage()` read.
2. `PL_local_data` field names used by `copy_local_data!` (prompt_*, modules_source/typein, debugstatus_*, prolog_flag_*, arith_f_flags): checked by grep, assignment types unverified (e.g. `debugstatus_skiplevel::UInt`, `prolog_flag_mask::UInt64`).
3. `setPrologRunMode!(ld, RUN_MODE_NORMAL)` in attach and copy (UInt64 mask assumed).
4. r05: `aliasThread!` raises through `PL_error` on a fresh engine outside a query (T2 r05 does the same on a database engine).
5. r09: `query_answers(ld, true)` on a bare `PL_global_data{_P}()` database (no boot): check `true/0` resolves there; if not, use a goal other T2/T1 tests run.
6. `PL_set_engine` return is a tuple compared with `==`; local data compare by identity.
7. Manifest rows with `Tuple{}` and `Tuple{LD, Nothing}`; JET may flag the Union-typed arguments.
8. Not run: fmt, `warm.sh check`, the file on three term types, `tools/pkgtest_way.sh`, test_type_discipline.jl, mutants (tools/mutants/THR-T3.py not written; TARGETS must list test_thr_t3, test_thr_t2, test_thr_t1, test_thread_exit_swipl.jl, test/thread/test_th1b_locks.jl).
