# ORIGINAL: S13ODD's mutant list: no swipl-devel counterpart.
# tools/mutants/S13ODD.py: destroyLocalDefinitions (src/pl-thread.jl, pl-thread.c:8045-8086) on the record of thread 1 before
# `_set_main_engine!` enters it. Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`.
# TARGETS (D-0238): the function has no caller in src/; test_thr_t14_class_a_swipl.jl r08 is the only file that exercises it.
# Verdicts: written for the battery, not yet run (NOT RUN).
TARGETS = ["test/core_lang/test_thr_t14_class_a_swipl.jl", "test/core_lang/test_s13rows12_wb.jl"]
F = "src/pl-thread.jl"
MUTANTS = [
    dict(id="S13ODD-1 destroyLocalDefinitions: thread 1's record is read for its own data only (KILL test_s13rows12_wb.jl)",
         file=F, targets=TARGETS[1:],
         old="tld = info === nothing ? nothing : _acquire_ldata(ld, info)",
         new="tld = info === nothing ? nothing : info.thread_data"),
    dict(id="S13ODD-2 destroyLocalDefinitions: no thread's cell is unregistered (KILL r08, both chains)",
         file=F, targets=TARGETS,
         old="tld === nothing || unregisterLocalDefinition(def, tld)",
         new="tld === nothing || nothing"),
]
