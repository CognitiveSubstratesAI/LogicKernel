# ORIGINAL: S13BRK1's mutant list: no swipl-devel counterpart.
# Mutation battery of assert_term!'s PL_CREATE_THREAD_LOCAL (src/pl-comp.jl). Format: tools/mutate_drive.py's. Run once, in CI. NOT RUN: every
# KILL is an EXPECTATION read off test/core_lang/test_comp3_swipl.jl (c10), none observed.
T = "test/core_lang/test_comp3_swipl.jl"
TARGETS = [T, "test/core_lang/test_thr_t14_class_a_swipl.jl", "test/db/test_assert_swipl.jl"]
COMP = "src/pl-comp.jl"
MUTANTS = [
    dict(id="S13BRK1-TL1 assert_term! does not make the new predicate thread-local (KILL `c10`: the flags)",
         file=COMP, targets=TARGETS,
         old="            setAttrDefinition(ld, proc.definition, P_THREAD_LOCAL, true)\n",
         new="            nothing\n"),
    dict(id="S13BRK1-TL2 assert_term! sets the attribute on a defined predicate too (KILL `c10`: the error of modifying a static procedure is raised)",
         file=COMP, targets=TARGETS,
         old="    if flags != 0 && !isDefinedProcedure(gd, proc) ",
         new="    if flags != 0 "),
]
