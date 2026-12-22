# S13V handoff: Evidence static analysis 9 -> 18 shards, remade on main 1665bb13d (audit D-1323, D-1599 item 3)

Worktree ~/code/lk-lane-rg1, branch wip/shards18b, base main 1665bb13d. One commit, not pushed. The old attempt
(699790845 on wip/evidence-shards18, base 6ef672048) was read, not cherry-picked; the SAME 9 -> 18 edit was applied by hand.

## Files (7 plus this handoff and the data table)
- .github/workflows/evidence.yml: SA_SHARDS '18', job name `static analysis ${{ matrix.shard }}/18`, matrix 1..18,
  LOGICKERNEL_SA_SHARD `/18`, comment block. timeout-minutes stays 180 (Shivaji 2026-12-04). Nothing else in .github;
  CI.yml and ci-compile.yml stay at 9.
- test/ci_slices.jl: LK_SA_ENTRY_WEIGHTS[18] = [8,6,8,8,8,8,7,8,8,8,8,8,8,8,8,8,8,8] (sum 141) and the docstring with the model.
- test/test_gate_split.jl: weights testset over N in (9, 18) (partition, none empty, light shards 2/4 at 9 and 2/7 at 18);
  Evidence's SA_SHARDS has a weights table; the count read by ONE extractor and compared with the job name, the matrix, the
  LOGICKERNEL_SA_SHARD and the verdict step's "$SA_SHARDS"; Aqua/jet_allowlist never share a shard at 9 and 18; `sa18` block
  in the evidence_ci.py testset (18 green, 18th shard dropped red, tool told 9 or 17 red).
- tools/ci_marker_jobs.tsv: Evidence rows `static analysis k/18` (k = 1..18), Evidence total 28.
- tools/test_ci_marker.sh: Evidence cases k/18, nev = 28, clash fixture names /18 over range(1, 19), and the old attempt's
  expected-string bug fixed: the rename verb replaces the LAST character, so the text is `static analysis 7/1X: a job ...`.
- tools/ci_marker.sh: comment only. docs/architecture.md: the two lines.

## Weights: source and derivation
Evidence run 50815366652 on main 1665bb13d (all 19 jobs green), read with the public jobs API (job times), the `[unit]` lines
through workflows/ci_job_log.sh (analysis seconds), and the `evidence-sa-k` artifacts through ~/backups/lk-tools/artifact_get.py
(the `partsecs` and entry counts). Per-shard table: evidence/S13V/run50815366652_shards.tsv.
- job minutes (9 shards): 122.3 96.9 43.5 60.6 107.8 50.2 66.3 126.0 73.8; analysis s: 7069 5589 2305 3383 6243 2751 3726 7291 4173.
- job seconds less analysis seconds = 225-305 s (setup), mean ~260 s; fit job = 279 + 0.995 * unit (r = 0.9999).
- one-off parts (partsecs): jet_package 272 s, call_path 165 s, every other part under 8 s (coverage 2.4 s).
- the entry count explains little of the time: dispatch seconds on entries r = 0.13 (shards with 1045 entries took 2185 to 6957 s).
  Pooled with run 47988283366 (old unit seconds, old part times): unit less part ~ 2836 + 433 * (9-table weight), residual 1 sd 1813 s,
  i.e. ~2836 s fixed per process + ~123 s per 18-table weight unit. At 18: shard 2 = 8 - 272/123 = 5.8 -> 6; shard 7 = 8 - 165/123 = 6.7 -> 7;
  all others 8. These equal the old attempt's weights: the new run CONFIRMS them (old part times 300 / 130 s, new 272 / 165 s).
- predicted job ~68 min (2836 + 8*123 + ~260 s), 1 sd ~30 min, against 43.5-126 min for the 9 shards of the same run
  (old attempt predicted 56-57 min with a smaller fixed cost: 1660 s). The fixed JET cost does not shrink with more shards.
- Not measured: a per-shard prediction (same-weight shards vary 3x); the 18 shards themselves (first run of the table).

## Checks run (no Julia, no warm.sh, no daemon)
- python planted cases for evidence_ci.py sa: 18 -> 0, 18th shard dropped -> 1, told 9 -> 1, told 17 -> 1.
- regex pins of test_gate_split.jl re-done in python on the new evidence.yml: 18 / 18 / 18 / matrix 1..18 / verdict line present.
- weights partition and ordering of the testset re-done in python for N = 9 and 18 (895 and 6720 entries): all true.
- `bash tools/test_ci_marker.sh`: result in the commit report (log ~/backups/lk-reports/s13v_tcm.log).
NOT RUN: Julia (test_gate_split.jl, ci_slices.jl are read-checked), fmt, `tools/warm.sh check`, per-file runs on three term types,
test_type_discipline, Pkg.test-way run, branch-gate, any push. A .github edit: the dispatcher needs the WF-OK line for the final SHA
(hunks only in .github/workflows/evidence.yml: SA_SHARDS, job name, matrix, LOGICKERNEL_SA_SHARD, a comment block);
tools/ci_marker.sh reads ci_marker_jobs.tsv from origin/main, so a gate push of this commit is refused by the marker until main carries it.
