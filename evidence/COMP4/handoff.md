# COMP4 handoff (2026-12-13, edit-only, nothing run)

Worktree ~/code/lk-lane-comp4, branch wip/comp4 (from wip/comp3 tip 5d94abcb3). The C source read is the pin 18168e629eab
(`git show 18168e629eab:src/pl-comp.c`; the checkout in dev-zone is at cf6960c2 and its line numbers differ; the break region is
identical in both). No julia, no test, no push was run.

## The census (27 REAL-GAP rows of GAPS1 for src/pl-comp.c)

| name | state |
|---|---|
| setBreak, clearBreak, clearBreakPointsClause, replacedBreakUnlocked, replacedBreak, cleanupBreakPoints, free_break_symbol, matching_unify_break, $break_at, $current_break | CODED in 7cab79c61 (src/pl-comp.jl, before the registration table) |
| $break_pc, $clause_term_position, $fetch_vm, $vmi_property | code exists on wip/measure-23 (pl_break_pc3_va ... :4327-4800); NOT taken here, they will merge from there |
| getVarDef, resetVarDefs, freeVarDefs, resetVars | no code, no Julia use: the kernel keeps `compileInfo.vardefs` as a Dict keyed by `var_key` (src/pl-comp.jl:296); there is no LD->comp.vardefs array to size, reset or free (design comments at :174, :267, :365) |
| make_atom_reachable, make_atoms_reachable, forAtomsInCodes, forAtomsInClause | no code: no atom GC in the kernel (clause literals are Julia values, a literal operand is an index) |
| put_functor | no code: builds a compound on the global stack from a functor and stores the word through a pointer; the term layer is immutable (the decompiler builds terms with PL_unify_functor) |
| fill_ca1_info | belongs with `ca1_name`/`$vmi_property` of wip/measure-23 (it fills the atom table ca1_info from ca1_name); no use without them |
| vm_compile_instruction, vm_compile, $vm_assert | NOT coded: the next piece (design below) |

## Piece 1 (commit 7cab79c61): the break table

Functions written (src/pl-comp.jl, section "break-points", just before `PL_predicates_from_comp`; pin lines):
`matching_unify_break` (:8952), `free_break_symbol` (:8973), `cleanupBreakPoints` (:8983), `setBreak` (:8997), `clearBreak` (:9040),
`clearBreakPointsClause` (:9081), `replacedBreakUnlocked` (:9105), `replacedBreak` (:9125), `pl_break_at3_va` ($break_at, :9144),
`pl_current_break2_va` ($current_break, :9183), plus the helper `_lookup_break` (ORIGINAL) and the consts BRK_NOTSET/BRK_SET/BRK_EXISTS.
Other files: `HAS_BREAKPOINTS` (0x0004, pl-incl.h:1142) and `struct break_point{T}` in src/pl-incl.jl; a NEW LAST FIELD
`comp_breakpoints::Vector{break_point{T}}` of `PL_global_data` (src/pl-global.jl) filled with `break_point{T}[]` in src/pl-setup.jl (the
only constructor call); two registration rows for `$break_at/3` (flags 0) and `$current_break/2` (NDET) before `$xr_member` in
`PL_predicates_from_comp`; 11 manifest rows in test/static_analysis_manifest.jl (all `false`, none claims allocation freedom).

THE DIVERGENCE (named in the file): the kernel declares no `D_BREAK` instruction (adding one means a new opcode, a boot-image pin and a
run-loop body in PL_next_solution). A break-point is therefore a table entry alone: `setBreak` records the instruction word it
would replace (and the second break at the `B_UNIFY_EXIT` of an inlined unification), the clause code is NOT changed, `clearBreak`
restores the same word. The Prolog-visible behaviour of `$break_at/3` and `$current_break/2` (table, HAS_BREAKPOINTS, the events
PLEV_BREAK / BREAK_EXISTS / NOBREAK / RETRACTNOBREAK, the errors) is upstream's; the run loop does not stop at a break (as before).
Offsets are 0-based (as `$break_pc/3` hands them out); `Code(clause, offset + 1)` is the position.

## Not verified (nothing was run)
- Load: `pl_break_at3_va` etc. use `PL_LOCK(gd, L_BREAK)`, `startCritical/endCritical` (src/pl-setup.jl), `delayEvents/sendDelayedEvents/callEventHook`
  (src/pl-event.jl), `PL_get_stdbool_ex(ld, t)`, `PL_get_size_ex(ld, t)` (the Int method), `PL_unify_clref(gd, ld, t, clause)`, `PL_open_foreign_frame`: signatures
  read, not run. `ERR_DOMAIN`/`ERR_EXISTENCE` calls follow `PL_error(ld, ERR_X, mk_sym(T, :a), term)` of neighbouring code.
- `fmt` (Blue, margin 92) was not run: code lines that carry a trailing comment run to ~100 columns as in `not_breakable`.
- The GD struct changed: the warm daemon restarts by itself; any test that builds `PL_global_data` with a positional constructor
  needs the new last argument (grep found only src/pl-setup.jl).
- Counts that may move: the boot-image pin (2 more registered predicates: `$break_at/3`, `$current_break/2`; see COMP3's pin 131),
  any test that counts `PL_predicates_from_comp` or the system predicates; test_gate_split header rule (the file test/core_lang/test_comp4_swipl.jl
  must keep a REFERENCE header, see COMP3's fix 1bdab9fa1).
- Merge with wip/measure-23: that branch adds `$vmi_property`, `$fetch_vm`, `$break_pc`, `$clause_term_position` rows to the same table
  (between `nth_clause` and `$xr_member`); the rows go in the C order: ... `$break_pc`, `$clause_term_position`, `$break_at`, `$current_break`, `$xr_member`.
  Its comments say "no `D_BREAK`, `'$break_at'/3` left for": that wording will be stale once this merges.
- Not wired (callers): `clearBreakPointsClause` is called by upstream's `freeClause`/`retract_clause` (pl-proc.jl:813, :878 carry "DIVERGES: no
  breakpoints"): a one-line call `clearBreakPointsClause(gd, ld, clause)` at the retract site would make it live; left alone (another file, another step).
  `cleanupBreakPoints` has its caller in `PL_cleanup`.

## Rows needed by the test step
- Testset cases (swipl 10.1.20 is the oracle): `$break_pc` is not on this branch, so offsets come from `$fetch_vm`-free means: take
  `clause(H, B, Ref)`, offsets from `vm_list` or from the clause's code (0 is the first instruction). Cases: `$break_at(Ref, Off, true)` on an
  `I_ENTER` / `I_CALL` offset then `$current_break(Ref, Off)` enumerates it; a second set answers with PLEV_BREAK_EXISTS (use
  `prolog_listen(break, G)`); `$break_at(Ref, Off, false)` clears; clearing a missing one raises `existence_error(break, break(Ref,Off))`;
  an offset >= code size raises `domain_error(program_counter, Off)`; a non-breakable instruction (`H_VOID`) raises
  `permission_error(set, break, break(Ref, Off))`; a unification clause (`a(X) :- X = f(Y), ...`) gets TWO entries (start and `B_UNIFY_EXIT`) and
  clearing the start clears both; erasing the clause does not call `clearBreakPointsClause` yet (see above).
- Mutant rows: HAS_BREAKPOINTS not set; second breakpoint of a unification missing; clearBreak not deleting the entry; BRK_EXISTS branch
  returning BRK_SET; event type `PLEV_BREAK_EXISTS` replaced by `PLEV_BREAK`; the domain test `>=` as `>`; `$current_break` resume index off by one.
  TARGETS: the new test file, test/db/test_nth_clause_swipl.jl (registration table), test/core_lang/test_comp3_swipl.jl (shares `not_breakable`,
  `$xr_member`), every file that reads `PL_predicates_from_comp`.

## Next piece: vm_compile_instruction, vm_compile, $vm_assert (pl-comp.c pin :8247, :8414, :8431-8590)
Needs `lookup_vmi` (on wip/measure-23, a name -> code_info table) or a local name lookup over `_CODE_TABLE`. The Julia compile API to use,
read first and not yet verified: `Output_0!`/`Output_1!`/`Output_a`-style emitters in src/pl-comp.jl, `addLiteral!` for CA1_DATA/FLOAT/MPZ/MPQ/STRING
(a literal operand is ONE word, an index into the literal table), `functor_operand` for CA1_FUNC, the clause's procedure table for CA1_PROC/LPROC,
`get_procedure`, the module INDEX for CA1_MODULE (upstream: the `Module` pointer), `VAROFFSET`. DIVERGES to name: `Output_an` of indirects (a literal here),
`PL_register_atom`. `$vm_assert/3` builds a `struct clause` on the stack, compiles, `assertProcedure!`-like insert at `where` (a clause position) or CL_END:
read `assert_term!`/`assertDefinition!` for the insert, and `PL_strip_module`. After the break table, this is the last piece of pl-comp.c with a possible
Julia equivalent; put_functor, the vardef helpers and the atom-reachable group stay without code for the reasons above.

## Dispatcher notes
No daemon was used by this step (edit-only). Gate steps owed on the commit: fmt, check, test file x3 term types, test_type_discipline, pkgtest_way, mutants.
