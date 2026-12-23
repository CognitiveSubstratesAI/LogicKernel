# S13BA handoff (edit-only, branch wip/s13bb over f417fd979): the flags library(qsave) reads, then the list of what the `swipl -c` path still needs. NOTHING WAS COMPILED OR RUN.

## Piece 1 DONE (commit 0cea24268877d034e13866d55373ddf03fb69088): `executable_format`, rows, mutants
- src/os/pl-prologflag.jl: `setPrologFlag(gd, "executable_format", FT_ATOM | FF_READONLY, "elf")` right before `executable` (pl-prologflag.c:2557-2559; EXEC_FORMAT of a Linux build,
  cmake/Params.cmake:68). The NOT DEFINED header comment (line ~33) no longer names it.
- test/core_lang/test_prolog_flag_swipl.jl: `"executable_format" => _BUILD` removed from PINNED_ONLY_SWIPL (the .pl/.out are untouched). New testset "executable_format, posix_shell and
  executable == live swipl (the qsave flags)", six rows t_ef1-t_ef3, t_ps1, t_ex1, t_ex2, expected values queried from swipl 10.1.20 (2026-12-22): executable_format `elf-read-atom`,
  `current_prolog_flag(executable_format, elf)` yes, posix_shell `/bin/sh-write-atom`, executable kind `atom-read-atom`, and `set_prolog_flag` on executable_format / executable raises
  permission_error(modify, flag, <key>) (the rows catch it and answer the three formal arguments). KNOWN DIFFERENCE, `executable`: swipl's value is its own binary
  (pl-prologflag.c:2560), the kernel's the Julia binary, so the row asks the kind of the value only (comment in the test).
- tools/mutants/S13BA.py: 7 rows (value pe, read-only dropped on executable_format, flag line removed, posix_shell value and access, executable access and empty value), each `old` counted once
  in src/os/pl-prologflag.jl (python3 -I). TARGETS test_prolog_flag_swipl.jl and test_q10_swipl.jl (posix_shell reaches shell/2 there).
- FIRST THINGS TO LOOK AT IF RED: (a) the `\\==` in the Julia triple-quoted program of t_ex1 (written `\\==` so the program text holds `\==`), (b) `rowline("t_ef2", _tls("yes"))`,
  (c) the key-set testset: it now expects `executable_format` in BOTH lists; if it still lists it as swipl-only, the PINNED_ONLY_SWIPL edit did not land.

## Piece 2: the ordered list on the `swipl -c` save path, after the flags (read, not run)
Read: library/qsave.pl at the swipl-devel checkout in ~/dev-zone/swipl-devel (the same text S13AX read at the pin), the kernel registration names (a name grep per predicate; the C tables
come from docs/r2_upstream.tsv, 706 names found registered by a regex that misses some forms, so every hit of the diff below was re-checked by hand).
Result by NAME: every foreign predicate that qsave.pl, prolog_autoload.pl and prolog_codewalk.pl call by name HAS code in the kernel; the rest they call is Prolog (boot/ or library/):
`'$head_name_arity'/3` (boot/init.pl:324), `'$save_lex_state'/'$restore_lex_state'`, `current_module/1`, `default_module/2`, `flag/3` (boot/syspred.pl:210), `current_foreign_library/2` (library(shlib)),
`zipper_append_file/4`, `copy_file/2` (library(filesex), a package foreign, only for `foreign(copy)`). Verified HAS: `$clause/4` (pl-comp.jl:6147), `$wrapped_predicate/2` (pl-wrap.jl:519),
`$get_dict_ex/3` (pl-dict.jl:1692), `$c_current_predicate/2` (pl-ext.jl:57), `$rule/2,3` (pl-comp.jl:6151), `$notrace/2`, `$call_no_catch/1` (pl-pro.jl, ported UNREGISTERED, comment line 24),
`current_flag/1` (S13AZ), `$qlf_module/2` (pl-qlf.jl:1205), `$push_input_context/1` (pl-file.jl:5065), `prompt/2` (pl-file.jl:5050), `current_format_predicate/2` (pl-fmt.jl:1501).
So the name check names NO predicate that blocks the path. DEPTH is still not measured: what remains is the order a run would test, with the first named refusal deciding the next piece:
1. qsave.pl:1404 `qsave_toplevel` -> `qsave_program` (141) -> `qsave_state` (151-176): flags `executable_format` (qsave.pl:267, done here), `executable`, `posix_shell` (make_header) all read now.
2. qsave.pl:750 `save_autoload` -> prolog_autoload.pl:103 `autoload_all/1` -> `prolog_walk_code`: Prolog over `$get_predicate_attribute/3`, `$closure_predicate/2`, `$current_source_module/1`, `$set_source_module/1`, `$qlf_module/2`, `clause/2`, `nth_clause/3`. DEPTH NOT MEASURED (a walk over every module).
3. qsave.pl:634 `save_program`: `$open_wic/2`, `create_mapping`, `save_modules` (663) with `$qlf_start_module/1`, `$add_directive_wic/1`, `$qlf_assert_clause/2`, `$predefine_foreign/1`, `$set_predicate_attribute/3`, then
   `save_records` (883), `save_flags` (900: `current_flag/1`, `flag/3`, `$add_directive_wic` of `set_flag/2`), `save_prompt`, `save_imports`, `save_prolog_flags` (`$current_prolog_flag/5`), `save_operators` (`$local_op/3`), `save_format_predicates`.
4. qsave.pl:1096 `save_foreign_libraries`: `current_foreign_library/2` with no loaded foreign library answers nothing at boot; a library loaded would need `open_shared_object/3` (pl-load.c, STILL WITHOUT CODE, a
   build-feature family `O_DYNAMIC_EXTENSIONS` the kernel answers as a build without it, see the NOT DEFINED comment of pl-prologflag.jl).
Still without code in the C tables and NOT on this path by the callers read (no caller found in boot/ library/qsave/prolog_autoload/prolog_codewalk): `$default_predicate/2` (pl-proc.c:4141),
`copy_predicate_clauses/2` (pl-proc.c:4328), `$require/1` (pl-ext.c:133, FRG META), `$foreign_predicate_source/2` (pl-proc.c:4394; callers boot/syspred.pl:1030 `$foreign_source_location`, library/listing.pl:309:
the message system's source location of a foreign predicate, not the save path), `$addr2line/2` (pl-proc.c:4410, same family). None is a one-edit port of a self-contained predicate that this path needs, so NO predicate was ported:
the ruling of the brief (port one only if clearly missing and self-contained) says stop here; `$foreign_predicate_source/2` is the smallest (it always fails without addr2line support: swipl's C says "Fails silently
if there is no support to fetch the description"), a candidate for a later small piece but not for this path.

## What the dispatcher must run (nothing was run)
`tools/warm.sh fmt` (the new rows and the `setPrologFlag` call), `check`; `test/core_lang/test_prolog_flag_swipl.jl` on all three term types; `test/core_lang/test_q10_swipl.jl` (posix_shell reader, untouched but a mutant target);
`test/test_type_discipline.jl`; `tools/pkgtest_way.sh test/core_lang/test_prolog_flag_swipl.jl`; mutants by CI after the `mutants/s13ba` push at the SAME SHA as the gate push. No manifest row (no new function).
Then (the open decision, as in S13AX/S13AZ): run `-c` on a daemon; the first named refusal of qsave_toplevel names the next piece.
Daemon state: none started or stopped by this agent; lanes.conf untouched.
