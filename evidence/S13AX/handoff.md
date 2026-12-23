# S13AX handoff (edit-only, branch wip/s13ax over b73a51798): `-c` along library(qsave), no boot archive. NOTHING WAS COMPILED OR RUN.

Read at the pin 18168e62: library/qsave.pl (qsave_toplevel 1404, qsave_program 141, qsave_state 150, write_state 178, write_zip_state 186, save_options 400,
save_resources 473, copy_resources 558, lock_files, save_program, save_modules/records/flags/...), boot/init.pl, src/pl-srcfile.c 767.

## The ordered predicate list of `swipl -f none -F none -c` (class runtime), has code or missing
Rulings kept: no boot archive, `'$rc_handle'/1` fails at boot, openResourceDB not called by PL_initialise!. So the path ends at step 9 (`'$rc_handle'` fails,
write_zip_state fails, cleanups run, `$compile` prints goal_failed, status 1). Steps 10-13 are what runs when a resource database exists.
1. `$compile` -> `qsave_toplevel`: `$cmd_option_val/2` HAS code (src/pl-prims.jl:5233); `set_prolog_flag(on_error)` has; `user:consult([])` has; `'$exit_code'/1` is
   PROLOG (boot/init.pl:4668, in home/boot/init.pl), no C.
2. `qsave_program`: check_options, meta_options, exe_file, qsave_init_file_option: Prolog over library(option)/library(error); `current_prolog_flag(windows)`.
3. `prepare_entry_points` -> `'$define_predicate'/1`: PROLOG (boot/autoload.pl:127); only reached with a goal/toplevel option (not plain `-c`).
4. `save_autoload` (default autoload(true)) -> `autoload_all/1` of library(prolog_autoload) -> `prolog_walk_code` of library(prolog_codewalk): a walk over every
   module. Foreign predicates it names (by reading the .pl, each found registered by name in src): predicate_property, clause/2 (pl-comp.jl:6139), nth_clause/3
   (pl-comp.jl:4295), `$get_predicate_attribute/3` (pl-proc.jl:3263), `$closure_predicate/2` (pl-wrap.jl:526), `$get_clause_attribute/3` (pl-proc.jl, used by
   clause_property/2 of boot/syspred.pl), `$module_property/2` (pl-modul.jl:1642), `$source_file_property/3`, `$init_goal/3` (dynamic, boot/init.pl:709). DEPTH NOT
   MEASURED: whether the walk over the whole kernel runs through is unknown; only a run names its first refusal. NOT proof of code beyond the name hits.
   Still without code in pl-srcfile.jl (listed in its NOT HERE comment): `$clause_from_source/4`, `$unload_file/1`, `$flush_predicate/1`, `$flushed_predicate/1` (nothing on this path was found to call them).
5. `qsave_state`: `system_specific_join` (flag executable_format, `absolute_file_name(path(objcopy))`), only with stand_alone(true); `open_map`; `prepare_state`
   (`$init_goal/3` forall, Prolog); `create_prolog_flag/3` HAS (src/os/pl-prologflag.jl:1814); `exists_file/1`, `delete_file/1` HAVE (src/os/pl-files.jl:1037-1041); `open/4` HAS (pl-file.jl).
6. `make_header`: `current_prolog_flag(executable)`, `posix_shell` (flag: NOT CHECKED, the grep was blocked by the context cap: first thing for the next agent), `format/3` on the stream.
7. `zip_open_stream/3` HAS (S13Y, src/pl-zip.jl:614).
8. `save_options`: `zipper_open_new_file_in_zip/4` HAS (pl-zip.jl:753), `format/3` and `close/1` on the entry stream (`SopenZIP`-like ZipEntry stream, `Snew(ZipEntry...)`) HAVE, `$cmd_option_val/2` HAS.
9. `save_resources` -> `copy_resources` -> `'$rc_handle'/1` HAS (pl-zip.jl:1026), FAILS at boot by the ruling. END of the boot path; `zip_close/2` of the cleanup HAS (pl_zip_close2_va, pl-zip.jl:683).
10. (behind a resource database) `zipper_members/2` (library/zip.pl: `zipper_goto/2`, `zip_file_info_/3`: HAVE, pl-zip.jl:817, 990), `copy_resource/3`: `zipper_goto`, `zipper_open_current/3` (HAS, 899), `zipper_open_new_file_in_zip/4`, `copy_stream_data/2` (HAS, pl-file.jl:3409).
11. `lock_files(runtime)` -> `'$set_source_files'/1`: WAS MISSING, PORTED THIS STEP (below).
12. `save_program`: `zipper_open_new_file_in_zip/4` with zip64(true), `current_prolog_flag(access_level)`, `'$open_wic'/2` HAS (pl-qlf.jl:848), then `create_mapping`, `save_modules`:
    `$qlf_start_module/1` (468), `$qlf_end_part/0` (556), `$add_directive_wic/1` (567), `$qlf_assert_clause/2` (624), `$qlf_current_source/1` (771), `$predefine_foreign/1` (pl-comp.jl:5312),
    `$set_predicate_attribute/3` (pl-proc.jl:1902), `$get_predicate_attribute/3`, `$current_prolog_flag/5` (pl-prologflag.jl:2052), `$local_op/3` (pl-op.jl:475), `current_key/1` (pl-rec.jl),
    `recorded/3` (pl-rec.jl:2133), `prompt/2`, `current_format_predicate/2` (pl-fmt.jl): all HAVE. `flag/3` is Prolog over `get_flag/2`, `set_flag/2` (pl-flag.jl HAS).
    **`current_flag/1` (pl-ext.c:173, `pl_current_flag` pl-flag.c:212, nondeterministic, FRG entry) is MISSING**: pl-flag.jl header says "not wanted yet". It is the next piece after `$set_source_files`.
    `$close_wic/0` HAS (pl-qlf.jl:873).
13. `save_foreign_libraries`: `current_foreign_library/2` (Prolog, library(shlib)), `'$mark_executable'/1` HAS (pl-files.jl:993) in finalize_state.

## Piece ported (one commit)
`'$set_source_files'/1`: src/pl-srcfile.jl `pl_set_source_files1_va` (PORT header names pl-srcfile.c:767-790), registered last in `PL_predicates_from_srcfile`
(the C table's order: set_source_files comes after fixup_reconsult). Behaviour: `system` marks every known file system and from_state, `from_state` marks every one
from_state, other atom -> domain_error(source_property, A1), non-atom -> type/instantiation error (PL_get_atom_ex). DIVERGES in the code comment: no `PL_LOCK(L_SRCFILE)`;
the loop reads `indexToSourceFile` (a destroyed slot is nothing).
- Manifest row: test/static_analysis_manifest.jl, after the `pl_set_source_file3_va` row (a foreign-context signature, so the T-parametric list is right).
- Tests: test/db/test_source_file_swipl.jl, last testset "'$set_source_files'/1 (S13AX)": the six error formals (nope, user, _, 1, "system", f(x)) as swipl 10.1.20 answered them
  (queried 2026-12-22), the from_state before/after answer [false,true] and resource [false,false], a file made after the call is untouched, system marks all, a two-file database
  (`LK.setupProlog`: indices 1 and 2) for the loop ends. `[]` as argument was left out (swipl answered domain_error; the kernel's PL_get_atom_ex on nil is unverified).
- tools/mutants/S13AX.py: 14 rows, each `old` counted once in src/pl-srcfile.jl (python3 -I check), S13AX-6 declared equivalent with the code reason (indexToSourceFile past the end gives nothing). TARGETS test_source_file_swipl.jl.
- Commit: ba086abab22383a94b3d45ea9daf79ff56dd84f4.

## What the dispatcher must run (nothing was run)
`tools/warm.sh fmt`, `check`; `test/db/test_source_file_swipl.jl` on all three term types (the new testset uses `_loaded`, `kcall`, `LK.setupProlog(_TL)`, `LK.SF_MAGIC`; first look if red:
(a) `enc(child(ball, 2))` of an error ball, (b) `lk_gnd(_TL, "system")` as a string argument, (c) `sa.index == 1` in the `setupProlog` database); `test/test_type_discipline.jl`;
`tools/pkgtest_way.sh test/db/test_source_file_swipl.jl`; mutants by CI after the `mutants/` push. docs/port_inventory.md, docs/architecture.md and docs/r2_upstream.tsv (row 215 `$set_source_files/1`) are
regenerated by the tool (Julia).

## Next pieces, ranked
1. `current_flag/1` (pl-flag.c:212, `pl_current_flag(term_t k, control_t h)`, nondeterministic over `gd.flags_table`; registered as FRG in pl-ext.c:173; pl-flag.jl header line 13 says "not wanted yet": a
   nondeterministic foreign with a context; see how pl_recorded / `current_key/1` (pl-rec.jl:1321) iterate). Test rows as `current_key`'s style plus a swipl query of `findall(K, current_flag(K), L)` after `flag(a,_,1)`.
2. Check `posix_shell` and `executable_format` flags exist (step 6, 5); `format/3` into a ZipEntry stream.
3. Run `-c` on the daemon after the pieces: the first named refusal in step 4 (autoload_all) decides the next piece; the test_firstboot_swipl.jl `-c` row accepts a plain return or a named refusal.
4. DESIGN (for the dispatcher, same as S13AU): faithful `-c` to completion needs the boot archive; the rulings hold, so the end state of the boot path stays `'$rc_handle'` failing.
