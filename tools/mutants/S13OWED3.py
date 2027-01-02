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

# The file that caught each row (GitHub run 53087199194, 31 December 2026; its starting run was cut at the job's limit, with every file of
# the list to run): a row runs that file alone. The rows of _NOT_REACHED were cut before a verdict; they run the files named there.
_CAUGHT_BY = {
    'test/core_lang/test_framewatch_swipl.jl': (
        'FW-D3', 'FW-D5', 'FW-D6', 'FW-L4', 'FW-T4',
    ),
    'test/core_lang/test_q10b_swipl.jl': (
        'Q10B-B9', 'Q10B-B10', 'Q10B-G2', 'Q10B-A10',
    ),
    # S13OWED9: test_thr_b1_swipl.jl waits for ever under T11-M2; its testsets b16 stand in a file of their own
    'test/core_lang/test_s13owed9_b16_wb.jl': (
        'T11-M2',
    ),
    'test/core_lang/test_thr_t11_class_a_swipl.jl': (
        'T11-M1', 'T11-M5',
    ),
    'test/files/test_reload_swipl.jl': (
        'RELOAD-15',
    ),
    'test/library/test_s13sigos_swipl.jl': (
        'S13SPAN-B3',
    ),
}
_NOT_REACHED = [
    ([
        'test/core_lang/test_thr_t11_class_a_swipl.jl',
        'test/core_lang/test_thr_b1_swipl.jl',
    ], (
        'T11-M3', 'T11-M4',
    )),
]
_FILES = {i: [t] for t, v in _CAUGHT_BY.items() for i in v} | {i: t for t, v in _NOT_REACHED for i in v}
MUTANTS = [dict(r, targets=_FILES.get(str(r["id"]).split()[0], r.get("targets") or TARGETS)) for r in MUTANTS]
assert set(_FILES) <= {str(r["id"]).split()[0] for r in MUTANTS}
TARGETS = list(dict.fromkeys(t for r in MUTANTS for t in r["targets"]))
