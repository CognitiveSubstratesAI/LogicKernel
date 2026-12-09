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

## (4) src/pl-init.c — DONE (1d3069891 code + manifest, 4088cbca7 test + mutants I1-I13), nothing compiled or run
Edited as designed: `# PORT: pl-init.c warning` marker line; `getVarFromStream(s)::Union{Nothing,Tuple{String,String}}`; `loadStateOptions(gd, ld, opts)::Bool`;
`findRelHome(ld, symbols, relhome)` (PLRELHOME = argument); `PL_set_resource_db_mem(ld, data, size)` (always NotPortedError, ZIP1). Manifest rows (4, `# LEFTROWS16`)
next to findHomeFromExecutable. DIVERGES carry the MEMORY/THREAD sentences (second thread, GC) per D-1303 (3).
Tests: four testsets appended to test/core_lang/test_leftrows16.jl. Mutants I1-I13 in tools/mutants/LEFTROWS16.py (chk2: every `old` once); I13 equivalent
(the return line after the always-throwing zip_open_archive_mem). No mutant drops the EOF test of getVarFromStream's value phase: it would loop for ever (value grows).
Skipped (reason): `abi_version`, `print_abi_version` (no PL_FLI_VERSION/PL_QLF_LOADVERSION/GD->foreign.signature/VM_SIGNATURE; giveVersionInfo refuses `--abi_version` by name),
`setTraditional` (needs `resetListAtoms`; `--traditional` raises NotPortedError at pl-init.jl:583), `register_halt`/`PL_on_halt`/`PL_exit_hook` (fields `GD->os.on_halt_list`/exit_hooks do not
exist: struct change plus function-pointer list), `openResourceDB` (zip_open_archive refusal, GD->paths.executable), all class C rows.

## Gate-step list (when the pieces are done)
`tools/warm.sh fmt` (aligned comments), `warm.sh check`, `warm.sh file test/core_lang/test_leftrows16.jl` on all three term types, `tools/pkgtest_way.sh test/core_lang/test_leftrows16.jl`, test/test_type_discipline.jl, `warm.sh inventory`,
mutants/LEFTROWS16 + gate at the same SHA (TARGETS = test_leftrows16.jl only: nothing else calls the new functions). New predicates: none (no PRED_IMPL ported). No struct touched.
Order: fmt first (it realigns the `# LEFTROWS16` and inline comments in pl-init.jl and the manifest; mutant `old` strings are code-only, so unaffected), then check (includes the Pkg.test-way run, D-0222).
Rows likely to fail first (nothing run): (i) `cleanupModules!` rows: `ld.modules_source = a.index` assumes the plain Int field; `LK.lookupModule(gd, atom)` on `setupProlog`'s database; (ii) the second engine in the cleanup testset (a fresh `setupProlog`
of the same term type in one process); (iii) `MODULE_user` compared by index after the table is emptied (field `gd.modules_user` stays the old record).
(iv) pl-init rows: `_l16_vars` over `Sopen_string` (ISO Latin-1 stream: Sgetc gives bytes; if `Sgetc` on a string stream needs a lock/`Slock`, wrap it); `findRelHome` boundary row `fits(PATH_MAX-23, 20)`
needs `canonicalisePath` to have no length limit of its own (pl-os.jl:AbsoluteFile absolute branch has none); `gd.options.goals` baseline taken before the loads; `PL_global_data{T}()` + `PL_local_data{T}(gd)` as in
test_lb7_swipl.jl:1010 (AbsoluteFile reads the flag FILEVARS: if that needs a booted flag table the findRelHome testset needs `_l16_engine()` instead).
(v) `PL_set_resource_db_mem`'s `db !== nothing` after a `Union{}` call: if JET/inference flags dead code, wrap as `zip_open_archive_mem(...)::Any`; manifest AllocCheck boolean `false` is a guess.
Questions: none that block.
