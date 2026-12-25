# ORIGINAL: S13CIFIX8's mutant list: no swipl-devel counterpart.
# tools/mutants/S13CIFIX8.py: the source repairs of the step S13CIFIX8 (the rows left of the second CI run of the joined tree): the chain of the
# counted mutexes starts as the L_* table (src/pl-thread.jl initPrologThreads!).
# Run ONCE, in CI. Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`. NOT RUN.
# TARGETS (audit D-0238): every test file that reaches the mutated code.
MUTEXES = [
    "test/core_lang/test_s13procps_swipl.jl",
    "test/core_lang/test_thr_a20_swipl.jl",
    "test/core_lang/test_thr_a22_swipl.jl",
    "test/core_lang/test_thr_t13_class_a_swipl.jl",
]
TARGETS = MUTEXES

TH = "src/pl-thread.jl"

MUTANTS = [
    dict(id="S13CIFIX8-1 initPrologThreads!: the chain of the counted mutexes stays empty (KILL the fork testset: m in gd.thread.mutexes; the L_MUTEX line)",
         file=TH, targets=MUTEXES,
         old="    link_mutexes(gd)                                # link_mutexes(): the L_* table is the chain (pl-thread.c:1051)\n",
         new=""),
]
