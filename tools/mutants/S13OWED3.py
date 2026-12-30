# STEP S13OWED3: the fault rows that are still owed, in ONE list, so one push decides them. No row is written anew: each is read
# from the list that holds it (its `old`, `new` and targets), so a row is spelled in one place. The behaviour each test states is
# swipl 11.1.0's (af9e2e7e).
#   (1) the gaps of the fifth upload's landing note whose tests S13R1110R, -S and -T wrote and no fault has seen;
#   (2) the older lists whose rows were fitted to moved lines and had no counted run: O1A2 (O1A holds the same rows with 55 more
#       target files on 14 of them, a run that GitHub's 100 minutes do not hold), Q10B, S13CIFIX17, S13LEAFM2_TIME, S13SPAN,
#       THR-T11.
# TARGETS: each row has all the files its own list gives it.
import pathlib
import runpy

_DIR = pathlib.Path(__file__).resolve().parent


def _rows(name, ids=None):
    ns = runpy.run_path(str(_DIR / f"{name}.py"))
    rows = [dict(r, targets=list(r.get("targets") or ns["TARGETS"])) for r in ns["MUTANTS"]]
    if ids is None:
        return rows
    by_name = {r["id"].split()[0]: r for r in rows}
    return [by_name[i] for i in ids]


MUTANTS = (
    _rows("AV3", ["AV3-W2"])
    + _rows("G1E", ["G1E-trim-global-room-gt-0"])
    + _rows("FRAMEWATCH", ["FW-D3", "FW-D5", "FW-D6", "FW-L4", "FW-T4"])
    + _rows("LB2c", ["LB2-75", "LB2-75b"])
    + _rows("PROC6", ["PROC6-destroy-codes-kept"])
    + _rows("RELOAD", ["RELOAD-8", "RELOAD-15"])
    + _rows("CSTACK1", ["CSTACK1-08", "CSTACK1-32"])
    + _rows("SYNC10121I", ["SYI-X1"])
    + _rows("O1A2")
    + _rows("Q10B")
    + _rows("S13CIFIX17")
    + _rows("S13LEAFM2_TIME")
    + _rows("S13SPAN")
    + _rows("THR-T11")
)
TARGETS = sorted({t for r in MUTANTS for t in r["targets"]})
