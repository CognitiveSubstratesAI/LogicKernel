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

## COMP4b STATE (2026-12-13, edit-only: no julia, no test, no push was run)

Test file test/core_lang/test_comp4_break_swipl.jl (REFERENCE header, NOT ALL), cost rows `core_lang/test_comp4_break_swipl.jl<TAB>3.0` in
test/pkgtest_costs.tsv and test/unit_costs.tsv (before `test_compare_cells.jl`: there are no comp3 rows in either file, the neighbours are the
alphabetical ones). Oracle files: evidence/COMP4/{program.pl,driver.pl,cases.tsv,gen.sh}; `gen.sh` writes probe_<id>.pl / probe_<id>.out, ONE swipl
10.1.20 process per case with `timeout 20` (b01-b17, plus probe_layout.* = `vm_list/1` of the three clauses). The 17 per-case lines equal one
single-process run of all cases (checked: hermetic). The `.err` files were removed (one earlier probe, an offset that is an operand, ended the swipl
process; that case is not a row).

Testsets (10):
- c01 layout (offsets of ca/cu/cf equal swipl's vm_list; code sizes 11/20/3), registration rows (`$break_at/3` flags, `$current_break/2` NDET), BRK_*, HAS_BREAKPOINTS 0x0004
- c02 setBreak/clearBreak on ca: entry (clause, offset, saved), codes unchanged, flag set and kept after a clear, BRK_EXISTS, not breakable, existence_error with the culprit `break(Ref, 0)`, another clause's offset
- c03 unify pair on cu: matching_unify_break, two entries (1, 8), clear 1 clears both, clear 8 alone, B_UNIFY_EXIT / H_FUNCTOR not breakable
- c04 `$break_at/3` called directly: set/clear, offset == code size is domain_error(program_counter), size-1 is fine, permission, existence, bad bool, bad reference
- c05 `$current_break/2`: empty fails, enumeration in INSERTION order (kernel answer pinned, swipl's is hash order), first argument bound, FRG_CUTTED, PL_retry(2) after the first answer
- c06 clearBreakPointsClause: flag-less clause returns 0, entries of one clause go (pair too), flag reset, other clause kept, second call 0
- c07 replacedBreak/replacedBreakUnlocked, free_break_symbol, cleanupBreakPoints
- c08 rows b01-b17 on the kernel against swipl's pinned lines (the whole Prolog path: `clause/3` references, listener `prolog_listen(break, bk_cb)`, the four events `true`/`exist`/`false`/`retract`)
- c09 non-vacuity of the rows + the divergence list is exactly `["b16"]`
- c10 live swipl comparison of the pins (skipped with a log line when swipl is not on PATH)

DIVERGENCE CHECKLIST (add to the divergence list when this lands):
1. `$break_at` on a clause: swipl replaces the instruction word by D_BREAK; the kernel changes only the table (src/pl-comp.jl "break-points" note). Pinned: c02/c03/c07 `cl.codes == codes0`.
2. `retract/1` of a clause with break-points: swipl calls clearBreakPointsClause (event `retract` per break, row b16 swipl `[true-0, retract-0]`); the kernel `[true-0]` (not wired, src/pl-proc.jl:813, :878). Row b16 pins both; when wired, b16 becomes exact and `_CP_DIVERGES` empties.
3. The ORDER of `$current_break/2` answers: kernel = insertion order (c05), swipl = hash order (its rows sort).

Could not verify (nothing was run):
- every kernel answer: the whole file (the gate decides). The risky points: `clause/3` references of dynamic clauses through `PL_get_clref` in `$break_at`; `prolog_listen(break, bk_cb)` firing `callEventHook` from inside a Prolog query (PL_call_predicate of a closure-less listener, the same path as test_event_swipl.jl's `erase` rows); `msort/2`, `findall/3`, `forall/2` in the program; the error shapes of bad offset/flag/reference rows b07/b08 (swipl: `domain_error(not_less_than_zero, -1)`, `type_error(integer, foo)`, `instantiation_error`, `type_error(bool, maybe)`, `type_error(db_reference, foo)`) against the kernel's `PL_get_size_ex`/`PL_get_stdbool_ex`/`PL_get_clref`.
- the kernel's compile of `cu(X) :- X = f(Y), cb(Y)` inlines the unification (B_UNIFY_VAR ... B_UNIFY_EXIT; c01 states swipl's layout, a different kernel layout fails c01 and the unify rows).
- `PL_foreign_context(PL__ctx)` as the resume index of `pl_current_break2_va` (an Int / UInt mix in `tbl[i]`, `PL_retry(i)`): read, not run; c05 resumes through it.
- clearBreakPointsClause's RETRACTNOBREAK events were NOT tested with a listener (an event listener outside a query is not set up); only its table and flag effects and its non-negative return are (c06); the event itself is swipl row b16 only.
- `fmt` (Blue) was not run on the test file (long comment lines and `@test` lines over 92 columns); `warm.sh check`, the three term types, test_type_discipline, pkgtest_way: not run.
- the mutant list and TARGETS: not written (next piece; rows listed in "Rows needed by the test step" above; TARGETS add the new file).

Dispatcher: this piece used no daemon (edit-only; swipl 10.1.20 runs of ~0.3 s each for the probes). No daemon state to report.

## COMP4c STATE (2026-12-13, edit-only: no julia, no test, no push was run)

Written in src/pl-comp.jl (section "'$vm_assert'/3", just before `PL_predicates_from_comp`; pin pl-comp.c lines in the markers):
`vm_compile_instruction` (:8247), `vm_compile` (:8414), `pl_vm_assert3_va` ($vm_assert/3, :8431, flags `PL_FA_TRANSPARENT | PL_FA_VARARGS`), plus
two ORIGINAL helpers `_vm_lookup_vmi(name)` (opcode + `code_info` by lower-cased name over `_CODE_TABLE`) and `_vm_atomic(ld, t)` (an atom/number/string
term reference as a term, on `_deref_loc`). The registration row for `$vm_assert/3` sits before `$break_at` (pin table order).
Each operand is the INVERSE of `unify_vmi`/`$fetch_vm` of wip/measure-23: variables `VAROFFSET`, CA1_INTEGER/JUMP/WORD the raw word, float/mpz/mpq/string
ONE literal index (`addLiteral!`), CA1_DATA of H_ATOM/B_ATOM/L_ATOM `atom_operand(lit, atom word)` and of B_UNIFY_FC/VC, B_EQ_VC, B_NEQ_VC the plain
literal index, CA1_FUNC `functor_operand` (`$expr/n` literal 0), CA1_MODULE the module index, CA1_AFUNC `indexArithFunction`, CA1_PROC/LPROC
`addProcedure!` of `get_procedure(.., GP_CREATE|GP_NAMEARITY)`. The DIVERGES list is in the file's group note.

SKIPPED / left (reasons): `fill_ca1_info` stays with wip/measure-23 (ca1_name). The whole pl-comp.c census is now: coded = break table (COMP4) + these three;
no code (reasons in the census above) = getVarDef/resetVarDefs/freeVarDefs/resetVars, make_atom(s)_reachable, forAtomsIn*, put_functor.

OVERLAPS with wip/measure-23: it has `lookup_vmi` (returns the `code_info` alone) and `unify_vmi`; at the merge replace `_vm_lookup_vmi` by it (opcode =
table position - 1). The registration table: `$vmi_property`, `$fetch_vm` go BEFORE `$vm_assert`, `$break_pc`, `$clause_term_position` between it and `$break_at`.

NOT DONE (owed by the next agent; the hook cap hit at ~150k before these):
1. The manifest rows in test/static_analysis_manifest.jl after the `LK.pl_current_break2_va` row (the python edit was blocked, nothing written there):
   `(LK._vm_lookup_vmi, Tuple{T}, false)`, `(LK._vm_atomic, Tuple{LD, Int}, false)`,
   `(LK.vm_compile_instruction, Tuple{GD, LD, Int, CInfo, Base.RefValue{Int}}, false)`, `(LK.vm_compile, Tuple{GD, LD, Int, CInfo, Base.RefValue{Int}}, false)`,
   `(LK.pl_vm_assert3_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false)`; (`CInfo`, `GD`, `LD` are the aliases of that block, GD/LD defined near the break rows).
2. Test rows (swipl 10.1.20 oracle, `$vm_assert(foo/1, [i_enter, ...], Ref)` then `$fetch_vm`/`vm_list` round trip and calling the clause): a fact (`h_atom(a)` + `i_exitfact`),
   a rule with `i_call(bar/0)`, replacing by clause reference (old clause erased, new Ref differs, line/source copied), errors `type_error(vmi, foo(1))`, `existence_error(vmi, nonesuch)`,
   `type_error(list, ..)`, a static predicate with clauses -> permission error from `get_procedure(GP_DEFINE)`; kernel layout differs from swipl's operand words (literals as indexes), so
   compare through `$fetch_vm`, never the raw words. Mutants: `UNIT_CLAUSE` not set on I_EXITFACT, `pv[]` not raised for CA1_VAR, the retract of the replaced clause dropped, line/source not copied.
3. UNVERIFIED (nothing run): load; `PL_error(ld, "", 0, msg, ERR_TYPE, sym, a)` for the mpz message; `get_functor` / `get_procedure` call shapes; `compileInfo{T}` ctor with a module of the body;
   `where_::Union{Int, ClauseRef{T}}` typed local; `Definition{T}` alias for `orig.predicate`; fmt (comment-trailing code lines run to ~100 columns); `cr.clause` field of `clause_ref`.
4. DIVERGES a reviewer may question: upstream `PL_get_clref` raises `type_error(db_reference)` for a predicate indicator and carries on (error pending); here `PL_is_dbref` is tried first.
   Upstream's CA1_MPZ test uses `isMPQNum` (pin 18168e629eab); here integers are accepted. Both are noted in the file.

COMMIT STATE: src/pl-comp.jl (the code above) is UNCOMMITTED in the worktree (the commit hook blocked it on the wording of a comment of the group note, about line 5277 of src/pl-comp.jl: reworded since; the agent hit the 150k cap and could not edit src). Check with: git diff --stat src/pl-comp.jl (evidence/COMP4/handoff.md)

## COMP4d STATE (2026-12-13, edit-only: no julia, no test, no push was run)

Committed (wip/comp4): b0b9bfa35 `ADDED: pl-comp.c vm_compile_instruction, vm_compile, $vm_assert/3` (code + the five manifest rows, the comment reworded);
the next commit is the test file test/core_lang/test_comp4_vmassert_swipl.jl (+ cost rows in test/unit_costs.tsv and test/pkgtest_costs.tsv).
Swipl 10.1.20 evidence: probe_vmassert.pl/.out and probe_vmassert2.pl/.out (one process each; the pins of the test's c07 are lines of probe_vmassert.out).
FINDING: every error of upstream's `$vm_assert/3` in 10.1.20 is the `type_error(db_reference, PI)` that `PL_get_clref` leaves pending (swipl prints "did not clear
exception"), a later call even died of a signal 11 in a probe with many errors: the error rows of c06 are the kernel's by upstream's source, not swipl's answers.
Test file: c01 registration + `_vm_lookup_vmi`; c02 fact; c03 rule + procedure table; c04 variable counts; c05 replacement keeps the place + line copy + append; c06 errors; c07 live pins.
Unverified (nothing ran): the whole file; `PL_strip_module(gd, ld, A2, 0, A2)` with a foreign frame and no environment; list terms built as `[|]` compounds (`_list`) accepted by
`PL_get_list`; `cl.generation_erased` changing by the retract; `_chain` over `def.impl_clauses.first_clause`; `number_kind` of a non-number in the `h_float(f(1))` row;
`fmt` (Blue) on the test file; manifest check; the three term types; pkgtest_way.
Left: the mutant list and TARGETS (mutants: UNIT_CLAUSE not set on I_EXITFACT; `pv[]` not raised for CA1_VAR; the retract of the replaced clause dropped; line/source not copied;
procedure operand not added to the table); the static-predicate permission row (needs the loader to make a static predicate); `warm.sh check`, per-file runs, gate.
Dispatcher: this piece used no daemon.

## COMP4e DONE (2026-12-13, edit-only: no julia, no test, no push was run)

Committed (wip/comp4): 3f130eebd `ADDED: tools/mutants/COMP4.py` (87 rows, 327 lines). Checked with python3 -I only: every `old` occurs exactly once in
src/pl-comp.jl, ids unique (first word), `python3 -I tools/mutate_ci.py plan tools/mutants/COMP4.py` exits 0 (count=87, <= 256).
TARGETS (D-0238), 4 files: test_comp4_break_swipl.jl, test_comp4_vmassert_swipl.jl, test_comp3_swipl.jl (reads `PL_predicates_from_comp`, `not_breakable`),
test_boot_image_swipl.jl (counts the foreign rows `PL_predicates_from_comp` registers). test_nth_clause_swipl.jl was grepped and dropped (no hit).
Rows: _lookup_break 2, setBreak 9 + matching_unify_break 3, free_break_symbol 1, cleanupBreakPoints 2, clearBreak 9, clearBreakPointsClause 7,
replacedBreak(Unlocked) 4, `$break_at` 11, `$current_break` 7, registration rows 3, _vm_lookup_vmi/_vm_atomic 2, vm_compile_instruction 17, vm_compile 2, pl_vm_assert3_va 8.
EQUIVALENT (declared, must survive): COMP4-CB4 (clearBreak reads matching_unify_break's instruction from bp.saved_instruction instead of the word at the offset),
COMP4-CB5 (clearBreak's restore write `clause.codes[offset + 1] = bp.saved_instruction`), COMP4-P4 (clearBreakPointsClause's `bp.clause === clause`, redundant with
`_lookup_break`), COMP4-R2 (replacedBreakUnlocked's `return bp.saved_instruction` against `return c`). CB4, CB5, R2 all rest on the DIVERGES note: setBreak never writes D_BREAK.
RISK OF THE BATTERY (read, not run): 
- test_boot_image_swipl.jl: `_BI_KERNEL_MISSING_FOREIGN = 131` (line 285) was NOT moved for the three rows COMP4 registers (`$vm_assert/3`, `$break_at/3`, `$current_break/2`);
  if swipl's boot .out lists them as foreign rows of `system` the pin is 128 and the baseline is red until the gate measures it (D-0083: a count of a registration table).
- rows that kill by an exception rather than a failed `@test` (COMP4-S9 offset+1 on the last offset, K1 `>` with offset == size): fine for the verdict, they are a BoundsError in the run.
- COMP4-P6 / VA5 / VA6 and the event rows K4-K7, K10, K11 rest on c08's listener rows (the whole Prolog path), which nothing has run yet.
SURVIVORS BY DESIGN: none listed as a row. The GAPS of the tests (a row would survive, so it is NOT in the list; each is in the file header): `_vm_atomic`'s number arm;
`Output_a!(ci, VAROFFSET(vn))` (no test reads the operand word); the CA1_CHP exclusion of the pv raise and prolog_vars vs variables (equal in every row); the CA1_INTEGER/WORD/FLOAT/MPZ/MPQ/STRING
success arms, CA1_FUNC, CA1_MODULE, CA1_AFUNC and the B_UNIFY_FC/VC, B_EQ_VC, B_NEQ_VC arm; the copy of source_no/owner_no; the RETRACTNOBREAK event in clearBreakPointsClause;
replacedBreakUnlocked's `bp.clause.codes === PC.codes` guard (needs `replacedBreak(gd, Code(cu, 3))` with ca's offset 2 set); `PL_discard_foreign_frame` in `$current_break`.
Loop-condition mutants (matching_unify_break's `stepPC`, `$current_break`'s `-1` resume) are left out as risks of a loop that never ends.
Dispatcher: no daemon was used by this piece (edit-only). Gate steps still owed: fmt, check, both test files x3 term types, test_type_discipline, pkgtest_way, push `mutants/COMP4` at the gate SHA.
