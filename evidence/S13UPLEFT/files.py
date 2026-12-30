#!/usr/bin/env python3
# ORIGINAL: no swipl-devel counterpart. Writes evidence/S13UPLEFT/files.tsv: every test file of swipl-devel at the pin (tests/**/*.pl,
# and the test files of the packages, listed apart), whether this tree holds its blob, which test/*.jl runs it and with what
# expectation, and its row in a measure run when one is given. Reads git and the source files only; runs nothing.
#   python3 -I evidence/S13UPLEFT/files.py [--swipl DIR] [--measure MEASURE_ROWS.tsv]
import argparse, collections, pathlib, re, subprocess

ROOT = pathlib.Path(__file__).resolve().parents[2]
CALL = re.compile(r"(?<![\w])(up_run_test_file|pk_run_test_file)\(")


# Files that look like tests by name and that swipl's CTest does not run, read at the pin.
NOT_RUN_UPSTREAM = {
    "packages/plunit/test_wizard.pl": "not a test: a library of plunit (CMakeLists.txt PL_LIBS); not in any test_libs()",
    "packages/pldoc/test_wiki.pl": "not a test: a demo web server, initialization(server(4040), main); not in test_libs()",
    "packages/semweb/test_rdfa.pl": "cannot run here: needs rdfql(sparql) (not part of swipl-devel) and the suite of rdfa.info "
    "(network); not in semweb's test_libs(), swipl's CTest does not run it",
}


def git(repo, *args):
    return subprocess.run(["git", "-C", str(repo), *args], capture_output=True, text=True, errors="replace", check=True).stdout


def calls(src):
    """(function, line, argument text) of every call that runs a file, definitions left out."""
    for m in CALL.finditer(src):
        if src[: m.start()].rstrip().endswith("function"):
            continue
        i, depth, quoted = m.end(), 1, False
        while i < len(src) and depth:
            c = src[i]
            if quoted:
                i += c == "\\"
                quoted = c != '"'
            elif c == '"':
                quoted = True
            elif c in "([{":
                depth += 1
            elif c in ")]}":
                depth -= 1
            i += 1
        yield m.group(1), src[: m.start()].count("\n") + 1, re.sub(r"\s+", " ", src[m.end() : i - 1]).strip()


def runs():
    """{path in this tree: [(test file, expectation)]} of the runner calls, and {basename: [test files]} of other mentions."""
    ran, named = collections.defaultdict(list), collections.defaultdict(set)
    for p in sorted((ROOT / "test").rglob("*.jl")):
        src, rel = p.read_text(errors="replace"), str(p.relative_to(ROOT))
        if p.name in ("up_tests_runner.jl", "pk_tests_runner.jl", "test_gate_split.jl"):
            continue
        for fn, line, args in calls(src):
            strs = re.findall(r'"([^"]*)"', args)
            files = [s for s in strs if s.endswith(".pl")]
            if not files:
                continue
            name, dirs = files[0], strs[: strs.index(files[0])]
            path = ("vendor/swipl-devel/tests/" if fn == "up_run_test_file" else "packages/") + "/".join(dirs[-1:] + [name])
            keys = [k for k in ("units=", "passed=", "plunit=false", "also=", "prelude=") if k in args]
            expect = "whole"
            if "units=" in keys:
                expect = "UNITS ONLY " + re.search(r"units=\[([^\]]*)\]", args).group(1)
            elif "passed=" in keys:
                expect = "whole, plunit passes %s" % re.search(r"passed=(\d+)", args).group(1)
            elif "plunit=false" in keys:
                expect = "whole, script: the goal succeeds"
            extra = [k.rstrip("=") for k in keys if k in ("also=", "prelude=")]
            goal = re.search(r'\.pl", :(\w+)', args)
            if goal and goal.group(1) != "test_" + name[:-3].removeprefix("test_") and goal.group(1) != name[:-3]:
                expect += "; goal " + goal.group(1)
            if extra:
                expect += "; with " + "+".join(extra)
            if not dirs:
                path = "?/" + name  # the directory is a variable in the call
            ran[path].append(("%s:%d" % (rel, line), expect))
        code = "\n".join(l for l in src.splitlines() if not l.lstrip().startswith("#"))
        for n in re.findall(r'[/"]([A-Za-z0-9_]+\.pl)"', code):
            named[n].add(rel)
    # the files test/library/s13plpk_upstream.pl runs: t(Suite, ..) :- run_in(Base, Package, [File], Goal, ..).
    for pkg, name, goal in re.findall(
        r"run_in\(Base, '?(\w+)'?, \[(\w+)\], (\w+)", (ROOT / "test/library/s13plpk_upstream.pl").read_text()
    ):
        ran["packages/%s/%s.pl" % (pkg, name)].append(
            ("test/library/s13plpk_upstream.pl", "LOAD ONLY" if goal == "current_predicate" else "whole")
        )
    return ran, named


def ours():
    """{blob id: [paths]} of this tree's HEAD."""
    out = collections.defaultdict(list)
    for l in git(ROOT, "ls-tree", "-r", "HEAD").splitlines():
        meta, path = l.split("\t", 1)
        out[meta.split()[2]].append(path)
    return out


def upstream(swipl):
    """(group, upstream path, blob) of the test files: tests/**/*.pl, then those of the packages at tools/SWIPL_VERSION."""
    ver = dict(l.split(":", 1) for l in (ROOT / "tools/SWIPL_VERSION").read_text().splitlines() if ":" in l and l[0] != "#")
    pin = ver.pop("commit").strip()
    ver.pop("version")

    def tree(repo, rev, prefix):
        for l in git(repo, "ls-tree", "-r", rev).splitlines():
            meta, path = l.split("\t", 1)
            if meta.split()[1] == "blob":
                yield prefix + path, meta.split()[2]

    for path, blob in tree(swipl, pin, ""):
        if path.startswith("tests/") and path.endswith(".pl"):
            yield "tests", path, blob
    for pkg, rev in sorted(ver.items()):
        for path, blob in tree(swipl / "packages" / pkg, rev.strip(), "packages/%s/" % pkg):
            if re.search(r"(^|/)test[^/]*\.pl$", path, re.I) or (re.search(r"/(test|tests|Tests)/.*\.pl$", path)):
                yield "package", path, blob


def main():
    a = argparse.ArgumentParser()
    a.add_argument("--swipl", type=pathlib.Path, default=pathlib.Path.home() / "dev-zone/swipl-devel")
    a.add_argument("--measure", type=pathlib.Path)
    o = a.parse_args()
    measure = {}
    if o.measure:
        for l in o.measure.read_text().splitlines():
            v = l.split("\t")
            if len(v) > 4 and v[0].startswith("tests/"):
                measure[v[0]] = "swipl %s/%s kernel %s/%s" % (v[2], v[1], v[4], v[3])
    ran, named = runs()
    held = ours()
    testpl = git(o.swipl, "show", "af9e2e7e:tests/test.pl")
    dirs = set(re.findall(r"^testdir\('([^']+)'\)", testpl, re.M)) | {"engines", "signals"}
    units = {l.split(":", 1)[1] for l in git(o.swipl, "grep", "-l", "-F", "begin_tests", "af9e2e7e", "--", "tests/*.pl").splitlines()}
    rows = []
    for group, path, blob in upstream(o.swipl):
        here = held.get(blob, [])
        same = [p for p in here if p == path or p.endswith("/" + path)]
        place = (same or sorted(here) or ["NO"])[0]
        mine = []
        for key, v in ran.items():
            if key in here or key == path or key == "vendor/swipl-devel/" + path:
                mine += v
        base = path.rsplit("/", 1)[-1]
        if not mine:
            mine = ran.get("?/" + base, []) if path.startswith("packages/") else []
        by = "; ".join(sorted({w for w, _ in mine})) or "-"
        expect = "; ".join(sorted({e for _, e in mine})) or "not run"
        other = "-"
        if not mine:
            other = " ".join(sorted(named.get(base, []))) or "-"
        if path in NOT_RUN_UPSTREAM:
            expect = NOT_RUN_UPSTREAM[path]
        cls = "-"
        if group == "tests":
            d = path[6:].rpartition("/")[0]
            if path == "tests/test.pl":
                cls = "runner"
            elif path in units and not path.startswith("tests/xsb/"):
                cls = "unit"
            elif d in dirs:
                cls = "script of test.pl"
            else:
                cls = "helper/data (test.pl runs no such directory)"
        rows.append((group, path, cls, blob[:12], place, by, expect, other, measure.get(path, "-")))
    out = ROOT / "evidence/S13UPLEFT/files.tsv"
    with open(out, "w") as fh:
        fh.write("# evidence/S13UPLEFT/files.py; swipl-devel tests/ and packages at the pin of tools/SWIPL_VERSION. measure27dec:\n")
        fh.write("# run 52122255552 (swipl 10.1.20 files, before 11.1.0 landed), '-' = not in that run.\n")
        fh.write("group\tfile\tclass\tblob\theld_at\trun_by\texpectation\tnamed_by\tmeasure27dec\n")
        for r in rows:
            fh.write("\t".join(r) + "\n")
    c = collections.Counter((r[0], r[2]) for r in rows)
    for k, n in sorted(c.items()):
        g = [r for r in rows if (r[0], r[2]) == k]
        print(k, n, "held", sum(r[4] != "NO" for r in g), "run", sum(r[5] != "-" for r in g), "run-or-named", sum(r[5] != "-" or r[7] != "-" for r in g))


main()
