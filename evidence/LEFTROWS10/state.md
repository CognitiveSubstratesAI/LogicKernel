# LEFTROWS10 state (edit-only lane, worktree lk-lane-leftrows10, base bfc946978)

Order: pl-prims.c, pl-init.c, pl-atom.c. Pin swipl-devel 18168e62. Piece 1 agent hit the 150k cap: the next agent
continues at "pl-init.c: TO DO" below.

## pl-prims.c (14 rows): DONE, committed e21079131
- ALREADY PORTED before this lane (marker present, registered in pl-prims.jl): $is_char ($is_char_code, $is_char_list,
  $is_code_list at pl-prims.jl:2827-2892), $term_id (2159), $unbind_template (3820), $filled_array (3788),
  term_hash/4 (marker `term_hash4`, 5799, registered 5905), $depth_limit, $depth_limit_true (5314, 5349, registered 5936).
- append_text_to_buffer: its logic lives in `atomic_list_concat` (parts vector + PL_concat_text); PORT marker added there.
- unvisit, popVisited: PORTED as `unvisit_marked_cells`, `popVisited_cells` (after unvisit_cells); manifest rows,
  test in test_walks_cells.jl (NOT RUN), mutants LEFTROWS10-P1..P6 in tools/mutants/LEFTROWS10.py (TARGETS_PRIMS).
- API_STUB (D): not a function.

## pl-init.c: IN PROGRESS (UNCOMMITTED edit in the worktree: src/pl-init.jl)
`src/pl-init.jl` has a block inserted just before `# PORT: pl-init.c usage as pl_usage0_va` (agent ran out of
context before commit). It holds: giveVersionInfo (help/arch/version; --abi_version raises NotPortedError; not wired into
PL_initialise! because upstream exit(0)s), BAD_HOME_* consts, ABI_MAX, remove_trailing_whitespace, match_abi_version,
check_home(dir, abi) (abi is an ARGUMENT: the kernel has no VM/foreign signature, so abi_version/print_abi_version are
SKIPPED), warn_bad_home(ld, prefix, dir, code) (collected via _qlf_Sdprintf!), PLHOMEVAR_1/2 + PLHOMEFILE consts,
findHomeFromEnvironment(), findHomeFromExecutable(ld, symbols), setStringP(loc, val) (returns the new value),
sysError/PL_system_error/PL_api_error/fatalError (Julia `error`, text "ERROR: system error: MSG" etc.),
emacs_module_init(::Any)=0, PL_winitialise!(gd, ld, wargv) (wide chars -> UTF-8, then PL_initialise!),
pl_run_state1_va (NOT registered in PL_predicates_from_init: registering moves the boot-image pin; the brief forbids it).
Nothing of it has been read back since the insert: next agent must `git diff src/pl-init.jl`, check it, then:
1. add manifest rows after `(LK.arch, Tuple{LD}, false),` in test/static_analysis_manifest.jl (every method must have one):
   (LK.giveVersionInfo, Tuple{LD, String}, false), (LK.remove_trailing_whitespace, Tuple{String}, false),
   (LK.match_abi_version, Tuple{String, String}, false), (LK.check_home, Tuple{String, String}, false),
   (LK.warn_bad_home, Tuple{LD, String, String, Int}, false), (LK.findHomeFromEnvironment, Tuple{}, false),
   (LK.findHomeFromExecutable, Tuple{LD, Union{Nothing, String}}, false),
   (LK.setStringP, Tuple{Union{Nothing, String}, Union{Nothing, String}}, false),
   (LK.sysError, Tuple{String}, false), (LK.PL_system_error, Tuple{String}, false), (LK.PL_api_error, Tuple{String}, false),
   (LK.fatalError, Tuple{String}, false), (LK.emacs_module_init, Tuple{Int}, false),
   (LK.PL_winitialise!, Tuple{GD, LD, Vector{Vector{Int32}}}, false),
   (LK.pl_run_state1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false)
   (RISK: always-throwing sysError/fatalError infer Union{}; if JET objects, make them return nothing after the error call
   inside a never-taken branch, or exempt them with a reason in DISPATCH_EXEMPT.)
2. tests in test/core_lang/test_lb7_swipl.jl (harness: `_LB7`, `_lb7_user_output_of(f, T)`, gd/ld from `LK.PL_global_data{T}()`,
   `LK.PL_local_data{T}(gd)`; ld.messages entries are `(:error, mk_sym(T, Symbol(text)))`, read with `sym_text`): giveVersionInfo
   ("--help" prints usage, "--arch" = PLARCH*"\n", "--version" as the version testset, "--abi_version" throws NotPortedError,
   "-x"/"help" false); check_home on a mktempdir (no dir -> -4, dir without ABI -> -1, empty ABI -> -2, ABI "abc\n" vs "abc" -> 1,
   vs "abd" -> -3, 70-byte first line cut at 49 bytes); warn_bad_home texts of the four codes and "?" for another;
   findHomeFromEnvironment with withenv (SWI_HOME_DIR wins over SWIPL; neither -> nothing); findHomeFromExecutable with a temp tree
   `<root>/bin/x` and `<root>/swipl.home` holding a relative and an absolute link (needs a ld: `AbsoluteFile` takes it); setStringP;
   sysError etc. `@test_throws ErrorException`; PL_winitialise! conversion (test the argv through a gd/ld whose parse fails, or
   factor the conversion into a helper `_winit_argv(wargv)` first: recommended); pl_run_state1_va through the CLN_* values.
3. mutants: append to tools/mutants/LEFTROWS10.py (TARGETS naming test_lb7_swipl.jl and any test reaching the code), `old` must occur once.
4. commit ("ADDED: pl-init.c ..."), then update this file.
SKIPPED (pl-init.c), with reasons:
- PL_set_resource_db_mem: GD->resources.DB does not exist and zip_open_archive_mem raises NotPortedError (pl-zip.jl:297).
- abi_version, print_abi_version: no PL_QLF_LOADVERSION/PL_FLI_VERSION/foreign signature/VM_SIGNATURE in the kernel.
- PL_on_halt, PL_exit_hook, register_halt, run_on_halt (D, pointer call): GD has no on_halt_list/exit_hooks/halting fields;
  adding them needs a struct change plus calls in PL_cleanup (pl-init.jl:61) and PL_halt (pl-fli.jl:2212).
- findRelHome: PLRELHOME is a build define not in the sources read. findHomeFromFramework (macOS dladdr), searchHome, findHome,
  initPaths, initDefaults, cleanupPaths: platform/exit (class C), the kernel has defaultSystemInitFile only.
- setTraditional: needs resetListAtoms (traditional lists); the kernel is SWI-7 only (parse raises NotPortedError, pl-init.jl:583).
- openResourceDB, loadStateOptions: saved states / resource DB not in the kernel (header LEFT OUT).
- abort_sig, set_cleanup_timeout, printCrashContext, vsysError, vfatalError, fatalNoResources, setupGNUEmacsInferiorMode: signals,
  timers, backtraces, process end (class C): represented by the Julia `error` wrappers above.
- warning: already ported (`vwarning as warning`); cleanupOptListP, opt_append, version, arch: done by claB2.
- BeginPredDefs (D), setEarlyDefines (D): not functions the kernel needs (EARLY_DEFINES table is ported).

## pl-atom.c: NOT STARTED (41 rows; claB2 did del_type_units, PL_blob_gc_released, considerAGCType, sub_size)
Queue ~/backups/lk-reports/progress_main/PORT_QUEUE.md line 823. C copy: `git -C ~/dev-zone/swipl-devel show 18168e62:src/pl-atom.c`.
Do NOT grep recursively over swipl-devel or src/ (hook): use `src/*.jl` globs; capability_search.sh searches the other repos, not the lane.
