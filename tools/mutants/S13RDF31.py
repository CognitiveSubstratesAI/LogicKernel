# tools/mutants/S13RDF31.py — the mutation battery of the administration, statistics and search of
# packages/semweb/rdf_db.c (rdf_db_admin.jl, rdf_db_info.jl, rdf_db_cursor.jl, rdf_db_query.jl). Format:
# tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T31 = "test/library/test_s13rdf31_wb.jl"
TI = "test/library/test_s13rdf27_install.jl"
TARGETS = [T31, TI]
A = "packages/semweb/rdf_db_admin.jl"
I = "packages/semweb/rdf_db_info.jl"
C = "packages/semweb/rdf_db_cursor.jl"
Q = "packages/semweb/rdf_db_query.jl"

MUTANTS = [
    dict(id="RDF31-1 symmetric is the existence of an inverse", file=A, targets=TARGETS,
         old="PL_BOOL, p.inverse_of === p\n", new="PL_BOOL, p.inverse_of !== nothing\n"),
    dict(id="RDF31-2 transitive is answered before inverse_of", file=A, targets=TARGETS,
         old="    :inverse_of,\n    :transitive,\n", new="    :transitive,\n    :inverse_of,\n"),
    dict(id="RDF31-4 the object branch factor of the sub properties is the direct one", file=A, targets=TARGETS,
         old="bf = object_branch_factor(ld, db, p, q, DISTINCT_SUB)",
         new="bf = Float64(object_branch_factor(ld, db, p, q, DISTINCT_DIRECT)) + 1.0"),
    dict(id="RDF31-5 the enumeration of the statistics skips a key", file=I, targets=TARGETS,
         old="    (:searched_nodes, 1),\n    (:duplicates, 1),\n", new="    (:duplicates, 1),\n    (:searched_nodes, 1),\n"),
    dict(id="RDF31-6 duplicates are answered when not up to date", file=I, targets=TARGETS,
         old="        db.duplicates_up_to_date || return false\n", new=""),
    dict(id="RDF31-7 the C string keeps what follows the NUL", file=I, targets=TARGETS,
         old="String(n === nothing ? copy(s) : s[1:(n - 1)])", new="String(copy(s))"),
    dict(id="RDF31-8 an optimize threshold of 20 is taken", file=I, targets=TARGETS,
         old="if 0 <= value < 20\n                db.hash[index + 1].optimize_threshold",
         new="if 0 <= value <= 20\n                db.hash[index + 1].optimize_threshold"),
    dict(id="RDF31-9 average_chain_len succeeds", file=I, targets=TARGETS,
         old='            PL_domain_error(ld, "average_chain_len", arg)\n            return FFALSE\n', new=""),
    dict(id="RDF31-10 reset is allowed inside a transaction", file=I, targets=TARGETS,
         old="if q.depth > 0 || q.transaction !== nothing", new="if q.depth > 0"),
    dict(id="RDF31-11 reset keeps the count of erased and created triples", file=I, targets=TARGETS,
         old="    db.created = 0\n    db.erased = 0\n", new=""),
    dict(id="RDF31-12 a duplicate is answered twice", file=C, targets=TARGETS,
         old="!t.is_duplicate && db.duplicates_up_to_date && return true", new="return true"),
    dict(id="RDF31-13 a search with a source drops duplicates", file=C, targets=TARGETS,
         old="    if state.src == 0                                         # with source, we report\n",
         new="    if true\n"),
    dict(id="RDF31-14 sub properties are not walked", file=C, targets=TARGETS,
         old="(state.flags & MATCH_SUBPROPERTY) != 0 || return false", new="return false"),
    dict(id="RDF31-15 the prefetched triple is forgotten", file=C, targets=TARGETS,
         old="                        state.prefetched = u2\n", new=""),
    dict(id="RDF31-16 the complexity of an unknown predicate is one", file=Q, targets=TARGETS,
         old="return PL_unify_integer(ld, complexity, 0) ? FTRUE : FFALSE",
         new="return PL_unify_integer(ld, complexity, 1) ? FTRUE : FFALSE"),
    dict(id="RDF31-17 the complexity of an unindexed pattern counts erased triples", file=Q, targets=TARGETS,
         old="c = db.created - db.erased                      # = total", new="c = db.created + 1                              # = total"),
]
