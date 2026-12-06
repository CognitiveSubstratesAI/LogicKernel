# THR-T2 handoff (row R1 of the thread block; UNCOMMITTED, edit-only, nothing run)

Worktree ~/code/lk-thr-t2, branch wip/thr-t2 (off wip/thr-t1 5dd94123e). The agent reached the 150k context cap before the commit: everything below is in the working tree, NOT committed (the cap hook also blocks `git commit`). Struct changed: yes.

## Coded in the working tree
- src/pl-incl.jl (after `counting_mutex`): `PL_THREAD_*` status values, `THREAD_STATUS_INVALID`, `PL_thread_info{T}` (pl_tid, open_count, detached, debug, has_tid, is_engine, stack_limit, status, thread_data, class::Union{Nothing,Symbol}, alias), `thread_state{T}` (infos by pl_tid, highest_allocated, highest_id, peak_id, thread_table alias key -> pl_tid).
- src/pl-global.jl: `PL_global_data.thread::thread_state{T}` (last GD field); `PL_local_data.thread_info::PL_thread_info{T}` (last LD field; the constructor passes `gd.thread.infos[1]`); a comment block "Since THR-T2" with the DIVERGES (every engine of a database names thread 1 until alloc_thread).
- src/pl-setup.jl: the GD constructor call gets `thread_state{T}()` and `initPrologThreads!(gd)` follows it.
- src/pl-thread.jl: `initPrologThreads!` (thread 1, status RUNNING, alias `main`), `alloc_thread`, `free_thread_info`, `aliasThread!(ld, tid, type, name)`, `unalias_thread!`, `get_thread(ld, t, warn)`, `PL_thread_self(ld)`, `PL_unify_thread_id`, `PL_get_thread_alias`, `unify_thread_id(ld, id, info)` and the old 2-argument form (= `ld.thread_info`). `pl_thread_self` and thread_exit/1 keep working through the 2-argument form.
- test/static_analysis_manifest.jl: 11 rows after the THR-T1 rows (the old `unify_thread_id, Tuple{LD, Int}` row at ~2574 stays valid).
- test/pkgtest_costs.tsv: `core_lang/test_thr_t2_class_a_swipl.jl 2.0` after the T1 line.
- test/core_lang/test_thr_t2_class_a_swipl.jl: 8 testsets r01-r08, header `TERM TYPES PER CHUNK: ALL`; swipl 10.1.20 probes recorded in its first line.

## NOT done (next agent)
1. docs/architecture.md row "THR-T2" after the THR-T1 section (~line 9085): fields changed (GD.thread, LD.thread_info), functions, DIVERGES (never-reuse ids, alias on the record and table alias -> id, no handle blob, main record without local data, all engines name thread 1), rows, left-out list.
2. Review the `# PORT:` markers I wrote for `tools/port_check.jl` acceptance (`pl-global.h thread as thread_state`, `pl-thread.h thread_status`); `# DIVERGES` lines are in place. Avoid the words listed in the public-text rules (check with pubscan).
3. `git add` everything, commit in a separate call (`ADDED: THR-T2 ...`, trailer `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`), then `bash ~/backups/lk-tools/pubscan.sh origin/main..HEAD x` must read commits=2, 0/0/0.
4. Struct changed (two structs): the warm daemon restarts itself; GD positional constructors elsewhere: grep showed only src/pl-setup.jl and the generated `copy_global_data` (default policy `:deep` copies `thread`; the template's records hold `thread_data === nothing`, so the copy carries no local data).

## Left out of R1 (not coded, listed per the brief)
- thread handle blob (`thread_handle`, `create_thread_handle`, `symbol_thread_handle`, `thread_blob`): a thread without an alias unifies its integer id; `get_thread` raises `type_error(thread, T)` for a blob atom.
- `unify_thread_status`, `thread_id_property`/`thread_property` enumeration (TH), `PL_get_thread_id_ex`.
- the `queueTable` half of `aliasThread`'s taken-name test (R9 adds it when the queue table exists).
- `ld->thread.seq_id`, `free_prolog_thread` (R5), `alertThread` over the record (R8 follow-up), `PL_thread_raise`.
- R2 engine lookup, R5, R9, R10: untouched.

## Rows found already on main
`PL_LOCK`/`L_THREAD`, `gd.statistics_threads_created`, `_bare_local_data`, `_query_gd`, PL_error ERR_EXISTENCE/ERR_PERMISSION, `PL_type_error`: used as they are. No thread table, PL_thread_info or alias table existed on main (capability check by what the code does: grep of `src/*.jl` for `highest_id`, `thread_table`, `PL_thread_info`, `thread_info`: none).

## First-run risks
1. Positional constructors: `PL_global_data` gained one field (`thread`, last) and `PL_local_data` one (`thread_info`, last); the argument counts must match (one added argument each in src/pl-setup.jl and `_bare_local_data`).
2. `initPrologThreads!` locks L_THREAD at database creation: the template's L_THREAD `count` is 1, copies reset it (deepcopy of `counting_mutex`).
3. `PL_error` raised outside a query (r05, r06 read the ball with `PL_exception(ld, 0)` and `child(ball, 2)`): the formal's third child of a type_error/existence_error with an integer or float is a GND, read as "<other>".
4. `is_blob`, `sym_text`, `kind`, `nchildren`, `child` are term-interface functions used by the test through `LK.`; check they are exported/qualified as used.
5. docs/port_inventory.md drift (`tools/port_check.jl --write-inventory`), fmt, `warm.sh check`, the new file on all three term types, `tools/pkgtest_way.sh test/core_lang/test_thr_t2_class_a_swipl.jl`, test_type_discipline.jl, mutants (tools/mutants/THR-T2.py not written; TARGETS must list test_thr_t2, test_thr_t1, test_thread_exit_swipl.jl, test/thread/test_th1b_locks.jl and any file that builds a database).

REGISTER: none
