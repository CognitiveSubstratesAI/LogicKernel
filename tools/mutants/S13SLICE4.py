# ORIGINAL: S13SLICE4 (audit D-1671 item 3) — no swipl-devel counterpart.
# tools/mutants/S13SLICE4.py — the mutation list of the rule for upstream's own files in tools/githooks/dterm.sh: a file is not read
# for the D-0164 terms only when its path here and its git blob id are one entry of tools/package_blobs.txt; a row with a second
# path gives its entry to that path only (audit D-1674 item 1). Mirrors DTERM3.py.
#
# Run in CI by tools/mutate_ci.py. Each entry is a dict: `id`, `file`, `old` (occurs EXACTLY once), `new`, `targets`, with a
# `(KILL ...)` clause naming the row of tools/test_dterm.sh that kills the mutant. TARGETS name every test that runs dterm.sh or a
# script changed with it (D-0238); the rows that kill are in tools/test_dterm.sh.

TARGETS = ["sh:tools/test_dterm.sh", "sh:tools/test_prepush_ci.sh", "sh:tools/test_land_check.sh", "sh:tools/test_verdict_read.sh",
           "test/test_vendored_packages.jl"]
T = TARGETS

D = "tools/githooks/dterm.sh"
L = "tools/package_blobs.txt"
MATCH = 'listed = (plain && blob != "" && substr($0, 1, 6) == "+++ b/" && ((blob "\\t" substr($0, 7)) in own))'
EMIT = 'out[++k] = substr($0, 13, 40) "\\t" here'
ZLIB = "100644 blob c68ca82d01e600f7b06ef2ee67b246bf2468538c\tpackages/zlib/zlib.pl\n"

MUTANTS = [
    dict(id="SL1 the blob id alone decides, at any path (KILL: rows 'UP-b2', 'UP-b3', 'UP-b5')", file=D, targets=T,
         old=MATCH, new='listed = 0; for (e in own) if (plain && blob != "" && index(e, blob) == 1) listed = 1'),
    dict(id="SL2 the path alone decides, with any content (KILL: rows 'UP-b1', 'UP-b3', 'UP-d1')", file=D, targets=T,
         old=MATCH, new='listed = 0; for (e in own) if (plain && substr(e, 42) == substr($0, 7)) listed = 1'),
    dict(id="SL3 the path may end in a listed one (KILL: row 'UP-b5')", file=D, targets=T,
         old=MATCH, new='listed = 0; for (e in own) if (plain && blob != "" && index(e, blob) == 1 && index($0, substr(e, 42))) listed = 1'),
    dict(id="SL4 a rename, a copy or a binary section is matched (KILL: rows 'UP-r1', 'UP-r2')", file=D, targets=T,
         old="GIT binary patch)/ { plain = 0; next }", new="GIT binary patch)/ { next }"),
    dict(id="SL5 a combined diff is matched (KILL: row 'UP-r3')", file=D, targets=T,
         old="plain = ($0 ~ /^diff --git /); next }", new="plain = 1; next }"),
    dict(id="SL6 header lines are read inside a hunk too (KILL: rows 'UP-b7', 'D1616-x4')", file=D, targets=T,
         old="!hunk && /^\\+\\+\\+ / {", new="/^\\+\\+\\+ / {"),
    dict(id="SL7 the list's SHA-256 is not compared (KILL: rows 'UP-l3', 'UP-p2', 'UP-p6')", file=D, targets=T,
         old="""[[ $'\\n'"$D0164_LIST_SHA256"$'\\n' == *$'\\n'"$pin $sum"$'\\n'* ]]""", new='[[ -n "$sum" ]]'),
    dict(id="SL8 a list of another commit than the pin is used (KILL: row 'UP-l4')", file=D, targets=T,
         old='" pin " ") != 1) { bad = 1; exit }; next }', new='" pin " ") != 1) { next }; next }'),
    dict(id="SL9 a malformed line is passed over (KILL: row 'UP-l5')", file=D, targets=T,
         old="RLENGTH != 53) { bad = 1; exit }", new="RLENGTH != 53) { next }"),
    dict(id="SL10 a path named twice is accepted (KILL: row 'UP-l6')", file=D, targets=T,
         old=" || here in seen) { bad = 1; exit }", new=") { bad = 1; exit }"),
    dict(id="SL11 a path outside packages/ is accepted (KILL: row 'UP-l7')", file=D, targets=T,
         old='if (index(f[2], "packages/") != 1 || index(here, "packages/") != 1 || here in seen)', new="if (here in seen)"),
    dict(id="SL12 a row with a second path gives nothing (KILL: rows 'UP-b4', 'UP-n1')", file=D, targets=T,
         old=EMIT, new="if (n == 2) " + EMIT),
    dict(id="SL13 a diff that cannot be read passes (KILL: row 'UP-f1')", file=D, targets=T,
         old='LC_ALL=C awk "$D0164_ADDED_AWK"\n    st="${PIPESTATUS[*]}"\n    [ "$st" = "0 0" ]',
         new='LC_ALL=C awk "$D0164_ADDED_AWK"\n    st="${PIPESTATUS[*]}"\n    [ -n "$st" ]'),
    dict(id="SL14 the list is never read: the rule is off (KILL: rows 'UP-a1', 'UP-a2')", file=D, targets=T,
         old='own="$(d0164_upstream)" || own=""', new='own=""'),
    dict(id="SL15 the pre-push hook gives abbreviated blob ids (KILL: row 'UP-t2')", file="tools/githooks/pre-push", targets=T,
         old="diff --full-index ", new="diff "),
    dict(id="SL16 tools/prepush.sh gives abbreviated blob ids (KILL: row 'UP-t2')", file="tools/prepush.sh", targets=T,
         old="diff --full-index ", new="diff "),
    dict(id="SL17 tools/land_check.sh gives abbreviated blob ids (KILL: row 'UP-t2')", file="tools/land_check.sh", targets=T,
         old="diff --full-index ", new="diff "),
    dict(id="SL18 tools/verdict_read.py gives abbreviated blob ids (KILL: row 'UP-t2')", file="tools/verdict_read.py", targets=T,
         old='"diff", "--full-index", ', new='"diff", '),
    dict(id="SL19 one digit of a blob id in the list is changed (KILL: row 'UP-t1')", file=L, targets=T,
         old=ZLIB, new=ZLIB.replace("c68ca", "c68cb")),
    dict(id="SL20 one byte of packages/zlib/zlib.pl is changed (KILL: test_vendored_packages.jl, the blob rows)", file="packages/zlib/zlib.pl",
         targets=T, old=":- module(zlib,", new=":- module(Zlib,"),
    dict(id="SL21 the list drops packages/zlib/zlib.pl (KILL: row 'UP-t1'; test_vendored_packages.jl: the present set, and the submodules)",
         file=L, targets=T, old=ZLIB, new=""),
    dict(id="SL22 a moved row exempts upstream's path as well (KILL: rows 'UP-m3', 'UP-n3')", file=D, targets=T,
         old=EMIT, new=EMIT + '; if (n == 3) out[++k] = substr($0, 13, 40) "\\t" f[2]'),
    dict(id="SL23 a moved row exempts upstream's path, not the path here (KILL: rows 'UP-b4', 'UP-m3', 'UP-n1', 'UP-n3')", file=D,
         targets=T, old=EMIT, new='out[++k] = substr($0, 13, 40) "\\t" f[2]'),
    dict(id="SL24 the second path may lie outside packages/ (KILL: rows 'UP-m5a', 'UP-m5b')", file=D, targets=T,
         old=' || index(here, "packages/") != 1', new=""),
    dict(id="SL25 the second path is not held as taken (KILL: row 'UP-m5d')", file=D, targets=T,
         old="seen[here] = 1", new="seen[f[2]] = 1"),
    dict(id="SL26 a line with two second paths is accepted (KILL: row 'UP-m5c')", file=D, targets=T,
         old="n > 3 ||", new="n > 4 ||"),
]
