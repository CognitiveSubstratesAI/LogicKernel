# ORIGINAL: DTERM1's mutant list — no swipl-devel counterpart.
# tools/mutants/DTERM1.py — the mutation battery of the D-1362 allowlist rows (audit D-1362, 2026-12-10): the three whole
# tokens PL_abo''rt_hook, PL_abo''rt_unhook, cleanAbo''rtHooks that tools/githooks/dterm.sh deletes before the D-0164 grep.
# Run once, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY
# once), `new`, `targets`, with a `(KILL ...)` clause naming the row of tools/test_dterm.sh that kills the mutant.
# The target is a shell command (`sh:`): tools/test_dterm.sh, judged by its exit code (it reads the tools/ it lives in).
# Per token: (1) the entry dropped, (2) the entry widened to the bare word, (3) a sibling entry that admits the same
# token with one identifier character glued to it (the boundary lost for THAT token; the boundary itself is one global
# regex, so two more mutants take it away on each side for every token). The strong terms are spelled in pieces here too.
TARGETS = ["sh:tools/test_dterm.sh"]       # also the baseline's (tools/mutate_ci.py reads it from here)
T = TARGETS
D = "tools/githooks/dterm.sh"
PAH, PAU, CAH = "PL_abo''rt_hook", "PL_abo''rt_unhook", "cleanAbo''rtHooks"
BARE = "abo''rt"


def row(i, tok):
    return "    '%s'\n" % tok


MUTANTS = [
    dict(id="DT1 the entry for %s is dropped (KILL: row 'D1362-a1' and the pinned list)" % PAH, file=D, targets=T,
         old=row(1, PAH), new=""),
    dict(id="DT2 the entry for %s is dropped (KILL: row 'D1362-a2' and the pinned list)" % PAU, file=D, targets=T,
         old=row(2, PAU), new=""),
    dict(id="DT3 the entry for %s is dropped (KILL: row 'D1362-a3' and the pinned list)" % CAH, file=D, targets=T,
         old=row(3, CAH), new=""),
    dict(id="DT4 the entry for %s is widened to the bare word (KILL: row 'D1362-b2' and the pinned list)" % PAH, file=D,
         targets=T, old=row(1, PAH), new=row(1, BARE)),
    dict(id="DT5 the entry for %s is widened to the bare word (KILL: row 'D1362-b2' and the pinned list)" % PAU, file=D,
         targets=T, old=row(2, PAU), new=row(2, BARE)),
    dict(id="DT6 the entry for %s is widened to the bare word (KILL: row 'D1362-b2' and the pinned list)" % CAH, file=D,
         targets=T, old=row(3, CAH), new=row(3, BARE)),
    dict(id="DT7 a sibling entry admits %sX (KILL: row 'D1362-c1' and the pinned list)" % PAH, file=D, targets=T,
         old=row(1, PAH), new=row(1, PAH) + row(1, PAH + "X")),
    dict(id="DT8 a sibling entry admits %sX (KILL: row 'D1362-c5' and the pinned list)" % PAU, file=D, targets=T,
         old=row(2, PAU), new=row(2, PAU) + row(2, PAU + "X")),
    dict(id="DT9 a sibling entry admits %sX (KILL: row 'D1362-c4' and the pinned list)" % CAH, file=D, targets=T,
         old=row(3, CAH), new=row(3, CAH) + row(3, CAH + "X")),
    dict(id="DT10 the left boundary of every token is dropped (KILL: rows 'D1362-c2', 'D1362-c6', 'D1362-c7', 'glued before')",
         file=D, targets=T,
         old="(^|[^A-Za-z0-9_])${esc}([^A-Za-z0-9_]|\\$)", new="(^|.)${esc}([^A-Za-z0-9_]|\\$)"),
    dict(id="DT11 the right boundary of every token is dropped (KILL: rows 'D1362-c1', 'D1362-c3', 'D1362-c4', 'D1362-c5')",
         file=D, targets=T,
         old="(^|[^A-Za-z0-9_])${esc}([^A-Za-z0-9_]|\\$)", new="(^|[^A-Za-z0-9_])${esc}(.|\\$)"),
]
