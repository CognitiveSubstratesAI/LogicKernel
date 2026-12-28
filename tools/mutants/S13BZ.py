# ORIGINAL: S13BZ's mutant list: no swipl-devel counterpart.
# tools/mutants/S13BZ.py: the arms of `scanAtomsRecord` (src/pl-rec.jl, pl-rec.c) added by S13BZ, and `resetProfiler`'s two
# calls (src/pl-prof.jl, pl-prof.c). Format: tools/mutate_drive.py's. Verdicts: NOT RUN.
TARGETS = ["test/core_lang/test_rec1_swipl.jl"]
R = "src/pl-rec.jl"


def m(i, old, new, file=R, targets=TARGETS):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


DICT = "            func(ATOM_dict)                                     # (*func)(ATOM_dict)\n"
EXT = "        elseif tag == PL_TYPE_EXT_ATOM || tag == PL_TYPE_EXT_WATOM\n"
INT = '        elseif tag == PL_TYPE_TAGGED_INTEGER || tag == PL_TYPE_PTRINT ||\n            tag == PL_TYPE_INTEGER\n'
MPZ = "            b.data = skipMPZOnCharp(code, b.data)\n"
MPQ = "            b.data = skipMPQOnCharp(code, b.data)\n"
FLT = ("        elseif tag == PL_TYPE_FLOAT || tag == PL_TYPE_EXT_FLOAT\n"
       "            b.data += sizeof(Float64)")
STR = "            len = fetchSizeInt(code, b)\n            b.data += len\n        elseif tag == PL_REC_VALUE"

MUTANTS = [
    m("S13BZ-1 scan: DICT calls nothing (KILL every kind: dict)", DICT, "            nothing\n"),
    m("S13BZ-2 scan: the external text atom has no arm (KILL every kind: EXT_ATOM)",
      EXT, "        elseif tag == PL_TYPE_EXT_WATOM\n"),
    m("S13BZ-3 scan: the external wide atom has no arm (KILL every kind: EXT_WATOM)",
      EXT, "        elseif tag == PL_TYPE_EXT_ATOM\n"),
    m("S13BZ-4 scan: PL_TYPE_INTEGER has no arm (KILL every kind: PL_TYPE_INTEGER)",
      INT, "        elseif tag == PL_TYPE_TAGGED_INTEGER\n"),
    m("S13BZ-5 scan: the MPZ is not skipped (KILL every kind: MPZ)", MPZ, "            nothing\n"),
    m("S13BZ-6 scan: the MPQ is skipped as an MPZ (KILL every kind: MPQ)",
      MPQ, "            b.data = skipMPZOnCharp(code, b.data)\n"),
    m("S13BZ-7 scan: the double of PL_TYPE_FLOAT has no arm (KILL every kind: FLOAT)",
      FLT, FLT.replace("tag == PL_TYPE_FLOAT || ", "")),
    m("S13BZ-8 scan: the external double has no arm (KILL every kind: EXT_FLOAT)",
      FLT, FLT.replace(" || tag == PL_TYPE_EXT_FLOAT", "")),
    m("S13BZ-9 scan: a string's bytes are not skipped (KILL every kind: STRING)",
      STR, STR.replace("b.data += len\n", "nothing\n")),
    m("S13BZ-10 scan: the external compound adds no work (KILL every kind: EXT_COMPOUND)",
      "            work += arity\n", "            work += 0\n"),
]

# resetProfiler (pl-prof.c): the walk before the tree is freed
P = "src/pl-prof.jl"
TP = ["test/core_lang/test_tail4.jl", "test/core_lang/test_prof1_swipl.jl",
      "test/core_lang/test_prof_swipl.jl", "test/core_lang/test_vmiplan1_swipl.jl"]
CLEAR = "    prof_clear_stacks(ld, ld.environment_frame, ld.BFR)\n"
UNMARK = "    unmark_stacks(ld, ld.environment_frame, ld.BFR, UInt32(FR_MARKED))\n"
MUTANTS += [
    m("S13BZ-11 resetProfiler: no prof_clear_stacks (KILL TAIL4 rows: the node pointers stay)",
      CLEAR, "", P, TP),
    m("S13BZ-12 resetProfiler: no unmark_stacks (KILL TAIL4 rows: frames stay marked)",
      UNMARK, "", P, TP),
    m("S13BZ-13 resetProfiler: the choice points are not walked (KILL TAIL4 rows)",
      CLEAR, CLEAR.replace("ld.BFR", "0"), P, TP),
]
# the baseline runs every file a mutant names (the target rule of tools/mutate_ci.py)
TARGETS = list(dict.fromkeys(TARGETS + [_f for _m in MUTANTS for _f in _m.get("targets", [])]))
