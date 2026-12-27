# ORIGINAL: the mutant list of S13THIN3, logic that lacked under a marker (pl-h*.c to pl-r*.c, os/) - no swipl-devel counterpart. NOTHING
# was run when this list was written. Each id names the testset that kills it.
#   tools/mutate.sh run tools/mutants/S13THIN3.py
TH = "test/core_lang/test_s13thin3_swipl.jl"
LB = "test/core_lang/test_lb7_swipl.jl"
RB = "test/db/test_recb.jl"
TARGETS = [TH, LB, RB]
I = "src/pl-init.jl"
R = "src/pl-rec.jl"
OD = " (KILL parseCommandLineOptions: -d topic)"
RX = " (KILL recorded_external: a record of another word length or version is reported)"


def m(id, file, old, new, targets):
    return dict(id=id, file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m("S13THIN3-1 `-d topic` is ignored" + OD, I, "                prolog_debug_from_string(gd, ld, argv0[k], 1)\n", "", [TH, LB]),
    m("S13THIN3-2 `-d topic` passes over an unknown topic" + OD, I, "prolog_debug_from_string(gd, ld, argv0[k], 1)",
      "prolog_debug_from_string(gd, ld, argv0[k], -2)", [TH, LB]),
    m("S13THIN3-3 the word length is not reported" + RX, R,
      '            _qlf_Sdprintf!(ld, "PL_recorded_external(): Incompatible word-length ($bits)\\n")\n', "", [TH, RB]),
    m("S13THIN3-4 the two word lengths are exchanged" + RX, R, "(m & REC_32) != 0 ? 32 : 64", "(m & REC_32) != 0 ? 64 : 32", [TH, RB]),
]
