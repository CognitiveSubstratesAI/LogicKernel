#!/usr/bin/env python3
"""lk_queue_tables.py -- the done table and the exclusion table of the port queue (D-1311 (1), D-1270 (1)).

PROPOSED module for workflows/lk_progress.py (see report.md, "diff plan"): pure functions, no git, no
Julia. `settle` splits the rows the queue lists into LEFT / DONE / EXCLUDED and reports the three numbers;
exclusion never hides work: every guard below fails closed.

Tables (read by lk_progress.py as blobs of the kernel's main, evidence/QUEUETABLES/):
  done.tsv      C file | C function | marker C name(s) | Julia place file:line | marker | status
                status DONE / DONE-PARTIAL count as done; STUB-LEFT (a NotPortedError refusal) does NOT.
  excluded.tsv  C file | C function | reason | detail | the DIVERGES site file:line, or the #if at the pin
Reasons added by D-1621: "declared difference" (detail cites D-1447 item 1, site is the Julia place that replaces
the C), "forced difference" (detail names the Julia type that owns what the C managed, site in Julia) and "not a
function" (detail starts `kind=<macro|type|label|data>:`, site is `src/<file>:<line> `<that line>`` at the pin;
the line is READ through `c_source` and must show the kind, so a function's name under this reason is refused).
Run the self-test as:  python3 -I evidence/QUEUETABLES/test_lk_queue_tables.py
"""
import re

DONE_STATUS = ("DONE", "DONE-PARTIAL")
LEFT_STATUS = ("STUB-LEFT",)
REASONS = ("by design", "debug-only", "not #defined at the pin", "dead at the pin (no caller)",
           "declared difference", "forced difference", "not a function", "other platform or build option")
KINDS = ("macro", "type", "label", "data")
# compiler keywords the queue's extractor took for names: no #define exists. A closed list, never a pattern.
COMPILER_KEYWORDS = ("__declspec",)


class TableError(Exception):
    """A table is malformed or contradicts the queue: the caller exits non-zero (never prints a number)."""


def rows_of(text, ncols):
    out = []
    for n, line in enumerate(text.splitlines(), 1):
        if not line.strip() or line.startswith("#"):
            continue
        cells = line.split("\t")
        if len(cells) < ncols:
            raise TableError(f"line {n}: {len(cells)} columns, need {ncols}")
        if cells[0] == "C file":          # the header row
            continue
        out.append(cells)
    return out


def is_function_in(lines, name):
    """True when `lines` hold an SWI-style definition of `name`: a return-type line, then `name(` at column 0."""
    for i in range(1, len(lines)):
        if re.match(rf"{re.escape(name)}\s*\(", lines[i]) and \
           re.match(r"(?:[A-Za-z_]\w*[ \t*]*)+$", lines[i - 1]):
            return True
    return False


def shows_kind(lines, lineno, name, kind):
    """True when line `lineno` (1-based) of `lines` shows `name` to be a `kind`, not a function."""
    text = lines[lineno - 1]
    n = re.escape(name)
    if kind == "macro":
        if name in COMPILER_KEYWORDS:
            return re.search(rf"\b{n}\s*\(", text) is not None
        m = re.match(rf"\s*#\s*define\s+{n}(?![\w])(\([^)]*\))?(.*)", text)
        if not m:
            return False
        body, i = m.group(2), lineno
        while body.rstrip().endswith("\\") and i < len(lines):
            body = body.rstrip()[:-1] + " " + lines[i]
            i += 1
        # a macro that only wraps a function of the same name is that function (SWI's LDFUNC pairs)
        return not re.search(rf"\b{n}\b|\b{n}__LD\b|\bLDFUNC\w*\(\s*{n}\b", body)
    if kind == "type":
        return re.search(rf"^\s*typedef\b.*\b{n}\s*;|^\s*}}\s*{n}\s*;|\b(struct|union|enum)\s+{n}\b\s*(\{{|$)",
                         text) is not None
    if kind == "label":
        return re.match(rf"\s*{n}\s*:(?!:)", text) is not None
    if kind == "data":
        return re.match(rf"\s*(?!return\b)(?:[A-Za-z_]\w*[ \t*]+)+{n}\s*(\[[^\]]*\])?\s*(=|;)", text) is not None
    return False


def check_not_a_function(key, detail, site, c_source):
    """Refuses a `not a function` row whose C line does not show its kind. `c_source(path)` -> the lines of
    the pin's file; without it the row cannot be checked, so it is refused."""
    m = re.match(r"kind=(\w+):", detail)
    if not m or m.group(1) not in KINDS:
        raise TableError(f"excluded.tsv: {key}: not a function needs `kind=` one of {KINDS}")
    kind = m.group(1)
    s = re.match(r"(src/\S+\.(?:c|h|ic)):(\d+) `(.+)`", site)
    if not s:
        raise TableError(f"excluded.tsv: {key}: not a function needs the C line: src/<file>:<line> `<text>`")
    if c_source is None:
        raise TableError(f"excluded.tsv: {key}: no C source to check the kind against")
    path, lineno, quoted = s.group(1), int(s.group(2)), s.group(3)
    lines = c_source(path)
    if not 0 < lineno <= len(lines) or lines[lineno - 1].split() != quoted.split():
        raise TableError(f"excluded.tsv: {key}: {path}:{lineno} does not read as quoted")
    name = key[1]
    if not shows_kind(lines, lineno, name, kind):
        raise TableError(f"excluded.tsv: {key}: {path}:{lineno} does not show a {kind}")
    for f in dict.fromkeys((key[0], path)):
        if is_function_in(c_source(f), name):
            raise TableError(f"excluded.tsv: {key}: {f} defines a function of that name")


def check_replaced(key, site, c_source):
    """A difference row names the C definition it replaces, `; replaces src/<file>:<line>`, and that line of
    the pin starts the definition of the row's function (D-1623 item 3)."""
    s = re.search(r"; replaces (src/\S+\.(?:c|h|ic)):(\d+)$", site)
    if not s:
        raise TableError(f"excluded.tsv: {key}: a difference names no `; replaces src/<file>:<line>` at the pin")
    if c_source is None:
        raise TableError(f"excluded.tsv: {key}: no C source to check the replaced line against")
    lines, lineno = c_source(s.group(1)), int(s.group(2))
    if not 0 < lineno <= len(lines) or not re.match(rf"{re.escape(key[1])}\s*\(", lines[lineno - 1]):
        raise TableError(f"excluded.tsv: {key}: {s.group(1)}:{lineno} does not define it")


def check_build_option(key, detail, site, c_source):
    """`other platform or build option` needs two proofs (D-1623 item 2): the pin's C line that guards the
    registration, quoted, and swipl's answer, the existence error our kernel gives too."""
    s = re.match(r"(src/\S+\.(?:c|h|ic)):(\d+) `(.+?)`", site)
    if not s or not re.match(r"#\s*if|if\s*\(", s.group(3)):
        raise TableError(f"excluded.tsv: {key}: a build option needs its guard: src/<file>:<line> `<the if line>`")
    if c_source is None:
        raise TableError(f"excluded.tsv: {key}: no C source to check the guard against")
    lines, lineno = c_source(s.group(1)), int(s.group(2))
    if not 0 < lineno <= len(lines) or lines[lineno - 1].split() != s.group(3).split():
        raise TableError(f"excluded.tsv: {key}: {s.group(1)}:{lineno} is not the guard quoted")
    if not re.search(rf"swipl [\d.]+ answers existence_error\(procedure,{re.escape(key[1])}/\d+\)", detail):
        raise TableError(f"excluded.tsv: {key}: a build option quotes no existence_error of swipl for it")


def parse_done(text):
    """{(cfile, cfunction): (status, place, marker)}; a repeated key is an error."""
    d = {}
    for c in rows_of(text, 6):
        key = (c[0], c[1])
        if key in d:
            raise TableError(f"done.tsv: {key} twice")
        if c[5] not in DONE_STATUS + LEFT_STATUS:
            raise TableError(f"done.tsv: {key}: status {c[5]!r}")
        if c[4].startswith("UNVERIFIED"):
            raise TableError(f"done.tsv: {key}: UNVERIFIED row (a row nobody could verify is not done)")
        d[key] = (c[5], c[3], c[4])
    if not d:
        raise TableError("done.tsv is empty")
    return d


def parse_excluded(text, c_source=None):
    """{(cfile, cfunction): (reason, site)}; every row needs a reason and a site (D-1311 (1c), (1d))."""
    d = {}
    for c in rows_of(text, 5):
        key = (c[0], c[1])
        if key in d:
            raise TableError(f"excluded.tsv: {key} twice")
        if c[2] not in REASONS:
            raise TableError(f"excluded.tsv: {key}: reason {c[2]!r} is none of {REASONS}")
        if not re.search(r"[\w.-]+\.(jl|c|h)[: ]\S*\d", c[4]):
            raise TableError(f"excluded.tsv: {key}: the site column names no file:line")
        if c[2] in ("declared difference", "forced difference") and not re.match(r"\S+\.jl:\d", c[4]):
            raise TableError(f"excluded.tsv: {key}: {c[2]} names no Julia file:line that replaces it")
        if c[2] == "declared difference" and "D-1447 item 1" not in c[3]:
            raise TableError(f"excluded.tsv: {key}: declared difference cites no D-1447 item 1")
        if c[2] == "forced difference" and not re.search(r"Julia type `?[A-Z]\w+", c[3]):
            raise TableError(f"excluded.tsv: {key}: forced difference names no Julia type")
        if c[2] in ("declared difference", "forced difference"):
            check_replaced(key, c[4], c_source)
        if c[2] == "other platform or build option":
            check_build_option(key, c[3], c[4], c_source)
        if c[2] == "not a function":
            check_not_a_function(key, c[3], c[4], c_source)
        d[key] = (c[2], c[4])
    if not d:
        raise TableError("excluded.tsv is empty")
    return d


def settle(queued, done, excluded, place_ok=lambda place: True):
    """queued: set of (cfile, cfunction) the queue lists (before any table). Returns the three numbers
    and the rows: {"left": [...], "done": [...], "excluded": [...], "n": {"left":, "done":, "excluded":}}.

    A done row counts only when `place_ok(place)` (lk_progress.py: the marker line is still there on
    main); one that fails goes back to LEFT. A key in a table that is not queued, or in both tables, is an
    error: a table never names work the queue does not list, never hides one row behind two reasons."""
    both = set(done) & set(excluded)
    if both:
        raise TableError(f"in done and excluded: {sorted(both)}")
    for name, t in (("done", done), ("excluded", excluded)):
        stale = sorted(k for k in t if k not in queued and (name == "excluded" or t[k][0] in DONE_STATUS))
        if stale:
            raise TableError(f"{name}.tsv names rows the queue does not list: {stale}")
    d_rows = sorted(k for k in queued if k in done and done[k][0] in DONE_STATUS and place_ok(done[k][1]))
    x_rows = sorted(k for k in queued if k in excluded)
    left = sorted(k for k in queued if k not in set(d_rows) and k not in set(x_rows))
    n = {"left": len(left), "done": len(d_rows), "excluded": len(x_rows)}
    if n["left"] + n["done"] + n["excluded"] != len(queued):
        raise TableError("left + done + excluded != queued")
    return {"left": left, "done": d_rows, "excluded": x_rows, "n": n}


def line(n):
    """The one line the queue prints (the three numbers; the excluded table follows it)."""
    return f"QUEUE LEFT {n['left']}, DONE {n['done']}, EXCLUDED ({n['excluded']}) with the table below"
