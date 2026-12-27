# ORIGINAL: the mutant list of the nine upstream names of 2026-12-24 in tools/githooks/dterm.sh — no swipl-devel counterpart.
# Per entry: (1) it is dropped; then the ways an entry can get too wide: the bare word, a shorter text, a sibling. The rows that kill are in
# tools/test_dterm.sh (rows "NINE-*" and the pinned list). The words are spelled in pieces, as in DTERM3.py.
TARGETS = ["sh:tools/test_dterm.sh", "sh:tools/test_prepush_ci.sh", "sh:tools/test_land_check.sh"]
D = "tools/githooks/dterm.sh"
NINE = [
    "abo''rt_transaction",
    "Java_org_jpl7_fli_Prolog_action_1abo''rt",
    '"action_abo\'\'rt"',
    "_sym_is(w, :seg''ment)",
    '"WARNING: mapped exception to abo\'\'rt due to stack overflow\\n"',
    '"Cannot wrap abo\'\'rt exception\\n"',
    "PLEV_ABO''RT",
    "test_seg''ment_messages",
    "seg''ment_to_template/2",
]


def row(tok):
    return "    '%s'\n" % tok


def m(name, i, new):
    return dict(id="NINE-%s" % name, file=D, targets=TARGETS, old=row(NINE[i]), new=new)


MUTANTS = [m("drop%d entry %d is gone (KILL: row 'NINE-t%d' and the pinned list)" % (i + 1, i + 61, i + 61), i, "") for i in range(9)] + [
    m("bare1 the bare word is listed beside the first name (KILL: rows 'NINE-w61', 'NINE-v13')", 0, row(NINE[0]) + row("abo''rt")),
    m("bare2 the bare word is listed beside the last name (KILL: rows 'NINE-w69', 'NINE-v13')", 8, row(NINE[8]) + row("seg''ment")),
    m("noquotes the native's name is listed without its quotes (KILL: row 'NINE-v3')", 2, row("action_abo''rt")),
    m("anyvar the comparison is listed without its variable (KILL: row 'NINE-v5')", 3, row(":seg''ment)")),
    m("words the warning is listed without its literal (KILL: row 'NINE-v8')", 4, row("mapped exception to abo''rt due to stack overflow")),
    m("anyarity the predicate is listed without its arity (KILL: row 'NINE-v12')", 8, row("seg''ment_to_template")),
]
