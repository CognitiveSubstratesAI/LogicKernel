# COMP-P1 handoff (2026-12-11)

Step: COMPPLAN1-P1, `clauseBodyContext` (pl-comp.c:5634, swipl-devel 18168e629eab) and `'$get_clause_attribute'(module)`.
Opus (D-1398), edit-only: NO Julia process ran, nothing pushed, no daemon used. Branch wip/compplan1, base a1acd8b27.

## Commits
- 3f9f56d7e `UPSTREAM: pl-comp.c clauseBodyContext (swipl-devel 18168e629eab)`: src/pl-comp.jl (after `stepPC`), src/pl-proc.jl
  (`:module` branch reads `clauseBodyContext(clause)`; the DIVERGES drops its module sentence), test/db/test_nth_clause_swipl.jl
  (module row `am3` -> swipl's `user`), test/static_analysis_manifest.jl (`(LK.clauseBodyContext, Tuple{C}, false)` beside prevPC).
- 650604d4d `TEST:`: test/core_lang/test_comp_p1_swipl.jl (3 testsets: bc01-bc12, bc13-bc16, white-box), tools/mutants/COMPP1.py
  (25 mutants, mutchk bad 0, union == TARGETS), cost rows (pkgtest_costs.tsv, unit_costs.tsv: 3.0 each), the probes and outputs here.

## swipl probes (10.1.20, the pin build)
- probe_bc01_12.pl: the rows exactly as the test runs them; output identical to the draft's table (and COMPPLAN1/probe_body_context.pl).
- probe_bc13_16.pl: bc13 erased context clause -> `user`; bc14 `type_error(db_reference,foo)`; bc15 bound `m2` fails, `user` succeeds;
  bc16 nth_clause(m2:n(_)) -> (1, `m2:n(16)`, `user:m3:foo`, `user`), (2, `m2:n(17)`, `true`, `m2`).

## Static re-read
- No `f()::R where {T} =` one-liners added: `clauseBodyContext` is a `function ... where {T}` form; test helpers carry no `where`.
- Callees exist: `Code(::Clause, ::Int)` (pl-incl.jl:757), `decode`, `stepPC` (pl-comp.jl), `I_CONTEXT`/`I_EXIT`/`I_EXITFACT`
  (pl-vmi.jl), `CL_BODY_CONTEXT` (pl-incl.jl:181), `clause.flags::UInt32` (mutable struct, pl-incl.jl:736), `LK.clause_clref`
  (pl-dbref.jl:157), `LK.MODULE_user(gd).index`, `nchildren`/`child` (exported).
- The kernel's `clause/3`, `nth_clause/3`, `erase/1`, `assertz/1,2`, `'$set_predicate_attribute'/3`, `'$get_clause_attribute'/3` are all
  registered in MODULE_system (kcall asserts it).

## Risk spots (for the first run)
1. bc16's head text `m2:n(16)`: depends on the kernel's clause/3 qualifying the head when the context (user) is not the predicate's module.
2. `'$set_predicate_attribute'(mm:p/1, multifile|dynamic, true)` through kcall: `get_bool_or_int_ex` on the atom `true`.
3. `_txt` renders GND by `string(lk_value(t))`: fine for Int64 on all three types if `lk_value` returns the Julia integer.
4. bc08 `(mm:p(1) :- true)` is expected as a unit clause (module mm, body true) as swipl answers.
5. Format: the test rows and two pl-comp.jl lines are longer than the formatter's margin: `tools/warm.sh fmt` will reflow them (run it first).

## Mutants with no killing row (not in the list, a gap for a later row)
- compileClause's `|| (proc.definition.flags & P_MULTIFILE) != 0`: only a FIRST rule of a multifile predicate asserted from its own
  module tells it (bc09 sets P_MFCONTEXT before bc10). A row needs a swipl probe outside this step's bc13-bc16 list.
- The walk's start `Code(clause, 1)` -> `Code(clause, 3)` is equivalent on a head of one two-word instruction; not listed.

## What the gate must run (nothing of it is run)
fmt; check (+ tools/pkgtest_way.sh for each changed test file, one at a time); per-file on all three term types:
test/core_lang/test_comp_p1_swipl.jl, test/db/test_nth_clause_swipl.jl; test/test_type_discipline.jl; static analysis manifest row
(test/static_analysis_manifest.jl); battery tools/mutants/COMPP1.py (TARGETS: test_comp_p1_swipl.jl, test_nth_clause_swipl.jl,
test_cont_run_swipl.jl, test_colon_body_swipl.jl, test_context_module_swipl.jl). The nth_clause module row (now `user`) is a
"needs a run": swipl's value, never run against the kernel.
