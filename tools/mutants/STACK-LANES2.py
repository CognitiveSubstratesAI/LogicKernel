# ORIGINAL: STACK-LANES2's combined mutant list — no swipl-devel counterpart.
# tools/mutants/STACK-LANES2.py (was STACK-LANES1.py: `mutants/STACK-LANES1` is on the remote at an older SHA; MREF-S02) — one of FOUR contiguous lists that together carry every mutant of the 18 lists of the stack (audit D-1348 (2);
# one list of 768 exceeds tools/mutate_ci.py MATRIX_MAX = 256, GitHub creates no jobs for a larger matrix). This one: CLAB2, CLAPROC2, CLAPROC2U, LEFTROWS2, LEFTROWS3, LEFTROWS4, LEFTROWS5.
# The family: STACK-LANES2 (CLAB2, CLAPROC2, CLAPROC2U, LEFTROWS2..5), STACK-LANES1B (LEFTROWS6, 7, 7D, 8, 9), STACK-LANES1C
# (LEFTROWS10..13), STACK-LANES2D (LEFTROWS15, 16). The 18 original files stay the SINGLE SOURCE: this file runs each of its groups
# (runpy, as LB4B2.py does for AUTOLOAD1.py) and takes its MUTANTS; nothing is copied. A push of the SHA to `mutants/STACK-LANES2` runs this
# list with the TARGETS below (.github/workflows/mutation.yml). TARGETS (audit D-0238) = the union of its groups' TARGETS and every
# mutant's own `targets`, in first-seen order (duplicates dropped); each mutant keeps its own `targets`. A name that two lists share
# would make the whole list invalid (mutate_ci.load: "two mutants share a name"): the check below stops at import with the names.
import os
import runpy

_HERE = os.path.dirname(os.path.abspath(__file__))
_LISTS = ["CLAB2", "CLAPROC2", "CLAPROC2U", "LEFTROWS2", "LEFTROWS3", "LEFTROWS4", "LEFTROWS5"]
MUTANTS = []
TARGETS = []
for _n in _LISTS:
    _g = runpy.run_path(os.path.join(_HERE, _n + ".py"))
    MUTANTS += _g["MUTANTS"]
    TARGETS += list(_g.get("TARGETS", []))
TARGETS = list(dict.fromkeys(TARGETS + [t for m in MUTANTS for t in m.get("targets", [])]))
_names = [m["id"].split()[0] for m in MUTANTS]
assert len(set(_names)) == len(_names), "STACK-LANES2: names shared by two lists: %s" % sorted({x for x in _names if _names.count(x) > 1})
