# S04M handoff (worktree /home/shivaji1012/code/lk-lane-rg1, branch wip/s04j; NOTHING run in Julia, no daemon started, nothing pushed)
All edits are reasoned from the source; none was run. Blue formatting by hand; `tools/warm.sh fmt` not run (code lines <= 92, trailing comments longer).
src/ untouched. `python3 -I tools/test_mutate_ci.py` OK; plan counts THR-T18 4, THR-T9 15.
The equivalence text is in the list (`equivalent=`) and in the channel clone evidence/S04M/equiv.md (not committed there).

## Commits on wip/s04j (after 0e1c334bf)
- 118039bda TL18-M3: KILL row in test/foreign/test_query.jl (testset after the clause GC one): thread_local `tl/1` with three clauses in the instance,
  `r(X) :- tl(X).` queried; first answer, retract tl(2) from the instance, move the generation, `ix_gc!`, `inst.impl_clauses.erased_clauses == 1`, answers
  1 2 3 under the logical update view, close, GC, 0. Mutant: the frame names the shared definition, markPredicatesInEnvironments! marks nothing for the
  instance, the clause is reclaimed (0) -> the `== 1` fails.
  TL18-M4: EQUIVALENT in THR-T18.py (`equivalent=`), with the one state where it becomes a kill (shared `transact` attribute cleared after the instance exists, in a transaction).
- a1d3920a0 THR-T9 T9-M10: the endless wait was in r02 of test/core_lang/test_thr_t9_class_a_swipl.jl, "a detached thread cannot be joined": w1 runs
  `thread_get_message(go)`, `thread_detach` leaves `detached` false in the mutant, `_join(ld, idref)` is then a real join of a running thread
  (pthread_join_interruptible waits for its task forever; `go` is sent only after the join). r03 does not wait: `_ended` there is a 120 s timedwait and
  the other joins are of ended threads; test_thr_b1 b6 uses the option detached(true), not thread_detach/1. Now the join and the two asserts after it run
  only `if info.detached`; the failed `@test ok && info.detached` is the verdict, and `go` is sent as before so w1 ends. The row id in THR-T9.py names r02.

## Risks / unrun
- test_query.jl row: assumes `ix_retract!` accepts an IxPred whose `def` is the instance (pl_retract! with the instance), `setThreadLocalDefinition!`
  on a dynamic IxPred with no clause returns true, `ix_assertz!` into the instance compiles for the instance (compileClause uses getProcDefinition, as
  tl36 says), and the first `_ynext` answer is 1. Run it on all three term types? It uses only the file's own `_Y` reference type.
- THR-T18.py header comment (lines 11-13) still describes M3/M2 the old way (label only).
- Daemon: none is mine; I started none.
