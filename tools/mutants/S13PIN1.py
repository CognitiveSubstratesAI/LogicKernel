# ORIGINAL: S13PIN1's mutant list - no swipl-devel counterpart.
# tools/mutants/S13PIN1.py - the wrapper supervisor's hold on its clause (pl-wrap.c at af9e2e7e, new in 10.1.21): `newClauseRef` in
# `$c_wrap_predicate`, `free_wrapper_cref`, `unregisterWrappedSupervisor`. Format: tools/mutate_drive.py's. Written edit-only (no Julia ran).
# KILL: WB = the testset "the wrapper supervisor holds its clause and gives it back" of test_wrap_swipl.jl; t22 = its swipl row.
W = "test/core_lang/test_wrap_swipl.jl"
TARGETS = [W, "test/core_lang/test_struct_c.jl", "test/core_lang/test_s13agcr1_swipl.jl",
           "test/core_lang/test_s13loop2_swipl.jl", "test/core_lang/test_tabling_tb5wrap_swipl.jl"]
WR = "src/pl-wrap.jl"
AL = "src/pl-alloc.jl"
MUTANTS = [
    dict(id="S13PIN1-1 a new wrapper's supervisor does not hold its clause (KILL t22, WB: cla.references == 2)", file=WR, targets=TARGETS,
         old="                crefs = ClauseRef{T}[newClauseRef(cref.clause::Clause{T}, word(0))]", new="                crefs = ClauseRef{T}[_index_clause_ref(cref.clause::Clause{T}, word(0))]"),
    dict(id="S13PIN1-2 a replaced wrapper's new clause is not held (KILL WB: clb.references == 2)", file=WR, targets=TARGETS,
         old="            crefs[Int(codes[i + 1])] = newClauseRef(", new="            crefs[Int(codes[i + 1])] = _index_clause_ref("),
    dict(id="S13PIN1-3 the closure keeps naming the replaced clause (KILL WB: c.wrapper after wh2)", file=WR, targets=TARGETS,
         old="            (closure_of_word(gd, codes[i + 2])::closure{T}).wrapper = cref.clause   # the hold on `old` goes to the lingering cell\n", new=""),
    dict(id="S13PIN1-4 a freed supervisor does not release its clause (KILL WB: clb.references == 0)", file=WR, targets=TARGETS,
         old="            release_clause!(gd, cl, ld)                      # freeClauseRef(code2ptr(ClauseRef, codes[1]))\n", new=""),
    dict(id="S13PIN1-5 the lingering clause of a replaced wrapper is not released (KILL WB: cla.references == 0)", file=AL, targets=TARGETS,
         old="        free_wrapper_cref(object, gd, ld)\n", new=""),
]
