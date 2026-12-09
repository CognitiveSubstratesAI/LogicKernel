# LEFTROWS16 state (lane leftrows16, wip/lane-leftrows16, base f4e4e45db = wip/stack-lanes1, edit-only; nothing compiled, nothing run)

Pin 18168e62 (upstream C = ~/dev-zone/swipl-devel, `git show 18168e62:src/<f>`). Queue: ~/backups/lk-reports/progress_main/PORT_QUEUE.md. Files in order:
pl-prims.c, pl-copyterm.c, pl-modul.c, pl-init.c. Tests: test/core_lang/test_leftrows16.jl; mutants: tools/mutants/LEFTROWS16.py.

## (1) src/pl-prims.c — nothing to port: every queue row is ALREADY marked in the base
`$is_char` (pl_is_char1_va), `$is_char_code`, `$is_char_list`, `$is_code_list`, `$term_id`, `$unbind_template`, `$filled_array`, `append_text_to_buffer`,
`popVisited` (as popVisited_cells), `unvisit` (as unvisit_marked_cells), `term_hash` (as pl_term_hash_4_va): `# PORT: pl-prims.c <name>` in src/pl-prims.jl.
`$depth_limit`, `$depth_limit_true`: class C (environment_frame, `O_LIMIT_DEPTH`): skipped. `API_STUB`: class D, a macro, no function.

## (2) src/pl-copyterm.c — nothing to port: every queue row is ALREADY marked
`TrailCyclic`, `initCyclicCopy`, `popForMark`, `pushForMark` (pl-copyterm.jl:227-450), `$fast_record` (marker form `fast_record as pl_fast_record2_va`, :856).

## (3) src/pl-modul.c — piece 1 (c3d481bff code + manifest, 6246b9094 test + mutants M1-M7)
Ported: `cleanupModules` (as `cleanupModules!(gd, ld)`), `empty_module` (not in the queue; the hook cleanupModules installs), `unallocModuleSymbol`
(`(gd, ld, m)`; the table has no hook field). Manifest rows: unallocModuleSymbol, empty_module, cleanupModules!.
Skipped, with a note in src/pl-modul.jl above the new rows: `unallocList`, `freeLingeringDefinitions`, `unallocProcedureSymbol` (heap frees, MEMORY: the GC
owns them; the destroyed module keeps its record, see `unallocModule`; `unallocProcedure` has no counterpart). `pl_set_prolog_hook`: inside `#ifdef O_PROLOG_HOOK`,
which NOTHING defines at the pin (`git grep O_PROLOG_HOOK 18168e62`: only `#ifdef` lines), so the C build does not contain it. `initModules` already marked (initModules!).
