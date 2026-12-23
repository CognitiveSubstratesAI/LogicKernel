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

# GAP-W3 on S08 (wip/s08-tabling): prof_release_def (pl-prof.c:1345-1348), the pinning row
Unit: C names at pin 18168e62 (read with `git show 18168e62:src/pl-prof.c`). Edit-only: no Julia was run, no daemon, no push.

| name | pin file:line | result | where | gate owes |
|---|---|---|---|---|
| prof_release_def | pl-prof.c:1345-1348 (`releaseModule(def->module)`; the type table's `release` entry; the matching acquire is profCall's `acquireModulePtr(def->module)` at :1731) | 2, ruled divergence already written: src/pl-prof.jl file-wide DIVERGES 5 and 6 (lines 32-36 at this tip; `freeProfileNode`'s DIVERGES, :536) | the file src/pl-prof.jl EXISTS on wip/s08-tabling (verified: `ls src/pl-prof.jl`); the row is test/core_lang/test_prof_swipl.jl, new testset "PROF: a profiled call takes no module reference and freeing the tree releases none (prof_release_def ...)" before "lookback walks the parent chain" | per-file run of test_prof_swipl.jl on all three term types, `tools/pkgtest_way.sh test/core_lang/test_prof_swipl.jl` |

What the row pins: a temporary module (`m.class = temporary`) of two profiled predicates: `profCall` twice, `m.references` is the same as before (upstream: +2), `freeProfileData` leaves it the same
(upstream: back to the start via `prof_release_def`), and a non-temporary module has no count either way. The expected values are hand-derived from the C lines (swipl does not show a module's count).
Doubtful: not run. The test reads `pf.module_` (the Definition's module index, as src/pl-proc.jl does) and `gd.modules[...]`; if the field name or the class symbol differs on this tip, the testset fails at its first line.
Doubtful: after `freeProfileData` the testset only requires a nonzero node pointer and `nodes == 1` for the next call, not pointer 1.

## Mutant row: none
`profCall(ld, def)` has no `gd` argument (the divergence itself: no module reference), so the only mutant that matches the testset (adding upstream's `acquireModulePtr` call) needs `gd`,
which the function does not have: a row would have to alter the signature. No list was written (tools/mutants/PROF1B.py is the list of this file and is not touched).

## Gate owes
fmt, `tools/warm.sh check`, the per-file run (three term types: the file's header is REFERENCE only), `tools/pkgtest_way.sh test/core_lang/test_prof_swipl.jl`, test_type_discipline.jl, D-0164 scan.
Struct additions: none. Daemon: none used.
---

# GAP-W3 on S15 (wip/s15-num-index-smallfile): mp_alloc, mp_realloc, mp_free, mp_cleanup (pl-gmp.c) as one Q1 block
Unit: C names at pin 18168e62 (lines read from `git show 18168e62:src/pl-gmp.c` and pl-gmp.h). Edit-only: no Julia was run, no daemon, no push.

| name | pin file:line | result | where | gate owes |
|---|---|---|---|---|
| mp_alloc | pl-gmp.c:169-210 | 2, Q1 declared divergence (audit design Q1 option B) | src/pl-gmp.jl, block "DECLARED DIVERGENCE Q1" inside the comment of `initGMP!` | the new testset of test/core_lang/test_gmp2.jl (below) |
| mp_realloc | pl-gmp.c:268-333 | 2, same block | same | same |
| mp_free | pl-gmp.c:224-263 | 2, same block | same | same |
| mp_cleanup | pl-gmp.c:337-345; caller pl-gmp.h:280-285 (call at :283) | 2, same block | same; `cleanupGMP!`'s comment points to it | same |
| mp_on_stack | pl-gmp.c:214-221 | named in the block; its marker is on wip/arith2 | same | none |

Doubtful: the brief names `AR_END` at pl-gmp.h:283; at the pin the call `mp_cleanup(&__PL_ar_ctx)` is inside `AR_CLEANUP` (:280-285); `AR_END` (:275-279) only asserts an empty list. The block says so.

## The row
test/core_lang/test_gmp2.jl: helper `_g2_run` gained the keyword `goal` (default the old goal, every old caller is the same); new constants `_G2_Q1_GOAL`, `_G2_Q1_OUT`
and testset "Q1: a raised evaluation leaves no arena state". Goal (swipl 10.1.20, LC_ALL=C, probed; the three output lines are the oracle's):
`catch(_ is 2**300+1/0,error(E,_),true),Z is 2**300+1,W is (3**500) mod 1000003,format(...)` -> `evaluation_error(zero_divisor)`, 2^300+1, 765567.
Term type: the file is `# TERM TYPES PER CHUNK: REFERENCE` (as GMPLIC1); no per-type list to extend.
Doubtful: the kernel's `-g` goal and `is/2` with `**` on a big integer were not run here; if the testset fails, read the first mismatching line of `out` before altering the block text.

## Mutant row: none
The testset pins existing arithmetic (`is/2`, `**`, `mod`), not code of `initGMP!`/`cleanupGMP!`; tools/mutants/GMP2.py mutates only `cleanupGMP!` and no Q1 text, so a row would
mutate code outside this step. Nothing is owed to `plan` (the list is not touched).

## Gate owes
fmt, `tools/warm.sh check`, `tools/pkgtest_way.sh test/core_lang/test_gmp2.jl` (an edited test file, ONE at a time), the file on all three term types, test_type_discipline.jl,
D-0164 scan (the block uses no listed term). Struct additions: none. Daemon: none used.
