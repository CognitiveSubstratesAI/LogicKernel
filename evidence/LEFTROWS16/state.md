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

## (4) src/pl-init.c — DESIGN ONLY, NOTHING EDITED YET (the first agent hit the 150k cap before the edit; the next agent writes it)
Read already (do not re-read the C; line numbers at the pin): `warning` :2132 (wrapper of vwarning; the Julia `warning` carries the marker `# PORT: pl-init.c vwarning as warning`
at src/pl-init.jl:103); `getVarFromStream` :1018-1053; `loadStateOptions` :1055-1066; `findRelHome` :546-576 (`#ifdef PLRELHOME`); `PL_set_resource_db_mem` :1687-1694;
`setTraditional` :1096; `abi_version` :1803; `print_abi_version` :1819; `register_halt` :1867; `PL_on_halt`/`PL_exit_hook` :1880/:1885; `openResourceDB` :1351.
Already marked: `$run_state` (`run_state as pl_run_state1_va`), `PL_api_error`, `PL_system_error`, `arch`, `check_home`, `cleanupOptListP`, `fatalError`, `findHomeFromEnvironment`,
`findHomeFromExecutable`, `giveVersionInfo`, `opt_append`, `setStringP`, `sysError`, `version`, `warn_bad_home`, `PL_winitialise`, `emacs_module_init`.
Plan (4 edits, then manifest + tests + mutants):
 a. src/pl-init.jl: one line `# PORT: pl-init.c warning` above `# PORT: pl-init.c vwarning as warning` (the queue row `warning` is the wrapper; the Julia function is both).
 b. src/pl-init.jl, before `# PORT: pl-init.c memarea_limit`: `getVarFromStream(s::IOSTREAM)::Union{Nothing,Tuple{String,String}}` — loop: name = UInt8[]; read Sgetc; EOF -> return nothing;
    '=' -> value phase; '\n' in the name phase -> discard, start again; else push UInt8(c & 0xff). Value phase: EOF or '\n' -> return (String(name), String(value)); else push.
    `loadStateOptions(gd::PL_global_data{T}, ld::PL_local_data{T}, opts::IOSTREAM)::Bool`: rc=false; while (nv = getVarFromStream(opts)) !== nothing: set_pl_option(gd, ld, nv[1], nv[2]); rc=true; end; rc.
    (`set_pl_option(gd, ld, name, value)` is src/pl-prims.jl:5205; OPTDEFS names: stack_limit goals toplevel init_file system_init_file script_file config compileout class search_paths defines pldoc_server nosignals home;
    "goal" is renamed "goals"; a Bool option takes "true"/"false"; an unknown option answers false but loadStateOptions still returns true.)
 c. src/pl-init.jl, before `# PORT: pl-init.c setStringP`: `findRelHome(ld::PL_local_data, symbols::Union{Nothing,AbstractString}, relhome::AbstractString)::Union{Nothing,String}`: symbols===nothing -> nothing;
    bindir = DirName(String(symbols)) (nothing -> fatalError("Executable path name too long")); if ncodeunits(bindir)+ncodeunits(relhome)+2 > PATH_MAX -> same fatalError;
    home = AbsoluteFile(ld, string(bindir, "/", relhome)); nothing -> same fatalError; return home. DIVERGES: PLRELHOME is a build constant (cmake/Params.cmake) -> argument `relhome`.
 d. src/pl-init.jl, before `# PORT: pl-init.c run_state as pl_run_state1_va`: `PL_set_resource_db_mem(ld::PL_local_data, data::AbstractVector{UInt8}, size::Int)::Bool`: `db = zip_open_archive_mem(ld, view(data, 1:size), RC_RDONLY)`;
    `return db !== nothing`. DIVERGES: `GD->resources.DB` has no field; zip_open_archive_mem (src/pl-zip.jl:302, signature `(ld, mem::AbstractVector{UInt8}, flags::Int)::Union{}`) is a named refusal (ZIP1): this always raises NotPortedError.
 e. manifest rows (test/static_analysis_manifest.jl, next to `LK.findHomeFromExecutable` ~:5175 and `LK.setStringP` ~:5218): (LK.getVarFromStream, Tuple{LK.IOSTREAM}, false), (LK.loadStateOptions, Tuple{GD, LD, LK.IOSTREAM}, false)
    (check the aliases GD/LD at that site), (LK.findRelHome, Tuple{LD, Union{Nothing,String}, String}, false), (LK.PL_set_resource_db_mem, Tuple{LD, Vector{UInt8}, Int}, false); comment `# LEFTROWS16`.
 f. test rows for test/core_lang/test_leftrows16.jl (engine helper `_l16_engine()` exists; findHomeFromExecutable's test in test_lb7_swipl.jl:1010 is the model, `LK.PL_local_data{T}(LK.PL_global_data{T}())` suffices for findRelHome):
    getVarFromStream on `LK.Sopen_string(Vector{UInt8}(codeunits(txt)), length(codeunits(txt)), "r")`: "a=b\n" -> ("a","b") then nothing; "x=\n" -> ("x",""); "=v\n" -> ("","v"); "\n\nk=v\n" and "junk\nk=v\n" -> ("k","v");
    "k=v" (no newline) -> ("k","v") then nothing; "abc" -> nothing; "k=a=b\n" -> ("k","a=b"). loadStateOptions: "toplevel=mytop\nnosignals=true\ngoals=g1\ngoal=g2\nunknown=zz\n" -> true, gd.options.topLevel=="mytop", nosignals true,
    goals == baseline*["g1","g2"] (take the length before); "" and "\n\n" and "abc" -> false. findRelHome(ld, root*"/bin/swipl", "..") == root (mktempdir, realpath), "../lib/swipl" == dirname(root)... use `root*"/lib/swipl"` via "../lib/swipl" from root*"/bin/x"; nothing -> nothing;
    too long: symbols "/"*"x"^(PATH_MAX-10)*"/swipl", relhome "y"^20 -> ErrorException with msg "[FATAL ERROR: Executable path name too long]". PL_set_resource_db_mem: `@test_throws LK.NotPortedError LK.PL_set_resource_db_mem(ld, UInt8[1,2,3], 3)` and for size 0.
 g. tools/mutants/LEFTROWS16.py: add I-mutants to the file (M1-M7 exist; `I = "src/pl-init.jl"` is defined): `'\n'` -> `'\r'` in each phase, `c == EOF && return nothing` dropped, `found || continue` removed, `rc = true` -> `rc = false`,
    `+ 2 > PATH_MAX` -> `+ 3 > PATH_MAX`, `"/", relhome` -> `"", relhome`, `db !== nothing` -> `db === nothing`. Every `old` once (verify with chk2.py, cwd = worktree, one argument).
 Skipped (reason): `abi_version`, `print_abi_version` (need `PL_FLI_VERSION`/`PL_QLF_LOADVERSION`/`GD->foreign.signature`/`VM_SIGNATURE`: none exists; giveVersionInfo already refuses `--abi_version` by name; a made-up signature is a design decision),
 `setTraditional` (needs `resetListAtoms`; the kernel is SWI-7 only, `--traditional` raises NotPortedError at pl-init.jl:583), `register_halt`/`PL_on_halt`/`PL_exit_hook` (the hook lists `GD->os.on_halt_list`, `exit_hooks` are fields that do not exist: a struct change
 and a function-pointer list; `run_on_halt` is class D), `openResourceDB` (zip_open_archive refusal, `GD->paths.executable`, `systemDefaults.home`: the resource database), all class C rows (OS, platform, threads).

## Gate-step list (when the pieces are done)
`tools/warm.sh fmt` (aligned comments), `warm.sh check`, `warm.sh file test/core_lang/test_leftrows16.jl` on all three term types, `tools/pkgtest_way.sh test/core_lang/test_leftrows16.jl`, test/test_type_discipline.jl, `warm.sh inventory`,
mutants/LEFTROWS16 + gate at the same SHA (TARGETS = test_leftrows16.jl only: nothing else calls the new functions). New predicates: none (no PRED_IMPL ported). No struct touched.
Rows likely to fail first (nothing run): (i) `cleanupModules!` rows: `ld.modules_source = a.index` assumes the plain Int field; `LK.lookupModule(gd, atom)` on `setupProlog`'s database; (ii) the second engine in the cleanup testset (a fresh `setupProlog`
of the same term type in one process); (iii) `MODULE_user` compared by index after the table is emptied (field `gd.modules_user` stays the old record).
Questions: none that block.
