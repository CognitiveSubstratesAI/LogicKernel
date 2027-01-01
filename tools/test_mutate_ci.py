#!/usr/bin/env python3
# ORIGINAL: no swipl-devel counterpart — the test of tools/mutate_ci.py: the CAPTURE path of a cut (audit D-0997 (1))
# and THE BASELINE COVERS EVERY TARGET (`plan`, `one` and tools/mutate_drive.py refuse a mutant target outside the set
# the baseline runs, and an empty own list; planted lists, `sh:` targets, no Julia, through the REAL command lines),
# AND EVERY LIST OF tools/mutants/ HOLDS TO THAT RULE (each one through `mutate_ci.covered_list`; no Julia, no network).
# AND THE WORKLOAD IS OFF FOR A MUTANT (`TheWorkloadIsOffForAMutant`; a stand-in for julia).
# Run as `python3 -I tools/test_mutate_ci.py`. Pure python, no Julia: a synthetic SIGQUIT dump of about 300 lines (the loop
# frame near the top, the toplevel include chain last, the shape measured at 286-302 lines) is written to a file and read
# through the REAL `tail_lines(f, EVIDENCE_LINES)`, the call `run_target` makes for a cut's evidence; the record then goes
# through the REAL `hang_verdict`. Not re-implemented here: the tail and the verdict are mutate_ci's own functions.
import json
import os
import subprocess
import sys
import tempfile
import tomllib
import unittest

sys.dont_write_bytecode = True     # no tools/__pycache__: an untracked file voids the evidence marker (a stale .pyc would also hide an edit of the constant)
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import mutate_ci  # noqa: E402
import mutate_drive  # noqa: E402
from mutate_drive import empty_targets  # noqa: E402

SITE = "_check_ref_chains!"
TOPLEVEL = ["include(mapexpr::Function, mod::Module, _path::String) at ./Base.jl:306",
            "exec_options(opts::Base.JLOptions) at ./client.jl:296",
            "_start() at ./client.jl:531",
            "main(argv::Vector{String}) at ./client.jl:600"]


def dump(with_site, total=300):
    """A fake SIGQUIT dump: preamble, the loop frame at about line 14 (when with_site), ~270 other frames, the toplevel chain last."""
    lines = ["WARNING: sample line %d" % i for i in range(1, 13)]
    lines.append("cmd: julia --project=. test/runtests.jl 1 running 1 of 1")
    lines.append("_check_ref_chains! at src/pl-gc.jl:852" if with_site else "_other_frame! at src/pl-other.jl:852")
    k = 0
    while len(lines) < total - len(TOPLEVEL):
        k += 1
        lines.append("other_frame_%d at src/pl-misc.jl:%d" % (k, k))
    return lines + TOPLEVEL


def capture(lines, n):
    with tempfile.TemporaryDirectory() as d:
        p = os.path.join(d, "out.log")
        with open(p, "w") as f:
            f.write("\n".join(lines) + "\n")
        with open(p, "rb") as f:
            return mutate_ci.tail_lines(f, n)


def cut_of(lines, kind="time"):
    return dict(kind=kind, reason="limit 600 s", evidence=capture(lines, mutate_ci.EVIDENCE_LINES))


class CapturePath(unittest.TestCase):
    def test_site_at_line_14_is_inside_the_window(self):
        out = dump(True)
        self.assertGreaterEqual(len(out), 295)
        self.assertEqual(out.index("_check_ref_chains! at src/pl-gc.jl:852"), 13)    # line 14
        self.assertEqual(out[-1].split("(")[0], "main")
        self.assertTrue(any(SITE in ln for ln in cut_of(out)["evidence"]))

    def test_declared_hang_with_site_is_caught(self):
        v, _ = mutate_ci.hang_verdict({"expect": "hang", "site": SITE}, cut_of(dump(True)))
        self.assertEqual(v, "caught (hang)")

    def test_declared_hang_site_absent_is_blocking(self):
        v, _ = mutate_ci.hang_verdict({"expect": "hang", "site": SITE}, cut_of(dump(False)))
        self.assertEqual(v, "TIMEOUT (hang declared, site not shown)")

    def test_no_expect_gives_the_kind_of_the_cut(self):
        v, _ = mutate_ci.hang_verdict({"site": SITE}, cut_of(dump(True)))
        self.assertEqual(v, "TIMEOUT (time)")
        v, _ = mutate_ci.hang_verdict({}, cut_of(dump(True), kind="memory"))
        self.assertEqual(v, "TIMEOUT (memory)")

    def test_negative_control_the_old_window_loses_the_site(self):
        # The window is what matters: the SAME output through tail_lines(out, 60) does not hold the site, so the
        # test above (test_declared_hang_with_site_is_caught) FAILS with EVIDENCE_LINES = 60 (checked by hand, D-0997).
        old = capture(dump(True), 60)
        self.assertEqual(len(old), 60)
        self.assertFalse(any(SITE in ln for ln in old))
        v, _ = mutate_ci.hang_verdict({"expect": "hang", "site": SITE}, dict(kind="time", reason="r", evidence=old))
        self.assertEqual(v, "TIMEOUT (hang declared, site not shown)")

    def test_window_holds_a_whole_dump(self):
        self.assertGreaterEqual(mutate_ci.EVIDENCE_LINES, 302)


def planted(d, mutants, targets=None):
    """A mutant list in `d` (each mutant: name → its own targets, None = no `targets` key) and the file they mutate."""
    rows = []
    for name, own in mutants:
        m = dict(id=name + " planted", file="f.txt", old="alpha", new="ALPHA")
        if own is not None:
            m["targets"] = own
        rows.append(m)
    with open(os.path.join(d, "m.py"), "w") as f:
        f.write("MUTANTS = %r\n" % rows + ("" if targets is None else "TARGETS = %r\n" % targets))
    with open(os.path.join(d, "f.txt"), "w") as f:
        f.write("alpha\n")


def cli(d, tool, *args):
    env = dict(os.environ, GITHUB_ACTIONS="true", MUTATE_CI_NO_REACH="1")     # CI's setting: no Julia pin
    env.pop("MUTATE_SHARD", None)
    env.pop("MUTATE_OUT", None)
    return subprocess.run([sys.executable, "-I", "-B", os.path.join(HERE, tool)] + list(args), cwd=d, env=env,
                          capture_output=True, text=True, timeout=120)


class BaselineCoversEveryTarget(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.d = tmp.name

    def read(self, *path):
        with open(os.path.join(self.d, *path)) as f:
            return f.read()

    def refused(self, r, *pairs):
        self.assertNotEqual(r.returncode, 0, r.stdout)
        self.assertNotIn("Traceback", r.stderr)
        self.assertIn("refused", r.stderr)
        for name, target in pairs:
            self.assertIn("\n  %s: %s" % (name, target), r.stderr)

    # plan
    def test_plan_refuses_an_outside_target_naming_each_mutant_and_file(self):
        planted(self.d, [("M1", ["a.jl"]), ("M2", ["a.jl", "b.jl"]), ("M3", ["c.jl"])], ["a.jl"])
        r = cli(self.d, "mutate_ci.py", "plan", "m.py")
        self.refused(r, ("M2", "b.jl"), ("M3", "c.jl"))
        self.assertNotIn("M1: ", r.stderr)
        self.assertNotIn("M2: a.jl", r.stderr)
        self.assertEqual(r.stdout, "")                  # nothing for $GITHUB_OUTPUT

    def test_plan_judges_the_whole_list_whatever_the_ids_select(self):
        planted(self.d, [("M1", ["a.jl"]), ("M2", ["b.jl"])], ["a.jl"])
        self.refused(cli(self.d, "mutate_ci.py", "plan", "m.py", "M1"), ("M2", "b.jl"))

    def test_plan_refuses_own_targets_in_a_list_without_TARGETS(self):
        planted(self.d, [("M1", ["a.jl"])])
        self.refused(cli(self.d, "mutate_ci.py", "plan", "m.py"), ("M1", "a.jl"))

    def test_plan_passes_a_covered_list(self):
        planted(self.d, [("M1", ["b.jl"]), ("M2", None), ("M3", ["a.jl", "b.jl"])], ["a.jl", "b.jl"])
        r = cli(self.d, "mutate_ci.py", "plan", "m.py")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("count=3\n", r.stdout)
        self.assertIn("targets=a.jl b.jl\n", r.stdout)

    def test_plan_refuses_a_matrix_over_256_and_passes_256(self):
        planted(self.d, [("M%d" % i, None) for i in range(mutate_ci.MATRIX_MAX + 1)])
        r = cli(self.d, "mutate_ci.py", "plan", "m.py")
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("257 mutants in the matrix", r.stderr)
        self.assertNotIn("Traceback", r.stderr)
        self.assertEqual(r.stdout, "")
        planted(self.d, [("M%d" % i, None) for i in range(mutate_ci.MATRIX_MAX)])
        r = cli(self.d, "mutate_ci.py", "plan", "m.py")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("count=256\n", r.stdout)

    def test_plan_passes_no_TARGETS_and_no_own_targets(self):
        planted(self.d, [("M1", None), ("M2", None)])
        r = cli(self.d, "mutate_ci.py", "plan", "m.py")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("targets=\n", r.stdout)

    # one: its TARGET… are the set `baseline` is given (a manual `targets` input replaces the list's TARGETS)
    def test_one_refuses_a_narrower_command_line_than_the_list_and_leaves_the_file(self):
        planted(self.d, [("M1", ["sh:false"])], ["sh:false"])
        self.assertEqual(cli(self.d, "mutate_ci.py", "plan", "m.py").returncode, 0)     # the list itself is covered
        r = cli(self.d, "mutate_ci.py", "one", "m.py", "M1", "20", "sh:true")
        self.refused(r, ("M1", "sh:false"))
        self.assertEqual(self.read("f.txt"), "alpha\n")
        self.assertFalse(os.path.exists(os.path.join(self.d, "mutation-out")))          # no verdict record

    def test_one_refuses_own_targets_with_no_command_line_target(self):
        planted(self.d, [("M1", ["sh:false"])], ["sh:false"])
        self.refused(cli(self.d, "mutate_ci.py", "one", "m.py", "M1", "20"), ("M1", "sh:false"))
        self.assertEqual(self.read("f.txt"), "alpha\n")

    def test_one_runs_a_covered_mutant_on_its_own_targets_only(self):
        planted(self.d, [("M1", ["sh:false"])], ["sh:true", "sh:false"])
        r = cli(self.d, "mutate_ci.py", "one", "m.py", "M1", "20", "sh:true", "sh:false")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn('"verdict": "caught"', self.read("mutation-out", "M1.json"))
        self.assertNotIn("=== sh:true", self.read("mutation-out", "M1.log"))

    def test_one_gives_a_mutant_without_own_targets_the_command_line(self):
        planted(self.d, [("M1", None)])
        r = cli(self.d, "mutate_ci.py", "one", "m.py", "M1", "20", "sh:false")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("=== sh:false: exit 1", self.read("mutation-out", "M1.log"))

    # an EMPTY own list: refused by all three, never read as "the command line's" or as "no target to run"
    def test_empty_is_a_targets_key_that_names_nothing(self):
        rows = [dict(id="N%d x" % i, targets=v) for i, v in enumerate(([], (), None, "", ["a.jl"]))]
        self.assertEqual(empty_targets(rows + [dict(id="NOKEY x")]), ["N0", "N1", "N2", "N3"])

    def test_plan_refuses_an_empty_own_list_naming_each_mutant(self):
        planted(self.d, [("M1", ["a.jl"]), ("M2", []), ("M3", None), ("M4", [])], ["a.jl"])
        for ids in ((), ("M1",)):                     # the whole list, whatever the IDS select
            r = cli(self.d, "mutate_ci.py", "plan", "m.py", *ids)
            self.refused(r, ("M2", "`targets` is empty"), ("M4", "`targets` is empty"))
            self.assertNotIn("M1: ", r.stderr)
            self.assertNotIn("M3: ", r.stderr)
            self.assertEqual(r.stdout, "")

    def test_one_refuses_an_empty_own_list_and_leaves_the_file(self):
        planted(self.d, [("M1", [])], ["sh:false"])
        self.refused(cli(self.d, "mutate_ci.py", "one", "m.py", "M1", "20", "sh:false"), ("M1", "`targets` is empty"))
        self.assertEqual(self.read("f.txt"), "alpha\n")
        self.assertFalse(os.path.exists(os.path.join(self.d, "mutation-out")))          # no verdict record

    # the local driver: its baselines run the command line's targets
    def drive(self, *args):
        os.makedirs(os.path.join(self.d, ".warm"), exist_ok=True)
        return cli(self.d, "mutate_drive.py", self.d, os.path.join(self.d, "m.py"), *args)

    def test_drive_refuses_before_the_baseline(self):
        planted(self.d, [("M1", ["sh:false"])])
        r = self.drive("sh:touch ran")
        self.refused(r, ("M1", "sh:false"))
        self.assertFalse(os.path.exists(os.path.join(self.d, "ran")))
        self.assertNotIn("baseline", r.stdout)
        self.assertEqual(self.read("f.txt"), "alpha\n")

    def test_drive_refuses_an_empty_own_list_before_the_baseline(self):
        planted(self.d, [("M1", [])])
        r = self.drive("sh:touch ran")
        self.refused(r, ("M1", "`targets` is empty"))
        self.assertFalse(os.path.exists(os.path.join(self.d, "ran")))
        self.assertNotIn("SURVIVED", r.stdout)
        self.assertNotIn("baseline", r.stdout)
        self.assertEqual(self.read("f.txt"), "alpha\n")

    def test_drive_judges_the_selected_mutants_and_runs_a_covered_one(self):
        planted(self.d, [("M1", ["sh:! grep -q ALPHA f.txt"]), ("M2", ["sh:false"])])
        r = self.drive("sh:! grep -q ALPHA f.txt", "--", "M1")
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("1 of 1 caught", r.stdout)
        self.refused(self.drive("sh:! grep -q ALPHA f.txt", "--", "M1", "M2"), ("M2", "sh:false"))


LISTS = os.path.join(HERE, "mutants")
# Floors, so a run over a wrong or emptied directory cannot pass. Measured 2026-11-29: 197 lists, 5881 mutants, 5797 of
# them with own targets. Lower a floor only with the reason written here.
LEAST_LISTS, LEAST_MUTANTS, LEAST_OWN = 197, 5000, 5000


def check_lists(directory):
    """Every `*.py` of `directory` through `mutate_ci.covered_list`, the rule `plan` runs on a list: the tool's own load
    and its own `refuse_outside` over the whole list against the list's TARGETS. Returns (lists passed, their mutants,
    those with own targets, failures). A list that does not load, for whatever reason, or holds no mutant, is a
    failure: none is skipped. `plan`'s other check, no blank in a target (its matrix output is blank-separated), is not
    this rule: a list whose `sh:` target has blanks is run by tools/mutate_drive.py."""
    lists = mutants = own = 0
    failures = []
    for name in sorted(n for n in os.listdir(directory) if n.endswith(".py")):
        path = os.path.join(directory, name)
        try:
            rows = mutate_ci.covered_list(path)[0]
        except (Exception, SystemExit) as e:
            failures.append("%s: %s: %s" % (path, type(e).__name__, e))
            continue
        if not rows:
            failures.append("%s: no mutant" % path)
            continue
        if len(rows) > mutate_ci.MATRIX_MAX:
            failures.append("%s: %d mutants, a matrix holds at most %d jobs" % (path, len(rows), mutate_ci.MATRIX_MAX))
            continue
        lists += 1
        mutants += len(rows)
        own += sum(1 for m in rows if "targets" in m)
    return lists, mutants, own, failures


def nameless_targets(directory, root):
    """(list, target) for each name in a list's TARGETS that is neither `sh:<command>` nor a file below `root`. Such a
    run has no verdict: the baseline is red before the first mutant. A list that does not load is `check_lists`'s."""
    out = []
    for name in sorted(n for n in os.listdir(directory) if n.endswith(".py")):
        try:
            targets = mutate_ci.covered_list(os.path.join(directory, name))[1]
        except (Exception, SystemExit):
            continue
        out += [(name, t) for t in targets if not t.startswith("sh:") and not os.path.isfile(os.path.join(root, t))]
    return out


class EveryListHoldsToTheTargetRule(unittest.TestCase):
    def hold(self, directory, least_lists, least_mutants, least_own):
        """THE ASSERTION, the same one for the repository's lists and for the planted ones."""
        lists, mutants, own, failures = check_lists(directory)
        if failures:
            self.fail("%d mutant list(s) of %s fail:\n%s" % (len(failures), directory, "\n".join(failures)))
        self.assertGreaterEqual(lists, least_lists, "too few lists in %s" % directory)
        self.assertGreaterEqual(mutants, least_mutants, "too few mutants in %s" % directory)
        self.assertGreaterEqual(own, least_own, "too few mutants with own targets in %s" % directory)

    def test_every_list_of_the_repository(self):
        self.hold(LISTS, LEAST_LISTS, LEAST_MUTANTS, LEAST_OWN)

    def test_every_target_of_the_repository_names_a_file(self):
        self.assertEqual(nameless_targets(LISTS, os.path.dirname(HERE)), [])

    def test_a_planted_target_with_no_file_is_named(self):
        text = 'TARGETS = ["a.jl", "gone.jl", "sh:true x"]\nMUTANTS = [{"id": "G1 x"}]\n'
        d = self.plant(planted=text)
        open(os.path.join(d, "a.jl"), "w").close()
        self.assertEqual(nameless_targets(d, d), [("planted.py", "gone.jl")])

    def plant(self, **lists):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        for name, text in lists.items():
            with open(os.path.join(tmp.name, name + ".py"), "w") as f:
                f.write(text)
        return tmp.name

    GOOD = 'MUTANTS = [{"id": "G1 x", "targets": ["a.jl"]}]\nTARGETS = ["a.jl"]\n'
    # each planted bad list, and what the failure must name beside the list: the mutant and the file, or the cause
    BAD = {
        "outside": ('MUTANTS = [{"id": "M2 x", "targets": ["a.jl", "b.jl"]}]\nTARGETS = ["a.jl"]\n', "\n  M2: b.jl"),
        "empty": ('MUTANTS = [{"id": "M3 x", "targets": []}]\nTARGETS = ["a.jl"]\n', "\n  M3: `targets` is empty"),
        "raises": ('raise RuntimeError("planted")\n', "RuntimeError: planted"),
        "syntax": ('MUTANTS = [\n', "SyntaxError"),
        "nomutants": ('TARGETS = []\n', "KeyError: 'MUTANTS'"),
        "exits": ('raise SystemExit(0)\n', "SystemExit: 0"),
        "nothing": ('MUTANTS = []\n', "no mutant"),
        "toomany": ('MUTANTS = [%s]\nTARGETS = []\n' % ", ".join('{"id": "T%d x"}' % i for i in range(257)), "257 mutants, a matrix holds at most 256 jobs"),
    }

    def test_a_planted_bad_list_fails_it_naming_list_mutant_and_file(self):
        for name, (text, shown) in self.BAD.items():
            with self.subTest(name):
                d = self.plant(good=self.GOOD, **{name: text})
                with self.assertRaises(AssertionError) as got:
                    self.hold(d, 1, 1, 1)             # the floors are met by the good list: only the bad one fails it
                msg = str(got.exception)
                self.assertIn("1 mutant list(s) of", msg)
                self.assertIn(os.path.join(d, name + ".py") + ": ", msg)
                self.assertIn(shown, msg)
                self.assertNotIn("good.py", msg)

    def test_a_good_directory_passes_and_each_floor_can_fail(self):
        d = self.plant(good=self.GOOD)
        self.hold(d, 1, 1, 1)
        for floors in ((2, 1, 1), (1, 2, 1), (1, 1, 2)):
            with self.subTest(floors), self.assertRaises(AssertionError):
                self.hold(d, *floors)
        with self.assertRaises(AssertionError):        # an empty directory is no pass
            self.hold(self.plant(), LEAST_LISTS, LEAST_MUTANTS, LEAST_OWN)


class AnnotateFitsTheNoticeLimit(unittest.TestCase):
    """`annotate` packs verdicts.md into at most ANNOTATIONS_MAX notices: 167 long caught rows fit (THRA26 needed 11 parts, run
    50727854257), a non-caught row keeps its full text, and a table that cannot fit still returns 1."""

    def run_annotate(self, lines):
        with tempfile.TemporaryDirectory() as d, open(os.path.join(d, "verdicts.md"), "w") as f:
            f.write("\n".join(lines) + "\n")
            f.flush()
            old = mutate_ci.OUT
            mutate_ci.OUT = d
            try:
                import contextlib
                import io
                buf = io.StringIO()
                with contextlib.redirect_stdout(buf):
                    rc = mutate_ci.annotate([])
                return rc, buf.getvalue()
            finally:
                mutate_ci.OUT = old

    def test_many_long_caught_rows_fit_and_a_survivor_keeps_its_text(self):
        long = "x" * 600
        rows = ["| A-M%d | caught | 10 s | what it breaks | %s |" % (i, long) for i in range(167)]
        rows.append("| A-M999 | SURVIVED | 10 s | what | " + long + " |")
        rc, out = self.run_annotate(rows)
        self.assertEqual(rc, 0)
        self.assertIn(long, out)                      # the survivor's full text
        self.assertEqual(out.count(long), 1)          # and only that one

    def test_a_table_of_hundreds_of_caught_rows_names_them_by_id(self):
        long = "x" * 600
        rows = ["| A-M%d | caught | 10 s | what it breaks | %s |" % (i, long) for i in range(300)]
        rows.insert(5, "| A-E1 | EQUIVALENT (declared) | 10 s | what | " + long + " |")
        rc, out = self.run_annotate(rows)
        self.assertEqual(rc, 0)
        self.assertEqual(out.count(long), 1)          # the one row that is not caught, in full
        for i in range(300):
            self.assertRegex(out, r"caught: A-M%d(%%0A|\n)" % i)

    def test_a_table_that_cannot_fit_still_fails(self):
        long = "x" * 600
        rows = ["| A-M%d | SURVIVED | 10 s | what | %s |" % (i, long) for i in range(167)]
        rc, _ = self.run_annotate(rows)
        self.assertEqual(rc, 1)


class TheWorkloadIsOffForAMutant(unittest.TestCase):
    """The configuration of a mutation run (audit D-1714 item 1), through the REAL command lines, in a planted tree that
    carries the package's name. `julia` is a stand-in on PATH: asked to precompile it notes the preference it finds, given
    a target it runs it with bash. No Julia is started."""
    PREFS = '[Other]\nflag = "x"\n\n[LogicKernel]\nkept = 7\nprecompile_workload = true\n'

    def setUp(self):
        t = tempfile.TemporaryDirectory()
        self.addCleanup(t.cleanup)
        self.d = os.path.realpath(t.name)
        for x in ("src", "bin", "test"):
            os.makedirs(os.path.join(self.d, x))
        self.put("Project.toml", 'name = "LogicKernel"\n')
        self.put("src/a.jl", "A\n")
        self.put("src/precompile_workload.jl", "W\n")
        self.put("test/a.jl", "grep -q A src/a.jl && grep -q W src/precompile_workload.jl || { echo Test Failed at test/a.jl:1; exit 1; }\n")
        self.put("m.py", "TARGETS = ['test/a.jl']\nMUTANTS = [\n"
                 "    dict(id='A1 a', file='src/a.jl', old='A', new='B'),\n"
                 "    dict(id='W1 the workload', file='src/precompile_workload.jl', old='W', new='V'),\n"
                 "    dict(id='A2 a comment', file='src/a.jl', old='A', new='A A'),\n]\n")
        self.put("bin/julia", "#!/bin/bash\ncase \"$*\" in\n"
                 "*Pkg.precompile*) echo \"build $(grep precompile_workload LocalPreferences.toml)\" >> builds ;;\n"
                 "*) bash \"${@: -1}\" ;;\nesac\n")
        os.chmod(os.path.join(self.d, "bin/julia"), 0o755)

    def put(self, name, text):
        with open(os.path.join(self.d, name), "w") as f:
            f.write(text)

    def get(self, name):
        with open(os.path.join(self.d, name)) as f:
            return f.read()

    def ci(self, *args, **env):
        e = {k: v for k, v in os.environ.items() if k not in ("MUTANTS", "IDS", "MUTATE_WORKLOAD")}
        e.update(GITHUB_ACTIONS="true", MUTATE_CI_POLL_S="0.05", MUTATE_CI_NO_REACH="1",
                 PATH=os.path.join(self.d, "bin") + ":" + os.environ["PATH"], **env)
        return subprocess.run([sys.executable, os.path.join(HERE, "mutate_ci.py")] + list(args), cwd=self.d, env=e,
                              capture_output=True, text=True, timeout=60)

    def record(self, name):
        return json.loads(self.get("mutation-out/%s.json" % name))

    def battery(self, *names):
        base = self.ci("baseline", "20", "test/a.jl", MUTANTS="m.py", IDS=" ".join(names))
        self.assertEqual(base.returncode, 0, base.stderr)
        for n in names:
            src = {f: self.get(f) for f in ("src/a.jl", "src/precompile_workload.jl")}
            self.assertEqual(self.ci("one", "m.py", n, "20", "test/a.jl").returncode, 0)
            for f, text in src.items():
                self.put(f, text)
        return self.ci("collect", "m.py", str(len(names)), *names)

    def test_an_ordinary_mutant_and_its_baseline_build_without_the_workload(self):
        self.put("LocalPreferences.toml", self.PREFS)
        r = self.battery("A1")
        self.assertEqual(r.returncode, 0, r.stdout)
        self.assertEqual(self.get("builds"), "build precompile_workload = false\n" * 2)
        self.assertEqual(self.record("A1")["workload"], "off")
        self.assertEqual(list(self.record("baseline")["configs"]), ["off"])
        self.assertIn("Configuration: precompile workload **off**, baseline exit 0", r.stdout)
        self.assertNotIn("### Mutants of", r.stdout)
        self.assertEqual(self.get("LocalPreferences.toml"), self.PREFS)            # put back, byte for byte

    def test_a_test_file_of_xpce_is_run_by_its_driver(self):
        os.makedirs(os.path.join(self.d, "packages/xpce/test"))
        self.put("packages/xpce/test/test_h2.jl", "echo Test Failed at the file itself: 1; exit 1\n")
        self.put("packages/xpce/test/on_package.jl",
                 "[ \"$LOGICKERNEL_XPCE_TEST\" = h2 ] && grep -q A src/a.jl || { echo Test Failed at test_h2.jl:1; exit 1; }\n")
        self.put("m.py", self.get("m.py").replace("test/a.jl", "packages/xpce/test/test_h2.jl"))
        t = "packages/xpce/test/test_h2.jl"
        self.assertEqual(self.ci("baseline", "20", t, MUTANTS="m.py", IDS="A1").returncode, 0)
        self.assertEqual(self.ci("one", "m.py", "A1", "20", t).returncode, 0)
        self.assertEqual(self.record("A1")["verdict"], "caught")

    def test_a_mutant_of_the_workload_file_has_it_on_its_own_baseline_and_its_own_table(self):
        r = self.battery("A1", "W1")
        self.assertEqual(r.returncode, 0, r.stdout)
        self.assertEqual([ln[-5:].strip() for ln in self.get("builds").splitlines()], ["false", "true", "false", "true"])
        self.assertEqual(list(self.record("baseline")["configs"]), ["off", "on"])
        self.assertEqual((self.record("W1")["workload"], self.record("W1")["verdict"]), ("on", "caught"))
        first, own = r.stdout.split("### Mutants of src/precompile_workload.jl")
        self.assertTrue("| A1 | caught" in first and "| W1 |" not in first and "| W1 | caught" in own, r.stdout)
        self.assertFalse(os.path.exists(os.path.join(self.d, "LocalPreferences.toml")))      # there was none

    def test_a_verdict_without_a_baseline_of_its_configuration_blocks(self):
        self.ci("baseline", "20", "test/a.jl")                                     # no MUTANTS: "off" alone
        self.ci("one", "m.py", "W1", "20", "test/a.jl")
        r = self.ci("collect", "m.py", "1", "W1")
        self.assertEqual(r.returncode, 1, r.stdout)
        self.assertIn("| W1 | NO VERDICT (no baseline with the workload on) |", r.stdout)

    def test_a_row_may_ask_for_the_workload(self):
        self.put("m.py", self.get("m.py").replace("id='A1", "workload='on', id='A1", 1))
        self.assertIn("workload='on'", self.get("m.py"))
        self.ci("baseline", "20", "test/a.jl", MUTANTS="m.py", IDS="A1")
        self.ci("one", "m.py", "A1", "20", "test/a.jl")
        self.assertEqual(self.get("builds"), "build precompile_workload = true\n" * 2)
        self.assertEqual((self.record("A1")["workload"], self.record("A1")["verdict"]), ("on", "caught"))
        r = self.ci("collect", "m.py", "1", "A1")
        self.assertEqual(r.returncode, 0, r.stdout)
        self.put("m.py", self.get("m.py").replace("workload='on'", "workload='yes'"))
        r = self.ci("one", "m.py", "A1", "20", "test/a.jl")
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("expected on or off", r.stdout + r.stderr)

    def test_a_workload_mutant_judged_with_the_workload_off_blocks(self):
        self.ci("baseline", "20", "test/a.jl")
        self.ci("one", "m.py", "W1", "20", "test/a.jl", MUTATE_WORKLOAD="off")
        r = self.ci("collect", "m.py", "1", "W1")
        self.assertEqual(r.returncode, 1, r.stdout)
        self.assertIn("| W1 | NO VERDICT (the workload's own mutant, judged with it off) |", r.stdout)

    def test_both_runs_the_list_twice_and_compares_by_name(self):
        r = self.ci("both", "m.py", "20", "A1", "A2")
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual([ln.split(" = ")[1] for ln in self.get("builds").splitlines()], ["false"] * 3 + ["true"] * 3)
        self.assertIn("**2 of 2 the same by name", r.stdout)
        self.assertEqual(self.get("src/a.jl"), "A\n")
        # a target that sees the configuration: the verdicts differ, by name
        self.put("test/a.jl", "grep -q true LocalPreferences.toml || grep -qx A src/a.jl || { echo Test Failed at test/a.jl:1; exit 1; }\n")
        r = self.ci("both", "m.py", "20", "A1")
        self.assertEqual(r.returncode, 1, r.stdout + r.stderr)
        self.assertRegex(r.stdout, r"\| A1 \| caught \| SURVIVED \|.*\*\*NO\*\*")

    def test_compare_needs_a_mutant_on_each_side_and_every_name(self):
        for side, names in (("x", ["M1", "M2"]), ("y", ["M1"]), ("z", [])):
            os.makedirs(os.path.join(self.d, side))
            self.put(side + "/baseline.json", json.dumps(dict(name="baseline", exit=0)))
            for n in names:
                self.put("%s/%s.json" % (side, n), json.dumps(dict(name=n, verdict="caught", seconds=1)))
        self.assertEqual(self.ci("compare", "x", "x").returncode, 0)
        r = self.ci("compare", "x", "y")
        self.assertEqual(r.returncode, 1)
        self.assertIn("| M2 | caught | MISSING |", r.stdout)
        self.assertEqual(self.ci("compare", "x", "z").returncode, 2)
        self.put("x/baseline.json", json.dumps(dict(name="baseline", exit=1)))
        self.assertEqual(self.ci("compare", "x", "x").returncode, 1)

    def test_the_preference_is_written_and_nothing_else(self):
        for text in ("", self.PREFS, '[Other]\nflag = "x"', "[LogicKernel]\nkept = 7\n\n[Other]\nprecompile_workload = true\n"):
            for mode in ("off", "on"):
                self.put("LocalPreferences.toml", text)
                mutate_drive.set_workload(self.d, mode)
                want = tomllib.loads(text)
                want.setdefault("LogicKernel", {})["precompile_workload"] = mode == "on"
                self.assertEqual(tomllib.loads(self.get("LocalPreferences.toml")), want)
        self.put("LocalPreferences.toml", "LogicKernel = {kept = 7}\n")               # a form it cannot edit: refused, unchanged
        with self.assertRaises(SystemExit):
            mutate_drive.set_workload(self.d, "off")
        self.assertEqual(self.get("LocalPreferences.toml"), "LogicKernel = {kept = 7}\n")

    def test_the_local_driver_runs_each_kind_between_its_own_baselines(self):
        os.makedirs(os.path.join(self.d, ".warm"))
        os.makedirs(os.path.join(self.d, "tools"))
        self.put("tools/warm.sh", "#!/bin/bash\n[ \"$1\" = restart ] && { echo \"restart $(grep precompile_workload LocalPreferences.toml)\" >> builds; exit 0; }\nbash \"$2\"\n")
        os.chmod(os.path.join(self.d, "tools/warm.sh"), 0o755)
        r = subprocess.run([sys.executable, os.path.join(HERE, "mutate_drive.py"), self.d, "m.py", "test/a.jl", "--", "W1", "A1"],
                           cwd=self.d, env={k: v for k, v in os.environ.items() if not k.startswith("MUTATE_")},
                           capture_output=True, text=True, timeout=60)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual([ln for ln in r.stdout.splitlines() if "baseline exit" in ln],
                         ["%sbaseline exit 0 (precompile workload %s)" % (f, w) for w in ("off", "on") for f in ("", "final ")])
        self.assertEqual([ln.split("\t")[0::3] for ln in self.get("verdicts.tsv").splitlines()], [["A1", "off"], ["W1", "on"]])
        self.assertEqual(self.get("builds"), "restart precompile_workload = false\n")    # from the default, on; back on is no change
        self.assertFalse(os.path.exists(os.path.join(self.d, "LocalPreferences.toml")))


if __name__ == "__main__":
    unittest.main(verbosity=1)
