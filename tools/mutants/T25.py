# ORIGINAL: the mutant list of R2 T25 (error/warning counting) — no swipl-devel counterpart.
# tools/mutants/T25.py — the mutation battery of the rows bp3i13-bp3i17 over `'$inc_message_count'/1`'s counting (src/pl-error.jl, pl-error.c:1457-1474)
# and the `errors` / `warnings` keys of statistics/2 (src/pl-prims.jl, pl-prims.c:6283-6286), run ONCE, in CI (.github/workflows/mutation.yml).
# Format: tools/mutate_drive.py's (as MOD3b.py): `id`, `file`, `old` (EXACTLY once), `new`, optional `equivalent` and `targets`.
# Verdicts: written by the battery, not yet run. The anchors are the tree's (the database's `statistics_errors|warnings`); the mutants of
# the lane's own copy that this tree's tools/mutants/BOOTPREDSUB.py (BP3-C1..C6) already holds are dropped: two rows stay here, the two that
# only the new rows bp3i13-bp3i17 kill.
# TARGETS (audit D-0238): test_bootpred3_swipl.jl calls `'$inc_message_count'/1` and reads both counters (rows bp3i11-bp3i17).
TARGETS = ["test/core_lang/test_bootpred3_swipl.jl"]
E = "src/pl-error.jl"
P = "src/pl-prims.jl"
MUTANTS = [
    dict(id="T25-3 a `warning` bumps the error count of the database (KILL bp3i13, bp3i15)",
         file=E, targets=TARGETS,
         old="            @atomic _query_gd(ld).statistics_warnings += 1      # ATOMIC_INC(&GD->statistics.warnings)\n",
         new="            @atomic _query_gd(ld).statistics_errors += 1        # ATOMIC_INC(&GD->statistics.warnings)\n"),
    dict(id="T25-4 statistics(errors, _) answers the warning count (KILL bp3i11, bp3i15)",
         file=P, targets=TARGETS,
         old="        v.i = @atomic _query_gd(ld).statistics_errors\n",
         new="        v.i = @atomic _query_gd(ld).statistics_warnings\n"),
]
