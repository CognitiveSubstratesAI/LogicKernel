#!/usr/bin/env python3
# tools/mutate_drive.py — the mutation driver, the same for every chunk (Tooling 1, 2026-10-11).
# Started by tools/mutate.sh, never by hand; a chunk keeps only its mutant list.
#
#   mutate_drive.py TREE MUTANTS.py TARGET… [-- ID…]    run the mutants (under `tools/warm.sh locked`)
#   mutate_drive.py --sync ROOT WORKTREE                copy ROOT's uncommitted work over WORKTREE
#   mutate_drive.py --workload on|off TREE              the precompile workload's preference in TREE (below)
#
# THE RUN. TREE is where mutants are applied and judged: the mutant worktree (tools/mutate.sh run)
# or the main tree (run-in-tree). MUTANTS.py defines MUTANTS, a list of dicts:
#     id      "A3 what it breaks" — the first word is the name used on the command line and in logs
#     file    the file to mutate, relative to the tree
#     old     the text to replace — it must occur EXACTLY once, or the mutant is BADMATCH
#     new     the replacement
#     expect  optional, "hang": a mutant that must time out (it is then "caught (hang)")
#     equivalent  optional, the REASON (file:line) a mutant cannot be told apart from the original —
#             recorded in the chunk's mutation memo first; such a mutant must SURVIVE ("EQUIVALENT
#             (declared)"); if a target catches it, the claim was wrong and that blocks
#     targets optional: this mutant's own targets, in place of the command line's. Each must be one of the
#             command line's targets, which the baselines run, and an empty list is no way to say "the command
#             line's" (leave the key out): else the run is refused (`refuse_outside`)
# Each TARGET is a test file, run whole in the tree's warm daemon (`tools/warm.sh file`, on the term
# implementation MUTATE_IMPL, default `reference`) — or `sh:<command>`, a shell command run in the
# tree and judged by its exit code alike (the warm lane's own tests, `sh:tools/test_warm.sh rss`,
# which no test file can run). The targets must pass on the unmutated tree
# first (the baseline) and again after the last mutant (the closing baseline: a daemon that
# degraded mid-run would turn every later mutant red for a reason of its own).
# THE VERDICT, from the exit code first: a target exits 1 = caught; every target exits 0 = SURVIVED;
# a target that runs past the limit = TIMEOUT (its own outcome, never caught — user, 2026-10-12; the
# daemon is restarted after one), unless the mutant expects a hang; anything else = INVALID. AN EXIT 1
# IS CAUGHT ONLY WHEN A TEST FAILED (D-0050, 2026-10-20; `judge`): the code did not parse or load
# (NOT_LOADED: ParseError, REVISE FAILED, a LoadError other than "Some tests did not pass") = NO
# VERDICT (does not load); a test file that exits 1 with no failing test line = NO VERDICT (no
# failing test). MEASURED 2026-10-19 (A-0035): a mutant that broke parsing was booked killed.
# SURVIVED, TIMEOUT, INVALID and NO VERDICT BLOCK a commit until the mutant is rerun to a verdict:
# killed by a test, or declared `equivalent` with its reason. The driver exits 0 only when both
# baselines are green AND no mutant blocks; 1 when a mutant blocks; 2 when the final baseline is not
# green. Every non-caught mutant is listed, and its output kept beside the mutant list (MUTATE_OUT
# overrides the directory); every verdict, with a caught one's first failing test line, goes to
# verdicts.tsv there.
# WHILE A MUTANT IS APPLIED, .warm/MUTATION_IN_PROGRESS in the tree names it and
# .warm/MUTATION_ORIGINAL holds the file as it was (`tools/mutate.sh recover`); SIGTERM restores
# the file first. MUTATE_LIMIT_S (900) is the limit per target.
# A CHILD PAST ITS LIMIT IS ENDED WITH ALL IT STARTED (audit D-1714 item 3; `run_capped`): each child leads a session of
# its own, and past the limit (a target: MUTATE_LIMIT_S + MUTATE_GRACE_S, 120, because `warm.sh file` keeps the limit
# itself; the daemon's restart: MUTATE_RESTART_LIMIT_S, 3600, a precompile included) or when the driver is stopped, the
# whole process group gets SIGKILL. The daemon is a systemd unit, in no such group: only `restart` ends it.
#
# THE PRECOMPILE WORKLOAD IS OFF FOR A MUTANT (audit D-1714 item 1, S13WORK2's question): each mutant is a build of the
# package, and the workload (src/precompile_workload.jl) is most of it while no verdict depends on it. The one exception
# is a mutant of that file itself, which the workload runs or nothing does. `workload_of` decides, `workload` sets the
# package's preference `precompile_workload` (what `tools/warm.sh workload` writes; Julia keeps one build for each value)
# and puts the file back. THE BASELINE RUNS IN THE MUTANT'S CONFIGURATION: a list with both kinds has two batteries, off
# then on, each with its baselines, and verdicts.tsv's fourth column says which. MUTATE_WORKLOAD=on|off sets one
# for every mutant (a comparison: `mutate_ci.py both`). A tree that is not the package has neither.
import contextlib
import hashlib
import os
import re
import runpy
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import tomllib

DEFAULT_LIMIT_S = 900       # MUTATE_LIMIT_S: 240 was too short for a cold daemon on test_arith_swipl.jl (A-0083 item 3)

# The does-not-load signature: "Some tests did not pass" is the one LoadError a failed test raises;
# the warm daemon's refusal (tools/warm_session.jl) exits 1 as a failed test does.
NOT_LOADED = re.compile(r"ParseError|REVISE FAILED|LoadError: (?!Some tests did not pass)")
FAILED_TEST = re.compile(r"(?:Test Failed|Error During Test) at \S+")


def run_capped(cmd, limit, cwd=None, env=None):
    """(exit code, output) of `cmd` in a session of its own; the exit code is None past `limit` seconds, and the whole
    process group is then killed: `subprocess.run(timeout=)` ends the direct child alone, and what that child started
    (a precompile, a `sleep`) went on. The same when anything stops the wait here (SIGTERM's `restore`, a case's
    limit in `selftest`). The output (stdout and stderr together) goes to a file, so no grandchild that holds it open is waited for."""
    with tempfile.TemporaryFile() as f:
        p = subprocess.Popen(cmd, cwd=cwd, env=env, stdout=f, stderr=subprocess.STDOUT, start_new_session=True)
        try:
            rc = p.wait(timeout=limit)
        except BaseException as e:
            try:
                os.killpg(p.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            p.wait()
            if not isinstance(e, subprocess.TimeoutExpired):
                raise
            rc = None
        f.seek(0)
        return rc, f.read().decode(errors="replace")


def judge(target, rc, out, root):
    """One target's result: 1 (a test failed), "noload", "notest", or `rc` unchanged — and the
    line that shows it (a caught one's first failing test line, `root` made relative)."""
    if rc != 1:
        return rc, ""
    lines = out.splitlines()

    def shown(pat):
        hit = next((ln for ln in lines if pat.search(ln)), None)
        return hit and hit.replace(root.rstrip("/") + "/", "").strip()[:200]

    why = shown(NOT_LOADED)
    if why:
        return "noload", why
    why = shown(FAILED_TEST)
    if why:
        return 1, why
    if target.startswith("sh:"):                       # a shell target: its exit code is the verdict
        return 1, next((ln.strip()[:200] for ln in reversed(lines) if ln.strip()), "(exit 1, no output)")
    return "notest", ""


def sync(root, wt):
    """Copy ROOT's uncommitted work over WT: what differs from HEAD, what is untracked, and the two
    ignored files that decide what loads. A file gone from ROOT is removed from WT. Prints the count."""
    root, wt = os.path.realpath(root), os.path.realpath(wt)
    if not os.path.isdir(os.path.join(wt, ".warm")) or root == wt or wt == "/":
        sys.exit("mutate: sync: %s is not a prepared worktree" % wt)

    def names(*cmd):
        out = subprocess.run(cmd, cwd=root, capture_output=True, check=True).stdout
        return [n.decode() for n in out.split(b"\0") if n]

    changed = names("git", "diff", "--name-only", "-z", "HEAD")
    changed += names("git", "ls-files", "-z", "-o", "--exclude-standard")
    n = 0
    for rel in sorted(set(changed)) + ["Manifest.toml", "LocalPreferences.toml"]:
        src, dst = os.path.join(root, rel), os.path.realpath(os.path.join(wt, rel))
        if os.path.commonpath([wt, dst]) != wt:
            sys.exit("mutate: sync: %s leaves the worktree" % rel)
        if os.path.isfile(src):
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            shutil.copy2(src, dst)
        elif os.path.isfile(dst):
            os.remove(dst)
        n += rel in changed
    print(n)


WORKLOAD_FILE = "src/precompile_workload.jl"


def is_package(tree):
    """Whether TREE is a checkout of the package: only there a configuration means anything."""
    try:
        with open(os.path.join(tree, "Project.toml"), "rb") as f:
            return tomllib.load(f).get("name") == "LogicKernel"
    except (OSError, tomllib.TOMLDecodeError):
        return False


def workload_of(m):
    """The configuration mutant `m` is judged in: "on" or "off"."""
    forced = os.environ.get("MUTATE_WORKLOAD", "")
    if forced not in ("", "on", "off"):
        sys.exit("mutate: MUTATE_WORKLOAD=%r: expected on or off" % forced)
    own = m.get("workload", "")                         # a row whose tests start the kernel in child processes: without the
    if own not in ("", "on", "off"):                    # workload each child compiles what it runs, past every limit
        sys.exit("mutate: workload=%r of %s: expected on or off" % (own, m.get("id", "?")))
    return forced or own or ("on" if os.path.normpath(m["file"]) == WORKLOAD_FILE else "off")


def workloads(mutants):
    """The configurations the mutants need, "off" first; of an empty list the one an ordinary mutant has."""
    needed = {workload_of(m) for m in mutants} or {workload_of({"file": ""})}
    return [w for w in ("off", "on") if w in needed]


def preference_file(tree):
    own = os.path.join(tree, "JuliaLocalPreferences.toml")          # Julia reads this one alone when it is there
    return own if os.path.isfile(own) else os.path.join(tree, "LocalPreferences.toml")


def set_workload(tree, mode):
    """Write `precompile_workload = true|false` into the package's table of TREE's preference file, every other key and
    line kept; exit when the result does not read back as exactly that. Whether the value Julia reads changed."""
    path, want = preference_file(tree), mode == "on"
    text = ""
    if os.path.isfile(path):
        with open(path) as f:
            text = f.read()
    before = tomllib.loads(text)
    lines, out, inside, done = text.splitlines(), [], False, False
    for ln in lines:
        if re.match(r"\s*\[", ln):
            inside = re.match(r'\s*\[\s*"?LogicKernel"?\s*\]\s*(#.*)?$', ln) is not None
            out.append(ln)
            if inside:
                out.append("precompile_workload = %s" % str(want).lower())
                done = True
        elif not (inside and re.match(r'\s*"?precompile_workload"?\s*=', ln)):
            out.append(ln)
    if not done:
        out += ["[LogicKernel]", "precompile_workload = %s" % str(want).lower()]
    new = "\n".join(out) + "\n"
    expected = dict(before, LogicKernel=dict(before.get("LogicKernel", {}), precompile_workload=want))
    try:
        ok = tomllib.loads(new) == expected
    except tomllib.TOMLDecodeError:
        ok = False
    if not ok:
        sys.exit("mutate: cannot set precompile_workload in %s: set it with `tools/warm.sh workload %s`" % (path, mode))
    with open(path, "w") as f:
        f.write(new)
    return before.get("LogicKernel", {}).get("precompile_workload", True) != want


@contextlib.contextmanager
def workload(tree, mode):
    """TREE in configuration `mode` for the block (yields whether that changed what Julia reads), its preference file as
    it was afterwards."""
    path = preference_file(tree)
    kept = None
    if os.path.isfile(path):
        with open(path, "rb") as f:
            kept = f.read()
    try:
        yield set_workload(tree, mode)
    finally:
        if kept is not None:
            with open(path, "wb") as f:
                f.write(kept)
        elif os.path.isfile(path):
            os.remove(path)


def outside_targets(mutants, targets):
    """(name, file) for every own target of a mutant that `targets`, the set the baseline runs, does not hold
    (the same string). A mutant with no `targets` names none of its own."""
    held = set(targets)
    return [(m["id"].split()[0], t) for m in mutants for t in m.get("targets") or () if t not in held]


def empty_targets(mutants):
    """The name of every mutant that has a `targets` key naming no file (an empty list; also None or "")."""
    return [m["id"].split()[0] for m in mutants if "targets" in m and not m["targets"]]


def refuse_outside(prog, mutants, targets, held_by):
    """THE BASELINE COVERS EVERY TARGET, both drivers: exit non-zero, naming each mutant and file, when a
    mutant's own target is not in `targets` (`held_by` says which set that is). The baseline runs only that
    set on the unmutated tree, so a "caught" from a file outside it has no green baseline.
    AN EMPTY OWN LIST IS REFUSED TOO, naming each mutant: it says neither which files judge the mutant nor
    that the command line's do, and a mutant judged by no file would pass every target there is."""
    empty = empty_targets(mutants)
    if empty:
        sys.exit("%s: refused, a mutant's own `targets` is empty, so it names no file to judge the mutant with. "
                 "Leave the key out (the command line's targets then run) or name the files:\n%s"
                 % (prog, "\n".join("  %s: `targets` is empty" % name for name in empty)))
    bad = outside_targets(mutants, targets)
    if bad:
        sys.exit("%s: refused, a mutant target is not in %s, so the baseline does not run it on the unmutated "
                 "tree and a \"caught\" from it proves nothing. Add each file there:\n%s"
                 % (prog, held_by, "\n".join("  %s: %s" % pair for pair in bad)))


def main(argv):
    tree, mutants_path = os.path.realpath(argv[1]), os.path.realpath(argv[2])
    rest = argv[3:]
    only = set()
    if "--" in rest:
        k = rest.index("--")
        rest, only = rest[:k], set(rest[k + 1:])
    targets = rest
    if not targets:
        sys.exit("mutate_drive: no target")
    mutants = runpy.run_path(mutants_path)["MUTANTS"]
    # before the baseline and before any mutant is applied; every selected mutant, so every shard says the same
    refuse_outside("mutate_drive", [m for m in mutants if not only or m["id"].split()[0] in only], targets,
                   "the command line's targets")
    out_dir = os.environ.get("MUTATE_OUT") or os.path.dirname(mutants_path)
    limit = int(os.environ.get("MUTATE_LIMIT_S", str(DEFAULT_LIMIT_S)))
    grace = int(os.environ.get("MUTATE_GRACE_S", "120"))
    restart_limit = int(os.environ.get("MUTATE_RESTART_LIMIT_S", "3600"))
    impl = os.environ.get("MUTATE_IMPL", "reference")
    sentinel = os.path.join(tree, ".warm", "MUTATION_IN_PROGRESS")
    saved = os.path.join(tree, ".warm", "MUTATION_ORIGINAL")

    def run1(target):
        env = dict(os.environ, WARM_TIMEOUT_S=str(limit))
        cmd = ["tools/warm.sh", "file", target, impl]
        if target.startswith("sh:"):
            cmd = ["bash", "-c", target[3:]]
        rc, out = run_capped(cmd, limit + grace, cwd=tree, env=env)
        if rc is None or (rc == 2 and cmd[0] != "bash"):  # timed out: the daemon is still busy
            again, said = run_capped(["tools/warm.sh", "restart"], restart_limit, cwd=tree)
            if again != 0:                              # the next target then exits 3 (no daemon): INVALID, never caught
                print("mutate_drive: the daemon's restart %s" % ("passed its limit of %d s" % restart_limit if again is None
                                                                 else "exited %d" % again), flush=True)
                out += "\n=== restart: exit %s\n%s" % (again, said)
            return "hang", out
        return judge(target, rc, out, tree)[0], out

    def run(tgts):
        """Every target (`run_targets`), each one in the tree's warm daemon."""
        return run_targets(tgts, run1, tree)

    def keep(name, out):
        with open(os.path.join(out_dir, name), "w") as f:
            f.write(out)

    def stop(*_):                                       # SIGTERM: `workload` puts the preference file back
        sys.exit(3)

    signal.signal(signal.SIGTERM, stop)
    shard = parse_shard(os.environ.get("MUTATE_SHARD", ""))
    selected = [m for m in mutants if not only or m["id"].split()[0] in only]
    chosen = [m for i, m in enumerate(selected, 1) if in_shard(i, shard)]
    results = []

    def book(m, v, why, mode):
        results.append((m["id"], v, why) + ((mode,) if mode else ()))

    def battery(ms, mode):
        """The mutants `ms` between two baselines, in configuration `mode` (None: not the package). 0, or 2 and the reason said."""
        note = " (precompile workload %s)" % mode if mode else ""
        rc, out, _ = run(targets)
        print("baseline exit %s%s" % (rc, note), flush=True)
        if rc != 0:
            keep("baseline.log", out)
            print("BASELINE NOT GREEN")
            if os.path.isfile(os.path.join(out_dir, "verdicts.tsv")) and results:   # the other configuration's: a table
                os.remove(os.path.join(out_dir, "verdicts.tsv"))                    # with half the list is no table (`merge`)
            return 2
        for m in ms:
            one_mutant(m, mode)
        table()
        rc, out, _ = run(targets)
        print("final baseline exit %s%s" % (rc, note), flush=True)
        if rc != 0:
            keep("final_baseline.log", out)
            print("FINAL BASELINE NOT GREEN — the verdicts above prove nothing")
            return 2
        return 0

    def one_mutant(m, mode):
        name = m["id"].split()[0]
        p = os.path.join(tree, m["file"])
        with open(p) as f:
            s = f.read()
        n = s.count(m["old"])
        if n != 1:
            why = "`old` occurs %d times in %s" % (n, m["file"])
            book(m, "BADMATCH(%d)" % n, why, mode)                 # the fields of every verdict: the
            print(m["id"], "BADMATCH", n, "—", why, flush=True)    # summary and verdicts.tsv read them
            return

        def restore(*_):
            with open(p, "w") as f:
                f.write(s)
            for x in (sentinel, saved):
                if os.path.exists(x):
                    os.remove(x)
            sys.exit(3)

        signal.signal(signal.SIGTERM, restore)
        with open(saved, "w") as f:                     # first the copy, then the sentinel naming it
            f.write(s)
        with open(sentinel, "w") as f:
            f.write("file=%s\nsha256=%s\nmutant=%s\n" %
                    (m["file"], hashlib.sha256(s.encode()).hexdigest(), m["id"]))
        with open(p, "w") as f:
            f.write(s.replace(m["old"], m["new"]))
        try:
            rc, out, why = run(m.get("targets", targets))
        finally:
            with open(p, "w") as f:
                f.write(s)
            for x in (sentinel, saved):                 # first the sentinel, then the copy (`restore` took both)
                if os.path.exists(x):
                    os.remove(x)
        signal.signal(signal.SIGTERM, stop)
        v = verdict(rc, m)
        if v != "caught":
            keep("mutant_%s.log" % name, out)
        why = "; ".join(x for x in (why, noload_hint(m, v)) if x)
        book(m, v, why, mode)
        print(m["id"], v, "—", why or "-", flush=True)

    def table():
        order = {m["id"]: i for i, m in enumerate(chosen)}              # the list's order, whatever ran first
        keep("verdicts.tsv", "".join("\t".join((r[0].split()[0],) + r[1:]) + "\n" for r in sorted(results, key=lambda r: order[r[0]])))

    if not is_package(tree):
        code = battery(chosen, None)
        if code:
            return code
    else:
        for mode in workloads(chosen):
            with workload(tree, mode) as changed:
                if changed:                             # the running daemon was built the other way
                    again, said = run_capped(["tools/warm.sh", "restart"], restart_limit, cwd=tree)
                    if again != 0:
                        print("mutate_drive: no daemon with the precompile workload %s (exit %s)\n%s" % (mode, again, said))
                        return 2
                code = battery([m for m in chosen if workload_of(m) == mode], mode)
            if changed:
                print("mutate_drive: the daemon still runs the build with the precompile workload %s" % mode)
            if code:
                return code
    print("SUMMARY", sum(1 for r in results if r[1].startswith("caught")), "of", len(results), "caught;",
          sum(1 for r in results if blocks(r[1])), "blocking")
    for r in results:
        if not r[1].startswith("caught"):
            print("  ", r[0], r[1])
    return 1 if any(blocks(r[1]) for r in results) else 0


def parse_shard(text):
    """`k/n` from MUTATE_SHARD (PARALLEL RUNS, D-0077 item 6): this worker takes every n-th selected mutant,
    from the k-th. Empty is the whole list, (1, 1); anything else malformed is an error."""
    if not text:
        return (1, 1)
    m = re.fullmatch(r"([1-9][0-9]*)/([1-9][0-9]*)", text)
    if not m or int(m.group(1)) > int(m.group(2)):
        sys.exit("mutate_drive: MUTATE_SHARD=%r: expected k/n with 1 <= k <= n" % text)
    return (int(m.group(1)), int(m.group(2)))


def in_shard(i, shard):
    """Whether the i-th (1-based) selected mutant belongs to shard (k, n)."""
    return (i - 1) % shard[1] == shard[0] - 1


def merge(mutants_path, out_dir, worker_dirs):
    """The verdicts of the workers' shards, in the mutant list's order, into OUT_DIR/verdicts.tsv; prints the
    summary the serial driver prints. Exit code: 1 if any verdict blocks, 2 if a worker wrote no verdicts (it
    did not finish) or two workers decided one mutant, else 0. Run it on the shards of ONE parallel run."""
    names = [m["id"].split()[0] for m in runpy.run_path(mutants_path)["MUTANTS"]]
    seen, rows = {}, []
    for d in worker_dirs:
        path = os.path.join(d, "verdicts.tsv")
        if not os.path.isfile(path):
            print("merge: no verdicts.tsv in %s — that worker did not finish" % d)
            return 2
        for line in open(path):
            f = line.rstrip("\n").split("\t")
            if f[0] in seen:
                print("merge: mutant %s decided by two workers" % f[0])
                return 2
            seen[f[0]] = f
    rows = [seen[n] for n in names if n in seen]
    with open(os.path.join(out_dir, "verdicts.tsv"), "w") as io:
        io.write("".join("\t".join(r) + "\n" for r in rows))
    print("SUMMARY (merged from %d workers)" % len(worker_dirs), sum(1 for r in rows if r[1].startswith("caught")),
          "of", len(rows), "caught;", sum(1 for r in rows if blocks(r[1])), "blocking")
    for r in rows:
        if not r[1].startswith("caught"):
            print("  ", r[0], r[1])
    return 1 if any(blocks(r[1]) for r in rows) else 0


def run_targets(targets, run1, root):
    """Every target through `run1` (target → (judged result, output)), stopping at the first that
    decides: (1 if a test failed, "noload", "notest", "hang", another code, else 0; the log; the
    deciding line). mutate_ci.py runs its fresh processes through this, too."""
    rcs, outs, why = [], [], ""
    for t in targets:
        rc, out = run1(t)
        rcs.append(rc)
        outs.append("=== %s: exit %s\n%s" % (t, rc, out))
        if rc in (1, "noload", "notest"):
            why = judge(t, 1, out, root)[1]
            break                                       # decided: the other targets add nothing
    log = "\n".join(outs)
    for decided in (1, "noload", "notest", "hang"):
        if decided in rcs:
            return decided, log, why
    bad = [r for r in rcs if r != 0]
    return (bad[0] if bad else 0), log, why


def verdict(rc, m):
    """A mutant's outcome from its targets' result (`run`: 1, 0, "hang" or another exit code)."""
    if rc == "hang":
        return "caught (hang)" if m.get("expect") == "hang" else "TIMEOUT"
    if rc == "noload":
        return "NO VERDICT (does not load)"
    if rc == "notest":
        return "NO VERDICT (no failing test)"
    if rc == 1:
        return "CAUGHT BUT DECLARED EQUIVALENT" if m.get("equivalent") else "caught"
    if rc == 0:
        return "EQUIVALENT (declared)" if m.get("equivalent") else "SURVIVED"
    return "INVALID(%s)" % rc


def noload_hint(m, v):
    """The hint on a deletion mutant that does not load (A-0084 item 5d): deleting an entry of a multi-line table
    can leave ONE entry without a trailing comma — the formatter writes none after the last entry — and
    `(entry)` is a parenthesised expression, no tuple. Replace the entry (rename it) instead of deleting it.
    "" for every other verdict and for a mutant that replaces text."""
    if v.startswith("NO VERDICT (does not load") and not m["new"].strip():
        return ("a deletion that does not load: a one-entry table left without its trailing comma is no tuple"
                " — replace the entry, do not delete its line")
    return ""


def blocks(v):
    """Whether outcome `v` blocks a commit: everything but caught and a declared equivalent."""
    return not (v.startswith("caught") or v == "EQUIVALENT (declared)")


# WHAT JULIA PRINTS for each file of the self-test (written by hand in the form of Julia 1.13, not recorded from a run:
# `--selftest live` is what holds these against the real one), by file: (its source, the exit code, the output, the judged result,
# the text its line holds). The self-test's stand-in for julia prints the output; `--selftest live` runs the sources.
_T = "using Test\n@testset \"t\" begin\n    @test %s\nend\n"
_FAILED = "ERROR: LoadError: Some tests did not pass: 0 passed, %d failed, %d errored, 0 broken.\nin expression starting at %s:2\n"
JULIA_SAYS = {
    "parse": (_T % "1 == (1", 1, "ERROR: LoadError: ParseError:\n# Error @ DIR/parse.jl:4:1\nend\n"
              "└ ── Expected `)`\nin expression starting at DIR/parse.jl:2\n", "noload", "ParseError"),
    "load": ("using Test\nnot_defined_anywhere()\n" + _T % "true", 1,
             "ERROR: LoadError: UndefVarError: `not_defined_anywhere` not defined in `Main`\n"
             "in expression starting at DIR/load.jl:2\n", "noload", "UndefVarError"),
    "fail": (_T % "1 == 2", 1, "t: Test Failed at DIR/fail.jl:3\n  Expression: 1 == 2\n\n"
             + _FAILED % (1, 0, "DIR/fail.jl"), 1, "Test Failed at fail.jl:3"),
    "throws": (_T % "not_defined_anywhere() == 1", 1,
               "t: Error During Test at DIR/throws.jl:3\n  Test threw exception\n  Expression: not_defined_anywhere() == 1\n"
               "  UndefVarError: `not_defined_anywhere` not defined in `Main`\n" + _FAILED % (0, 1, "DIR/throws.jl"),
               1, "Error During Test at throws.jl:3"),
    "exit": ("exit(1)\n", 1, "", "notest", ""),
    "pass": (_T % "1 == 1", 0, "Test Summary: | Pass  Total  Time\nt             |    1      1  0.1s\n", 0, "")}


class CaseLimit(Exception):
    """A self-test case passed its own limit."""


def gone(pid, within=5.0):
    """Whether process `pid` ends (or is a zombie, killed and not yet reaped) within `within` seconds."""
    end = time.monotonic() + within
    while True:
        try:
            with open("/proc/%d/stat" % pid) as f:
                if f.read().rsplit(")", 1)[1].split()[0] == "Z":
                    return True
        except (OSError, IndexError):
            return True
        if time.monotonic() > end:
            return False
        time.sleep(0.05)


def _case_verdicts(_):
    plain, hang, eq = {}, {"expect": "hang"}, {"equivalent": "x.jl:1 — never read"}
    table = [((1, plain), "caught", False), ((0, plain), "SURVIVED", True),
             (("hang", plain), "TIMEOUT", True), (("hang", hang), "caught (hang)", False),
             ((5, plain), "INVALID(5)", True), ((0, eq), "EQUIVALENT (declared)", False),
             ((1, eq), "CAUGHT BUT DECLARED EQUIVALENT", True),
             (("noload", plain), "NO VERDICT (does not load)", True),
             (("noload", eq), "NO VERDICT (does not load)", True),
             (("noload", hang), "NO VERDICT (does not load)", True),
             (("notest", plain), "NO VERDICT (no failing test)", True)]
    for (rc, m), want, blocking in table:
        got = verdict(rc, m)
        assert got == want, (rc, m, got, want)
        assert blocks(got) == blocking, (got, blocks(got), blocking)


def _case_judge(_):
    # the warm daemon's refusal: the signature must name what tools/warm_session.jl prints
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "warm_session.jl")) as f:
        assert '"REVISE FAILED' in f.read(), "warm_session.jl no longer prints REVISE FAILED"
    assert judge("t.jl", 1, "x\nREVISE FAILED — refusing to run this snippet:\n", "/r")[0] == "noload"
    assert judge("t.jl", 0, "LoadError: ParseError", "/r") == (0, "")       # exit 0: nothing to judge
    assert judge("sh:false", 1, "", "/r") == (1, "(exit 1, no output)")


def _case_julia(name, live):
    """One file of JULIA_SAYS, run by the stand-in (or by julia itself, `live`) and judged."""
    source, exits, says, want, line = JULIA_SAYS[name]

    def case(d):
        with open(os.path.join(d, name + ".jl"), "w") as f:
            f.write(source)
        julia = live
        if not live:
            julia = os.path.join(d, "julia")
            with open(os.path.join(d, name + ".says"), "w") as f:
                f.write(says.replace("DIR", d))
            with open(julia, "w") as f:
                f.write("#!/bin/bash\n[ \"$2\" = %s.jl ] || exit 99\ncat %s.says >&2\nexit %d\n" % (name, name, exits))
            os.chmod(julia, 0o755)
        rc, out = run_capped([julia, "--startup-file=no", name + ".jl"], 300, cwd=d)
        got, why = judge(name + ".jl", rc, out, d)
        assert rc == exits and got == want and line in why, (name, rc, got, why, out)
    return case


def _case_limit(d):
    """Past the limit the child AND what it started end, and nobody waits for the output they hold open."""
    t0 = time.monotonic()
    rc, out = run_capped(["bash", "-c", "sleep 300 & echo $! > grandchild; echo said; wait"], 1, cwd=d)
    assert rc is None and out == "said\n", (rc, out)
    assert time.monotonic() - t0 < 10, "the limit of 1 s took %.1f s" % (time.monotonic() - t0)
    with open(os.path.join(d, "grandchild")) as f:
        assert gone(int(f.read())), "the child's own child outlived the limit"
    assert run_capped(["bash", "-c", "echo out; echo err >&2; exit 7"], 30, cwd=d) == (7, "out\nerr\n")


def _case_drive(d):
    """The whole driver on a stand-in tools/warm.sh: a target that never ends is a TIMEOUT, a restart that never ends is
    cut as well and said, and no process of either is left."""
    tree = os.path.join(d, "tree")
    for x in (".warm", "src", "tools"):
        os.makedirs(os.path.join(tree, x))
    with open(os.path.join(tree, "src", "x.txt"), "w") as f:
        f.write("BASE")
    warm = os.path.join(tree, "tools", "warm.sh")
    with open(warm, "w") as f:
        f.write("#!/bin/bash\ncase \"$1\" in\n"
                "file) grep -q BASE src/x.txt && exit 0; sleep 300 & echo $! >> pids; wait ;;\n"
                "restart) sleep 300 & echo $! >> pids; wait ;;\nesac\n")
    os.chmod(warm, 0o755)
    with open(os.path.join(d, "m.py"), "w") as f:
        f.write("MUTANTS = [dict(id='H1 never ends', file='src/x.txt', old='BASE', new='OTHER')]\n")
    env = dict(os.environ, MUTATE_OUT=d, MUTATE_LIMIT_S="1", MUTATE_GRACE_S="0", MUTATE_RESTART_LIMIT_S="1", MUTATE_SHARD="")
    rc, out = run_capped([sys.executable, os.path.abspath(__file__), tree, os.path.join(d, "m.py"), "t.jl"], 30, env=env)
    assert rc == 1 and "H1 never ends TIMEOUT" in out and "the daemon's restart passed its limit of 1 s" in out, (rc, out)
    assert "final baseline exit 0" in out, out
    with open(os.path.join(tree, "pids")) as f:
        pids = [int(x) for x in f.read().split()]
    assert len(pids) == 2 and all(gone(p) for p in pids), ("left running", pids)


def selftest(live=None):
    """The verdict table, `judge` on what Julia prints, both ways (a file that does not parse or load is no kill, a failed
    test is), and the limits. Run: mutate_drive.py --selftest. NO JULIA IS STARTED: a stand-in prints JULIA_SAYS (audit
    D-1714 item 3). `--selftest live` runs the same six files in the real julia (JULIA, else the one on PATH), after a
    move of the Julia pin: plain files that load Test alone, never the package. Each case has a limit of its own and
    prints its name and its seconds; the first that fails or passes its limit ends the run, exit 1."""
    if live is not None:
        live = os.environ.get("JULIA") or shutil.which("julia")
        assert live, "selftest live: no julia (set JULIA)"
    cases = [("verdicts", 10, _case_verdicts), ("judge", 10, _case_judge)]
    cases += [("julia " + n, 300 if live else 10, _case_julia(n, live)) for n in JULIA_SAYS]
    cases += [("limit ends the group", 20, _case_limit), ("driver past its limits", 40, _case_drive)]

    def past(*_):
        raise CaseLimit()

    signal.signal(signal.SIGALRM, past)
    for name, limit, case in cases:
        t0, why = time.monotonic(), None
        with tempfile.TemporaryDirectory() as d:
            signal.alarm(limit)
            try:
                case(os.path.realpath(d))
            except CaseLimit:
                why = "passed its limit of %d s" % limit
            except AssertionError as e:
                why = str(e)
            finally:
                signal.alarm(0)
        print("  %s %s (%.1f s)%s" % ("FAIL" if why is not None else "ok  ", name, time.monotonic() - t0,
                                     ": " + why if why else ""), flush=True)
        if why is not None:
            return 1
    print("mutate_drive selftest%s: %d cases ok" % (" live" if live else "", len(cases)))
    return 0


if __name__ == "__main__":
    if len(sys.argv) == 2 and sys.argv[1] == "--selftest":
        sys.exit(selftest())
    elif sys.argv[1:] == ["--selftest", "live"]:
        sys.exit(selftest("live"))
    elif len(sys.argv) == 4 and sys.argv[1] == "--sync":
        sync(sys.argv[2], sys.argv[3])
    elif len(sys.argv) == 4 and sys.argv[1] == "--workload" and sys.argv[2] in ("on", "off"):
        if is_package(sys.argv[3]):
            set_workload(sys.argv[3], sys.argv[2])
    elif len(sys.argv) >= 5 and sys.argv[1] == "--merge":
        sys.exit(merge(sys.argv[2], sys.argv[3], sys.argv[4:]))
    elif len(sys.argv) >= 4:
        sys.exit(main(sys.argv))
    else:
        sys.exit("usage: mutate_drive.py TREE MUTANTS.py TARGET… [-- ID…]  |  --sync ROOT WORKTREE  |  --merge MUTANTS.py OUTDIR WORKERDIR…")
