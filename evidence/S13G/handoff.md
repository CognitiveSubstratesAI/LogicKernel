# S13G handoff (audit D-1567 item 2)

Branch wip/s13-g, made from wip/s13-r8 bda3bf997 (on top of c0047bdac = gate/s13f). All picks with `git cherry-pick -x`.

## Picks (old sha -> new sha)

| old | new | subject |
|---|---|---|
| 9e3712de4 | 0b6539714 | QLFB11 piece 1 |
| 37704c098 | 15418e5b7 | QLFB11 piece 2 |
| 93fa78edd | 2ce1fc0c4 | QLFB11 piece 3 |
| 252f08bdb | 0a765764f | QLFB11 tests |
| 1c696548f | fd9a3d063 | QLFB11 mutant rows (QLFB9, QLFB8, LEFTROWS13) |
| cf0a9f621 | 1c3ac3ee4 | QLFB11 mutant rows (QLFB.py, XR28, D4, QLFB7) |
| feffff32b | caeed7b48 | QLFB11 mutant rows (LB3C) |
| 1dffe0fc3 | 71241b8c0 | Blue formatting of test_qlfb9_load.jl |
| cc8ed8d83 | 602133536 | test_qlfb9_load atom text compare |
| 745eeda4b | e1724f03a | test_qlf_swipl exception expectation |
| d0cbed4e9 | 121977d5c | GMP1 test_gmp_hooks.jl and probes |
| 69a3a3299 | 0a8fc1e0a | GMP1 handoff rows |
| 227e8545f | bfd058724 | TRACKATOM1 track_atom refusal |
| 42778bddc | 360da2dff | SMALLGAP5 VMH row |

No pick was empty (none skipped). No conflicts, so no resolution was needed. evidence/SMALLGAP5/handoff.md holds both rows: the VMH row at :27 and the track_atom row at :29 (the static_assert row from the base sits at :28).

## Inventory and check

`tools/warm.sh inventory` and `tools/warm.sh check` were both REFUSED by the warm lane guard:
"another checkout's warm daemon is running ... unit logickernel-warm-7b8fdb50.service, pid 671991, worktree /home/shivaji1012/code/lk-lane-s04r4, age 52:09, rss 2.7 GB".
Neither ran, so no inventory commit was made and there is no check verdict. Logs: ~/backups/lk-reports/s13g_inventory.log, s13g_check.log. A daemon is not started or stopped by this step. To finish: run both when that daemon is free or from the lane that owns it.

## Pubscan

`pubscan.sh c0047bdac..360da2dff8486a7d318de85a01d97829c8afaddd S13G`: commits=15 private-id-lines=0 term-hit-lines=0 wording-lines=0 (the 15 are the 14 picks plus bda3bf997).
