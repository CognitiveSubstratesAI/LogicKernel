# BRK-S03A handoff (2026-12-14, edit-only: no julia, no daemon, no push; swipl 10.1.20 was run for two probes)

Worktree ~/code/lk-lane-s03, branch wip/s03-comp-wam, from tip 1fa9b3a8c. C read: pl-comp.c at the pin 18168e629eab
(`git show 18168e629eab:src/pl-comp.c`, 8940-9284), pl-proc.c:1704 and :1939.

## Finding: the break table was ALREADY on S03 (COMP4, from wip/comp4)

All seven names of the brief are on the branch, with `# PORT:` markers, manifest rows (test/static_analysis_manifest.jl:548-559),
registration rows (src/pl-comp.jl:5702-5712), tests (test/core_lang/test_comp4_break_swipl.jl, test_break_pc_swipl.jl) and a mutant list
(tools/mutants/COMP4.py, CHEAPROWS.py). Compared line by line with the C: faithful but for the one named divergence, below.

| C name | Julia (src/pl-comp.jl) |
|---|---|
| setBreak (:8997) | `setBreak` :5142 |
| clearBreak (:9040) | `clearBreak` :5181 |
| clearBreakPointsClause (:9081) | `clearBreakPointsClause` :5225 |
| replacedBreakUnlocked / replacedBreak (:9105, :9125) | :5257, :5271 |
| `$break_at`/3 (:9144) | `pl_break_at3_va` :5284 |
| `$current_break`/2 (:9183) | `pl_current_break2_va` :5336 |
| `$break_pc`/3 (:8881) | `pl_break_pc3_va` :5371 |
| matching_unify_break, free_break_symbol, cleanupBreakPoints | ported too (:5080-5125) |

S10 (wip/s10-trace) has no break-table body: it carries only D_BREAK as instruction 224 (8ecabce1d) and a mutant list DBREAK1.py. S03 and
S10 are NOT ancestors of each other (48 commits vs 127 apart): nothing was duplicated.

## What this step added (3 commits + this note)

1. 7163ccb1f src/pl-proc.jl:871: `retract_clause!` ends with `clearBreakPointsClause(gd, ld, clause) >= 0` (pl-proc.c:1704), skipped
   when `ld === nothing` (named DIVERGES: no listener can run; the notes at :813 and :880 are updated). Before, retract/erase of a clause
   with break-points left them in the table and sent no event `retract` (COMP4's KNOWN DIFFERENCE 2).
2. 90997cf60 test/core_lang/test_comp4_break_swipl.jl: `_CP_KERNEL = copy(_CP_SWIPL)`, `_CP_DIVERGES = String[]` (b16 exact now); new row
   b18 (erase/1 of a clause with two break-points: two `retract` events, the other clause's break-point stays), swipl-pinned
   (evidence/BRK-S03A/probe_b18.pl/.out); testset c07 gains the replacedBreak row for a position another clause holds a break at (`cf`'s
   I_EXITFACT, not `ca`'s saved I_CALL).
3. 37551f9a2 row b19 (retract of a plain clause is `true`, swipl-pinned, probe_b19.*).
4. 1f812e9aa tools/mutants/BRK1.py: 7 rows (R1, R2 on retract_clause!; E1-E3 on the event of clearBreakPointsClause; G1, G2 on
   replacedBreakUnlocked's clause guard). `python3 -I tools/mutate_ci.py plan tools/mutants/BRK1.py` prints count=7 and exits 0; each
   `old` occurs once in its file (checked with a script). TARGETS: test_comp4_break_swipl.jl, test_comp4_vmassert_swipl.jl, test_comp3_swipl.jl.

No new function, no struct field: no manifest or `_enum_hash` row owed.

## Open / doubtful (for the dispatcher)

- D_BREAK: setBreak does not replace the word by D_BREAK (src/pl-comp.jl:5063 DIVERGES block, :5151, :5155, :5253). S03 declares no D_BREAK;
  S10 declares it (instruction 224). When the two stacks meet, the owner of the merge makes `setBreak` write `encode(D_BREAK)`,
  `_lookup_break`'s "is D_BREAK" test read the word, and `replacedBreakUnlocked` read the table only for a D_BREAK word; test c02's
  `cl.codes == codes0` row (src/pl-comp.jl note, COMP4-CB5 EQUIVALENT) then changes. NOT done here: it needs S10's opcode (a duplicate).
- NOT wired (callers not on this stack, as in COMP4's handoff): pl-proc.c:1939 (the reload end, `endReconsult`, LB6b), pl-init.c:2027
  `cleanupBreakPoints` (`cleanupProlog`, the reduced PL_cleanup of src/pl-init.jl has none), pl-gc.c:1980 and pl-vmi.c:281 (`replacedBreak`
  readers, no D_BREAK word).
- `retract_clause!` with `ld === nothing` (the tests' database builders) never clears break-points; no row kills a mutant of that line (BRK1.py header).
- A raising event listener (`clearBreakPointsClause` answers -1, retract fails): no row (BRK1.py header).
- b18 depends on swipl and the kernel both accepting `erase/1` on the clause reference of `clause/3`; the kernel's path is pl-rec.jl:1047
  (`retractClauseDefinition!` with `ld`). Not run.
- The three-argument DIVERGES comment in pl-proc.jl:813-818 has a long line; `fmt` leaves comments alone.

## Gate owes (nothing was run)

fmt (`tools/warm.sh fmt`), check (`tools/warm.sh check`, includes the Pkg.test-way run), per-file runs on all three term types of
test/core_lang/test_comp4_break_swipl.jl (changed) and test/core_lang/test_comp4_vmassert_swipl.jl + test/core_lang/test_comp3_swipl.jl (they
reach `retract_clause!`'s new tail through `$vm_assert`), test/test_type_discipline.jl, `tools/pkgtest_way.sh test/core_lang/test_comp4_break_swipl.jl`
(one at a time), push `mutants/BRK1` and `gate/...` at the same SHA, branch-gate, the term-scan grep. Tests in pl-proc/pl-transaction that
retract with local data now call `clearBreakPointsClause` (an empty-table early return, 0): a regression there would show in `check`.
The boot-image pin and any count of the registered predicates are unaltered (no row added).

Daemons: I used none. I cannot say whether one is free (lanes.conf is the dispatcher's).
