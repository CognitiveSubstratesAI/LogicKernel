#!/usr/bin/env python3
# ORIGINAL: no swipl-devel counterpart — the test of tools/mutate_ci.py: the CAPTURE path of a cut (audit D-0997 (1))
# and THE BASELINE COVERS EVERY TARGET (`plan`, `one` and tools/mutate_drive.py refuse a mutant target outside the set
# the baseline runs, and an empty own list; planted lists, `sh:` targets, no Julia, through the REAL command lines),
# AND EVERY LIST OF tools/mutants/ HOLDS TO THAT RULE (each one through `mutate_ci.covered_list`; no Julia, no network).
# Run as `python3 -I tools/test_mutate_ci.py`. Pure python, no Julia: a synthetic SIGQUIT dump of about 300 lines (the loop
# frame near the top, the toplevel include chain last, the shape measured at 286-302 lines) is written to a file and read
# through the REAL `tail_lines(f, EVIDENCE_LINES)`, the call `run_target` makes for a cut's evidence; the record then goes
# through the REAL `hang_verdict`. Not re-implemented here: the tail and the verdict are mutate_ci's own functions.
import os
import subprocess
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True     # no tools/__pycache__: an untracked file voids the evidence marker (a stale .pyc would also hide an edit of the constant)
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import mutate_ci  # noqa: E402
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

    def test_a_table_that_cannot_fit_still_fails(self):
        long = "x" * 600
        rows = ["| A-M%d | SURVIVED | 10 s | what | %s |" % (i, long) for i in range(167)]
        rc, _ = self.run_annotate(rows)
        self.assertEqual(rc, 1)


if __name__ == "__main__":
    unittest.main(verbosity=1)
