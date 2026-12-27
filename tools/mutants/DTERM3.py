# ORIGINAL: DTERM3's mutant list — no swipl-devel counterpart.
# tools/mutants/DTERM3.py — the mutation battery of the D-1456 item 1 allowlist rows (audit D-1456, 2026-12-14): the whole
# token GCREQUEST_ABO''RT (a C macro of swipl-devel's pl-thread.h) and ONE exact tracer-help line (the rendered row of
# pl-trace.c:908, pinned by test_thr_a9_swipl.jl) that tools/githooks/dterm.sh deletes before the D-0164 grep. Mirrors
# tools/mutants/DTERM2.py.
# Run once, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY
# once), `new`, `targets`, with a `(KILL ...)` clause naming the row of tools/test_dterm.sh that kills the mutant.
# The targets are shell commands (`sh:`), each judged by its exit code. D-0238: EVERY test file that runs the mutated
# file, not only tools/test_dterm.sh: tools/test_prepush_ci.sh (the pre-push hook sources dterm.sh) and
# tools/test_land_check.sh (land_check.sh sources it) also run it; the rows that kill are in tools/test_dterm.sh.
# Per entry: (1) the entry dropped; (2) the entry widened (the phrase alone as an entry, the table row of pl-trace.c as
# an entry, the line with its padding altered); (3) a sibling entry that admits the same text with an identifier
# character glued on each side; (4) the whole-token boundary dropped on the left, on the right, on both sides (one global
# regex, so one mutant takes it away for every entry). The strong terms are spelled in pieces here too.
TARGETS = ["sh:tools/test_dterm.sh", "sh:tools/test_prepush_ci.sh", "sh:tools/test_land_check.sh"]   # also the baseline's
T = TARGETS
D = "tools/githooks/dterm.sh"
GCA = "GCREQUEST_ABO''RT"
LINE = "a                 abo''rt to toplevel     | A              alternatives"
PHRASE = "abo''rt to toplevel"
ROWC = '("a", "abo\'\'rt to toplevel"),'
FIELD = "printCrashContext_running"
USAGE = "-toplevel goal   (Prolog) abort toplevel goal"
LINE_ONE_LESS = "a                abo''rt to toplevel     | A              alternatives"
BOUND = "(^|[^A-Za-z0-9_])${esc}([^A-Za-z0-9_]|\\$)"


def row(tok):
    return "    '%s'\n" % tok


def quoted(tok, at):
    """`tok` as tools/githooks/dterm.sh writes it: an empty quote pair after its first `at` characters."""
    return tok[:at] + "''" + tok[at:]


FIELD_ROW, USAGE_ROW = quoted(FIELD, 8), quoted(USAGE, 29)   # the names are allowed (D-1620), so they stand plainly above


MUTANTS = [
    dict(id="DY1 the entry for %s is dropped (KILL: row 'D1456-a1' and the pinned list)" % GCA, file=D, targets=T,
         old=row(GCA), new=""),
    dict(id="DY2 the entry for the help line is dropped (KILL: row 'D1456-a4' and the pinned list)", file=D, targets=T,
         old=row(LINE), new=""),
    dict(id="DY3 the phrase alone is added as an entry after the help line (KILL: rows 'D1456-b4', 'D1456-b5', 'D1456-b9' and the pinned list)",
         file=D, targets=T, old=row(LINE), new=row(LINE) + row(PHRASE)),
    dict(id="DY4 the table row of pl-trace.c is added as an entry after the help line (KILL: row 'D1456-b5' and the pinned list)",
         file=D, targets=T, old=row(LINE), new=row(LINE) + row(ROWC)),
    dict(id="DY5 the help line's entry loses one space of padding (KILL: rows 'D1456-a4', 'D1456-a5' and the pinned list)",
         file=D, targets=T, old=row(LINE), new=row(LINE_ONE_LESS)),
    dict(id="DY6 a sibling entry admits %sX (KILL: row 'D1456-c2' and the pinned list)" % GCA, file=D, targets=T,
         old=row(GCA), new=row(GCA) + row(GCA + "X")),
    dict(id="DY7 a sibling entry admits x%s (KILL: row 'D1456-c1' and the pinned list)" % GCA, file=D, targets=T,
         old=row(GCA), new=row(GCA) + row("x" + GCA)),
    dict(id="DY8 a sibling entry admits the help line with a y glued after it (KILL: row 'D1456-c5' and the pinned list)",
         file=D, targets=T, old=row(LINE), new=row(LINE) + row(LINE + "y")),
    dict(id="DY9 a sibling entry admits the help line with an x glued before it (KILL: row 'D1456-c7' and the pinned list)",
         file=D, targets=T, old=row(LINE), new=row(LINE) + row("x" + LINE)),
    dict(id="DY10 a bare-word entry is added after the help line (KILL: rows 'D1456-b1', 'D1456-b3', 'D1456-b11' and the pinned list)",
         file=D, targets=T, old=row(LINE), new=row(LINE) + row("abo''rt")),
    dict(id="DY11 the left boundary of every token is dropped: a prefix identifier character passes "
            "(KILL: rows 'D1456-c1', 'D1456-c3', 'D1456-c7', 'D1456-c8', 'D1456-c9')",
         file=D, targets=T, old=BOUND, new="(^|.)${esc}([^A-Za-z0-9_]|\\$)"),
    dict(id="DY12 the right boundary of every token is dropped: a suffix identifier character passes "
            "(KILL: rows 'D1456-c2', 'D1456-c4', 'D1456-c5', 'D1456-c6')",
         file=D, targets=T, old=BOUND, new="(^|[^A-Za-z0-9_])${esc}(.|\\$)"),
    dict(id="DY13 both boundaries dropped: every entry is a substring match (KILL: rows 'D1456-c1' to 'D1456-c9')",
         file=D, targets=T, old=BOUND, new="(^|.)${esc}(.|\\$)"),
    # audit D-1620: the three entries of 2026-12-22
    dict(id="DY14 the entry for the field %s is dropped (KILL: rows 'D1620-t45', 'D1620-u1' and the pinned list)" % FIELD,
         file=D, targets=T, old=row(FIELD_ROW), new=""),
    dict(id="DY15 a sibling entry admits the near-miss field name (KILL: row 'D1620-v1' and the pinned list)",
         file=D, targets=T, old=row(FIELD_ROW), new=row(FIELD_ROW) + row(FIELD_ROW.replace("running", "runs"))),
    dict(id="DY16 the usage line's entry is shortened to its description (KILL: row 'D1620-v6' and the pinned list)",
         file=D, targets=T, old=row(USAGE_ROW), new=row(USAGE_ROW[17:])),
]
