# ORIGINAL: BRK1's mutant list (a tool of this repository; swipl-devel has no mutation battery).
# tools/mutants/BRK1.py — the mutation battery of BRK1 (the break table of pl-comp.c on S03: the one call it lacked, `retract_clause!`'s
# tail `clearBreakPointsClause(clause) >= 0` of pl-proc.c:1704, and the rows COMP4's NOT LISTED block left open: the event of
# `clearBreakPointsClause`, the clause guard of `replacedBreakUnlocked`), run ONCE, in CI (.github/workflows/mutation.yml; locally:
# tools/mutate.sh run). Format: tools/mutate_drive.py's (as COMP4.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional
# `equivalent` and `targets`. Killed by test/core_lang/test_comp4_break_swipl.jl (rows b16, b18, b19 of testset c08, the testset c07),
# named in each id's KILL.
# TARGETS (D-0238): the one test file that reaches a break-point (the break table is empty everywhere else: `clearBreakPointsClause`
# returns 0 at its first test and `replacedBreakUnlocked` reads an empty table), plus COMP4's other files that run the table's
# functions (the `$vm_assert` file replaces a clause through `retractClauseDefinition!`, which ends in `retract_clause!`) and
# test/core_lang/test_comp3_swipl.jl (`not_breakable`, the registration rows). The `old` strings are written against the source as
# committed (`tools/warm.sh fmt` NOT run on them): RE-FIT any that a later fmt rewraps.
# NOT LISTED (each with its reason):
#   * `ld === nothing && return true` of `retract_clause!`: the method without local data is reached by the tests' database builders
#     (many files, none breaks a clause), so a mutant of it has no kill row of its own.
#   * `>= 0` weakened to `>= -1` (a listener that raised no longer fails the retract): no row has a listener that raises; owed to a row.
TARGETS = [
    "test/core_lang/test_comp4_break_swipl.jl",
    "test/core_lang/test_comp4_vmassert_swipl.jl",
    "test/core_lang/test_comp3_swipl.jl",
    "test/core_lang/test_brk1_retract_wb.jl",
]
C = "src/pl-comp.jl"
P = "src/pl-proc.jl"
MUTANTS = [
    # ── retract_clause! (pl-proc.c:1704) ──
    dict(id="BRK1-R1 retract_clause! never clears the clause's break-points (KILL break c08 rows b16, b18: the event `retract` is lost, the table keeps the erased clause)", file=P,
         old="    return clearBreakPointsClause(gd, ld, clause) >= 0",
         new="    return true"),
    dict(id="BRK1-R2 retract_clause! answers false for a clause that had no break-point, `> 0` for `>= 0` (KILL brk1_retract: no other file gets a verdict, the boot itself retracts plain clauses)", file=P,
         old="    return clearBreakPointsClause(gd, ld, clause) >= 0",
         new="    return clearBreakPointsClause(gd, ld, clause) > 0",
         targets=["test/core_lang/test_brk1_retract_wb.jl"]),
    # ── clearBreakPointsClause's event (pl-comp.c:9081) ──
    dict(id="BRK1-E1 clearBreakPointsClause raises `break` instead of `retract` (KILL break c08 rows b16, b18)", file=C,
         old="callEventHook(gd, ld, PLEV_RETRACTNOBREAK, clause, offset) && rc",
         new="callEventHook(gd, ld, PLEV_NOBREAK, clause, offset) && rc"),
    dict(id="BRK1-E2 clearBreakPointsClause reports the offset 0 (KILL break c08 row b18: `retract-10` expected)", file=C,
         old="callEventHook(gd, ld, PLEV_RETRACTNOBREAK, clause, offset) && rc",
         new="callEventHook(gd, ld, PLEV_RETRACTNOBREAK, clause, 0) && rc"),
    dict(id="BRK1-E3 clearBreakPointsClause sends no event for the break-point it clears (KILL break c08 rows b16, b18)", file=C,
         old="callEventHook(gd, ld, PLEV_RETRACTNOBREAK, clause, offset) && rc",
         new="true && rc"),
    # ── replacedBreakUnlocked (pl-comp.c:9105) ──
    dict(id="BRK1-G1 replacedBreakUnlocked takes a break-point of another clause at the same position (KILL break c07: cf's I_EXITFACT, not ca's saved I_CALL)", file=C,
         old="            if bp.clause.codes === codes && bp.offset + 1 == pc\n",
         new="            if bp.offset + 1 == pc\n"),
    dict(id="BRK1-G2 replacedBreakUnlocked compares the offset with the position, not the position minus one (KILL break c07)", file=C,
         old="            if bp.clause.codes === codes && bp.offset + 1 == pc\n",
         new="            if bp.clause.codes === codes && bp.offset == pc\n"),
]
