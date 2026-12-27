#!/usr/bin/env python3
# not run in CI: missing tool: the git history of swipl-devel in ~/dev-zone (a CI checkout has the pinned commit alone)
"""Self-test and mutation proof of lk_queue_tables.py; run:  python3 -I evidence/QUEUETABLES/test_lk_queue_tables.py
Reads the files beside it (the real tables, read-only) and, for the `not a function` rows, the C of the pin
(`git show` in ~/dev-zone/swipl-devel). No Julia."""
import subprocess
import sys
from pathlib import Path

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
SRC = (HERE / "lk_queue_tables.py").read_text()


def load(src):
    ns = {"__name__": "lk_queue_tables_under_test"}
    exec(compile(src, "lk_queue_tables", "exec"), ns)
    return ns


PIN = "18168e629eab"
_CACHE = {}


def pin_source(path):
    if path not in _CACHE:
        p = subprocess.run(["git", "-C", str(Path.home() / "dev-zone" / "swipl-devel"), "show", f"{PIN}:{path}"],
                           capture_output=True, text=True, errors="replace")
        if p.returncode != 0:
            sys.exit(f"test_lk_queue_tables: no {path} at {PIN}: {p.stderr}")
        _CACHE[path] = p.stdout.split("\n")
    return _CACHE[path]


FIXTURE = {
    "src/a.c": [
        "#define MAC(x) \\",                          # 1
        "\tint x(void)",                               # 2
        "#define wrap(m) LDFUNC(wrap, m)",              # 3
        "static inline void",                           # 4
        "wrap(DECL_LD const mark *m)",                  # 5
        "{ }",                                          # 6
        "#define shadow(s) other(s)",                   # 7
        "static int",                                   # 8
        "shadow(int s)",                                # 9
        "{ return s; }",                                # 10
        "int",                                          # 11
        "realfn(void)",                                 # 12
        "{ realfn2();",                                 # 13
        "  return realfn;",                             # 14
        "typedef struct t_s t_t;",                      # 15
        "out:",                                         # 16
        "static const int tab[] =",                     # 17
        "__declspec(dllexport) void",                   # 18
        "  if ( WEAK(x) )",                             # 19
    ],
}


def refused_rows():
    """(name, kind, line, text of the error) -- each a row that must be refused."""
    return [
        ("wrap", "macro", 3, "does not show a macro"),      # a function behind an LDFUNC pair
        ("shadow", "macro", 7, "defines a function"),       # a function with a macro of its name
        ("realfn", "macro", 12, "does not show a macro"),
        ("realfn", "type", 12, "does not show a type"),
        ("realfn", "label", 12, "does not show a label"),
        ("realfn", "data", 14, "does not show a data"),
        ("realfn2", "data", 13, "does not show a data"),
        ("realfn", "function", 12, "needs `kind=`"),
    ]


def nf_row(name, kind, line, quoted=None):
    q = FIXTURE["src/a.c"][line - 1].strip() if quoted is None else quoted
    return "C file\tf\tr\td\ts\nsrc/a.c\t%s\tnot a function\tkind=%s: d\tsrc/a.c:%d `%s`\n" % (name, kind, line, q)


def checks(m):
    """Every check returns an error text; [] = the module holds. Verdict level: the checks look at what the
    queue would PRINT (the three numbers and the rows), never at an internal helper."""
    errs = []
    done = m["parse_done"](
        "C file\tC function\tm\tplace\tmarker\tstatus\n"
        "a.c\tf1\tf1\ta.jl:1\t# PORT: a.c f1\tDONE\n"
        "a.c\tf2\tf2\ta.jl:2\t# PORT: a.c f2\tSTUB-LEFT\n"
        "a.c\tf3\tf3\ta.jl:3\t# PORT: a.c f3\tDONE-PARTIAL\n")
    exc = m["parse_excluded"](
        "C file\tC function\treason\tdetail\tsite\n"
        "a.c\tg1\tby design\td\tsrc/a.jl:10\n"
        "a.c\tg2\tdebug-only\td\ta.c:5 `#if O_DEBUG`\n")
    queued = {("a.c", n) for n in ("f1", "f2", "f3", "g1", "g2", "h1", "h2")}
    r = m["settle"](queued, done, exc)
    if r["n"] != {"left": 3, "done": 2, "excluded": 2}:
        errs.append("three numbers wrong: %r" % (r["n"],))
    if ("a.c", "f2") not in r["left"]:
        errs.append("a refusal stub (STUB-LEFT) was counted done: it must stay LEFT")
    if ("a.c", "h1") not in r["left"] or ("a.c", "h2") not in r["left"]:
        errs.append("untouched rows are not LEFT")
    if m["line"](r["n"]) != "QUEUE LEFT 3, DONE 2, EXCLUDED (2) with the table below":
        errs.append("the printed line is not the three numbers")
    # a done row whose marker is gone from main goes back to LEFT
    r2 = m["settle"](queued, done, exc, place_ok=lambda p: p != "a.jl:1")
    if ("a.c", "f1") not in r2["left"] or r2["n"]["done"] != 1:
        errs.append("a done row whose marker is gone did not go back to LEFT")
    # exclusion must not hide a row: the rows of the three groups are the queue, nothing else
    if set(r["left"]) | set(r["done"]) | set(r["excluded"]) != queued:
        errs.append("left+done+excluded is not the queue")
    # guards that must refuse (a guard that cannot fail is useless)
    def refuses(fn, what, text=""):
        try:
            fn()
        except m["TableError"] as e:
            if text not in str(e):
                errs.append("wrong error for %s: %s" % (what, e))
            return
        errs.append("no error for: " + what)
    refuses(lambda: m["settle"](queued, done, {**exc, ("a.c", "f1"): ("by design", "x.jl:1")}), "a row in both tables", "in done and excluded")
    refuses(lambda: m["settle"](queued, done, {**exc, ("a.c", "zz"): ("by design", "x.jl:1")}), "an excluded row the queue does not list", "does not list")
    refuses(lambda: m["settle"](queued, {**done, ("a.c", "zz"): ("DONE", "a.jl:9", "m")}, exc), "a done row the queue does not list", "does not list")
    refuses(lambda: m["parse_excluded"]("C file\tf\tr\td\ts\na.c\tg\tby design\td\tno site here\n"), "an excluded row with no DIVERGES/#if site (D-1311 (1d))")
    refuses(lambda: m["parse_excluded"]("C file\tf\tr\td\ts\na.c\tg\tbecause\td\tx.jl:3\n"), "an excluded row with a free-text reason")
    refuses(lambda: m["parse_done"]("C file\tf\tm\tp\tmk\ts\na.c\tg\tg\tp:1\tUNVERIFIED: x\tDONE\n"), "an UNVERIFIED done row")
    refuses(lambda: m["parse_done"]("# only a comment\n"), "an empty done table")
    refuses(lambda: m["parse_excluded"]("# only a comment\n"), "an empty exclusion table")
    src = FIXTURE.__getitem__
    for row in (("MAC", "macro", 1), ("t_t", "type", 15), ("out", "label", 16), ("tab", "data", 17),
                ("__declspec", "macro", 18)):
        try:
            m["parse_excluded"](nf_row(*row), src)
        except m["TableError"] as e:
            errs.append("a true not-a-function row refused: %s" % e)
    for name, kind, ln, text in refused_rows():
        refuses(lambda: m["parse_excluded"](nf_row(name, kind, ln), src), "%s as %s" % (name, kind), text)
    refuses(lambda: m["parse_excluded"](nf_row("MAC", "macro", 1, "#define MAC"), src), "a misquoted line", "as quoted")
    refuses(lambda: m["parse_excluded"](nf_row("MAC", "macro", 1)), "not a function with no C source", "no C source")
    refuses(lambda: m["parse_excluded"]("C file\tf\tr\td\ts\na.c\tg\tdeclared difference\tD-1447 item 1\ta.c:3\n"), "a declared difference with no Julia place", "no Julia file")
    refuses(lambda: m["parse_excluded"]("C file\tf\tr\td\ts\na.c\tg\tdeclared difference\td\ta.jl:3\n"), "a declared difference with no ruling", "cites no D-1447")
    refuses(lambda: m["parse_excluded"]("C file\tf\tr\td\ts\na.c\tg\tforced difference\td\ta.jl:3\n"), "a forced difference with no type", "names no Julia type")
    hd = "C file\tf\tr\td\ts\n"
    dd = hd + "src/a.c\t%s\tdeclared difference\tD-1447 item 1\ta.jl:3%s\n"
    fd = hd + "src/a.c\t%s\tforced difference\tthe Julia type BigInt\ta.jl:3%s\n"
    bo = hd + "src/a.c\topt\tother platform or build option\t%s\t%s\n"
    ans, guard = "swipl 10.1.20 answers existence_error(procedure,opt/1)", "src/a.c:19 `if ( WEAK(x) )`"
    for good in (dd % ("realfn", "; replaces src/a.c:12"), fd % ("realfn", "; replaces src/a.c:12"), bo % (ans, guard)):
        try:
            m["parse_excluded"](good, src)
        except m["TableError"] as e:
            errs.append("a true row refused: %s" % e)
    refuses(lambda: m["parse_excluded"](dd % ("realfn", ""), src), "a declared difference with no C line", "names no `; replaces")
    refuses(lambda: m["parse_excluded"](fd % ("realfn", ""), src), "a forced difference with no C line", "names no `; replaces")
    refuses(lambda: m["parse_excluded"](dd % ("realfn", "; replaces src/a.c:9"), src), "a difference with another function's line", "does not define it")
    refuses(lambda: m["parse_excluded"](dd % ("realfn", "; replaces src/a.c:12")), "a difference with no C source", "no C source")
    refuses(lambda: m["parse_excluded"](bo % (ans, "src/a.c:12 `realfn(void)`"), src), "a build option whose line is no guard", "needs its guard")
    refuses(lambda: m["parse_excluded"](bo % (ans, "src/a.c:18 `if ( WEAK(x) )`"), src), "a build option with a misquoted guard", "is not the guard quoted")
    refuses(lambda: m["parse_excluded"](bo % (ans.replace("opt/", "other/"), guard), src), "a build option with another predicate's answer", "quotes no existence_error")
    refuses(lambda: m["parse_excluded"](bo % (ans, guard)), "a build option with no C source", "no C source")
    return errs


MUTANTS = [
    # exclusion hides work: a stub counted as done
    ('DONE_STATUS = ("DONE", "DONE-PARTIAL")', 'DONE_STATUS = ("DONE", "DONE-PARTIAL", "STUB-LEFT")'),
    # excluded rows silently dropped from the numbers / left computed without them being reported
    ('"excluded": len(x_rows)}', '"excluded": 0}'),
    # excluded rows vanish from the queue (left loses the rows that are in neither table)
    ('left = sorted(k for k in queued if k not in set(d_rows) and k not in set(x_rows))', 'left = sorted(k for k in queued if k not in done and k not in excluded)'),
    # the stale-row guard cannot fail
    ('if k not in queued and (name == "excluded" or t[k][0] in DONE_STATUS)', 'if False'),
    # the both-tables guard cannot fail
    ('if both:', 'if False:'),
    # the site guard cannot fail
    ('if not re.search(r"[\\w.-]+\\.(jl|c|h)[: ]\\S*\\d", c[4]):', 'if False:'),
    # a done row with a vanished marker still counts
    ('and place_ok(done[k][1]))', ')'),
    # the sum guard cannot fail / the line prints two numbers
    ('f"QUEUE LEFT {n[\'left\']}, DONE {n[\'done\']}, EXCLUDED ({n[\'excluded\']}) with the table below"', 'f"QUEUE LEFT {n[\'left\']}, DONE {n[\'done\']}"'),
    # not a function: the kind is not checked against the C line (a real function name goes through)
    ('if not shows_kind(lines, lineno, name, kind):', 'if False:'),
    # the LDFUNC pair passes as a macro
    ('return not re.search(rf"\\b{n}\\b|', 'return True or re.search(rf"\\b{n}\\b|'),
    # a function that also has a macro of its name passes
    ('if is_function_in(c_source(f), name):', 'if False:'),
    # the quoted line is not compared
    ('or lines[lineno - 1].split() != quoted.split():', ':'),
    # no C source, no refusal
    ('if c_source is None:\n        raise TableError(f"excluded.tsv: {key}: no C source to check the kind against")', 'if c_source is None:\n        return'),
    ('if c[2] == "declared difference" and "D-1447 item 1" not in c[3]:', 'if False:'),
    ('if c[2] == "forced difference" and not re.search(', 'if False and re.search('),
    ('if c[2] in ("declared difference", "forced difference") and not re.match(', 'if False and not re.match('),
    # the C line of a difference: not asked for, not compared
    ('            check_replaced(key, c[4], c_source)', '            pass'),
    ('or not re.match(rf"{re.escape(key[1])}\\s*\\(", lines[lineno - 1]):', 'or False:'),
    # a build option: the guard's form, the quoted guard, swipl's answer
    ('if not s or not re.match(r"#\\s*if|if\\s*\\(", s.group(3)):', 'if not s:'),
    ('or lines[lineno - 1].split() != s.group(3).split():', 'or False:'),
    ('if not re.search(rf"swipl [', 'if False and re.search(rf"swipl ['),
]


def main():
    base = checks(load(SRC))
    if base:
        print("BASELINE FAILS:", base); return 1
    # the real tables parse and settle against themselves (queue = every row of both tables plus 3 invented left rows)
    m = load(SRC)
    done = m["parse_done"]((HERE / "done.tsv").read_text())
    exc = m["parse_excluded"]((HERE / "excluded.tsv").read_text(), pin_source)
    # the pin itself: real function names given `not a function` are refused
    for path, name, ln in (("src/pl-wam.c", "__do_undo", 1601), ("src/pl-proc.c", "freeClauseRef", 1239)):
        row = "%s\t%s\tnot a function\tkind=macro: d\t%s:%d `%s`\n" % (path, name, path, ln, pin_source(path)[ln - 1].strip())
        try:
            m["parse_excluded"](row, pin_source)
        except m["TableError"]:
            continue
        print("REAL FUNCTION ACCEPTED:", name)
        return 1
    print("real functions at the pin refused: 2 of 2")
    q = set(done) | set(exc) | {("x.c", "a"), ("x.c", "b"), ("x.c", "c")}
    r = m["settle"](q, done, exc)
    stubs = sum(1 for v in done.values() if v[0] == "STUB-LEFT")
    print("real tables:", r["n"], "stubs kept LEFT:", stubs)
    assert r["n"]["done"] == len(done) - stubs and r["n"]["excluded"] == len(exc) and r["n"]["left"] == stubs + 3
    bad = 0
    for old, new in MUTANTS:
        assert SRC.count(old) == 1, ("mutant site not unique", old)
        mm = load(SRC.replace(old, new))
        try:
            caught = checks(mm)
        except mm["TableError"] as e:      # a guard that fires inside the settle is a verdict too
            caught = ["guard fired: %s" % e]
        print(("CAUGHT   " if caught else "SURVIVED ") + new[:70].replace("\n", " "))
        bad += not caught
    print("mutants survived:", bad)
    return 1 if bad else 0


sys.exit(main())
