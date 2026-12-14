# GAP-W3 on S03 (wip/s03-comp-wam): the two owed rows of GAP-W2 (freeVarDefs pl-comp.c:631, make_atom_reachable pl-comp.c:2317)
Unit: C names at pin 18168e62. Edit-only: no Julia was run, no daemon, no push.

| name | result | where | gate owes |
|---|---|---|---|
| freeVarDefs (pl-comp.c:631) | 2, ruled divergence already written (src/pl-comp.jl DIVERGES on `compileInfo`); the row is new | test/core_lang/test_comp3_swipl.jl, testset "COMP3 c13" (helpers `_db`, `_c`, `_v`, `_clause` of that file): `c2` compiled again after another clause that used the same variables in another order has the same `codes`, `variables` and `prolog_vars` as `c1` | per-file run of test_comp3_swipl.jl on all three term types (header: REFERENCE chunk line), pkgtest_way |
| make_atom_reachable (pl-comp.c:2317) | 2, ruled divergence already written (src/pl-comp.jl:6922 DIVERGES) | same testset: `sizeof(LK.code) == sizeof(LK.word)`, not `<`, and 8 (the types are `UInt64`, src/pl-incl.jl:60 and :69) | same |

Mutant row: tools/mutants/COMPW3.py, 1 row (`const code = UInt64` -> `UInt32` in src/pl-incl.jl, KILL c13's size test); `python3 -I tools/mutate_ci.py plan tools/mutants/COMPW3.py` exits 0 (count=1).
No row for freeVarDefs: the testset claims the absence of leftover state and no line keeps state between compiles to mutate.
Doubtful: not run. c13 relies on `LK.compileClause` accepting the same variable terms in two compiles and on the codes being equal for equal input in one `gd` (atom and functor words are the database's, so they are stable inside one `gd`); if c2.codes differs from c1.codes, read which operand differs before reading it as leftover state (a literal-table index or a procedure index would be a different finding).
The mutant on `code` may fail the load of the package rather than the testset: either verdict is a kill for the plan.

## Gate owes
fmt, `tools/warm.sh check`, test_comp3_swipl.jl on all three term types, `tools/pkgtest_way.sh test/core_lang/test_comp3_swipl.jl`, test_type_discipline.jl, push `mutants/COMPW3` at the WIP SHA, D-0164 scan.
Struct additions: none. Daemon: none used.
