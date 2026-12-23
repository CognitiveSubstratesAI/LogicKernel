# S13AU handoff (edit-only; branch wip/s13au over wip/s13at 3f1f42d7b): where `swipl -f none -F none -c` (no files) goes next. NOTHING WAS COMPILED OR RUN.

## The path, read at the pin 18168e62 (call order, file:line in ~/dev-zone/swipl-devel)
1. src/pl-init.c:1676 `prologToplevel('$compile')` -> boot/toplevel.pl:1139-1152 `$compile` -> `$compile_` (load system init, `use_module(library(qsave))`, `qsave:qsave_toplevel`).
2. library/qsave.pl:1404-1411 `qsave_toplevel`: `qsave_options`, `$cmd_option_val(compileout, Out)`, `user:consult([])`, `qsave_program(Out, user:Options)` (:138-148, class runtime by default).
3. qsave_state (:150-175) -> write_state (:178-185) `zip_open_stream` -> write_zip_state (:187-192): `save_options` (writes `$prolog/options.txt`: S13AM), then
   `save_resources(RC, runtime)` (:473-478) -> `copy_resources/1` (:558-566) -> `'$rc_handle'(FromRC)`.
4. `'$rc_handle'/1`, src/pl-zip.c:1179-1195: `GD->resources.DB` NULL -> false. The kernel: `pl_rc_handle1_va` (src/pl-zip.jl, S13AS) is the whole body; `gd.resources_DB === nothing`, so it fails.
   write_zip_state fails, the cleanups run (zip_close/2, finalize_state deletes the file) and `$compile` prints goal_failed and halts 1: a plain return, st == 1 (not measured).
   If it answered: `zipper_members` (library/zip.pl:144: `zipper_goto(first)`, `zip_file_info_/3`, `zipper_goto(next)`), `copy_resource/3` (qsave.pl:570-586: `zipper_goto(file(Name))`,
   `zipper_open_current/3`, `zipper_open_new_file_in_zip/4`, `copy_stream_data`): all registered in the kernel (PL_predicates_from_zip: 10 predicates, the C table's 10). Then `lock_files`,
   `save_program` (`$open_wic`, pl-qlf.jl), `save_foreign_libraries`.

## The first obstacle is state, not a predicate
`GD->resources.DB` is opened by PL_initialise: pl-init.c:1515-1520 (`zip_open_archive(GD->paths.executable)`) or :1563-1568 (`openResourceDB(is_hash_bang)`, defined :1351-1394:
`-x file`, `<exe>.prc`, `<exedir>/swipl.prc`, `<home>/boot.prc`; `fatalNoResources` :713 when none). The kernel boots from the template's copy (PL_initialise_tail! DIVERGES 1; header of src/pl-init.jl)
and its home tree (`home/`: `boot`, `library`) holds no boot archive. `GD->paths.executable` has no field (the flag `executable` is the Julia binary).
Faithful next step (named, NOT done, a design for the dispatcher): a boot archive in the home tree, i.e. what pl-init.c:1559 (`GD->bootsession`: `zip_open_archive(compileOut, RC_WRONLY|RC_CREATE|RC_TRUNC)`)
and `swipl -b` write (`$prolog/state.qlf`, `$prolog/options.txt`, the boot resources), then a call of `openResourceDB` in `PL_initialise!` (:1563-1570, with `loadStateOptions` of its options.txt: written, pl-init.jl:422).
Opening one in every kernel run would make `'$rc_handle'/1` answer in all runs: the rows of test_zip1_swipl.jl that expect it to fail with no database (the S13AS handoff names them) would need the database cleared first.

## Ported (commits, oldest first)
1. b1c57f084 ADDED: `replace_extension(path, ext)` (pl-init.c:1323-1339, static) and `openResourceDB(ld, is_hash_bang, executable)` (pl-init.c:1351-1394, static) and `SWIPL_BOOT_BASE`, in src/pl-init.jl before `run_state`;
   manifest rows in test/static_analysis_manifest.jl after PL_set_resource_db_mem. DIVERGES (in the code comment): the executable path is an argument; `fatalError` is `error`; the errno text is always "not a ZIP file";
   the length tests are on `ncodeunits`; called by nothing.
2. 32996b2af TEST: test/core_lang/test_leftrows16.jl: testsets "replace_extension (pl-init.c:1323) ..." (9 rows, values from the C: swipl cannot answer a static function) and "openResourceDB (pl-init.c:1351) ..."
   (temporary tree: nothing, home without boot.prc, home/boot.prc, garbage swipl.prc passed over, bin/swipl.prc, foo.prc, -x file, -x garbage -> ErrorException text, `#!` ignores -x). tools/mutants/S13AU.py: 14 rows,
   each `old` once in src/pl-init.jl (python3 -I), py_compile clean, TARGETS = test_leftrows16.jl (the only test file that calls the two functions).
3. (this commit) DOC: the comments of the DIVERGES 3 text in src/pl-zip.jl, the LEFT OUT line of the pl-init.jl header, and the `-c` pin comment of test_firstboot_swipl.jl name the obstacle. The pin itself is not edited:
   its outcome (plain return, st != 0, or a NotPortedError) still holds; if the first run shows st == 1 plus the goal_failed message, tighten it to that.

## What the dispatcher must run (nothing below was run)
- `tools/warm.sh fmt`, `tools/warm.sh check`.
- Per-file runs on all three term types: test/core_lang/test_leftrows16.jl, test/core_lang/test_firstboot_swipl.jl; test/test_type_discipline.jl; `tools/pkgtest_way.sh test/core_lang/test_leftrows16.jl` (one at a time).
- Mutants: tools/mutants/S13AU.py by CI after the `mutants/` push.
- Read first on a red run: (a) `zipper_file(z)` is `z.path`: the open keeps the path string it was given (the rows compare strings built with `string(dir, "/name")`; `mktempdir` paths are absolute and clean);
  (b) a 3- or 4-byte garbage file must make `map_file` + `zip_open_archive_mem` answer nothing (not an exception); (c) `PL_global_data{_L16}()` + `PL_local_data` as the S13AT testset builds them
  (`_l16_engine()` runs `setupProlog`: it should serve `_query_gd(ld)`); (d) `err.msg` of `error(...)` is the text of fatalError; (e) fmt may re-align the comment columns of the new code.
- Static-analysis manifest: rows added for `replace_extension` (Tuple{String,String}) and `openResourceDB` (Tuple{LD,Bool,String}); `SWIPL_BOOT_BASE` is a const. docs/port_inventory.md and docs/architecture.md need regeneration (Julia).

## NOT RUN
Everything Julia. Not done, by design of the brief: no boot archive, no call of openResourceDB at boot (a design step), `fatalNoResources` (pl-init.c:713, needs `searchHome`), `is_hash_bang_file`.
