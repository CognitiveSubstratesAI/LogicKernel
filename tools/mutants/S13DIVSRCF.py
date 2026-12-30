# ORIGINAL: S13DIVSRCF's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13DIVSRCF.py - the departures found comparing pl-debug.c (and the files read with it) with the port. NOT run.
T = ["test/core_lang/test_s13divsrcf_swipl.jl"]
D = T + ["test/core_lang/test_misc1_swipl.jl", "test/core_lang/test_s13rules_genverify_wb.jl"]
N = T + ["test/core_lang/test_lb7_swipl.jl", "test/library/test_s13sigos_swipl.jl"]
TARGETS = D + N[1:]

MUTANTS = [
    dict(id='S13DIVSRCF-1 prolog_debug reads the topic as UTF-8', file="src/pl-debug.jl",
         old='text = PL_get_chars(ld, t, CVT_ATOM | CVT_STRING | CVT_EXCEPTION)',
         new='text = PL_cvt_i_string(ld, t)',
         targets=D),
    dict(id='S13DIVSRCF-2 --no-signals keeps the records of the OS signals', file="src/pl-init.jl",
         old='_forget_os_signal_records!(gd.signals_handlers)    # initSignals',
         new='nothing    # initSignals',
         targets=N),
    dict(id='S13DIVSRCF-3 --no-signals keeps the flagged signals', file="src/pl-setup.jl",
         old='for (sig, _) in SIGNAMES_FLAGS                          # for( ; sn->name; sn++) if ( sn->flags )',
         new='for (sig, _) in ()                                      # for( ; sn->name; sn++) if ( sn->flags )',
         targets=N),
]
