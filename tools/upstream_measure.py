#!/usr/bin/env python3
# ORIGINAL: no swipl-devel counterpart — the PROGRESS MEASURE of the project, in CI (.github/workflows/upstream.yml): how many
# swipl-devel test files (the unit files of tests/ at the pin, 191 at 18168e62, xsb excluded) pass unchanged on the kernel.
# It is the logic of the VM runs (RESULT_88b83b5e: make_snippet.py, run_kernel.sh, run_swipl.sh, compare.py, fails.py, and
# classify.py's error_term) in ONE file, so the VM and CI count the same way:
#   a file "passes" when the kernel's summary has total == swipl's total and every test passed (compare.py: k[1]>=s[1] and
#   k[0]==s[0] and k[1]==k[0]); "swipl passes every test" = swipl's summary has total>0 and passed==total.
#
#   plan    --upstream DIR --baseline FILE --shards N --plan-json FILE     the unit files, split into <= N shards (stdout: key=value
#                                                                          lines for $GITHUB_OUTPUT: matrix=, count=, files=)
#   run     --repo DIR --upstream DIR --out DIR --files "f:limit f:limit"  one shard: swipl per file, then the kernel per file
#                                                                          through ONE supervised Julia process (tools/upstream_worker.jl)
#   rows    --files FILE --swipl-dir D --kernel-dir D [--notes F] [--times F] --out FILE    rows from finished outputs (the baseline)
#   compare-runs --a ROWS --b ROWS [--baseline FILE] [--summary FILE]   two kernel runs of ONE SHA: files whose kernel pass/fail
#                                                                          differs are UNSTABLE and stay out of gained/lost
#   gather  --rows-dir DIR --plan-json FILE --baseline FILE --summary FILE --new-baseline FILE    the headline, the tables, the diff
#
# ROWS (TSV, one per file): file, sw_total, sw_passed, k_total, k_passed, note, k_s, sw_s ('-' = none). `note` is what the table
# shows as the first blocker and is built from STRUCTURE only (D-0164, the repository and its logs are public): the first
# non-passing test id with the error class of its reason (existence_error(procedure, PI), the error functor, wrong-output), or for
# a run without a summary the exception TYPE (and a NotPortedError's feature name), TIMEOUT-<n>s, no-tests. Raw outputs are
# artifacts only when the workflow is told to keep them.
# Seams for tools/test_upstream_measure.py: UPSTREAM_SWIPL (the swipl command), UPSTREAM_WORKER_CMD (the worker's command
# prefix, JSON list), --first-limit and --swipl-limit.
import argparse
import collections
import heapq
import json
import os
import re
import signal
import subprocess
import sys
import time

SUMMARY_RX = re.compile(
    r"LK-RESULT summary total=(\d+) passed=(\d+) failed=(\d+) timeout=(\d+) blocked=(\d+) fixme=(\d+) skipped=(\d+)"
)
TEST_RX = re.compile(  # classify.py's TEST_RE
    r"^TEST (?P<id>(?P<unit>[^:]+):(?P<name>.*?)#(?P<ord>\d+(?:\[\d+\])?)) "
    r"(?P<status>passed|failed|blocked|skipped|fixme) (?P<reason>.*)$"
)
FIELDS = ["file", "sw_total", "sw_passed", "k_total", "k_passed", "note", "k_s", "sw_s", "class"]
# src/CMakeLists.txt:365-377 SWIPL_TEST_DIRS holds these two beside the testdir/1 directories of tests/test.pl
CTEST_ONLY_DIRS = ("engines", "signals")
RUNNER = "tests/test.pl"
DEFAULT_LIMIT = 300  # the VM's per-file limit (RESULT_88b83b5e Method)
SLOW_LIMIT = 1200  # the VM's limit for the first send after a (re)start, and for the files that timed out before
MAX_SHARDS = 48  # the plan's ceiling (the organisation runs 60 jobs at once; the plan and the gather take two)
SWIPL_LIMIT = 180  # run_swipl.sh
DEFAULT_WEIGHT = 20.0  # planning seconds of a file the baseline does not know
SWIPL_WEIGHT = 2.0  # planning seconds of the swipl side of a file
RSS_CAP_KB = 12 * 1024 * 1024  # the hosted runner has 16 GB: a worker past 12 GB is killed, its file noted


# ---------------------------------------------------------------------------------------------- reading outputs
def flat(f):
    return f[len("tests/"):].replace("/", "__")


def read(path):
    try:
        with open(path, errors="replace") as fh:
            return fh.read()
    except FileNotFoundError:
        return None


def summ(text):
    """compare.py's summ: [total, passed, failed, timeout, blocked, fixme, skipped] or None."""
    m = SUMMARY_RX.search(text or "")
    return list(map(int, m.groups())) if m else None


# classify.py (swipl-devel test comparison), kept as is: split_args and error_term.
def split_args(text, start):
    """The arguments of a compound whose '(' ends just before `start`. Returns (args, closed)."""
    args, depth, i, last = [], 0, start, start
    while i < len(text):
        c = text[i]
        if c in "'\"":
            if c == "'" and i > 0 and text[i - 1] == "0" and (i < 2 or not text[i - 2].isalnum()):
                i += 2  # a character code such as 0'a
                continue
            j = i + 1
            while j < len(text) and text[j] != c:
                j += 2 if text[j] == "\\" else 1
            i = j + 1
            continue
        if c in "([{":
            depth += 1
        elif c in ")]}":
            if depth == 0:
                args.append(text[last:i])
                return args, True
            depth -= 1
        elif c == "," and depth == 0:
            args.append(text[last:i])
            last = i + 1
        i += 1
    args.append(text[last:])
    return args, False


def error_term(reason):
    """existence_error(procedure,PI) by PI, else the error functor, else wrong-output."""
    text = reason
    k = text.find("wrong_error(")
    if k >= 0:  # classify what was thrown, not what the test expected
        args, _ = split_args(text, k + len("wrong_error("))
        text = args[1] if len(args) > 1 else ""
        if not text:
            return "wrong-output (reason cut before the thrown term)"
    m = re.search(r"existence_error\(procedure,", text)
    if m:
        args, closed = split_args(text, m.end())
        cut = "" if closed or len(args) > 1 else " (cut)"
        return "existence_error(procedure," + args[0] + ")" + cut
    m = re.search(r"(?<![A-Za-z0-9_])error\(", text)
    if m:
        args, _ = split_args(text, m.end())
        f = re.match(r"\s*([a-z]\w*|'(?:[^'\\]|\\.)*')", args[0])
        return f.group(1) if f else "error(?)"
    return "wrong-output"


def result_note(text):
    """The first LK-RESULT line that is not `script ...`, reduced to its structure (never the free text)."""
    for line in (text or "").split("\n"):
        if not line.startswith("LK-RESULT ") or line.startswith("LK-RESULT script"):
            continue
        parts = line[len("LK-RESULT "):].split(" ", 1)
        kind, body = parts[0], (parts[1] if len(parts) > 1 else "")
        if kind in ("run-error", "load-error", "harness-error", "halt-called", "load-failed") and body:
            if body.startswith("error(") or kind == "load-error":
                return "%s %s" % (kind, error_term(body)[:150])
            head = re.match(r"([A-Za-z_][\w.]*?)(?:\{|\(|:|\s|$)", body)
            name = head.group(1).split(".")[-1] if head else "?"
            if not name[:1].isupper():  # a bare ErrorException message: no type to show, its first words instead
                name = body[:40]
            feat = ""
            if name == "NotPortedError":
                i = body.find("(", body.find("NotPortedError"))
                q = re.search(r'"((?:[^"\\]|\\.)*)"', body[i:]) if i >= 0 else None
                feat = ": " + q.group(1)[:100] if q else ""
            return "%s %s%s" % (kind, name, feat)
        return kind
    return "no output"


def first_blocker(k_text, k):
    """'<failed> failed, <skipped> skipped; first: <id> <status> <class>' (fails.py's reason, by structure)."""
    first = None
    for line in k_text.split("\n"):
        m = TEST_RX.match(line)
        if m and m["status"] != "passed":
            first = m
            break
    head = "%d failed, %d skipped; " % (k[2], k[6])
    if first is None:
        return head + "first: no failing test line (kernel ran fewer tests than swipl)"
    cls = error_term(first["reason"]) if first["status"] == "failed" else first["status"]
    return head + "first: %s %s %s" % (first["id"], first["status"], cls[:150])


# ---------------------------------------------------------------------------------------------- rows
def script_outcome(text, note):
    """The outcome of a file that has no plunit summary, as tests/test.pl run_test_script/1 judges it: the goal of the file's
    name succeeds, and nothing ends the run first. None when the file was not run."""
    if text is None or (not text and not note):
        return None
    bad = ("load-error", "load-failed", "run-error", "harness-error", "halt-called")
    lines = [l.split(" ", 2) for l in text.split("\n") if l.startswith("LK-RESULT ")]
    if note or any(l[1] in bad for l in lines):
        return 0
    return 1 if ["LK-RESULT", "script", "passed"] in lines else 0


# The files compared test by test (audit D-1858 (ii)). test_syntax_unicode.pl:521 compiles two tests only where library(unicode) is
# there; the reference is built without that package, the kernel has it.
MORE_HERE = ("tests/core_text/test_syntax_unicode.pl",)


def named_results(text):
    """`(unit:name#n, status)` per test: n counts the tests of that name in the unit. The shim's own number counts every test of the unit,
    so it moves for all tests behind a conditional one that only one side compiles. A forall instance keeps its `[k]`."""
    rows = []
    for m in map(TEST_RX.match, (text or "").split("\n")):
        if m:
            name, _, number = m["id"].rpartition("#")
            order, bracket, inst = number.partition("[")
            rows.append((name, int(order), bracket + inst, m["status"]))
    orders = collections.defaultdict(set)
    for name, order, _, _ in rows:
        orders[name].add(order)
    place = {(name, o): i for name, os_ in orders.items() for i, o in enumerate(sorted(os_), 1)}
    return [("%s#%d%s" % (name, place[name, order], inst), status) for name, order, inst, status in rows]


def by_test(sw_text, k_text):
    """`(n, more)`: how many of the reference's tests have the same result in the kernel, and the ids of the kernel's other tests when all
    of those passed (None: one did not, or the lines are not the summary's)."""
    got = [collections.Counter(named_results(t)) for t in (sw_text, k_text)]
    s, k = summ(sw_text), summ(k_text)
    more = sorted((got[1] - got[0]).elements())
    whole = s is not None and k is not None and s[0] == sum(got[0].values()) and k[0] == sum(got[1].values())
    return sum((got[0] & got[1]).values()), [i for i, _ in more] if whole and all(st == "passed" for _, st in more) else None


def make_row(f, sw_text, k_text, k_note="", sw_note="", k_s=None, sw_s=None):
    s, k = summ(sw_text), summ(k_text)
    cls = "plunit"
    if s is None:  # no plunit summary from swipl: the file passes or fails as a whole, on both sides
        sw = script_outcome(sw_text, sw_note)
        if sw is not None:
            cls = "runner" if f == RUNNER else "script"
            s = [1, sw]
            ko = script_outcome(k_text, k_note)
            k_pass = 1 if ko == 1 and k is None else 0
            why = k_note or (result_note(k_text) if not k_pass else "-")
            note = "-" if k_pass else "script: " + why
            if not sw:
                note = "swipl: " + (sw_note or result_note(sw_text)) + "; " + note
            return row(f, s, [1, k_pass], note, k_s, sw_s, cls)
    if f in MORE_HERE and s is not None and k is not None and not k_note and not sw_note:
        n, more = by_test(sw_text, k_text)
        same = n == s[0] and more is not None
        note = ("%d more here, passed: %s" % (len(more), ", ".join(more)) if more else "-") if same else (
            "%d of the reference's %d tests agree; " % (n, s[0]) + first_blocker(k_text, k))
        return row(f, s, [s[0], s[1] if same else min(n, s[0] - 1)], note, k_s, sw_s, cls)
    if k:
        passed = s is not None and k[1] >= s[1] and k[0] == s[0] and k[1] == k[0]  # compare.py's k_all
        note = "-" if passed else first_blocker(k_text, k)
    elif k_note:
        note = "no summary: " + k_note
    else:
        note = "no summary: " + result_note(k_text)
    if s is None:
        note = ("swipl: " + (sw_note or "no summary")) + "; " + note
    return row(f, s, k, note, k_s, sw_s, cls)


def row(f, s, k, note, k_s, sw_s, cls):
    num = lambda v: "-" if v is None else str(v)
    return {
        "file": f,
        "sw_total": num(s and s[0]),
        "sw_passed": num(s and s[1]),
        "k_total": num(k and k[0]),
        "k_passed": num(k and k[1]),
        "note": note.replace("\t", " ").replace("\n", " "),
        "k_s": "-" if k_s is None else "%.0f" % k_s,
        "sw_s": "-" if sw_s is None else "%.0f" % sw_s,
        "class": cls,
    }


def pair(r, a, b):
    return None if r[a] == "-" or r[b] == "-" else (int(r[a]), int(r[b]))


def sw_all(r):
    s = pair(r, "sw_total", "sw_passed")
    return bool(s and s[0] > 0 and s[1] == s[0])


def k_all(r):
    s, k = pair(r, "sw_total", "sw_passed"), pair(r, "k_total", "k_passed")
    return bool(k and s and k[1] >= s[1] and k[0] == s[0] and k[1] == k[0])


def totals(rows):
    """compare.py's three numbers: swipl-passing files, of those the kernel passes, tests swipl passes, the kernel passes of them."""
    out = collections.OrderedDict(files=len(rows), sw_all=0, both=0, sw_tests=0, k_tests=0)
    for r in rows:
        s, k = pair(r, "sw_total", "sw_passed"), pair(r, "k_total", "k_passed")
        out["sw_all"] += sw_all(r)
        out["both"] += sw_all(r) and k_all(r)
        out["sw_tests"] += s[1] if s else 0
        out["k_tests"] += min(k[1], s[1] if s else k[1]) if k else 0
    return out


def write_rows(path, rows, header=()):
    with open(path, "w") as fh:
        for h in header:
            fh.write("# %s\n" % h)
        fh.write("\t".join(FIELDS) + "\n")
        for r in rows:
            fh.write("\t".join(r[x] for x in FIELDS) + "\n")


def read_rows(path):
    rows, meta = [], []
    with open(path) as fh:
        for line in fh:
            line = line.rstrip("\n")
            if line.startswith("#"):
                meta.append(line[1:].strip())
            elif line and not line.startswith("file\t"):
                v = line.split("\t")
                v += ["-"] * (len(FIELDS) - len(v))
                rows.append(dict(zip(FIELDS, v)))
    return rows, meta


def read_tsv_map(path, keycol, valcol):
    out = {}
    if path and os.path.exists(path):
        for line in open(path):
            v = line.rstrip("\n").split("\t")
            if len(v) > max(keycol, valcol):
                out[v[keycol]] = v[valcol]
    return out


# ---------------------------------------------------------------------------------------------- plan
def script_files(upstream):
    """The files tests/test.pl runs as scripts (run_test_scripts/1: the *.pl files directly in a directory of testdir/1,
    plus CTEST_ONLY_DIRS), and tests/test.pl itself. A unit file among them is in unit_files() already."""
    runner = os.path.join(upstream, RUNNER)
    text = read(runner)
    dirs = re.findall(r"^testdir\('([^']+)'\)", text or "", re.M)
    if not dirs:
        sys.exit("plan: no testdir/1 clauses in %s" % runner)
    found = [RUNNER]
    for d in list(dirs) + list(CTEST_ONLY_DIRS):
        path = os.path.join(upstream, "tests", d)
        if os.path.isdir(path):
            found += ["tests/%s/%s" % (d, n) for n in os.listdir(path) if n.endswith(".pl") and os.path.isfile(os.path.join(path, n))]
    return sorted(set(found))


def unit_files(upstream):
    """The unit files: tests/**/*.pl that mention begin_tests, xsb excluded (the VM's unit_files.txt, 191 at the pin)."""
    root = os.path.join(upstream, "tests")
    found = []
    for d, dirs, names in os.walk(root, followlinks=False):
        for n in names:
            if n.endswith(".pl"):
                p = os.path.join(d, n)
                rel = os.path.relpath(p, upstream).replace(os.sep, "/")
                if rel.startswith("tests/xsb/"):
                    continue
                with open(p, "rb") as fh:
                    if b"begin_tests" in fh.read():
                        found.append(rel)
    return sorted(found)


def weights(files, baseline_rows):
    base = {r["file"]: r for r in baseline_rows}
    out = {}
    for f in files:
        b = base.get(f)
        slow = bool(b and "TIMEOUT" in b["note"])
        ks = float(b["k_s"]) if b and b["k_s"] != "-" else DEFAULT_WEIGHT
        out[f] = (SLOW_LIMIT if slow else DEFAULT_LIMIT, float(SLOW_LIMIT) if slow else ks + SWIPL_WEIGHT)
    return out


def split_shards(files, w, n):
    """Longest-processing-time first; inside a shard ascending, so a file that may time out comes last."""
    n = max(1, min(n, len(files)))
    heap = [(0.0, k) for k in range(n)]
    heapq.heapify(heap)
    shards = [[] for _ in range(n)]
    for f in sorted(files, key=lambda x: (-w[x][1], x)):
        load, k = heapq.heappop(heap)
        shards[k].append(f)
        heapq.heappush(heap, (load + w[f][1], k))
    return [sorted(s, key=lambda x: (w[x][1], x)) for s in shards if s]


def cmd_plan(a):
    units = unit_files(a.upstream)
    if not units:
        sys.exit("plan: no unit files under %s/tests" % a.upstream)
    files = sorted(set(units) | set(script_files(a.upstream)))
    brows = read_rows(a.baseline)[0] if os.path.exists(a.baseline) else []
    w = weights(files, brows)
    shards = split_shards(files, w, min(a.shards, MAX_SHARDS))
    plan = [
        {"shard": k + 1, "files": [{"file": f, "limit": w[f][0], "weight": w[f][1]} for f in s]}
        for k, s in enumerate(shards)
    ]
    with open(a.plan_json, "w") as fh:
        json.dump({"files": files, "shards": plan}, fh)
    matrix = {"include": [{"shard": p["shard"], "files": " ".join("%s:%d" % (x["file"], x["limit"]) for x in p["files"])} for p in plan]}
    for p in plan:
        sys.stderr.write(
            "shard %2d: %3d files, expected %5.0f s of test time\n" % (p["shard"], len(p["files"]), sum(x["weight"] for x in p["files"]))
        )
    print("matrix=" + json.dumps(matrix, separators=(",", ":")))
    print("count=%d" % len(plan))
    print("files=%d" % len(files))


# ---------------------------------------------------------------------------------------------- run (one shard)
def parse_entries(spec):
    out = []
    for tok in spec.split():
        f, _, lim = tok.rpartition(":")
        if not f.startswith("tests/") or not f.endswith(".pl") or "'" in f or not lim.isdigit():
            sys.exit("run: bad file entry %r (want tests/<path>.pl:<seconds>)" % tok)
        out.append((f, int(lim)))
    return out


def kill_group(p):
    try:
        os.killpg(p.pid, signal.SIGKILL)
    except ProcessLookupError:
        pass
    p.wait()


def run_swipl(entries, upstream, harness, outdir, limit, swipl):
    notes, secs = {}, {}
    os.makedirs(outdir, exist_ok=True)
    for f, _ in entries:
        path = os.path.join(upstream, f)
        goal = "load_files('%s',[silent(true)]),lk_swipl_tests:lk_run_test_file('%s')" % (harness, path)
        t0 = time.time()
        with open(os.path.join(outdir, flat(f) + ".out"), "w") as so, open(os.path.join(outdir, flat(f) + ".err"), "w") as se:
            p = subprocess.Popen(
                [swipl, "-f", "none", "-q", "-g", goal, "-t", "halt"],
                cwd=os.path.dirname(path), stdin=subprocess.DEVNULL, stdout=so, stderr=se, start_new_session=True,
            )
            try:
                p.wait(timeout=limit)
            except subprocess.TimeoutExpired:
                kill_group(p)
                notes[f] = "TIMEOUT-%ds" % limit
        secs[f] = time.time() - t0
    return notes, secs


def rss_kb(pid):
    try:
        with open("/proc/%d/statm" % pid) as fh:
            return int(fh.read().split()[1]) * (os.sysconf("SC_PAGE_SIZE") // 1024)
    except (OSError, ValueError, IndexError):
        return 0


def run_kernel(entries, upstream, harness, outdir, worker_cmd, first_limit, rss_cap_kb, poll=0.5, log=print):
    """ONE Julia process runs the files in order (the compile is paid once); a file past its limit, or a worker that has exited,
    is noted and the next file starts in a fresh process (the VM's daemon restart). Returns (notes, seconds)."""
    kdir = os.path.join(outdir, "kernel")
    os.makedirs(kdir, exist_ok=True)
    listfile = os.path.join(outdir, "kernel_list.tsv")
    with open(listfile, "w") as fh:
        for f, _ in entries:
            fh.write("%s\t%s\n" % (os.path.join(upstream, f), os.path.join(kdir, flat(f) + ".out")))
    notes, secs, n, i, procs = {}, {}, len(entries), 0, 0
    while i < n:
        prog = os.path.join(outdir, "progress_%d.log" % procs)
        procs += 1
        open(prog, "w").close()
        wlog = open(os.path.join(outdir, "worker_%d.log" % (procs - 1)), "w")
        p = subprocess.Popen(
            worker_cmd + [prog, harness, listfile, str(i)], stdin=subprocess.DEVNULL, stdout=wlog, stderr=subprocess.STDOUT,
            start_new_session=True,
        )
        pos, cur, t0, last_end, why = 0, None, 0.0, i - 1, None

        def drain():
            nonlocal pos, cur, t0, last_end
            with open(prog) as fh:
                fh.seek(pos)
                data = fh.read()
            while "\n" in data:
                line, data = data.split("\n", 1)
                pos += len(line) + 1
                v = line.split("\t")
                if v[0] == "B":
                    cur, t0 = int(v[1]), time.time()
                elif v[0] == "E":
                    secs[entries[int(v[1])][0]] = float(v[2])
                    last_end, cur = int(v[1]), None
                    log("kernel %d/%d done: %s (%.0f s)" % (int(v[1]) + 1, n, entries[int(v[1])][0], float(v[2])))

        while True:
            rc = p.poll()
            drain()
            if rc is not None:
                break
            if cur is not None:
                lim = max(entries[cur][1], first_limit if cur == i else 0)
                if time.time() - t0 > lim:
                    kill_group(p)
                    why = "TIMEOUT-%ds" % lim
                    break
                if rss_cap_kb and rss_kb(p.pid) > rss_cap_kb:
                    kill_group(p)
                    why = "MEMORY-CAP"
                    break
            time.sleep(poll)
        drain()
        wlog.close()
        if why is None and cur is None:
            if last_end == n - 1:
                break
            sys.exit("run: the worker (exit %s) stopped after file %d of %d without starting the next" % (rc, last_end + 1, n))
        if why is None:
            why = "WORKER-GONE"
        notes[entries[cur][0]] = why
        secs[entries[cur][0]] = time.time() - t0
        log("kernel %d/%d noted: %s %s" % (cur + 1, n, entries[cur][0], why))
        i = cur + 1
    return notes, secs


def cmd_run(a):
    upstream, out = os.path.abspath(a.upstream), os.path.abspath(a.out)
    harness = os.path.join(os.path.abspath(a.repo), "tools", "swipl_tests_shim_harness.pl")
    entries = parse_entries(a.files)
    os.makedirs(out, exist_ok=True)
    swipl = os.environ.get("UPSTREAM_SWIPL", "swipl")
    worker = json.loads(os.environ["UPSTREAM_WORKER_CMD"]) if os.environ.get("UPSTREAM_WORKER_CMD") else [
        "julia", "--project=" + os.path.abspath(a.repo), os.path.join(os.path.abspath(a.repo), "tools", "upstream_worker.jl")
    ]
    sw_notes, sw_secs = run_swipl(entries, upstream, harness, os.path.join(out, "swipl"), a.swipl_limit, swipl)
    print("swipl side done: %d files" % len(entries), flush=True)
    k_notes, k_secs = run_kernel(entries, upstream, harness, out, worker, a.first_limit, a.rss_cap_kb)
    rows = []
    for f, _ in entries:
        rows.append(
            make_row(
                f,
                read(os.path.join(out, "swipl", flat(f) + ".out")) or "",
                read(os.path.join(out, "kernel", flat(f) + ".out")) or "",
                k_notes.get(f, ""), sw_notes.get(f, ""), k_secs.get(f), sw_secs.get(f),
            )
        )
    write_rows(os.path.join(out, "rows.tsv"), rows)
    t = totals(rows)
    print("shard %s: %d files; swipl passes every test in %d; kernel passes every test too in %d" % (a.shard, t["files"], t["sw_all"], t["both"]))


# ---------------------------------------------------------------------------------------------- rows (from finished outputs)
def cmd_rows(a):
    files = [l.strip() for l in open(a.files) if l.strip()]
    notes = read_tsv_map(a.notes, 1, 2)
    times = read_tsv_map(a.times, 1, 3)
    rows = []
    for f in files:
        k_text = read(os.path.join(a.kernel_dir, flat(f) + ".out")) or ""
        rows.append(
            make_row(
                f, read(os.path.join(a.swipl_dir, flat(f) + ".out")) or "", k_text, notes.get(f, "") if not summ(k_text) else "",
                "", float(times[f]) if f in times else None, None,
            )
        )
    write_rows(a.out, rows, a.header)
    print(json.dumps(totals(rows)))


# ---------------------------------------------------------------------------------------------- gather
def delta(new, base):
    """Per-file changes against the baseline: (now passing, no longer passing, count changes, new files, dropped files)."""
    b = {r["file"]: r for r in base}
    n = {r["file"]: r for r in new}
    gained = [f for f in n if f in b and k_all(n[f]) and sw_all(n[f]) and not (k_all(b[f]) and sw_all(b[f]))]
    lost = [f for f in n if f in b and (k_all(b[f]) and sw_all(b[f])) and not (k_all(n[f]) and sw_all(n[f]))]
    changed = [f for f in n if f in b and (n[f]["k_passed"], n[f]["k_total"]) != (b[f]["k_passed"], b[f]["k_total"])]
    return gained, lost, changed, [f for f in n if f not in b], [f for f in b if f not in n]


RAW_HEADER = "| file | swipl passed/total | kernel passed/total |"


def raw_line(r):
    return "| %s | %s/%s | %s/%s |" % (r["file"], r["sw_passed"], r["sw_total"], r["k_passed"], r["k_total"])


def cmd_gather(a):
    plan = json.load(open(a.plan_json))
    rows = []
    for d, _, names in os.walk(a.rows_dir):
        if "rows.tsv" in names:
            rows += read_rows(os.path.join(d, "rows.tsv"))[0]
    rows.sort(key=lambda r: r["file"])
    have = {r["file"] for r in rows}
    missing = [f for f in plan["files"] if f not in have]
    by_class = collections.OrderedDict((c, totals([r for r in rows if r["class"] == c])) for c in ("plunit", "script", "runner"))
    base, bmeta = read_rows(a.baseline) if os.path.exists(a.baseline) else ([], [])
    t, bt = totals(rows), totals(base)
    head = "files where swipl passes every test: %d; kernel passes every test too: %d" % (t["sw_all"], t["both"])
    md = ["## Upstream swipl-devel test files on the kernel", "", "`" + head + "`", ""]
    md += [a.meta, ""] if a.meta else []
    md += ["| class of file | run | swipl passes | kernel passes too |", "|---|---|---|---|"]
    md += ["| %s | %d | %d | %d |" % (c, v["files"], v["sw_all"], v["both"]) for c, v in by_class.items()]
    md.append("")
    md += ["| | baseline | this run |", "|---|---|---|"]
    for label, key in (
        ("files run", "files"), ("files where swipl passes every test", "sw_all"),
        ("of those the kernel passes every test too", "both"), ("tests swipl passes (all files)", "sw_tests"),
        ("kernel passes of them", "k_tests"),
    ):
        md.append("| %s | %s | %s |" % (label, bt[key] if base else "-", t[key]))
    if bmeta:
        md += ["", "Baseline: " + "; ".join(bmeta)]
    if missing:
        md += ["", "**INCOMPLETE: %d of %d files have no row (a shard failed or was cancelled):** %s" % (len(missing), len(plan["files"]), ", ".join(missing[:40]))]
    if base:
        gained, lost, changed, newf, dropped = delta(rows, base)
        md += ["", "### Against the baseline", "",
               "files now passing: %d%s" % (len(gained), "" if not gained else " — " + ", ".join(g[6:] for g in gained)),
               "files no longer passing: %d%s" % (len(lost), "" if not lost else " — " + ", ".join(g[6:] for g in lost)), ""]
        if changed:
            b = {r["file"]: r for r in base}
            n = {r["file"]: r for r in rows}
            md += ["| file | baseline kernel | this run |", "|---|---|---|"]
            md += ["| %s | %s/%s | %s/%s |" % (f[6:], b[f]["k_passed"], b[f]["k_total"], n[f]["k_passed"], n[f]["k_total"]) for f in changed]
            md.append("")
        if newf or dropped:
            md.append("files not in the baseline: %d; baseline files not run: %d" % (len(newf), len(dropped)))
    fails = [r for r in rows if sw_all(r) and not k_all(r)]
    md += ["", "### Files where swipl passes every test and the kernel does not: %d" % len(fails), "",
           "| file | swipl | kernel | first blocker |", "|---|---|---|---|"]
    for r in fails:
        md.append("| %s | %s/%s | %s/%s | %s |" % (r["file"][6:], r["sw_passed"], r["sw_total"], r["k_passed"], r["k_total"], r["note"].replace("|", "&#124;")))
    nosw = [r for r in rows if not sw_all(r)]
    if nosw:
        md += ["", "Files where swipl itself does not pass every test (not counted above): %d" % len(nosw)]
    md += ["", "<details><summary>raw per-file list (%d files)</summary>" % len(rows), "", RAW_HEADER, "|---|---|---|"]
    md += [raw_line(r) for r in rows]
    md += ["", "</details>"]
    text = "\n".join(md) + "\n"
    open(a.summary, "a").write(text)
    write_rows(a.new_baseline, rows, [a.meta] if a.meta else [])
    print(head)
    if missing or not rows:
        print("INCOMPLETE: %d files without a row" % len(missing))
        sys.exit(1)
    if not t["sw_all"]:  # the oracle side is empty: a measure that compares against nothing is red (D-1194 (3)(a))
        print("ORACLE-EMPTY: swipl passes every test in 0 of %d files, so the kernel side is compared with nothing; raw list:" % len(rows))
        print(RAW_HEADER)
        for r in rows:
            print(raw_line(r))
        sys.exit(1)


# ---------------------------------------------------------------------------------------------- compare-runs
def rows_of(path):
    """Rows of one run: a rows.tsv file, or a directory of shard outputs (rows.tsv anywhere below it), as gather reads them."""
    if os.path.isdir(path):
        out = []
        for d, _, names in os.walk(path):
            if "rows.tsv" in names:
                out += read_rows(os.path.join(d, "rows.tsv"))[0]
        return sorted(out, key=lambda r: r["file"])
    return read_rows(path)[0]


def unstable_files(rows_a, rows_b):
    """(unstable, count_drift, only_a, only_b): files whose kernel verdict (k_all) differs between two runs of ONE SHA;
    files with the same verdict but other kernel counts; files present in one run only."""
    a = {r["file"]: r for r in rows_a}
    b = {r["file"]: r for r in rows_b}
    both = sorted(f for f in a if f in b)
    unstable = [f for f in both if k_all(a[f]) != k_all(b[f])]
    drift = [f for f in both if k_all(a[f]) == k_all(b[f]) and (a[f]["k_passed"], a[f]["k_total"]) != (b[f]["k_passed"], b[f]["k_total"])]
    return unstable, drift, sorted(f for f in a if f not in b), sorted(f for f in b if f not in a)


def cmd_compare_runs(a):
    ra, rb = rows_of(a.a), rows_of(a.b)
    if not ra or not rb:  # both sides must be non-empty: a comparison with nothing says nothing
        print("EMPTY: run a has %d rows, run b has %d rows" % (len(ra), len(rb)))
        sys.exit(1)
    unstable, drift, only_a, only_b = unstable_files(ra, rb)
    bad = set(unstable)
    name = lambda f: f[6:] if f.startswith("tests/") else f
    ka = {r["file"]: r for r in ra}
    kb = {r["file"]: r for r in rb}
    md = ["", "### Two kernel runs of one SHA", "",
          "files compared: %d; UNSTABLE (kernel pass/fail differs between the runs): %d" % (len(ka.keys() & kb.keys()), len(unstable))]
    if unstable:
        md += ["", "| file | run a kernel | run b kernel |", "|---|---|---|"]
        md += ["| %s | %s/%s | %s/%s |" % (name(f), ka[f]["k_passed"], ka[f]["k_total"], kb[f]["k_passed"], kb[f]["k_total"]) for f in unstable]
    md += ["", "same verdict, other kernel counts: %d%s" % (len(drift), "" if not drift else " — " + ", ".join(name(f) for f in drift))]
    if only_a or only_b:
        md += ["", "**UNCOMPARED: %d files only in run a, %d only in run b**" % (len(only_a), len(only_b))]
    if a.baseline:
        base = read_rows(a.baseline)[0]
        stable_b = [r for r in rb if r["file"] not in bad]  # UNSTABLE files stay out of the gained/lost counts
        gained, lost, _, _, _ = delta(stable_b, base)
        md += ["", "against the baseline, UNSTABLE files left out: now passing %d%s; no longer passing %d%s" % (
            len(gained), "" if not gained else " — " + ", ".join(name(g) for g in gained),
            len(lost), "" if not lost else " — " + ", ".join(name(g) for g in lost))]
    text = "\n".join(md) + "\n"
    if a.summary:
        open(a.summary, "a").write(text)
    print("UNSTABLE: %d%s" % (len(unstable), "" if not unstable else " — " + ", ".join(unstable)))
    print("count drift (same verdict): %d" % len(drift))
    if only_a or only_b:
        print("UNCOMPARED: %d only in a, %d only in b" % (len(only_a), len(only_b)))
        sys.exit(1)


def main(argv):
    ap = argparse.ArgumentParser(description="the upstream test-file measure (the file header says how)")
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("plan")
    p.add_argument("--upstream", required=True)
    p.add_argument("--baseline", required=True)
    p.add_argument("--shards", type=int, default=8)
    p.add_argument("--plan-json", required=True)
    p.set_defaults(fn=cmd_plan)
    p = sub.add_parser("run")
    p.add_argument("--repo", required=True)
    p.add_argument("--upstream", required=True)
    p.add_argument("--out", required=True)
    p.add_argument("--files", required=True)
    p.add_argument("--shard", default="?")
    p.add_argument("--first-limit", type=int, default=SLOW_LIMIT)
    p.add_argument("--swipl-limit", type=int, default=SWIPL_LIMIT)
    p.add_argument("--rss-cap-kb", type=int, default=RSS_CAP_KB)
    p.set_defaults(fn=cmd_run)
    p = sub.add_parser("rows")
    p.add_argument("--files", required=True)
    p.add_argument("--swipl-dir", required=True)
    p.add_argument("--kernel-dir", required=True)
    p.add_argument("--notes")
    p.add_argument("--times")
    p.add_argument("--header", action="append", default=[])
    p.add_argument("--out", required=True)
    p.set_defaults(fn=cmd_rows)
    p = sub.add_parser("gather")
    p.add_argument("--rows-dir", required=True)
    p.add_argument("--plan-json", required=True)
    p.add_argument("--baseline", required=True)
    p.add_argument("--summary", required=True)
    p.add_argument("--new-baseline", required=True)
    p.add_argument("--meta", default="")
    p.set_defaults(fn=cmd_gather)
    p = sub.add_parser("compare-runs")
    p.add_argument("--a", required=True)
    p.add_argument("--b", required=True)
    p.add_argument("--baseline", default="")
    p.add_argument("--summary", default="")
    p.set_defaults(fn=cmd_compare_runs)
    a = ap.parse_args(argv)
    a.fn(a)


if __name__ == "__main__":
    main(sys.argv[1:])
