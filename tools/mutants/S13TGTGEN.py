# ORIGINAL: S13TGTGEN's mutant list — the default of the flag gc_generational (src/os/pl-prologflag.jl; swipl 11.1.0: true).
# Format: tools/mutate_drive.py's.
TARGETS = ['test/core_lang/test_s13tgtn_flags_swipl.jl']
MUTANTS = [
    dict(id='S13TGTGEN-M1 gc_generational is off by default (KILL: row t_f00, and the collector\'s bit)', file='src/os/pl-prologflag.jl',
         old='    setPrologFlag(gd, "gc_generational", FT_BOOL, true, PLFLAG_GC_GENERATIONAL)\n',
         new='    setPrologFlag(gd, "gc_generational", FT_BOOL, false, PLFLAG_GC_GENERATIONAL)\n'),
]
