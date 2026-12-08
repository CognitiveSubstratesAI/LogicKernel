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

## MARKER RULE for a PRED_IMPL port (decided by reading workflows/lk_progress.py, 2026-12-08)
The queue's names for a C file are `c_defs` of each line: a C definition at line start, plus the string of `PRED_IMPL("name", ...)`
(lk_progress.py:230). `ported_in` (:352) counts a name only when a `# PORT: <file>.c <name>` marker names it exactly (RX_PORT :69, `\S+`, so
`$name` is fine), or when workflows/LK_PORT_NAME_MAP.tsv (dispatcher-owned, D-1271 (1)) maps the queue name to a marker name that is counted.
So a PRED_IMPL port carries `# PORT: pl-x.c $pred_name as pl_pred_name_va` (precedent pl-qlf.c $qlf_dependency); the C cname
(`unbind_template`, `pl_depth_limit`, `term_hash4`) is NOT the queue name. A marker of a real C function of the same cname (`is_char`
at pl-prims.jl:2827, the helper C function) stays. `# ORIGINAL:` is not counted. Rows already in the name map ($depth_limit_false,
$depth_limit_except, $factorize_term, ...) are left. Applied in the pl-prims.jl block: $term_id, $is_char, $is_char_code, $is_char_list,
$is_code_list, $filled_array, $unbind_template, $depth_limit, $depth_limit_true (marker now `$name`), term_hash (was `term_hash4`, the
queue name is the PRED_IMPL string `term_hash`). Comments only.

## pl-atom.c: STATE AT THE 2026-12-08 HAND-BACK (piece 3; supersedes the "DONE IN THE WORKTREE" paragraph below)
COMMITTED: d7278105d (pl-prims.c marker renames, rule above), c435c62cf ($atom_references test + mutants A1-A4), 2bf1dd9f4 ($atom_completions/2 code:
pl_atom_completions2_va, extend_alternatives, is_identifier_text, compareMatch, _strcmp_key, get_atom_ptr_text, ALT_SIZ/ALT_MAX; manifest rows),
142b85798 (tests for them at the end of test/core_lang/test_atom_api_swipl.jl + mutants C1-C18, C4b; C6 EQUIVALENT). All UNRUN.
UNCOMMITTED in the worktree: src/pl-atom.jl `del_type_live(reg, a)` and `add_type_units(reg, a)` (after del_type_units, markers present). STILL TO DO for
them: (a) manifest rows after `(LK.del_type_units, ...)` at test/static_analysis_manifest.jl ~6440: `(LK.del_type_live, Tuple{LK.blob_registration, LK.atom}, false)`
and `(LK.add_type_units, ...)`; (b) a testset at the end of test/core_lang/test_atom_api_swipl.jl (do_init_atoms!(atoms_t()), a 15-byte atom,
blob_registration(text_atom,1,1,UInt64(0)): live 3 / space 40 -> (2,25) -> (1,10) -> (0,0) no wrap; add_type_live then del_type_live = (0,0); add_type_units
only with gc_margin 5: 15, then 30, del_type_units back to 15); (c) mutants D1-D4 in tools/mutants/LEFTROWS10.py (add `A = "src/pl-atom.jl"`;
live -= 0; space without sub_size; add_type_units without the gc_margin test; +2*length), TARGETS_ATOM; (d) commit. Check each mutant `old` once
with `python3 -I` (a scratch script like the one used: runpy the mutants file, count `old` in `file`).
Naming rule for markers decided in task 1 (above). Not tested: the `index % 256 == 0 && PL_handle_signals(ld) < 0` interrupt branch of extend_alternatives.
Assumptions the first run must confirm: `_atom_word!(ld, _aas(T, "..ā"))` makes a ucs_text atom; `atomSymbol` is nothing for an atom made by
lookupAtom on bytes; `LK.PL_get_text` returns a non-canonical text (so PL_canonicalise_text_ex in the predicate matters); a second `PL_local_data{T}(gd)`
works for the unbound-prefix row; `ld.atom_nil_w` is set on a fresh ld (`get_atom_ptr_text` of `[]` row).
TASK 4 (rest of "### src/pl-atom.c" of PORT_QUEUE.md), decided by reading the C at the pin (pl-atom.c:264-300, 640-665, 780-830, 1785-1815):
- PORTED: del_type_live, add_type_units (above, once committed); $atom_references, $atom_completions, extend_alternatives, is_identifier_text, compareMatch.
- SKIPPED dbgAtomName: only caller is the "OOPS: PL_unregister_atom(): -1 references" diagnostic (:1732) of a refusal here, and its third branch calls
  the blob type's `write`, which PL_blob_t (src/SWI-Prolog.jl:435: flags, name) does not have.
- SKIPPED findAtomSelf: `#ifdef O_DEBUG` only (pl-atom.c:1787), debug build.
- SKIPPED PL_unregister_blob_type: unlinks the type from GD->atoms.types and re-marks every atom of the type unregistered_blob_atom (PL_LOCK(L_MISC),
  `unregistered_blob_atom` type, atoms are never destroyed here); the kernel's registrations live in atoms_t.types with no unlink step: needs a design.
- NOT YET READ (next piece decides, all atom-GC/thread internals, expected SKIPPED as the earlier decided ones): claimAtomSlot, reserveAtomSlots (the
  hole-finding branch is O_ATOMGC; the kernel has `reserveAtom`, single thread), bump_atom_references, register_atom, unregister_atom (the reference
  API is a refusal, D-0634 D5), markAtom, unmarkAtoms, invalidateAtom, destroyAtom, collectAtoms, cleanupAtoms, atom_generator_create_key and
  atom_generator, BeginPredDefs and static_assert (D, not functions).
- Earlier decided SKIPPED stay as written below.
Sandbox note: the 150k cap hook blocked the last Bash call (the python script that would have applied (a)-(c) never ran: nothing of it is on disk).

## pl-atom.c: IN PROGRESS (41 rows; claB2 did del_type_units, PL_blob_gc_released, considerAGCType, sub_size)
DONE IN THE WORKTREE, UNCOMMITTED at the 150k hand-back (git diff src/pl-fli.jl test/static_analysis_manifest.jl): (1) marker fixes: the
queue names a PRED_IMPL row by the predicate name, so `# PORT: pl-atom.c complete_atom as pl_complete_atom3_va` became `$complete_atom as ...`
and `# ORIGINAL: pl-atom.c blob/2 as pl_blob2_va` became `# PORT: pl-atom.c blob as pl_blob2_va` (precedent: pl-qlf.jl `$qlf_dependency`);
(2) NEW `pl_atom_references2_va` ($atom_references/2, class A) after pl_complete_atom3_va in src/pl-fli.jl, NOT registered (pin step), manifest
row added in the pl_*_va list next to pl_complete_atom3_va (test/static_analysis_manifest.jl ~2099). STILL TO DO for it: a test (append to
test/core_lang/test_atom_api_swipl.jl; harness `_AAT`, `_aas(T, name)`; call `LK.pl_atom_references2_va(ld, t, 2, ctx)` with ctx =
`LK.foreign_context{T}(LK.FRG_FIRST_CALL, UInt(0), nothing)`, `ld.GD` need not be set; expected: FTRUE and the integer
`ATOM_REF_COUNT(atomValue(ld.atoms, w).references)` (w from `LK._atom_word!(ld, a)`), >= 1; a differing bound integer -> FFALSE; check
PL_get_integer / PL_put_integer signatures first), a mutant (src/pl-fli.jl: `ATOM_REF_COUNT(av.references)` -> `av.references`-free constant 0;
`(k == DU_WORD && isAtomW(w)) || return FFALSE` -> removed; TARGETS test_atom_api_swipl.jl), then commit.
DECIDED FOR THE REST (reading done, nothing else coded):
- ALREADY PORTED, queue row is a naming artefact: `$complete_atom` (marker fixed above), `blob` (marker fixed above).
- SKIPPED (no atom GC, no per-thread reserved slots, no gc hook in atoms_t: a struct change would also touch the boot image): AGC_wanted, PL_agc_hook
  (needs a `gc_hook` field: GD->atoms.gc_hook), releaseReservedAtoms (LD->atoms.reserved batches; reserveAtom is single-thread), considerAGC,
  maybe_free_atom_tables (rehashAtoms keeps no previous table), exitAtoms (DEBUG(MSG_HASH_STAT) + PL_on_halt: halt hooks are a later step).
- SKIPPED, debug build only (O_DEBUG / O_DEBUG_ATOMGC not set): checkAtoms_src, track_atom (`$track_atom/2`, `track_atom/2`).
- SKIPPED: resetListAtoms (the `--traditional` switch; the kernel is SWI-7 only, as setTraditional), compare_unavailable (needs the
  `unavailable` blob type of dead blobs: no PL_free_blob, deadBlobType not ported, see pl_blob2_va DIVERGES).
- NOT YET DONE, portable with what exists: `$atom_completions/2` + extend_alternatives (C :2353-2600; ALT_SIZ 80, ALT_MAX 256; walk like
  `current_blob` over atoms with an interface symbol; helpers to check by `src/*.jl src/os/*.jl` glob: PL_cmp_text (os/pl-text.jl),
  get_atom_ptr_text, is_identifier_text (NOT found), qsort by strcmp of the name; unregistered like the others), dbgAtomName (C :1605-1620: text
  atom -> name + enc 'L', UCS -> 'W', else the type's write into a memory stream; only used by the debug trace), PL_atom_generator /
  PL_atom_generator_w / atom_generator (C :2640-2740, readline completion: state is LD->atoms.generator, no such field in the local data: skip
  unless a field is added; thread-key variant is class C).
Original note:
Queue ~/backups/lk-reports/progress_main/PORT_QUEUE.md line 823. C copy: `git -C ~/dev-zone/swipl-devel show 18168e62:src/pl-atom.c`.
Do NOT grep recursively over swipl-devel or src/ (hook): use `src/*.jl` globs; capability_search.sh searches the other repos, not the lane.
