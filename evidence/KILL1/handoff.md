# KILL1 handoff (worktree ~/code/lk-lane-kill2, branch wip/kill-s04e, base 5c510e521)

Nothing was run (edit-only). Oracle values from swipl 10.1.20 where noted.

## Table

| Survivor | Result |
|---|---|
| T10-M2 | EQUIVALENT candidate: `PL_erase(r::record)::Nothing = nothing` (src/pl-fli.jl:2602), so the `PL_erase(sg.goal)` that the mutant leaves reachable (src/pl-thread.jl:6775-6777) does nothing; `sg` is not read afterwards. |
| T8-M9 | killed by test/core_lang/test_thr_t8_class_a_swipl.jl r07 (queue read while the thread waits; `q.destroyed && !q.initialized` after the task ends; the mutant leaves it initialised). |
| T8-M12 | killed by r08 (`gd.thread_enabled = false`, expects `permission_error(create, thread, true)`; swipl --no-threads gives the same). |
| T8-M15 | killed by r08 (`thread_create(true, 2, [])` with 2 the next tid: swipl gives `uninstantiation_error(2)`; with the check gone `unify_thread_id` accepts the integer and a thread is made; the existing r01 rows were covered by the later unify failure path, which raises the same formal). |
| QLF2A-M3 | killed by test/core_lang/test_qlf2_classa.jl getMagicString EOF row: `buf[1:3] == [0x61,0x62,0xff]` and `buf[4:8]` keeps its fill 0xee (the mutant reads on and writes 0xff). |
| QLFB9-C6 | EQUIVALENT candidate: `assert_term!` (src/pl-comp.jl:4408-4546) reads `where_` only at the `assertProcedure!(gd, ld, proc, clause, where_)` line after the `if loc !== nothing ... return clause end` block (4545); `addClauseWic` always passes a `loc`, so CL_START/CL_END is never read (upstream pl-comp.c: `where` is used after the `if ( loc )` return, too). |
| TL-M7 | killed by test/db/test_thread_local_off_swipl.jl, white-box testset: new row on a fresh static no-clause predicate `wb_fresh/1` reads all four bits (the old row used a dynamic predicate, which already holds P_TRANSACT). |
| TL-M14 | killed by the new row tl36 (UNCOMMITTED, see below): `nth_clause(_, N, Ref)` with a bound Ref reads `clause.predicate` (src/pl-comp.jl:4233 walk of its list); the mutant gives the clause the shared definition, whose list is empty, so the call fails. swipl: `i2`. |
| TL-M17 | row tl37 (UNCOMMITTED, see below): `dynamic` cleared on the shared definition, then `assertz`, then `predicate_property(_, dynamic)`: swipl answers `no`; with the mutant the first site reads the shared (static) definition and `setDynamicDefinition!` sets it dynamic again (or `isDefinedProcedure` raises): both differ. UNVERIFIED on the kernel: if the real code answers differently from swipl here, that is a kernel divergence to report, not a mutant result. |

## State at hand-back (context cap)

Commits on wip/kill-s04e: c85db4544 (T8 r07/r08), dcba6c6f3 (QLF2A-M3), 61b5252bd (TL-M7).
UNCOMMITTED in the worktree: test/db/test_thread_local_off_swipl.jl rows tl36 and tl37 (header note, `_TLO_CASES`, `_TLO_SWIPL`, the exact-rows list); the next agent (or the dispatcher) stages and commits it as `TEST: KILL1 tl36/tl37 kill TL-M14 and TL-M17`. The oracle lines were produced with the file's own driver text and program (swipl 10.1.20, LC_ALL=C): tl36 `i2`, tl37 `a[110,111]` (`no`).

## Commands for the dispatcher (no manifest rows needed: no new helper with LD in its signature)

- `tools/warm.sh fmt` then `tools/warm.sh check`
- per-file runs on all three term types: test/core_lang/test_thr_t8_class_a_swipl.jl, test/core_lang/test_qlf2_classa.jl, test/db/test_thread_local_off_swipl.jl
- `tools/pkgtest_way.sh <file>` one at a time for those three files
- the mutants T8-M9, T8-M12, T8-M15, QLF2A-M3, TL-M7, TL-M14, TL-M17 can be debugged one at a time against the three files.
- Not reached / not run: all of the above (no Julia run in this step).
