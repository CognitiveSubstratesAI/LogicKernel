# tools/mutants/S13RDF34.py — the mutation battery of the semweb numeric matching, monitor, duplicate, pattern,
# graph, unify and update code of packages/semweb. Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
W34 = "test/library/test_s13rdf34_wb.jl"
P34 = "test/library/test_s13rdf34_swipl.jl"
T30 = "test/library/test_s13rdf30_wb.jl"
T32 = "test/library/test_s13rdf32_swipl.jl"
TARGETS = [W34, P34, T30, T32]
G = "packages/semweb/rdf_db_gc.jl"
A = "packages/semweb/rdf_db_args.jl"
S = "packages/semweb/rdf_db_search.jl"

MUTANTS = [
    dict(id="RDF34-1 ge takes only smaller stored values", file=G, targets=TARGETS,
         old="how == STR_MATCH_GE && return cmp_xsd_info(ld, np, lex.atom, nv, v.string) <= 0",
         new="how == STR_MATCH_GE && return cmp_xsd_info(ld, np, lex.atom, nv, v.string) < 0"),
    dict(id="RDF34-2 a pattern without a value matches nothing", file=G, targets=TARGETS,
         old="p.string == 0 && return true", new="p.string == 0 && return false"),
    dict(id="RDF34-3 a monitor outside the mask is called", file=S, targets=TARGETS,
         old="if (cb.mask & mask) != 0", new="if true"),
    dict(id="RDF34-4 a raising monitor does not stop the broadcast", file=S, targets=TARGETS,
         old="                return false\n            else\n                PL_close_query(ld, qid)",
         new="                return true\n            else\n                PL_close_query(ld, qid)"),
    dict(id="RDF34-5 the earlier duplicate is not marked", file=A, targets=TARGETS,
         old="                d.is_duplicate = true\n", new=""),
    dict(id="RDF34-6 the duplicate count is not cleared", file=A, targets=TARGETS,
         old="            @atomic db.duplicates = 0\n", new=""),
    dict(id="RDF34-7 an unknown predicate is an error", file=A, targets=TARGETS,
         old="rc != 1 && return rc", new="rc != 1 && return -1"),
    dict(id="RDF34-8 the line of a graph is dropped", file=A, targets=TARGETS,
         old="return false\n        t.line = line % UInt32",
         new="return false\n        t.line = UInt32(NO_LINE)"),
    dict(id="RDF34-9 a failed unification keeps its bindings", file=A, targets=TARGETS,
         old="        PL_discard_foreign_frame(ld, fid)\n        return 0",
         new="        PL_close_foreign_frame(ld, fid)\n        return 0"),
    dict(id="RDF34-10 inversed names the predicate itself", file=A, targets=TARGETS,
         old='codeunits("inverse_of"), 1,', new='codeunits("inverse"), 1,'),
    dict(id="RDF34-11 update looks at the graph too", file=S, targets=TARGETS,
         old="if match_triples(ld, db, p, t, q, UInt8(MATCH_EXACT))\n",
         new="if match_triples(ld, db, p, t, q, UInt8(MATCH_EXACT | MATCH_SRC))\n"),
]
