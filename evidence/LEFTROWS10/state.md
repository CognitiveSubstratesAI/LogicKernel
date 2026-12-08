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

## pl-init.c: DONE (UNRUN), committed 9ef20dd64 (block), 529c15d46 (read back; _winit_argv split out), 772229c01 (manifest rows), 78baec46c (tests + findHomeFromEnvironment Getenv fix), b9afaabf7 (mutants I1-I31)
Block read back against pl-init.c at the pin: logic matches. Fix: findHomeFromEnvironment treats a value of PATH_MAX bytes or more as unset
(Getenv NULL) and tries the second variable. Manifest: 5 rows in the LB7 T-list after `arch`, 11 in `_MANIFEST_LB7_FREE`.
Tests: end of test/core_lang/test_lb7_swipl.jl (NOT RUN). Mutants: tools/mutants/LEFTROWS10.py I1-I31, TARGETS_INIT = test_lb7_swipl.jl.
For the gate step: (a) JET on the always-throwing sysError/PL_system_error/PL_api_error/fatalError (infer Union{}; dispatcher: leave,
the gate step handles the exemption); (b) the mutants' `old` lines are unique but a `tools/warm.sh fmt` rewrap needs a re-fit; (c) in the tests:
`findHomeFromExecutable` rows assume AbsoluteFile canonicalises `//` and `./` and `..` (pl-os.jl:540) and that a fresh gd has `file_name_variables` off;
(d) `$run_state/1` is NOT registered in PL_predicates_from_init (pin step later, dispatcher decision); (e) halt hooks (PL_on_halt, PL_exit_hook,
register_halt, run_on_halt) are a separate later step: GD needs on_halt_list/exit_hooks fields and calls in PL_cleanup (pl-init.jl:61) and
PL_halt (pl-fli.jl:2212).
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
