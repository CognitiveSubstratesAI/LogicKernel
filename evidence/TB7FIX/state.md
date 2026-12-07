# TB7FIX state (overnight lane TB7FIX; audit D-1306, D-1299 (1), D-0950 (2c)); edit-only, NOTHING RUN (no Julia, no tests)

Worktree ~/code/lk-tb7, branch wip/tb7-mono, start tip 3444b4611. Nothing pushed.

## Sub-step log
- [x] read: lane preamble, proposal.md, diagnosis.md, TB7.py, test_tabling_tb7_wb.jl, src/pl-tabling.jl:9139-9235, pl-tabling.c at the pin.
- [ ] (1) TB7-scc-complete-mono label rewritten (TB7.py)
- [ ] (2) wb03/wb04 in test_tabling_tb7_wb.jl + TB7-scc-complete-queue targets=[TWB]+TARGETS
- [ ] (3) hypothesis on which target drove the memory (below)

## Upstream reading (pin 18168e62, src/pl-tabling.c, from `git show <pin>:src/pl-tabling.c`)
- mdep_is_empty: pl-tabling.c:10682-10708 (queue entries: a clause reference not CL_ERASED, or a trie node with `value` => not empty; chain walked through `mdep->next.any` while magic == IDG_MDEP_MAGIC).
- mono_scc_is_complete_loop: pl-tabling.c:10715-10748; the queue test is :10724-10728:
  `if ( (mdep=idg_mdeps(dep, state->idg)) && !mdep_is_empty(mdep) ) { ... return state->idg; }`
  i.e. the answer is the node whose DEPENDENT has queued answers: the node being walked (`state->idg`), NOT `dep`.
- mono_scc_is_complete: pl-tabling.c:10761-: on `!invalid` every node in `visited` gets falsecount = 0, tt_notrail = false.
- NOTE: the "(pl-tabling.c:107xx-107xx at the pin)" line numbers in the PORT comments of src/pl-tabling.jl (e.g. mdep_is_empty 10665-10695,
  loop 10701-10748) are about 14-17 lines lower than the pin's file as read now (mdep_is_empty 10682, loop 10715). Not touched here; open question.

## Done in the files (all UNRUN)
- (1) tools/mutants/TB7.py: TB7-scc-complete-mono label rewritten: names TWB wb01 = test/core_lang/test_tabling_tb7_wb.jl:67
  (`@test LK.mono_scc_is_complete(ld, p) === c`), observed caught by TWB first in 243 s, run 47920010405, mutants/TB7 3444b4611; the "mono06" and "b9 memory TIMEOUT ... label to be rewritten" texts are gone.
  Header comment of the TWB constant updated (rows wb01-wb04, four mutants).
- (2) test/core_lang/test_tabling_tb7_wb.jl: helper `_t7_queued` (hand-built idg_mdep chain, queue [nid], nid a node of c's answer trie, `c.mono.deps[p] === mdep`),
  wb03 (:97-, live queued answer => `mono_scc_is_complete(ld,p) === p`, counts kept, `has_queued_answers` true), wb04 (vacuity: empty queue; only a deleted answer
  (value 0) => `nothing`, counts cleared, `has_queued_answers` false). TB7-scc-complete-queue: targets=[TWB]+TARGETS, label names wb03 test line 103.
  MUTANT TEXT THAT MUST FAIL (TB7.py row TB7-scc-complete-queue, old -> new, src/pl-tabling.jl `mono_scc_is_complete_loop`):
    old: `            if mdep !== nothing && !mdep_is_empty(gd, gd.tries[dep.atrie], mdep)`
    new: `            if mdep !== nothing && mdep_is_empty(gd, gd.tries[dep.atrie], mdep)`
  Under it wb03: the live-queue chain is "empty"-negated => not returned; c.falsecount is 0 so the walk ends with `nothing`; the `=== p` @test FAILS
  (no Prolog, no loop: one idg_set entry, empty agenda). wb04 both variants return `p` under the mutant and fail too (so the vacuity checks are live on both sides).
  Why wb03 can fail only through the queue test: c.falsecount = 0, so the `dep.falsecount != 0` branch (wb01's) is never entered.
- Expected values: pl-tabling.c:10724-10728 (queue test returns `state->idg`), :10682-10708 (mdep_is_empty), :10761-10780 mono_scc_is_complete (counts cleared only when !invalid).

## (3) Which TARGET drove the memory under TB7-scc-complete-queue: HYPOTHESIS, UNVERIFIED (read from the code, nothing run)
- Mechanism, read off src/pl-tabling.jl:9155-9190 and vendor/swipl-devel/boot/tabling.pl:2131-2200: under the mutant the queue test is inverted: a chain with NO live
  queued answer (the normal state after `'$idg_mono_empty_queue'`) makes mono_scc_is_complete_loop return `state.idg` as the invalid node, and a chain WITH queued
  answers is passed over. `'$mono_reeval_done'` (pl_mono_reeval_done3_va) therefore keeps reporting invalid dependencies (Deps not [] and not false) for a lazy monotonic table,
  and reeval_monotonic_node/2 does `reeval_nodes(Deps), reeval_node(ATrie)` again without end: the stacks and tables grow. Only LAZY monotonic tables reach it.
- Files of TARGETS by number of "lazy" mentions (grep -c, text only, not a measure of what runs): test_tabling_monotonic_lazy_upstream_swipl.jl (TMONL) 58, test_tabling_tb7rows_swipl.jl (TR7) 51,
  test_tabling_w2_swipl.jl (TW2) 21, test_tabling_idg_swipl.jl (TI) 10, test_tabling_mono_subsumptive_upstream_swipl.jl (TMSUB) 6, test_tabling_monotonic_upstream_swipl.jl (TMON) 4,
  TM 1, TMIN 1, TMREU 0.
- Hypothesis: the process that blew is TR7 (first target, groups LAZY/QUEUE reevaluate lazy tables) or, if TR7 raised an assertion before the loop (as at b9, where the mutant was caught),
  one of TW2 / TMONL / TMSUB / TMON later in the order; with 5832 MB at second 111 the growth is fast, so it is a wall-clock race between the first failing @test and the cap, which would explain
  b9 (caught) vs 3444b4611 (TIMEOUT) without a change in the files. NOT measured: the sampler lines of the verdict artifact (verdict-TB7-scc-complete-queue) name the target; read them to settle.
- With wb03/wb04 as the first target the tests of TWB fail at an assertion and the driver stops there, so none of these files is started under the mutant.
