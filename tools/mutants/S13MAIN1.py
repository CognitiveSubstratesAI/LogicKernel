# ORIGINAL: S13MAIN1's mutant list: no swipl-devel counterpart.
# Mutation battery of the main engine in thread 1's record (src/pl-thread.jl `_set_main_engine!`) and of its copy (src/gd_template.jl).
# Format: tools/mutate_drive.py's. Run once, in CI. NOT RUN: every KILL is an EXPECTATION read off the tests, none observed.
# TARGETS (audit D-0238): the new file and the test files that signal, query or copy the main thread's record.
T = "test/thread/test_thread_signal_main_swipl.jl"
G = "test/db/test_gd_template.jl"
TARGETS = [
    T,
    G,
    "test/thread/test_th1b_locks.jl",
    "test/core_lang/test_thr_a15_swipl.jl",
    "test/core_lang/test_thr_b1_swipl.jl",
    "test/core_lang/test_thr_rest1_class_a_swipl.jl",
    "test/core_lang/test_thr_t2_class_a_swipl.jl",
    "test/core_lang/test_thr_t4_class_a_swipl.jl",
    "test/core_lang/test_thr_t8_class_a_swipl.jl",
    "test/core_lang/test_thr_t9_class_a_swipl.jl",
    "test/core_lang/test_thr_t10_class_a_swipl.jl",
]
THR = "src/pl-thread.jl"
TPL = "src/gd_template.jl"
MUTANTS = [
    dict(id="S13MAIN1-E1 thread_create/3 does not enter the main engine (KILL `m1`: the signal finds no engine)",
         file=THR, targets=TARGETS,
         old="    _set_main_engine!(gd, ld)                           # threads[1]->thread_data, set upstream at initPrologThreads\n",
         new=""),
    dict(id="S13MAIN1-E2 a second engine replaces the first in the record (KILL `m5`)",
         file=THR, targets=TARGETS,
         old="    (main === nothing || main.thread_data !== nothing) && return nothing\n    PL_LOCK(gd, L_THREAD)\n    try\n        if main.thread_data === nothing && ld.thread_info === main\n",
         new="    main === nothing && return nothing\n    PL_LOCK(gd, L_THREAD)\n    try\n        if ld.thread_info === main\n"),
    dict(id="S13MAIN1-E3 another thread's engine is entered as the main one (KILL `m5`)",
         file=THR, targets=TARGETS,
         old="    (main === nothing || main.thread_data !== nothing) && return nothing\n    PL_LOCK(gd, L_THREAD)\n    try\n        if main.thread_data === nothing && ld.thread_info === main\n",
         new="    (main === nothing || main.thread_data !== nothing) && return nothing\n    PL_LOCK(gd, L_THREAD)\n    try\n        if main.thread_data === nothing\n"),
    dict(id="S13MAIN1-C1 the copy of a database takes the main engine with it (KILL test_gd_template `the main engine`)",
         file=TPL, targets=TARGETS,
         old="        f === :thread_data && (v = :(info.pl_tid == 1 ? nothing : $v))\n",
         new=""),
    dict(id="S13MAIN1-C2 the copy of a record is not remembered (KILL test_gd_template `the main engine`: two copies of one record)",
         file=TPL, targets=TARGETS,
         old="        stay[info] = y                                  # first: an object of the record may name the record\n",
         new=""),
]
