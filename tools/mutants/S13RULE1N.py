# ORIGINAL: S13RULE1N's mutant list: no swipl-devel counterpart.
# Mutation battery of the notes whose reason was no reason (test/core_lang/test_s13rule1n_wb.jl).
# Format: tools/mutate_drive.py's. Run once, in CI. NOT RUN: every KILL is an EXPECTATION read off the test rows, none observed.
TW = "test/core_lang/test_s13rule1n_wb.jl"
A7 = "test/core_lang/test_thr_a7_class_a_swipl.jl"
TARGETS = [TW, A7]
MUTANTS = [
    dict(id="S13RULE1N-C1 the type of a jump is read from the wrapper's code (KILL the two rows with a wrapper)", file="src/pl-trace.jl", targets=[TW, A7],
         old="            codes = innermost_supervisor(_query_gd(ld), def)[1]\n", new="            codes = def.codes\n"),
    dict(id="S13RULE1N-Y1 a spy point is set on the shared definition (KILL `mine.flags`)", file="src/pl-trace.jl", targets=[TW],
         old="        def = getProcDefinition(gd, ld, proc)           # a spy point on a thread-local predicate is this thread's\n        if (def.flags & SPY_ME) == 0", new="        def = proc.definition\n        if (def.flags & SPY_ME) == 0"),
    dict(id="S13RULE1N-Y2 nospy clears the shared definition (KILL the last `mine.flags`)", file="src/pl-trace.jl", targets=[TW],
         old="        def = getProcDefinition(gd, ld, proc)           # a spy point on a thread-local predicate is this thread's\n        if (def.flags & SPY_ME) != 0", new="        def = proc.definition\n        if (def.flags & SPY_ME) != 0"),
    dict(id="S13RULE1N-U1 the module of a definition without one is left unbound (KILL `<garbage_collected>`)", file="src/pl-comp.jl", targets=[TW],
         old="                PL_unify_atom(ld, h, mk_sym(T, Symbol(\"<garbage_collected>\")))    # ATOM_garbage_collected\n", new=""),
]
