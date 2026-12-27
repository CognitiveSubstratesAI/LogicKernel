# ORIGINAL: S13BRK2's mutant list: no swipl-devel counterpart.
# Mutation battery of the supervisor S_THREAD_LOCAL (src/pl-wam.jl, src/pl-supervisor.jl, src/pl-proc.jl). Format: tools/mutate_drive.py's. Run
# once, in CI. NOT RUN: every KILL is an EXPECTATION read off test/db/test_thread_local_off_swipl.jl (TL) and test/core_lang/test_supgap1.jl (SG).
# NOT LISTED: `setGenerationFrame` left out of the instruction: the frame has the generation of the call already, so only another thread's
# transaction could tell the two apart, and no row has one.
TL = "test/db/test_thread_local_off_swipl.jl"
SG = "test/core_lang/test_supgap1.jl"
TARGETS = [TL, SG, "test/core_lang/test_thr_t14_class_a_swipl.jl", "test/core_lang/test_comp3_swipl.jl",
           "test/core_lang/test_qlfb.jl", "test/core_lang/test_s13rows12_wb.jl"]
WAM = "src/pl-wam.jl"
SUP = "src/pl-supervisor.jl"
PROC = "src/pl-proc.jl"
ARM = "    @label S_THREAD_LOCAL\n    DEF = getLocalProcDefinition(gd, ld, DEF)\n"
MUTANTS = [
    dict(id="S13BRK2-V1 S_THREAD_LOCAL runs the shared definition as a dynamic one (KILL TL tl01, tl38-tl40: no clause is found)",
         file=WAM, targets=TARGETS,
         old=ARM,
         new="    @label S_THREAD_LOCAL\n    @goto S_DYNAMIC\n"),
    dict(id="S13BRK2-V2 the frame keeps the shared predicate (KILL test_s13rows12_wb.jl: the frame's predicate)",
         file=WAM, targets=TARGETS[-1:],
         old=ARM + "    setFramePredicate(ld.frames[FR], DEF)\n",
         new=ARM),
    dict(id="S13BRK2-V3 setThreadLocalDefinition! leaves the virgin supervisor (KILL TL tl38 `s_virgin`, the white-box row)",
         file=PROC, targets=TARGETS,
         old="        def.codes = def.code_data.thread_local ",
         new="        def.codes = def.code_data.virgin "),
    dict(id="S13BRK2-V4 the thread_local block is not a shared one (KILL SG: sizeof_supervisor is 16, not 0)",
         file=SUP, targets=TARGETS,
         old="codes === cd.incr_dynamic || codes === cd.thread_local ||",
         new="codes === cd.incr_dynamic ||"),
    dict(id="S13BRK2-V5 the thread_local block holds S_DYNAMIC (KILL TL tl38, the white-box row)",
         file=SUP, targets=TARGETS,
         old="        code[S_THREAD_LOCAL, I_EXIT], ",
         new="        code[S_DYNAMIC, I_EXIT], "),
]
