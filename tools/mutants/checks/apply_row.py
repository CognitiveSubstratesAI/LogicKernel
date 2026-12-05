#!/usr/bin/env python3
# ORIGINAL: LogicKernel's own mutation tooling; no swipl-devel counterpart.
# tools/mutants/checks/apply_row.py: apply ONE row of a mutant list (the harness's own rule: `old` occurs exactly once and differs
# from `new`) to a tree, or restore its file with `git checkout`.   apply_row.py TREE LIST.py ID_PREFIX apply|restore
import os
import runpy
import subprocess
import sys

tree, lst, pre, mode = sys.argv[1:5]
rows = [m for m in runpy.run_path(os.path.join(tree, lst))["MUTANTS"] if m["id"].split()[0] == pre]
assert len(rows) == 1, "row %s: %d matches" % (pre, len(rows))
m = rows[0]
path = os.path.join(tree, m["file"])
if mode == "apply":
    s = open(path).read()
    assert s.count(m["old"]) == 1 and m["old"] != m["new"], "row %s: old occurs %d times" % (pre, s.count(m["old"]))
    open(path, "w").write(s.replace(m["old"], m["new"]))
    print("applied", pre, "to", m["file"])
else:
    subprocess.check_call(["git", "-C", tree, "checkout", "--", m["file"]])
    print("restored", m["file"])
