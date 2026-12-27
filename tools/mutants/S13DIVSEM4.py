# tools/mutants/S13DIVSEM4.py — the mutation battery of the repairs of S13DIVSEM4 in packages/semweb.
# Format: tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
# The failed broadcasts are in S13RDFMON.py.
W31 = "test/library/test_s13rdf31_wb.jl"
P32 = "test/library/test_s13rdf32_swipl.jl"
P34 = "test/library/test_s13rdf34_swipl.jl"
M17 = "test/core_lang/test_s13mut17.jl"
TARGETS = [W31, P32, P34, M17]
D = "packages/semweb/rdf_db.jl"
A = "packages/semweb/rdf_db_admin.jl"

MUTANTS = [
    dict(id="DIVSEM4-1 an inverse search on the subject keeps its index", file=D, targets=[M17],
         old="    BY_O,                                       # BY_S\n",
         new="    BY_S,                                       # BY_S\n"),
    dict(id="DIVSEM4-2 transitive/1 with no Boolean closes the query", file=A, targets=TARGETS,
         old="        val === nothing && return nothing\n", new="        val === nothing && return false\n"),
    dict(id="DIVSEM4-3 a property of no predicate closes the query", file=A, targets=TARGETS,
         old="p === nothing && return FFALSE  # `q` stays open, as in C",
         new="p === nothing && (close_query(ld, db, q); return FFALSE)"),
    dict(id="DIVSEM4-4 the last property closes the query", file=A, targets=TARGETS,
         old="            state.prop < length(predicate_key) && return PL_retry_address(k)\n",
         new="            state.prop < length(predicate_key) && return PL_retry_address(k)\n"
             "            close_query(ld, db, q)\n"),
    dict(id="DIVSEM4-5 the walker of bf_expand is not the state's", file=A, targets=TARGETS,
         old="        tw = state.cursor                           # next_sub_property() rewinds it\n",
         new="        tw = triple_walker(0, 0, 0, nothing, nothing, nothing)\n"),
]
