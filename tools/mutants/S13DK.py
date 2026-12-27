# ORIGINAL: S13DK's mutant list: no swipl-devel counterpart.
# tools/mutants/S13DK.py: the registration rows of the foreign predicates that had code (src/pl-ext.jl, src/pl-proc.jl, src/pl-thread.jl,
# src/pl-trace.jl). Run ONCE, in CI. Format: tools/mutate_drive.py's (as S13BD.py). NOT RUN. Every `old` was counted once by a text count.
# TARGETS (audit D-0238): the boot-image guard reads every row's presence and flags; the trace and thread files read their tables;
# the w2b, leftrows and index files run the predicates' functions.
TARGETS = [
    "test/db/test_boot_image_swipl.jl",
    "test/core_lang/test_trace1e_registration.jl",
    "test/core_lang/test_event_threads_off_swipl.jl",
    "test/core_lang/test_thr_t7_class_a_swipl.jl",
    "test/core_lang/test_wam2b_swipl.jl",
    "test/core_lang/test_leftrows12.jl",
    "test/db/test_index_leftrows15.jl",
    "test/core_lang/test_pro2.jl",
    "test/core_lang/test_s13rows12_wb.jl",
]
MUTANTS = [
    dict(id="S13DK-1 current_functor/2 loses PL_FA_NONDETERMINISTIC (KILL test_s13rows12_wb.jl)",
         file="src/pl-ext.jl", targets=TARGETS[-1:],
         old='PL_extension("current_functor", 2, pl_current_functor, PL_FA_NONDETERMINISTIC),',
         new='PL_extension("current_functor", 2, pl_current_functor, 0x00),'),
    dict(id="S13DK-2 !/0 loses PL_FA_ISO (KILL: the boot-image row flags)",
         file="src/pl-ext.jl", targets=TARGETS,
         old='PL_extension("!", 0, pl_metacut, PL_FA_ISO),',
         new='PL_extension("!", 0, pl_metacut, 0x00),'),
    dict(id="S13DK-3 $spy/1 loses the transparent flag (KILL: the boot-image row flags)",
         file="src/pl-ext.jl", targets=TARGETS,
         old='PL_extension("\\$spy", 1, pl_spy, PL_FA_TRANSPARENT),',
         new='PL_extension("\\$spy", 1, pl_spy, 0x00),'),
    dict(id="S13DK-4 prolog_choice_attribute/3 is bound to the skip-level function (KILL test_s13rows12_wb.jl)",
         file="src/pl-trace.jl", targets=TARGETS[-1:],
         old='"prolog_choice_attribute", 3, pl_prolog_choice_attribute3_va, PL_FA_VARARGS',
         new='"prolog_choice_attribute", 3, pl_prolog_skip_level2_va, PL_FA_VARARGS'),
    dict(id="S13DK-5 thread_property/2 loses PL_FA_NONDETERMINISTIC (KILL test_s13rows12_wb.jl)",
         file="src/pl-thread.jl", targets=TARGETS[-1:],
         old='        PL_FA_VARARGS | PL_FA_NONDETERMINISTIC | PL_FA_ISO\n    ),\n    PL_extension("thread_exit"',
         new='        PL_FA_VARARGS | PL_FA_ISO\n    ),\n    PL_extension("thread_exit"'),
    dict(id="S13DK-6 $candidate_indexes/3 loses the transparent flag (KILL: the boot-image row flags)",
         file="src/pl-proc.jl", targets=TARGETS,
         old='"\\$candidate_indexes", 3, pl_candidate_indexes3_va,\n        PL_FA_VARARGS | PL_FA_TRANSPARENT',
         new='"\\$candidate_indexes", 3, pl_candidate_indexes3_va,\n        PL_FA_VARARGS'),
]
