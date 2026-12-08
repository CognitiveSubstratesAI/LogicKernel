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

# TB7-RUN (D-1306; agent run 2026-12-08, Julia allowed in lk-tb7 only; Do NOT push)
- (1) `tools/warm.sh fmt`: exit 0, "fmt: no changed .jl file" (fmt diffs against HEAD; the TWB file is committed), no daemon was started by it. evidence/TB7FIX/step1_fmt.log
- (7) done early (no Julia): evidence/TB7FIX/b10_commits.txt (b10 = 101f18e25 + 2 commits: 3444b4611, 17b92b784), b10_diff_names.txt (state.md, test_tabling_tb7_wb.jl, tools/mutants/TB7.py),
  b10_changed_lists.txt = TB7. Stand rule read from tools/verdict_read.py stand_checks: `git diff --stat OLD SHA -- src tools/mutants/<LIST>.py` empty. Measured: 225 lists (tools/mutants/*.py), 224 stand, 1 changed (TB7); `git diff --stat 101f18e25 17b92b784 -- src` is empty.
- (2) `tools/warm.sh check` run 1: exit 1 (rc=1) in 154 s: ONLY failure "NOT Blue-formatted: ./test/core_lang/test_tabling_tb7_wb.jl" (the trailing comma after the last `variants` tuple of wb04; fmt did not see it because it only formats files differing from HEAD).
  Everything else of check passed (source greps, term scopes valid, 3 meta files pass); inert/Pkg.test-way stage "over budget (estimate 2160s > 120s) — left to the branch-gate" => step (5) run by hand. The "Failed to format ... evidence/F1B, F2 ... @@CASES@@" ParseError warnings are template files, not failures. Log: evidence/TB7FIX/step2_check.log
  Fixed in the tree by JuliaFormatter `format(file)` in the daemon: one change, test_tabling_tb7_wb.jl:115 trailing comma removed. UNCOMMITTED (needs the commit hook marker); check will be rerun after the commit.
- (3) TWB unmutated, `bash tools/warm.sh file test/core_lang/test_tabling_tb7_wb.jl` (all three types: reference, alt, alt_interned): exit 0, 18m26.0s total (reference 5m13.6s, alt 6m29.8s, alt_interned 6m42.6s), 37 pass each = 111/111 (wb01-wb04 incl. both wb04 variants and the vacuity asserts). SKIP/Warning grep of the log: 0 lines. Log: evidence/TB7FIX/step3_twb_unmutated.log. (Test file in the tree = with the trailing-comma format fix.)
- (4a) TB7-scc-complete-queue (applied via a scratch applier that reads old/new from tools/mutants/TB7.py, exact-once check; the driver itself refuses a one-file command line because the mutant's targets list TWB+TARGETS must lie inside the command line's): `tools/warm.sh file test/core_lang/test_tabling_tb7_wb.jl reference` under the mutant: exit 1, 605 s wall (first testset wb01 5m33 = Revise reload/JIT after the src edit; wb02 0.2 s, wb03 2.3 s, wb04 0.8 s), KILLED: wb03 2 fails (`mono_scc_is_complete(ld,p) === p` got `nothing`; `p.falsecount == 1` got 0), wb04 4 fails (both variants, lines 121 and 122: returns p, counts not cleared). 31 pass / 6 fail. No memory blow-up: daemon service memory.peak 2.86 GB (cumulative since daemon start, before the run 2.70 GB). Tree restored (`git checkout -- src/pl-tabling.jl`), `git status --short src` empty. Log evidence/TB7FIX/step4_TB7-scc-complete-queue.log
- (4b) TB7-scc-complete-mono: same procedure, exit 1, 387 s wall (wb01 5m37.8s includes the post-edit reload), KILLED by wb01: `LK.mono_scc_is_complete(ld, p) === c` fails and `p.falsecount == 1 && c.falsecount == 1` fails (2 pass / 2 fail in wb01; wb02-wb04 pass: 35 pass, 2 fail). daemon service memory.peak 3.04 GB (cumulative since start). Tree restored, `git status --short src` empty. Log evidence/TB7FIX/step4_TB7-scc-complete-mono.log
- (5) `bash tools/pkgtest_way.sh test/core_lang/test_tabling_tb7_wb.jl` (scope MemoryMax 6G wrapper): exit 0, "passed the way Pkg.test runs it", 37/37 pass, test time 5m33.7s, peak 2008 MiB (cap 3G, oom_kill 0); the stale-cache error did NOT appear (LOGICKERNEL_PKGTEST_WAY_NO_STALE not needed); 0 lines of skip/warning/stale in .out/.err. Copy: evidence/TB7FIX/step5_pkgtest_way.{log,out}.
- (2b) `tools/warm.sh check` rerun with the format fix in the tree: PASS in 957 s (format_port_check 881 s: reload after the mutant edits), rc=0. evidence/TB7FIX/step2b_check.log. The inert/Pkg.test-way stage again "over budget", covered by (5).
- (6) lk_gate_evidence.sh NOT RUN: it accepts any branch (base fixed at refs/remotes/origin/main), but step 2 of it runs `warm.sh file` on all three term types for the 37 test files that differ from origin/main on this stack (list: evidence/TB7FIX/gate_evidence_files.txt; TWB alone took 18m26s), i.e. many hours, and its marker is accepted by the commit hook only on a gate/ branch. So the one-line format fix (evidence/TB7FIX/format_fix_twb.patch) stays UNCOMMITTED in the working tree (test/core_lang/test_tabling_tb7_wb.jl:115, trailing comma). Dispatcher: either commit it with the gate-light marker on the gate/ branch, or fold into the next commit.
