# LEFTROWS3: remaining LEFT rows, third lane (audit D-1331 row 25 / D-1332)

Worktree ~/code/lk-lane-leftrows3, branch wip/lane-leftrows3, base wip/stack-c1 ec694e9b4. Edit-only: NOTHING RUN (no Julia). Pin 18168e62.
STATE AT HAND-BACK (agent 2, 2026-12-08): everything below is COMMITTED on wip/lane-leftrows3 EXCEPT the test file, which the commit
hook refuses (see BLOCKED). Commits after ab781adaf: 967e51534 (pl-index.c iargsName + PORT markers), 85b458e42 (initModules!),
0a7c5a19e (pl-op.c doc), 135de07c6 (pl-load.c cleanupForeign). NOTHING RUN (edit-only lane).

## BLOCKED: test/core_text/test_code_class_swipl.jl cannot be committed
The file is written (kept at ~/code/lk-lane-leftrows3-pending/test_code_class_swipl.jl, a copy in the agent scratchpad; NOT in the
worktree, because an untracked file there blocks every commit). Committing it is refused by the absence-claim hook: line 21 of the
file carries the phrase of the sibling tests ("the kernel's side alone (also where swipl is missing: Pkg.test)", with the word the hook
matches), the only code-shaped subject of the claim line is `pkg`, and workflows/absence_verified/pkg already exists (a history file,
mtime 2026-10-18, so the hook reads it as stale). The brief allows only NEW verification files; none can name `pkg`. Dispatcher's
options: refresh that file (yours; the 2026-10-18 record is a comment about the test environment, not a port claim), then copy the
pending file to test/core_text/ and commit (stage in one call, commit in the next: the hook reads the INDEX). runtests.jl picks the
file up by its directory glob; no list entry. Content: 32 code points x 8 classes (swipl 10.1.20 table regenerated 2026-12-08 from the
scratchpad generator; 40 true cells), 16 error and accepted-form rows, 18 upcase/downcase pins plus a swipl differential, titlecase rows
(0x1c4..0x1c6, a, 1, e-acute). Risk for the gate: the `cct(C, Ks)` line format `cct(97,[id_start,id_continue]) det` is my reading of
the driver's write_canonical output.

## Piece 1 (committed ab781adaf): pl-read.c PL_toupper, PL_tolower, PL_totitle, $code_class
- src/pl-read.jl: PL_toupper/PL_tolower/PL_totitle after PL_wcwidth (wrappers of pl_toupper/pl_tolower/pl_totitle, src/pl-umap.jl);
  pl_code_class2_va (PRED_IMPL "$code_class", 2) before the PL_predicates_from_read comment, registered in the table between
  term_string/2 and $is_named_var/1 (C order); the "LEFT TO A LATER STEP" comment no longer lists $code_class.
- test/static_analysis_manifest.jl: rows for pl_code_class2_va (after pl_is_named_var1_va) and PL_toupper/PL_tolower/PL_totitle (after PL_wcwidth).
- DIVERGES recorded at pl_code_class2_va: upstream's `if(!VALID_CODE_POINT(code)) PL_error(...)` discards its result; PL_get_char has already refused invalid code points.
- Commit message suggestion: "ADDED: pl-read.c $code_class/2 and PL_toupper/PL_tolower/PL_totitle (class-A/B rows of the frozen port queue)".

## Test still to write (expected values from swipl 10.1.20, probed 2026-12-08)
- New file test/core_text/test_code_class_swipl.jl on the pattern of test/core_lang/test_term_id_var_number_swipl.jl (rules_common.jl, `_rf/_rlines/_rswipl`, kernel-side pins plus swipl differential).
- swipl's rows: generator in the session scratchpad (…/scratchpad/cc/gen.pl; 31 codes x 8 classes: layout symbol solo punct upper id_start id_continue invalid; output out.txt NOT yet produced for the full table). Regenerate: a Prolog loop over `'$code_class'(C,K)` printing `row(N,C,K,true|false)`.
- Error rows probed (swipl, `catch(G, error(F,_), R=F)`):
  `'$code_class'(foo,layout)` type_error(character,foo); `(0'a,foo)` domain_error(category,foo); `(0'a,1)` type_error(atom,1);
  `(_,layout)` and `(0'a,_)` instantiation_error; `(-1,layout)` type_error(character_code,-1); `(0x110000,layout)` type_error(character_code,1114112);
  `(1.5,layout)` type_error(character,1.5); `("a",layout)` and `(a,layout)` and `([0'a],layout)` false (a one-char atom/string/list is accepted as the code of `a`: layout false);
  `(ab,layout)` type_error(character,ab); `(0xd800,layout)` type_error(character_code,55296); `(0'a,"layout")` type_error(atom,"layout");
  `(0'a,[])` domain_error(category,[]); `(end_of_file,layout)` type_error(character,end_of_file).
- PL_toupper/tolower pins (code -> upper, lower; from upcase_atom/downcase_atom): 97->65,97; 122->90,122; 65->65,97; 49->49,49; 233->201,233; 223->223,223;
  454->452,454; 453->452,454; 452->452,454; 963->931,963; 962->931,962; 305->73,305; 66600->66560,66600; 66560->66560,66600; 8560->8544,8560; 255->376,255; 376->376,255; 7838->7838,223.
  (304 downcases to 105 in swipl via downcase_atom; kernel pl_tolower(304) should be read from src/pl-umap.jl, not assumed.) PL_totitle is not queryable from swipl: compare to pl_totitle and 0x1c4/0x1c6 -> 0x1c5.

## Boot-image pin
Registering `$code_class/2` may lower `_BI_KERNEL_MISSING_FOREIGN` (test/db/test_boot_image_swipl.jl, now 184) by 1 if the oracle lists it as a foreign row of `system`.
NOT edited here (a measured count; stacked lanes overlap): the gate agent derives it from the `PIN (_BI_KERNEL_MISSING_FOREIGN)` line.

## Row decisions, src/pl-index.c (24 queued) — NOT coded
- ALREADY PORTED UNDER ANOTHER MARKER: ci_is_flag, ci_get_flag, initClauseIndexing exist in src/os/pl-prologflag.jl (lines ~417-448) with an `# ORIGINAL (pl-index.c ...)` comment, not a PORT marker.
  Next step: add `# UPSTREAM: swipl-devel src/pl-index.c @ 18168e629eab` to that file's header and `# PORT: pl-index.c ci_is_flag` (etc.) with a DIVERGES (constants, not GD->clause_index) in place of the ORIGINAL line; test: current_prolog_flag(ci_min_speedup, X) etc. vs swipl (1.5, 0.1, 3.0, 100, 10).
- canIndex: logic exists as `_argv_key != 0` in bestHash! (DIVERGES recorded at pl-index.jl:2113); skip.
- ci_set_flag: blocked (the parameters are constants; R2 F1b refuses setting them: src/os/pl-prologflag.jl:1574).
- Memory release, no Julia counterpart by design (GC): free_assessment_set, free_keys_in_assessment_set, freeClauseListRef, vfree_clause_list_ref, lingerClauseListRef, unallocClauseIndexTableEntries, unallocClauseIndexTable, unalloc_ci, unalloc_index_array (deleteIndexes! DIVERGES at pl-index.jl:1605 already says so); skip.
- Skipped, missing callee: deleteClauseBucket and delClauseFromIndex (deleteClauseList not ported; nothing calls delClauseFromIndex upstream), deleteIndexesDefinition (halt not ported).
- Debug/maintenance only, not ported (pl-index.jl header says so): checkClauseIndexSizes, checkClauseIndexes, sizeofClauseIndexes, listIndexGenerations.
- iargsName (debug text "[1,2]"): portable, small, not done.
- $candidate_indexes/3 and init_dict_keys: need a dict put (`PL_put_dict` has no Julia twin: src/pl-dict.jl `put_dict`, 544), get_procedure, hash_hints -> dict; not done.

## Row decisions, the other files — NOT looked at yet except pl-read, pl-copyterm
- pl-copyterm.c: TrailCyclic, initCyclicCopy, popForMark, pushForMark: their logic is INLINED (cp_lstack pushes at pl-copyterm.jl:491-558; `initCyclicCopy: nothing to do` at :603; the segstack tag push/pop is pl-arith.jl:3072-3147's idiom for `$term_size`-style stacks). Candidate: named wrappers `TrailCyclic(ld, p)` = push!(ld.cp_lstack, p), `pushForMark/popForMark` on `ld.cp_stack` with MC tags; $fast_record is class O (pl-rec callee).
- pl-read.c: discard_pframe, need_unlock, unlock, free_read_data, truePrologFlagNoLD: atom locking / buffers are the GC's here (rd->locked: no atom GC; architecture.md:3908); skip with that reason. $qq_open: the reader refuses quasi-quotations (pl-read.jl comment); skip.
- pl-modul.c (cleanupModules, pl_set_prolog_hook, unallocModuleSymbol, freeLingeringDefinitions, unallocList, unallocProcedureSymbol, initModules), pl-op.c (newOperatorTable, copyOperatorSymbol, freeOperatorSymbol), pl-load.c (atom_domain_error, find_dl_entry, PL_dlsym, ...): NOT READ. pl-list.c has no queued row.
- Note: a recursive grep over src/ is blocked by the pre-bash hook; use `src/*.jl src/os/*.jl` globs.

## Agent 2: row decisions (2026-12-08), all edit-only (supersede the "NOT read" lines above)
- pl-index.c: ci_is_flag, ci_get_flag, initClauseIndexing (initClauseIndexing! in Julia) and ciflags (CI_FLAG_NAMES) now carry `# PORT: pl-index.c`
  and DIVERGES, the header cites pl-index.c at the pin (967e51534); iargsName is in src/pl-index.jl (String result) with a manifest row.
  Skipped: ci_set_flag (constants; refusal at src/os/pl-prologflag.jl:1588; record workflows/absence_verified/ci_set_flag).
  The other pl-index.c rows stay as decided in the section above (memory release, debug/maintenance, `$candidate_indexes/3`, init_dict_keys).
- pl-modul.c: initModules is initModules! (85b458e42; setupProlog calls it). Skipped: unallocModuleSymbol, unallocList, unallocProcedureSymbol,
  freeLingeringDefinitions, cleanupModules (memory release, the GC's); pl_set_prolog_hook (inside O_PROLOG_HOOK, which nothing at the pin defines:
  `git grep O_PROLOG_HOOK 18168e62` shows only #ifdef uses).
- pl-op.c: newOperatorTable, copyOperatorSymbol, freeOperatorSymbol skipped; the header says why (0a7c5a19e): the operator table is a Dict field of the
  module record with tuple records, GC (record workflows/absence_verified/newoperatortable).
- pl-load.c: cleanupForeign is the static build's no-op (135de07c6). Skipped, all inside `#ifndef O_STATIC_EXTENSIONS` upstream, so no code in the
  static build the kernel follows (owner LOADER1): PL_dlopen, PL_dlerror, PL_dlsym, PL_dlclose, blocked_unload_shared_objects, atom_domain_error,
  open_shared_object/2,3, find_dl_entry, close_shared_object/1, call_shared_object_function/2.
- Boot-image pin: registering `$code_class/2` (ab781adaf) may lower _BI_KERNEL_MISSING_FOREIGN (still 184 in the file); the gate derives it.

## Mutant list (written edit-only 2026-12-08, NOT RUN)
tools/mutants/LEFTROWS3.py: 32 mutants: PL_toupper/PL_tolower/PL_totitle (6), `$code_class/2` pl_code_class2_va (16: each class branch, the domain
error, the result, the guard, `eof`, the registration), initModules! (4), initClauseIndexing!'s flag names (6; killed only by the key differential of
test_prolog_flag_swipl.jl where swipl is on PATH). TARGETS: test_code_class_swipl.jl; the module files (module_path, module_swipl, module_enum,
context_module, gd_template) for initModules!; test_type_discipline.jl everywhere.
## Open rows: NO TEST (no mutant written, no expected value invented)
- `iargsName` (src/pl-index.jl): no test file calls it.
- `ci_is_flag`, `ci_get_flag` and the VALUES/types `initClauseIndexing!` stores (src/os/pl-prologflag.jl): no test reads a clause-indexing flag's value
  (`current_prolog_flag(ci_min_speedup, X)` etc.: swipl's 1.5, 0.1, 3.0, 100, 10 would be the expected values, from the oracle).
- `cleanupForeign` (src/pl-load.jl): a no-op, nothing to mutate; no caller.
