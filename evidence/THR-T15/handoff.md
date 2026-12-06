# THR-T15 handoff (R12 (a) second half; edit-only, nothing run)

STATE: DONE (2026-12-06). Worktree ~/code/lk-thr-t15, branch wip/thr-t15 (off wip/thr-t14). Struct change: NO (THR-T14's `local_` field is used). Nothing run in Julia, nothing pushed.

## Source (src commits 92303b532, a7f0984e1, 4c6f0475d)
- Row 1: `setThreadLocalDefinition!` (src/pl-proc.jl) is the `O_ENGINES` body of pl-proc.c:3797-3838: early `true` when the flag already matches; `val` on a predicate with a first clause: permission_error(modify, static_procedure, PI); else `local_ = new_ldef_vector`, flags `P_DYNAMIC|P_TRANSACT|P_VOLATILE|P_THREAD_LOCAL`, codes reset to `S_VIRGIN` with `freeCodesDefinition!` (stands for `SUPERVISOR(thread_local)`); `!val` on a thread-local predicate: refused, message "predicate is thread-local". Upstream refuses and does not wipe clauses; the kernel follows upstream. `getLocalProcDefinition` tests `P_THREAD_LOCAL` alone.
- Row 2: `getProcDefinition(gd, ld, proc)` (src/pl-wam.jl) routes compileClause, clause/2, the first call of nth_clause, assert_term! (two reads), assertProcedure!, retract/1, retractall/1, redefineProcedure and the `$get_predicate_attribute` keys number_of_clauses, last_modified_generation, number_of_rules, size, erased_clauses/erased_clause_space. `_hasLocalClausesDefinition` is deleted with its manifest row; mutant LB2-85 of tools/mutants/LB2c.py is retired.
- Not routed (reason): copy_predicate_clauses/2, `$foreign_predicate_source`, pl_check_procedure, pl_list_generations, `$clause_from_source/4` have no Julia version yet; `unify_index_pattern(def)`, `sizeof_module(m)` take no local data; sites that upstream leaves as `proc.definition` stay.

## Tests and mutants (TEST/ADDED commits c06c9006a .. bc78ded8f, plus the final DOC commit)
- test/db/test_thread_local_off_swipl.jl rewritten: `_TLO_KERNEL_DIFF`/`_TLO_DIVERGES` deleted, rows tl13-tl19 exact, `_TLO_VM_PENDING` (tl01 tl05 tl08 tl09 tl10 tl12 tl21 tl23: answered through a VM call, so the shared definition's empty answer is accepted until the engine-core row below lands), white-box test of the new body, two-thread rows tl25-tl31, single-thread rows tl32-tl35; swipl 10.1.20 answers pinned (run twice, identical).
- Adjusted: test_thr_t14_class_a_swipl.jl r03 and `_tl_pred`; test_nth_clause_swipl.jl (`_NTH_OFF` deleted, `_NTH_VM_PENDING`); test_pr1_swipl.jl (`_PR_RD_VM_PENDING`, t_rd6); test_reload_blocks_swipl.jl r13 (uses the switch). test/files/test_load_swipl.jl: no change (its thread_local row has no VM call).
- tools/mutants/THR-T15.py: 24 mutants TL-M1..TL-M24; expected survivors TL-M7 and TL-M18 named in the file.

## BLOCKED ON ENGINE CORE (needs the audit's design word or Opus): src/pl-wam.jl run loop, not edited
1. `@label S_VIRGIN` (~6093-6112): add pl-vmi.c:3343-3349 as an `elseif` after the `_impl_any_defined` block: `elseif (DEF.flags & P_THREAD_LOCAL) != 0; DEF = getLocalProcDefinition(gd, ld, DEF); setFramePredicate(ld.frames[FR], DEF); setGenerationFrame(gd, ld, FR); end`. One branch; with it I_CALL, I_DEPART and the meta-call paths reach the instance.
2. The `S_THREAD_LOCAL` supervisor (pl-vmi.c:3499, pl-supervisor.c:572): optional once item 1 is in.
3. The frame set-up at ~5065 needs no change (PROCEDURE_dcall1 is never thread-local).
Stays inexact until item 1: a thread-local predicate called from the VM reads the shared definition and answers empty.

## First-run risks
- `setThreadLocalDefinition!` calls `_query_gd(ld)` (needs `ld.GD`); `freeCodesDefinition!(gd, def, true)` signature as setDynamicDefinition! uses it.
- `compileClause` registers an instance in the thread's chain at the first clause: T14 chain-length assertions (r02-r04) may see one more cell.
- `clause.predicate` of a thread-local clause is the instance now: readers that compare it with `proc.definition`.
- Rows tl25-tl31 create threads from Prolog inside the `_tlo_load` harness (`ld.GD` set, `TLD_set_LD`): a thread_get_message in that main thread is the main risk; `_tlo_formal` relies on `ld.exception_term` and `PL_clear_exception` after `PL_error` outside a query; the `nil` line of the pending rows is a reading, not a measurement.
- tl30/tl31 assume `sizeof_predicate` counts clause bytes (read, believed true).
- Gate: fmt, `warm.sh check`, the changed files on all three term types, test_type_discipline, then the mutants file.
