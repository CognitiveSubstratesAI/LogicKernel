# ORIGINAL: DTERM2's mutant list — no swipl-devel counterpart.
# tools/mutants/DTERM2.py — the mutation battery of the D-1367 item 3 allowlist rows (audit D-1367, 2026-12-10): the six
# whole tokens PL_abo''rt_process, close_on_abo''rt, abo''rt_sig, _abo''rt_head, EXCEPT_ABO''RT, printCra''shContext that
# tools/githooks/dterm.sh deletes before the D-0164 grep. Mirrors tools/mutants/DTERM1.py.
# Run once, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY
# once), `new`, `targets`, with a `(KILL ...)` clause naming the row of tools/test_dterm.sh that kills the mutant.
# The target is a shell command (`sh:`): tools/test_dterm.sh, judged by its exit code (it reads the tools/ it lives in).
# Per token: (1) the entry dropped. Then: (2) the match turned into a prefix, a suffix and a substring match (the boundary
# is one global regex, so one mutant takes it away on each side for every token), (3) a bare-word entry added, and a
# `:`-prefixed bare-word entry added (D-1367 item 5 forbids it), (4) a sibling entry that admits close_on_abo''rt with an
# identifier character glued on each side. The strong terms are spelled in pieces here too.
TARGETS = ["sh:tools/test_dterm.sh"]       # also the baseline's (tools/mutate_ci.py reads it from here)
T = TARGETS
D = "tools/githooks/dterm.sh"
PAP, COA, ASG, AHD, EXA, PCC = ("PL_abo''rt_process", "close_on_abo''rt", "abo''rt_sig", "_abo''rt_head",
                                "EXCEPT_ABO''RT", "printCra''shContext")
BARE = "abo''rt"
BOUND = "(^|[^A-Za-z0-9_])${esc}([^A-Za-z0-9_]|\\$)"


def row(tok):
    return "    '%s'\n" % tok


MUTANTS = [
    dict(id="DX1 the entry for %s is dropped (KILL: row 'D1367-a1' and the pinned list)" % PAP, file=D, targets=T,
         old=row(PAP), new=""),
    dict(id="DX2 the entry for %s is dropped (KILL: row 'D1367-a2' and the pinned list)" % COA, file=D, targets=T,
         old=row(COA), new=""),
    dict(id="DX3 the entry for %s is dropped (KILL: row 'D1367-a3' and the pinned list)" % ASG, file=D, targets=T,
         old=row(ASG), new=""),
    dict(id="DX4 the entry for %s is dropped (KILL: row 'D1367-a4' and the pinned list)" % AHD, file=D, targets=T,
         old=row(AHD), new=""),
    dict(id="DX5 the entry for %s is dropped (KILL: row 'D1367-a5' and the pinned list)" % EXA, file=D, targets=T,
         old=row(EXA), new=""),
    dict(id="DX6 the entry for %s is dropped (KILL: row 'D1367-a6' and the pinned list)" % PCC, file=D, targets=T,
         old=row(PCC), new=""),
    dict(id="DX7 the left boundary of every token is dropped: a prefix identifier character passes "
            "(KILL: rows 'D1367-c1', 'D1367-c3', 'D1367-c5', 'D1367-c7', 'D1367-c9', 'D1367-c11', 'D1367-c13', 'glued before')",
         file=D, targets=T, old=BOUND, new="(^|.)${esc}([^A-Za-z0-9_]|\\$)"),
    dict(id="DX8 the right boundary of every token is dropped: a suffix identifier character passes "
            "(KILL: rows 'D1367-c2', 'D1367-c4', 'D1367-c6', 'D1367-c8', 'D1367-c10', 'D1367-c12', 'D1367-c14', 'glued after')",
         file=D, targets=T, old=BOUND, new="(^|[^A-Za-z0-9_])${esc}(.|\\$)"),
    dict(id="DX9 both boundaries dropped: every token is a substring match "
            "(KILL: rows 'D1367-c1' to 'D1367-c14', 'glued both sides')",
         file=D, targets=T, old=BOUND, new="(^|.)${esc}(.|\\$)"),
    dict(id="DX10 a bare-word entry is added after the last new token (KILL: rows 'D1367-b1', 'D1367-b3' and the pinned list)",
         file=D, targets=T, old=row(PCC), new=row(PCC) + row(BARE)),
    dict(id="DX11 a `:`-prefixed bare-word entry is added after the last new token (KILL: row 'D1367-b2' and the pinned list)",
         file=D, targets=T, old=row(PCC), new=row(PCC) + row(":" + BARE)),
    dict(id="DX12 a sibling entry admits %sX (KILL: row 'D1367-c2' and the pinned list)" % COA, file=D, targets=T,
         old=row(COA), new=row(COA) + row(COA + "X")),
    dict(id="DX13 a sibling entry admits x%s (KILL: row 'D1367-c1' and the pinned list)" % COA, file=D, targets=T,
         old=row(COA), new=row(COA) + row("x" + COA)),
]
