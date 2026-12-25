# ORIGINAL: S13SCAN12's mutant list: the owner's lines of 2026-12-25 in tools/githooks/dterm.sh (no swipl-devel counterpart).
# One mutant per entry that drops it (KILL: its row "LINE-t<n>" and "LINE-list" of tools/test_dterm.sh), then the ways the key can get
# too wide, the library file, the pin and the reviewed lists. The entries are read from dterm.sh itself, so that this file holds no word
# of the scan, whole or in pieces.
import os

TARGETS = ["sh:tools/test_dterm.sh", "sh:tools/test_prepush_ci.sh", "sh:tools/test_land_check.sh", "sh:tools/test_verdict_read.sh",
           "test/test_vendored_packages.jl"]
T = TARGETS[:4]                                        # every test that runs dterm.sh
ROWS = ["sh:tools/test_dterm.sh"]                      # an entry is data: only the rows of its own list can see it
D = "tools/githooks/dterm.sh"
P = "tools/package_blobs_pending.txt"
V = "test/test_vendored_packages.jl"

with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "githooks", "dterm.sh"), encoding="utf-8") as f:
    _BODY = f.read().split("\nD0164_PATH_LINES=(\n", 1)[1].split("\n)\n", 1)[0].split("\n")
ENTRIES = [l + "\n" for l in _BODY if l.startswith("    '")]
assert len(ENTRIES) == 119 and len(set(ENTRIES)) == 119, len(ENTRIES)

LOOK = '((at substr($0, 2)) in whole)'
RULE = 'hunk && /^\\+/ && !listed && at != "" && ' + LOOK + ' { lines++; next }'
AT = 'at = (substr($0, 1, 6) == "+++ b/") ? substr($0, 7) ":" : ""'
BLOB = "    'd7265664492e6898b11a97b6da3f81fc9f887552 vendor/swipl-devel/library/sandbox.pl'\n"
PIN = 'D0164_PIN="${D0164_LIST%/*}/../vendor/swipl-devel/PIN"\n[ -e "$D0164_PIN" ] || D0164_PIN="${D0164_LIST%/*}/SWIPL_VERSION"\n'


def w(name, old, new, targets=T, file=D):
    return dict(id="S13SCAN12-%s" % name, file=file, targets=targets, old=old, new=new)


def wide(cond):
    """The rule with a wider question: `e` is an entry, `s` the added line, `at` the path and its colon."""
    return ('hunk && /^\\+/ && !listed && at != "" { s = substr($0, 2); hit = 0; for (e in whole) if (' + cond +
            ') hit = 1; if (hit) { lines++; next } }')


MUTANTS = [w("drop%d entry %d is gone (KILL: rows 'LINE-t%d', 'LINE-list')" % (i + 1, i + 1, i + 1), e, "", ROWS)
           for i, e in enumerate(ENTRIES)] + [
    w("anyfile a listed line passes in every file (KILL: rows 'LINE-p*', 'LINE-q*', 'LINE-v3')", RULE,
      wide('substr(e, index(e, ":") + 1) == s')),
    w("wholefile every line of a listed file passes (KILL: rows 'LINE-g*', 'LINE-w*', 'LINE-v4')", RULE, wide('index(e, at) == 1')),
    w("blanks the blanks at the ends do not count (KILL: rows 'LINE-i*', 'LINE-e*', 'LINE-v2')", RULE,
      wide('sq(e) == sq(at s)').replace("hunk &&", "function sq(x) { gsub(/ /, \"\", x); return x }\nhunk &&", 1)),
    w("prefix a line that only begins with a listed text passes (KILL: rows 'LINE-w*', 'LINE-e*', 'LINE-m*')", RULE,
      wide('index(at s, e) == 1')),
    w("inner a line that holds a listed text passes (KILL: rows 'LINE-i*', 'LINE-w*', 'LINE-v8')", RULE,
      wide('index(e, at) == 1 && index(s, substr(e, length(at) + 1))')),
    w("nopath the path of the first file stays (KILL: rows 'LINE-t2', 'LINE-v12')", AT, 'if (first == "") first = substr($0, 7) ":"; at = first'),
    w("off the lines are never looked up (KILL: rows 'LINE-t*', 'LINE-v16')", LOOK, "0"),
    w("rest what follows a listed line is not read (KILL: row 'LINE-v14')", "{ lines++; next }", "{ lines++; listed = 1; next }"),
    w("silent the number of lines let through is not said (KILL: row 'LINE-v16')", "    if (lines) print", "    if (0) print"),
    w("blobgone the library file has no entry (KILL: rows 'BLOB-t', 'BLOB-list')", BLOB, ""),
    w("blobid the library file's entry has another blob id (KILL: rows 'BLOB-t', 'BLOB-list')", BLOB, BLOB.replace("d7265", "d7266")),
    w("blobpath the library file's entry has upstream's path (KILL: rows 'BLOB-t', 'BLOB-v3')", BLOB,
      BLOB.replace("vendor/swipl-devel/", "")),
    w("oldpin the pin is tools/SWIPL_VERSION's (KILL: rows 'UP-p1', 'UP-p7')", PIN, 'D0164_PIN="${D0164_LIST%/*}/SWIPL_VERSION"\n'),
    w("nofall a tree without vendor/swipl-devel/PIN has no pin (KILL: row 'UP-p9')", PIN, PIN.split("\n")[0] + "\n"),
    w("anypin a reviewed list counts under every pin (KILL: rows 'UP-p2', 'UP-p4', 'UP-p7')",
      """*$'\\n'"$pin $sum"$'\\n'*""", """*" $sum"$'\\n'*"""),
    w("anysum a list counts by the pin alone (KILL: rows 'UP-l3', 'UP-p4', 'UP-p5')",
      """*$'\\n'"$pin $sum"$'\\n'*""", """*$'\\n'"$pin "*"""),
    w("pending packages/http/websocket.pl is pending again (KILL: test_vendored_packages.jl, the listed and the pending files are disjoint)",
      "100644 blob 9900346ba5965f839aafcd26efcb0273d4dccef9\tpackages/http/http_server_health.pl\n",
      "100644 blob 9900346ba5965f839aafcd26efcb0273d4dccef9\tpackages/http/http_server_health.pl\n"
      "100644 blob 0a9186b2d92891b22d237209fb89b5bcb0473023\tpackages/http/websocket.pl\n", [V], P),
]
