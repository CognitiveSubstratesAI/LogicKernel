#!/usr/bin/env python3
# ORIGINAL: no swipl-devel counterpart — the tests of tools/upstream_measure.py (the upstream test-file measure, CI workflow
# .github/workflows/upstream.yml). Run as `python3 -I tools/test_upstream_measure.py` (or tools/test_upstream_measure.sh).
# Python only: no Julia, no swipl, no network, about ten seconds. SAVED real outputs of the VM run RESULT_88b83b5e (kernel main
# 88b83b5e) in tools/fixtures/upstream/{swipl,kernel}/: a file that passes, a partial one, a run-error, no tests, a load-error,
# a kernel that ran fewer tests than swipl, and a swipl that does not pass every test itself. Every other case is built here:
# a fake swipl and a fake worker (the seams UPSTREAM_SWIPL and UPSTREAM_WORKER_CMD) stand in for the two programs, one worker
# file hangs past its limit and one dies, so the supervisor's timeout, restart and note paths run for real.
# Both sides of every guard: a passing and a failing file, a complete gather and one with a missing shard, a clean baseline
# comparison and one with a gained and a lost file. The committed baseline (evidence/upstream_baseline.tsv) is held to the VM's
# numbers: 191 files, 179 where swipl passes every test, 77 of them on the kernel, 4642 and 2820 tests.
import io
import json
import os
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
TOOL = os.path.join(HERE, "upstream_measure.py")
FIX = os.path.join(HERE, "fixtures", "upstream")
BASELINE = os.path.join(REPO, "evidence", "upstream_baseline.tsv")
sys.path.insert(0, HERE)
import upstream_measure as um  # noqa: E402


def slurp(path):
    with open(path) as fh:
        return fh.read()

FILES = [
    "tests/attvar/test_attvar.pl",
    "tests/GC/test_cleanup_shift.pl",
    "tests/core_lang/test_compare_cyclic.pl",
    "tests/core_lang/test_random.pl",
    "tests/tabling/test_trie_attvars.pl",
    "tests/files/test_glob.pl",
    "tests/core_lang/test_arith.pl",
]


def tool(*args, env=None):
    e = dict(os.environ)
    e.update(env or {})
    return subprocess.run([sys.executable, "-I", TOOL] + list(args), capture_output=True, text=True, env=e)


def fixture_rows(tmp, extra_files=(), notes=None):
    lst = os.path.join(tmp, "files.txt")
    with open(lst, "w") as fh:
        fh.write("\n".join(FILES + list(extra_files)) + "\n")
    nt = os.path.join(tmp, "notes.tsv")
    with open(nt, "w") as fh:
        for i, (f, n) in enumerate((notes or {}).items()):
            fh.write("%d\t%s\t%s\n" % (i + 1, f, n))
    out = os.path.join(tmp, "rows.tsv")
    r = tool("rows", "--files", lst, "--swipl-dir", os.path.join(FIX, "swipl"), "--kernel-dir", os.path.join(FIX, "kernel"),
             "--notes", nt, "--out", out)
    assert r.returncode == 0, r.stderr
    return out, json.loads(r.stdout)


class Rows(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp()

    def tearDown(self):
        shutil.rmtree(self.tmp)

    def test_numbers_of_the_saved_outputs(self):
        out, t = fixture_rows(self.tmp, ["tests/db/test_abolish.pl"], {"tests/db/test_abolish.pl": "TIMEOUT-300s"})
        # swipl passes every test in 6 of the 8 (arith: 230 of 233; abolish: no output), the kernel passes every test in one
        self.assertEqual(t, {"files": 8, "sw_all": 6, "both": 1, "sw_tests": 349, "k_tests": 48})
        rows = {r["file"]: r for r in um.read_rows(out)[0]}
        self.assertEqual(rows["tests/attvar/test_attvar.pl"]["note"], "-")
        self.assertEqual((rows["tests/GC/test_cleanup_shift.pl"]["k_passed"], rows["tests/GC/test_cleanup_shift.pl"]["k_total"]), ("9", "12"))
        self.assertTrue(um.k_all(rows["tests/attvar/test_attvar.pl"]))
        self.assertFalse(um.k_all(rows["tests/GC/test_cleanup_shift.pl"]))
        # kernel ran 30 of swipl's 33 tests, all passed: NOT a pass (compare.py needs the totals equal)
        self.assertFalse(um.k_all(rows["tests/files/test_glob.pl"]))
        self.assertTrue(um.sw_all(rows["tests/files/test_glob.pl"]))
        self.assertFalse(um.sw_all(rows["tests/core_lang/test_arith.pl"]))  # swipl 230/233

    def test_notes_are_structure_only(self):
        out, _ = fixture_rows(self.tmp, ["tests/db/test_abolish.pl"], {"tests/db/test_abolish.pl": "TIMEOUT-300s"})
        n = {r["file"]: r["note"] for r in um.read_rows(out)[0]}
        self.assertEqual(n["tests/GC/test_cleanup_shift.pl"], "3 failed, 0 skipped; first: cleanup_shift:gexcept#10 failed wrong-output")
        self.assertEqual(n["tests/core_lang/test_compare_cyclic.pl"],
                         "no summary: run-error NotPortedError: setIncomparable (LD->prolog_flag.incomparable_error)")
        self.assertEqual(n["tests/core_lang/test_random.pl"], "no summary: no-tests")
        self.assertEqual(n["tests/tabling/test_trie_attvars.pl"],
                         "no summary: load-error existence_error(procedure,'$syspreds':'$foreign_predicate_source'/2)")
        self.assertIn("kernel ran fewer tests than swipl", n["tests/files/test_glob.pl"])
        self.assertEqual(n["tests/db/test_abolish.pl"], "swipl: no summary; no summary: TIMEOUT-300s")
        for note in n.values():  # never the exception's printed type parameters or message
            self.assertNotIn("Term{", note)

    def test_error_term_and_result_note(self):
        self.assertEqual(um.error_term("throw(error(existence_error(procedure,lists:succ/2),context(lists:nth1/4,A)))"),
                         "existence_error(procedure,lists:succ/2)")
        self.assertEqual(um.error_term("wrong_error(error(existence_error(stream,A),B),error(type_error(list,x),C))"), "type_error")
        self.assertEqual(um.error_term("wrong_answer('1000'=='1,000')"), "wrong-output")
        self.assertEqual(um.result_note("LK-RESULT script passed\nLK-RESULT run-error BoundsError: attempt to access 4-element Vector at index [0]\n"),
                         "run-error BoundsError")
        self.assertEqual(um.result_note("LK-RESULT run-error global cell 553 holds 0x100: no variable"), "run-error global cell 553 holds 0x100: no variable")
        self.assertEqual(um.result_note("nothing at all"), "no output")

    def test_baseline_file_is_the_vm_run(self):
        rows, meta = um.read_rows(BASELINE)
        self.assertEqual(dict(um.totals(rows)), {"files": 191, "sw_all": 179, "both": 77, "sw_tests": 4642, "k_tests": 2820})
        self.assertTrue(any("88b83b5e" in m for m in meta))
        self.assertEqual(len({r["file"] for r in rows}), 191)
        slow = sorted(r["file"] for r in rows if "TIMEOUT" in r["note"])
        self.assertEqual(slow, ["tests/core_lang/test_resource_error.pl", "tests/db/test_abolish.pl", "tests/files/test_files.pl"])
        for r in rows:  # a row that claims a kernel pass has both counts, and the kernel counts are never larger than total
            if r["k_total"] != "-":
                self.assertLessEqual(int(r["k_passed"]), int(r["k_total"]))


def make_tree(root, files):
    for f in files:
        p = os.path.join(root, f)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, "w") as fh:
            fh.write(":- begin_tests(x).\n:- end_tests(x).\n")


class Plan(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp()
        self.up = os.path.join(self.tmp, "up")
        self.names = ["tests/a/test_%d.pl" % i for i in range(20)] + ["tests/b/test_slow.pl"]
        make_tree(self.up, self.names)
        make_tree(self.up, ["tests/xsb/test_x.pl"])  # xsb is excluded
        os.makedirs(os.path.join(self.up, "tests", "a"), exist_ok=True)
        with open(os.path.join(self.up, "tests/a/helper.pl"), "w") as fh:
            fh.write("% no unit tests here\n")
        with open(os.path.join(self.up, "tests/a/notes.txt"), "w") as fh:
            fh.write("begin_tests\n")
        with open(os.path.join(self.up, "tests/test.pl"), "w") as fh:  # as upstream's: it has tests of its own
            fh.write("testdir('a').\ntestdir('xsb') :- true.\ntestdir('no_such_dir').\n")
        os.makedirs(os.path.join(self.up, "tests", "engines", "deeper"))
        for n in ("engines/e.pl", "engines/deeper/not_globbed.pl"):
            with open(os.path.join(self.up, "tests", n), "w") as fh:
                fh.write("e.\n")
        scripts = ["tests/a/helper.pl", "tests/engines/e.pl", "tests/test.pl", "tests/xsb/test_x.pl"]
        self.all = sorted(self.names + scripts)
        rows = []
        for n in self.all[:]:
            slow = n.endswith("slow.pl")
            rows.append(um.make_row(n, "", "", "TIMEOUT-300s" if slow else "", "", 300.0 if slow else 10.0, None))
        self.base = os.path.join(self.tmp, "base.tsv")
        um.write_rows(self.base, rows)

    def tearDown(self):
        shutil.rmtree(self.tmp)

    def plan(self, shards):
        pj = os.path.join(self.tmp, "plan.json")
        r = tool("plan", "--upstream", self.up, "--baseline", self.base, "--shards", str(shards), "--plan-json", pj)
        self.assertEqual(r.returncode, 0, r.stderr)
        out = dict(l.split("=", 1) for l in r.stdout.splitlines())
        return out, json.loads(slurp(pj))

    def test_every_unit_file_once_xsb_and_non_units_out(self):
        out, plan = self.plan(4)
        self.assertEqual(out["files"], "25")
        self.assertEqual(plan["files"], self.all)
        got = [x["file"] for s in plan["shards"] for x in s["files"]]
        self.assertEqual(sorted(got), self.all)
        m = json.loads(out["matrix"])
        self.assertEqual(len(m["include"]), int(out["count"]))
        listed = [t.rsplit(":", 1)[0] for e in m["include"] for t in e["files"].split()]
        self.assertEqual(sorted(listed), self.all)

    def test_slow_file_has_the_long_limit_and_a_shard_of_its_own(self):
        out, plan = self.plan(4)
        slow = [s for s in plan["shards"] if any(x["file"].endswith("slow.pl") for x in s["files"])][0]
        self.assertEqual(len(slow["files"]), 1)  # 1200 s of weight: the others fill the other shards
        self.assertEqual(slow["files"][0]["limit"], um.SLOW_LIMIT)
        others = [x for s in plan["shards"] for x in s["files"] if not x["file"].endswith("slow.pl")]
        self.assertTrue(all(x["limit"] == um.DEFAULT_LIMIT for x in others))

    def test_a_slow_file_comes_last_in_a_shared_shard(self):
        out, plan = self.plan(1)
        self.assertEqual(len(plan["shards"]), 1)
        self.assertTrue(plan["shards"][0]["files"][-1]["file"].endswith("slow.pl"))

    def test_shard_count_is_clamped(self):
        out, _ = self.plan(500)
        self.assertEqual(out["count"], "25")  # one file per shard at most
        self.assertEqual(um.MAX_SHARDS, 48)
        files = ["tests/f%03d.pl" % i for i in range(100)]
        shards = um.split_shards(files, {f: (300, 5.0) for f in files}, 10_000)
        self.assertEqual(len(shards), 100)  # split_shards itself never makes an empty shard

    def test_balance(self):
        out, plan = self.plan(4)
        loads = sorted(sum(x["weight"] for x in s["files"]) for s in plan["shards"])
        # the slow shard (1200) apart, the other three differ by at most one file's weight (12 s)
        self.assertLessEqual(loads[2] - loads[0], 12.0)


class Scripts(unittest.TestCase):
    """A file without a plunit summary passes or fails as a whole, on both sides."""

    OK = "LK-RESULT script passed\nLK-RESULT no-tests \n"

    def test_both_pass(self):
        r = um.make_row("tests/a/s.pl", self.OK, self.OK)
        self.assertEqual((r["class"], r["sw_passed"], r["sw_total"], r["k_passed"], r["note"]), ("script", "1", "1", "1", "-"))
        self.assertTrue(um.sw_all(r) and um.k_all(r))

    def test_the_kernel_side_red(self):
        for bad in ("LK-RESULT script failed\n", "LK-RESULT run-error error(type_error(a,b),_)\n", "",
                    self.OK + "LK-RESULT load-error error(x,_)\n", self.OK + "LK-RESULT halt-called 1\n"):
            r = um.make_row("tests/a/s.pl", self.OK, bad)
            self.assertEqual((r["sw_passed"], r["k_passed"]), ("1", "0"), bad)
            self.assertFalse(um.k_all(r))
        r = um.make_row("tests/a/s.pl", self.OK, self.OK, "TIMEOUT-300s")
        self.assertEqual(r["k_passed"], "0")
        self.assertIn("TIMEOUT-300s", r["note"])

    def test_the_unicode_file_is_compared_test_by_test(self):
        f = um.MORE_HERE[0]

        def text(*rows):
            return "".join("TEST u:%s#1 %s -\n" % r for r in rows) + (
                "LK-RESULT summary total=%d passed=%d failed=%d timeout=0 blocked=0 fixme=0 skipped=0\n"
                % (len(rows), sum(s == "passed" for _, s in rows), sum(s == "failed" for _, s in rows)))

        ref, p = text(("a", "passed"), ("b", "passed")), "passed"
        r = um.make_row(f, ref, text(("a", p), ("b", p), ("c", p)))
        self.assertTrue(um.k_all(r))
        self.assertEqual((r["k_total"], r["note"]), ("2", "1 more here, passed: u:c#1"))
        self.assertFalse(um.k_all(um.make_row("tests/a/other.pl", ref, text(("a", p), ("b", p), ("c", p)))))      # no other file
        for bad in ([("a", p), ("b", p), ("c", "failed")], [("a", p), ("b", "failed"), ("c", p)], [("a", p), ("c", p)],
                    [("a", p), ("c", p), ("d", p)]):
            self.assertFalse(um.k_all(um.make_row(f, ref, text(*bad))), bad)
        self.assertEqual(um.make_row(f, ref, ref)["note"], "-")

    def test_a_test_behind_a_conditional_one_keeps_its_place(self):
        f = um.MORE_HERE[0]

        def text(*rows):
            return "".join("TEST u:%s %s -\n" % r for r in rows) + (
                "LK-RESULT summary total=%d passed=%d failed=%d timeout=0 blocked=0 fixme=0 skipped=0\n"
                % (len(rows), sum(s == "passed" for _, s in rows), sum(s == "failed" for _, s in rows)))

        p = "passed"
        ref = text(("a#1", p), ("b#2", p), ("b#3[1]", p), ("b#3[2]", p))
        r = um.make_row(f, ref, text(("a#1", p), ("new#2", p), ("b#3", p), ("b#4[1]", p), ("b#4[2]", p)))
        self.assertTrue(um.k_all(r))
        self.assertEqual(r["note"], "1 more here, passed: u:new#1")
        # the same number of tests of one name, one of them failing: not the same results
        self.assertFalse(um.k_all(um.make_row(f, ref, text(("a#1", p), ("new#2", p), ("b#3", p), ("b#4[1]", p), ("b#4[2]", "failed")))))
        # one test of the name fewer
        self.assertFalse(um.k_all(um.make_row(f, ref, text(("a#1", p), ("new#2", p), ("b#3", p), ("b#4[1]", p)))))

    def test_a_file_swipl_does_not_pass_is_never_counted(self):
        r = um.make_row("tests/a/s.pl", "LK-RESULT script failed\n", self.OK)
        self.assertEqual(r["sw_passed"], "0")
        self.assertFalse(um.sw_all(r))
        r = um.make_row("tests/a/s.pl", "", "")
        self.assertEqual(r["sw_total"], "-")

    def test_the_runner_has_its_own_class(self):
        self.assertEqual(um.make_row(um.RUNNER, self.OK, self.OK)["class"], "runner")


FAKE_SWIPL = """#!{py}
import os, shutil, sys
goal = sys.argv[sys.argv.index("-g") + 1]
path = goal.split("lk_run_test_file('")[1].split("')")[0]
flat = path[path.index("tests/") + 6:].replace("/", "__")
src = os.path.join({fix!r}, "swipl", flat + ".out")
if os.path.exists(src):
    shutil.copy(src, "/dev/stdout")
"""

FAKE_WORKER = """#!{py}
# the worker's protocol: PROGRESS HARNESS LIST START; hang on a file named *hang*, die on one named *die*
import os, shutil, sys, time
progress, harness, lst, start = sys.argv[1:5]
lines = [l.rstrip("\\n").split("\\t") for l in open(lst) if l.strip()]
for i in range(int(start), len(lines)):
    f, out = lines[i]
    with open(progress, "a") as p:
        p.write("B\\t%d\\n" % i)
    t0 = time.time()
    if "hang" in f:
        time.sleep(600)
    if "die" in f:
        os._exit(9)
    flat = f[f.index("tests/") + 6:].replace("/", "__")
    src = os.path.join({fix!r}, "kernel", flat + ".out")
    if os.path.exists(src):
        shutil.copy(src, out)
    with open(progress, "a") as p:
        p.write("E\\t%d\\t%.1f\\n" % (i, time.time() - t0))
"""


class Run(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp()
        self.up = os.path.join(self.tmp, "up")
        self.names = FILES[:3] + ["tests/x/test_hang.pl"] + FILES[3:5] + ["tests/x/test_die.pl"] + FILES[5:]
        make_tree(self.up, self.names)
        self.swipl = os.path.join(self.tmp, "swipl")
        self.worker = os.path.join(self.tmp, "worker.py")
        for path, body in ((self.swipl, FAKE_SWIPL), (self.worker, FAKE_WORKER)):
            with open(path, "w") as fh:
                fh.write(body.format(py=sys.executable, fix=FIX))
            os.chmod(path, os.stat(path).st_mode | stat.S_IXUSR)

    def tearDown(self):
        shutil.rmtree(self.tmp)

    def run_shard(self, names, limit=2, extra=()):
        out = os.path.join(self.tmp, "out")
        env = {"UPSTREAM_SWIPL": self.swipl, "UPSTREAM_WORKER_CMD": json.dumps([sys.executable, self.worker])}
        r = tool("run", "--repo", REPO, "--upstream", self.up, "--out", out, "--files",
                 " ".join("%s:%d" % (f, limit) for f in names), "--shard", "7", "--first-limit", "2", *extra, env=env)
        return r, out

    def test_timeout_and_death_are_noted_and_the_run_goes_on(self):
        r, out = self.run_shard(self.names)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        rows = {x["file"]: x for x in um.read_rows(os.path.join(out, "rows.tsv"))[0]}
        self.assertEqual(len(rows), len(self.names))
        self.assertEqual(rows["tests/x/test_hang.pl"]["note"], "swipl: no summary; no summary: TIMEOUT-2s")
        self.assertEqual(rows["tests/x/test_die.pl"]["note"], "swipl: no summary; no summary: WORKER-GONE")
        # the files after the hung one ran in the NEXT process, and the ones before it kept their results
        self.assertEqual(rows["tests/attvar/test_attvar.pl"]["k_passed"], "9")
        self.assertEqual(rows["tests/core_lang/test_random.pl"]["note"], "no summary: no-tests")
        self.assertEqual(rows["tests/files/test_glob.pl"]["k_total"], "30")
        self.assertEqual(rows["tests/core_lang/test_arith.pl"]["sw_passed"], "230")
        self.assertIn("shard 7: 9 files; swipl passes every test in 6; kernel passes every test too in 1", r.stdout)
        # one worker process per stretch: start, after the hang, after the death
        logs = sorted(p for p in os.listdir(out) if p.startswith("worker_"))
        self.assertEqual(len(logs), 3)

    def test_clean_run_is_one_worker_process(self):
        r, out = self.run_shard(FILES)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual(len([p for p in os.listdir(out) if p.startswith("worker_")]), 1)
        t = dict(um.totals(um.read_rows(os.path.join(out, "rows.tsv"))[0]))
        self.assertEqual(t, {"files": 7, "sw_all": 6, "both": 1, "sw_tests": 349, "k_tests": 48})

    def test_the_first_file_after_a_restart_gets_the_long_limit(self):
        # entries' own limit 1 s, first-limit 5 s: a 3 s file in first place survives, a later 3 s file does not
        ents = [("tests/x/a.pl", 1), ("tests/x/b.pl", 1)]
        slow = os.path.join(self.tmp, "slow_worker.py")
        with open(slow, "w") as fh:
            fh.write("import sys, time\nprog, h, lst, start = sys.argv[1:5]\nlines = [l for l in open(lst) if l.strip()]\n"
                     "for i in range(int(start), len(lines)):\n    open(prog, 'a').write('B\\t%d\\n' % i)\n    time.sleep(3)\n"
                     "    open(prog, 'a').write('E\\t%d\\t3.0\\n' % i)\n")
        os.makedirs(os.path.join(self.tmp, "o"))
        notes, secs = um.run_kernel(ents, self.up, "h", os.path.join(self.tmp, "o"), [sys.executable, slow], 5, 0, poll=0.1, log=lambda *_: None)
        self.assertEqual(notes, {"tests/x/b.pl": "TIMEOUT-1s"})  # the first (5 s limit) finished; the second (1 s) was killed
        self.assertIn("tests/x/a.pl", secs)

    def test_a_worker_that_never_starts_fails_the_shard(self):
        bad = os.path.join(self.tmp, "bad.py")
        with open(bad, "w") as fh:
            fh.write("raise SystemExit(3)\n")
        os.makedirs(os.path.join(self.tmp, "o"))
        with self.assertRaises(SystemExit):
            um.run_kernel([("tests/x/a.pl", 1)], self.up, "h", os.path.join(self.tmp, "o"), [sys.executable, bad], 5, 0, poll=0.1, log=lambda *_: None)

    def test_bad_entry_is_refused(self):
        for bad in ("tests/a.pl", "../x.pl:5", "tests/a'b.pl:5", "tests/a.txt:5"):
            r = tool("run", "--repo", REPO, "--upstream", self.up, "--out", os.path.join(self.tmp, "o"), "--files", bad)
            self.assertNotEqual(r.returncode, 0, bad)


class Gather(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp()
        out, self.t = fixture_rows(self.tmp)
        self.rows = um.read_rows(out)[0]
        self.base = os.path.join(self.tmp, "base.tsv")
        um.write_rows(self.base, self.rows, ["a baseline made of the saved outputs"])
        with open(os.path.join(self.tmp, "plan.json"), "w") as fh:
            json.dump({"files": FILES, "shards": []}, fh)

    def tearDown(self):
        shutil.rmtree(self.tmp)

    def shards(self, rows, split=3):
        d = os.path.join(self.tmp, "gathered")
        shutil.rmtree(d, ignore_errors=True)
        parts = [rows[:split], rows[split:]]
        for k, part in enumerate(parts):
            os.makedirs(os.path.join(d, "upstream-rows-%d" % k))
            if part is not None:
                um.write_rows(os.path.join(d, "upstream-rows-%d" % k, "rows.tsv"), part)
        return d

    def gather(self, d, base=None):
        summ_path = os.path.join(self.tmp, "summary.md")
        with open(summ_path, "w"):
            pass
        r = tool("gather", "--rows-dir", d, "--plan-json", os.path.join(self.tmp, "plan.json"), "--baseline", base or self.base,
                 "--summary", summ_path, "--new-baseline", os.path.join(self.tmp, "new.tsv"), "--meta", "kernel abc123")
        return r, slurp(summ_path)

    def test_complete_run_identical_to_the_baseline(self):
        r, md = self.gather(self.shards(self.rows))
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual(r.stdout.strip(), "files where swipl passes every test: 6; kernel passes every test too: 1")
        self.assertIn("`files where swipl passes every test: 6; kernel passes every test too: 1`", md)
        self.assertIn("files now passing: 0", md)
        self.assertIn("files no longer passing: 0", md)
        self.assertIn("### Files where swipl passes every test and the kernel does not: 5", md)
        self.assertIn("| GC/test_cleanup_shift.pl | 12/12 | 9/12 | 3 failed, 0 skipped; first: cleanup_shift:gexcept#10 failed wrong-output |", md)
        self.assertIn("kernel abc123", md)
        self.assertEqual(len(um.read_rows(os.path.join(self.tmp, "new.tsv"))[0]), 7)

    def test_gained_and_lost_files_against_the_baseline(self):
        new = [dict(r) for r in self.rows]
        for r in new:
            if r["file"].endswith("test_cleanup_shift.pl"):  # now passes
                r["k_passed"], r["note"] = "12", "-"
            if r["file"].endswith("test_attvar.pl"):  # no longer passes
                r["k_passed"] = "8"
        r, md = self.gather(self.shards(new))
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("files now passing: 1 — GC/test_cleanup_shift.pl", md)
        self.assertIn("files no longer passing: 1 — attvar/test_attvar.pl", md)
        self.assertIn("| attvar/test_attvar.pl | 9/9 | 8/9 |", md)
        self.assertIn("| GC/test_cleanup_shift.pl | 9/12 | 12/12 |", md)
        self.assertEqual(r.stdout.strip(), "files where swipl passes every test: 6; kernel passes every test too: 1")

    def test_a_missing_shard_is_incomplete_and_red(self):
        d = self.shards(self.rows)
        shutil.rmtree(os.path.join(d, "upstream-rows-1"))
        r, md = self.gather(d)
        self.assertEqual(r.returncode, 1)
        self.assertIn("**INCOMPLETE: 4 of 7 files have no row", md)
        self.assertIn("INCOMPLETE", r.stdout)

    def test_no_rows_at_all_is_red(self):
        d = os.path.join(self.tmp, "empty")
        os.makedirs(d)
        r, md = self.gather(d)
        self.assertEqual(r.returncode, 1)

    def test_a_run_where_swipl_passes_no_file_is_red_and_prints_both_counts_and_the_raw_list(self):
        # D-1194 (3)(a): every file has a row, the kernel side is non-empty, the oracle side is empty: red, never a comparison with nothing
        def raw(rows):  # ONE extractor for the expected raw list: the same fields the tool prints, from the rows under test
            return ["| %s | %s/%s | %s/%s |" % (r["file"], r["sw_passed"], r["sw_total"], r["k_passed"], r["k_total"]) for r in rows]

        for how in ("no-summary", "failing"):
            new = [dict(r) for r in self.rows]
            for r in new:
                if how == "no-summary":
                    r["sw_total"] = r["sw_passed"] = "-"
                else:  # swipl ran tests but fails one in every file
                    r["sw_total"], r["sw_passed"] = "5", "4"
            self.assertEqual(um.totals(new)["sw_all"], 0, how)
            self.assertTrue(any(r["k_passed"] != "-" for r in new), how)  # the kernel side is NOT empty
            r, md = self.gather(self.shards(new))
            self.assertEqual(r.returncode, 1, how + r.stdout + r.stderr)
            self.assertIn("files where swipl passes every test: 0; kernel passes every test too: 0", r.stdout)
            self.assertIn("ORACLE-EMPTY", r.stdout)
            self.assertIn("`files where swipl passes every test: 0; kernel passes every test too: 0`", md)
            for line in raw(new):
                self.assertIn(line, r.stdout.splitlines(), how)
                self.assertIn(line, md.splitlines(), how)
        # the other side: swipl passing in 6 of the 7 files is green, and the raw list is there too
        r, md = self.gather(self.shards(self.rows))
        self.assertEqual(r.returncode, 0)
        self.assertNotIn("ORACLE-EMPTY", r.stdout)
        self.assertIn("raw per-file list (7 files)", md)
        for line in raw(self.rows):
            self.assertIn(line, md.splitlines())

    def test_without_a_baseline_the_run_still_reports(self):
        r, md = self.gather(self.shards(self.rows), base=os.path.join(self.tmp, "none.tsv"))
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertNotIn("Against the baseline", md)

    def test_table_cells_cannot_break_the_row(self):
        new = [dict(r) for r in self.rows]
        new[0]["note"] = "a | b"
        new[0]["k_passed"] = "1"
        r, md = self.gather(self.shards(new))
        self.assertIn("a &#124; b", md)


class CompareRuns(unittest.TestCase):
    """D-1195 (3): two kernel runs of ONE SHA; a file whose kernel pass/fail differs is UNSTABLE and is never a gained/lost file.
    The real case: tests/tabling/test_reeval_wfs.pl is `no summary: run-error BoundsError` in the VM baseline (the committed
    evidence/upstream_baseline.tsv, 88b83b5e) and 6/6 in CI run 46867178856 of the same source (fixtures/upstream/runs: that one row)."""

    REEVAL = "tests/tabling/test_reeval_wfs.pl"

    def setUp(self):
        self.tmp = tempfile.mkdtemp()
        self.base_rows = um.read_rows(BASELINE)[0]
        self.ci_row = um.read_rows(os.path.join(FIX, "runs", "ci_46867178856_reeval.tsv"))[0][0]

    def tearDown(self):
        shutil.rmtree(self.tmp)

    def run_b(self, edit=None, name="b.tsv"):
        """The second run: the baseline's rows with the CI run's row for the reeval file (and `edit` applied to the rest)."""
        rows = [dict(self.ci_row) if r["file"] == self.REEVAL else dict(r) for r in self.base_rows]
        for r in rows:
            if edit:
                edit(r)
        path = os.path.join(self.tmp, name)
        um.write_rows(path, rows)
        return path

    def compare(self, b, a=BASELINE, base=BASELINE):
        summ_path = os.path.join(self.tmp, "summary.md")
        r = tool("compare-runs", "--a", a, "--b", b, "--baseline", base, "--summary", summ_path)
        return r, slurp(summ_path) if os.path.exists(summ_path) else ""

    def test_the_fixture_is_the_real_case(self):
        base = {r["file"]: r for r in self.base_rows}[self.REEVAL]
        self.assertEqual((base["k_total"], base["k_passed"], base["note"]), ("-", "-", "no summary: run-error BoundsError"))
        self.assertTrue(um.k_all(self.ci_row) and um.sw_all(self.ci_row))
        self.assertFalse(um.k_all(base))

    def test_the_reeval_file_is_unstable_and_not_a_gained_file(self):
        r, md = self.compare(self.run_b())
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("UNSTABLE: 1 — " + self.REEVAL, r.stdout)
        self.assertIn("UNSTABLE (kernel pass/fail differs between the runs): 1", md)
        self.assertIn("| tabling/test_reeval_wfs.pl | -/- | 6/6 |", md)
        # the other side of the same file: run b alone would count it as GAINED against the baseline, so the exclusion is what hides it
        gained = um.delta(um.read_rows(self.run_b())[0], self.base_rows)[0]
        self.assertEqual(gained, [self.REEVAL])
        self.assertIn("now passing 0; no longer passing 0", md)
        self.assertEqual(len(um.read_rows(self.run_b())[0]), 191)

    def test_identical_runs_have_no_unstable_file(self):
        r, md = self.compare(BASELINE)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("UNSTABLE: 0\n", r.stdout)
        self.assertIn("files compared: 191; UNSTABLE (kernel pass/fail differs between the runs): 0", md)

    def test_a_stable_gain_is_still_counted_next_to_an_unstable_file(self):
        def edit(r):
            if r["file"].endswith("test_cleanup_shift.pl"):  # fails in the baseline, passes in b only; a == baseline fails it too
                r["k_total"], r["k_passed"], r["note"] = r["sw_total"], r["sw_total"], "-"
        r, md = self.compare(self.run_b(edit), a=self.run_b(edit, "a.tsv"))
        # run a here is the same as run b (both carry the gains), so nothing is unstable and BOTH gains are counted
        self.assertIn("UNSTABLE: 0\n", r.stdout)
        self.assertIn("now passing 2", md)
        r, md = self.compare(self.run_b(edit))  # a = baseline: reeval AND cleanup_shift differ: both unstable, none gained
        self.assertIn("UNSTABLE: 2", r.stdout)
        self.assertIn("now passing 0", md)

    def test_same_verdict_other_counts_is_drift_not_unstable(self):
        def edit(r):
            if r["file"].endswith("test_cleanup_shift.pl"):  # 9/12 in the baseline, 8/12 here: both fail
                r["k_passed"] = "8"
        r, md = self.compare(self.run_b(edit))
        self.assertIn("UNSTABLE: 1 — " + self.REEVAL, r.stdout)
        self.assertIn("count drift (same verdict): 1", r.stdout)

    def test_an_empty_side_or_an_uncompared_file_is_red(self):
        empty = os.path.join(self.tmp, "empty.tsv")
        um.write_rows(empty, [])
        r, _ = self.compare(empty)
        self.assertEqual(r.returncode, 1)
        self.assertIn("EMPTY", r.stdout)
        short = os.path.join(self.tmp, "short.tsv")
        um.write_rows(short, self.base_rows[:-1])
        r, _ = self.compare(short)
        self.assertEqual(r.returncode, 1)
        self.assertIn("UNCOMPARED: 1 only in a, 0 only in b", r.stdout)
        r, _ = self.compare(BASELINE, a=BASELINE)  # the green side of the same two guards
        self.assertEqual(r.returncode, 0)


class Wiring(unittest.TestCase):
    """What the Julia worker and the workflow must agree on with the supervisor (neither runs here)."""

    def test_worker_speaks_the_supervisors_protocol(self):
        src = slurp(os.path.join(HERE, "upstream_worker.jl"))
        self.assertIn('"B\\t$(i - 1)"', src)
        self.assertIn('"E\\t$(i - 1)\\t', src)
        self.assertIn("LK-RESULT run-error", src)
        self.assertIn("lk_swipl_tests", src)

    def test_worker_starts_a_file_as_the_command_line_does(self):
        # the options of run_swipl (but the goal, which the worker calls itself), the OS signals, and only then the exit seam off
        src = re.sub(r"(?m)^\s*#.*$", "", slurp(os.path.join(HERE, "upstream_worker.jl")))
        run = src[src.index("function upstream_run_file("):src.index("function upstream_progress(")]
        start = re.search(r"PL_initialise!\(\s*gd, ld, (\[[^\]]*\]);\s*os_signals=true\s*\)", run)
        self.assertEqual(json.loads(start.group(1)), ["swipl", "-f", "none", "-q", "-g", "true", "-t", "halt"])
        self.assertIn('[swipl, "-f", "none", "-q", "-g", goal, "-t", "halt"]', slurp(os.path.join(HERE, "upstream_measure.py")))
        self.assertLess(start.end(), run.index("gd.halt_exit = false"))
        self.assertIn("closeOSSignals!(gd)", run[run.index("finally"):])
        # the flag `executable` is set before the start; its script starts this program with --swipl: the kernel's own main and exit status
        self.assertLess(run.index("upstream_executable!(gd, upstream_swipl_script())"), start.start())
        self.assertRegex(src, r'args\[1\] == "--swipl"\s+gd = [^\n]*\n\s+upstream_executable!\(gd, args\[2\]\)[^\n]*\n\s+status = LogicKernel\.main\([^\n]*\n\s+exit\(status\)')

    def test_the_kernel_side_reads_no_input_as_the_swipl_side(self):
        src = slurp(os.path.join(HERE, "upstream_measure.py"))
        self.assertEqual(src.count("stdin=subprocess.DEVNULL"), src.count("subprocess.Popen("))

    def test_workflow_triggers_and_hygiene(self):
        wf = slurp(os.path.join(REPO, ".github", "workflows", "upstream.yml"))
        self.assertIn("- 'upstream/**'", wf)
        self.assertNotIn("gate/", re.sub(r"(?m)^\s*#.*$", "", wf))
        self.assertNotIn("secrets.", wf)
        self.assertIn("permissions:\n  contents: read", wf)
        for line in wf.splitlines():  # every action pinned to a commit
            m = re.match(r"\s*-?\s*uses:\s*(\S+)", line)
            if m and not m.group(1).startswith("./"):
                self.assertRegex(m.group(1), r"@[0-9a-f]{40}$")
        self.assertTrue(os.path.exists(os.path.join(HERE, "swipl_tests_shim_harness.pl")))
        self.assertTrue(os.path.exists(os.path.join(HERE, "swipl_tests_shim.pl")))


if __name__ == "__main__":
    unittest.main()
