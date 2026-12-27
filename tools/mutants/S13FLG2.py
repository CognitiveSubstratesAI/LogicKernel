# S13FLG2: the flags `engines` and `emacs_inferior_process`.
F = "test/core_lang/test_s13flg2_swipl.jl"
P = "test/core_lang/test_prolog_flag_swipl.jl"
T = "test/core_lang/test_s13ttyc_swipl.jl"          # the other PL_initialise! caller
TARGETS = [F, P, T]
PF = "src/os/pl-prologflag.jl"


def m(id, old, new, targets, file):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


ENG = 'setPrologFlag(gd, "engines", FT_BOOL, true, 0)'

MUTANTS = [
    m("S13FLG2-A engines is not defined (KILL 'the booted copy has engines'; the pinned list)",
      ENG, "nothing", [F, P], PF),
    m("S13FLG2-B engines is false (KILL 'the flags of a PL_initialise!d database == swipl')",
      ENG, 'setPrologFlag(gd, "engines", FT_BOOL, false, 0)', [F, P], PF),
    m("S13FLG2-C the boot does not run setupGNUEmacsInferiorMode (KILL 'the booted copy has ... emacs_inferior_process')",
      "    setupGNUEmacsInferiorMode(gd, ld)                             # pl-init.c:1603",
      "    nothing                                                       # pl-init.c:1603", [F, P], "src/pl-qlf.jl"),
    m("S13FLG2-D PL_initialise! does not run setupGNUEmacsInferiorMode (KILL '... without and under Emacs': under Emacs)",
      "    setupGNUEmacsInferiorMode(gd, ld)                              # :1603",
      "    nothing                                                        # :1603", [F, T], "src/pl-init.jl"),
]
