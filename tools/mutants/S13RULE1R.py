# ORIGINAL: S13RULE1R's mutant list: no swipl-devel counterpart.
# Mutation battery of the notes whose reason was no reason (test/core_lang/test_s13rule1r_wb.jl).
# Format: tools/mutate_drive.py's. Run once, in CI. NOT RUN: every KILL is an EXPECTATION read off the test rows, none observed.
TW = "test/core_lang/test_s13rule1r_wb.jl"
GS = "test/core_lang/test_g1gc_safe_points.jl"
TARGETS = [TW, GS]
MUTANTS = [
    dict(id="S13RULE1R-G1 the head of a goal clause is its predicate's (KILL `$call`)", file="src/pl-comp.jl", targets=[TW],
         old="    if (clause.flags & GOAL_CLAUSE) != 0\n        return PL_unify_atom(", new="    if false\n        return PL_unify_atom("),
    dict(id="S13RULE1R-F1 argument(N) may not collect (KILL g56: the site is not recorded)", file="src/pl-trace.jl", targets=[GS],
         old="ensureGlobalSpace(ld, 0, ALLOW_GC, :prolog_frame_attribute)", new="ensureGlobalSpace(ld, 0)"),
    dict(id="S13RULE1R-P1 the frame of a continuation keeps its record's old profiler node (KILL `prof_node == 0`)", file="src/pl-cont.jl", targets=[TW],
         old="    f.prof_node = 0                                             # fr->prof_node = NULL (O_PROFILE): the record is a reused one\n", new=""),
]
