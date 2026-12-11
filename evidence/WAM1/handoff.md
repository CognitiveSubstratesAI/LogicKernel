# WAM1 handoff (lane clone ~/code/lk-lane-wam1, branch wip/wam1 on main 803b4dba6)

Written at the context cap. State: code COMMITTED, test file written (committed with this note), mutants file DRAFTED
(evidence/WAM1/WAM1.py.draft, not yet in tools/mutants/), cost rows and pubscan NOT done. Nothing was run (no Julia).

## Done
- bc326798e `UPSTREAM: pl-wam.c grow_trail_ptr, protect_var, unify_gl, put_call_goal (swipl-devel 18168e629eab)`: src/pl-wam.jl
  (grow_trail_ptr after TrailAssignment!; protect_var, unify_gl, put_call_goal before checkCallAtContextInstantiation) and 4
  manifest rows in test/static_analysis_manifest.jl (grow_trail_ptr in the per-type block next to TrailAssignment!; the other three in the MOD2 block, `false` = may allocate).
- test/core_lang/test_wam1_swipl.jl: 4 testsets (rows hand-written: none of the four is reachable from a predicate).

## Dedup (git grep -nw over HEAD and the 10 refs; gapscan lists 13 names)
- setContextModule__: already ported as `setContextModule!` (src/pl-wam.jl:~2757, PORT marker names it): skipped, a duplicate.
- exception_hook: names only in comments of b_throw (not entered): a real gap, but see skipped.
- DbgPrintInstruction, protect_var, unify_gl, put_call_goal, put_vm_call, callBreakHook, grow_trail_ptr, debug_yield,
  is_yieled_exception, PL_set_query_data, PL_query_data: no hit anywhere.

## Skipped, with reason (left for a later piece)
- put_vm_call, callBreakHook: the VMI (instruction operands, code2ptr, FUNCTOR_call1, break_hook/7 with the debugger state).
- exception_hook: needs a new LD field (`exception.in_hook`), `PROCEDURE_exception_hook5` in GD, `isCaughtInOuterQuery` (none exist), PL_open_query from inside the throw.
- debug_yield, is_yieled_exception: need `LD->trace.yield.port` and `queryFrame.yield.wstate` (yield is not ported, decision 1: pl-incl.jl:2155).
- PL_set_query_data, PL_query_data: upstream's `data[PL_MAX_QUERY_DATA]` (=2, SWI-Prolog.h:442) lives in the `queryRef` that IS the qid; here the qid is a position, so a new field on `queryFrame` (struct change, one constructor site src/pl-gc.jl:289, reset in pushQuery!) is needed. Option for the next piece: add `data::Vector{Any}` (length 2) to queryFrame.
- DbgPrintInstruction: `#ifdef O_DEBUG` only, prints through the debugger/codeTable.

## Static re-read (done for the code; the test once)
- where-binding: all four functions are multi-line `function f(...)::R where {T}` (no one-line form).
- callees exist: ensureGlobalSpace(ld,n,flags,site) pl-alloc.jl:598; _trail_push!/_trail_addr/TRAIL_GLOBAL; gc_new_term_ref!(ld,w) pl-gcmark.jl:222; _slot_copy! pl-inline.jl:728; _slot_new_var! :738; _bind_const! pl-attvar.jl:139; _cell_link! pl-inline.jl:962; _alloc_compound!(ld,f,n) :472; lookupFunctorDef(functors, atomword, arity) pl-funct.jl:609; _atom_word!; argFrameP; consPtr; ld.queries[ld.query].next_environment.
- No constructor arity changed (no struct touched).

## Risk spots for the gate agent
1. test: `ld.slots` must cover `ld.lTop + 8 + ARGOFFSET + 3` after `ensureLocalSpace(ld, 64)` in `_w1_query`; if a BoundsError, lower the offset 8.
2. test: the refused-limit row sets `ld.stacks_limit = 0` and expects `grow_trail_ptr` false with `ld.exception_term != 0`; `outOfStack!` may leave `exception_processing`/`outofstack` set (test then clears via PL_clear_exception and restores the limit); if the row errors, use a fresh engine for it.
3. test: the unify_gl testset sets `ld.mark_bar = ld.gTop` itself (Mark! keeps NO_MARK_BAR sticky); guards `qold <= mark_bar < qnew` assert it.
4. test: `LK.setSlotValue!(ld, c+1, _rg(2.5))` must yield `SLOT_VALUE` (slot older than the innermost foreign frame: fid2 opened after `c`); the guard row says so. Under a term type without Float64 in the union this row would need an adapted value (the header is the usual `Union{Int64, Float64, String}` of rules_common.jl).
5. src: protect_var's `gc_new_term_ref!` errors (not asserts) when no local space; unify_gl's has_firstvar branch makes a fresh cell for an unwritten (0) slot, a divergence documented in the DIVERGES lines (upstream reads the raw unset variable).
6. Static analysis: manifest rows are `false` (may allocate); run the Pkg.test-way run on test_wam1_swipl.jl before the push (tools/pkgtest_way.sh), one at a time.

## Left to do (next agent, a fresh one)
1. `cp evidence/WAM1/WAM1.py.draft tools/mutants/WAM1.py`; `python3 -I ~/backups/lk-reports/mutchk.py tools/mutants/WAM1.py` -> bad 0 (fix `old` counts; the draft is ~38 mutants, one declared equivalent with a reason); drop the "DRAFT" lines from its header.
2. Cost rows: look at test/pkgtest_costs.tsv and test/unit_costs.tsv for the neighbours of test_gc_trail.jl / test_cont_run_swipl.jl and add a test_wam1_swipl.jl row (Edit tool, not sed).
3. Commit `TEST:` (test + mutants + cost rows together; stage and commit in separate calls); then `bash ~/backups/lk-tools/pubscan.sh 803b4dba6..HEAD wam1` (expect 0 on every counter; avoid the D-0164 terms in files and messages).
4. The gate: fmt, check, test_wam1_swipl.jl on all three term types, test_type_discipline.jl, pkgtest_way.sh, as in the brief.
No daemon was used; lanes.conf untouched; nothing pushed.
