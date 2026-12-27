# tools/mutants/S13RDF30.py — the mutation battery of the semweb matching, argument conversion, monitor and update
# code of packages/semweb (rdf_db_gc.jl, rdf_db_args.jl, rdf_db_search.jl). Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T30 = "test/library/test_s13rdf30_wb.jl"
TARGETS = [T30]
G = "packages/semweb/rdf_db_gc.jl"
A = "packages/semweb/rdf_db_args.jl"
S = "packages/semweb/rdf_db_search.jl"

MUTANTS = [
    dict(id="RDF30-1 a new triple is not marked allocated", file=G, targets=TARGETS,
         old="t.allocated = true", new="t.allocated = false"),
    dict(id="RDF30-2 the tail of a bucket is not moved", file=G, targets=TARGETS,
         old="    @atomic bucket.tail = T_ID(t)\n", new=""),
    dict(id="RDF30-3 erasing keeps the duplicate count", file=G, targets=TARGETS,
         old="t.is_duplicate && (@atomic db.duplicates -= 1)", new="t.is_duplicate && (@atomic db.duplicates -= 0)"),
    dict(id="RDF30-4 lt takes the value equal to the pattern", file=G, targets=TARGETS,
         old="how == STR_MATCH_LT && return compare_literals(ld, lex, v) > 0",
         new="how == STR_MATCH_LT && return compare_literals(ld, lex, v) >= 0"),
    dict(id="RDF30-5 between drops its upper end", file=G, targets=TARGETS,
         old="            compare_literals(ld, lex, v) >= 0 && return true\n",
         new="            return true\n"),
    dict(id="RDF30-6 another object kind is taken", file=G, targets=TARGETS,
         old="plit.objtype != 0 && plit.objtype != tlit.objtype && return false", new="nothing"),
    dict(id="RDF30-7 the graph counts without MATCH_SRC", file=G, targets=TARGETS,
         old="if (flags & MATCH_SRC) != 0", new="if true"),
    dict(id="RDF30-8 a partial variable literal atom is an error", file=A, targets=TARGETS,
         old="(flags & LIT_PARTIAL) != 0 && PL_is_variable(ld, t) && return word(0)",
         new="false && return word(0)"),
    dict(id="RDF30-9 an unknown predicate is found", file=A, targets=TARGETS,
         old="p === nothing || return (1, p)", new="return (1, p)"),
    dict(id="RDF30-10 a tagged literal is typed", file=A, targets=TARGETS,
         old="        lit.qualifier = Q_LANG\n", new="        lit.qualifier = Q_TYPE\n"),
    dict(id="RDF30-11 begin and end lose their level", file=A, targets=TARGETS,
         old="PL_put_integer(ld, av, level) || return false",
         new="PL_put_integer(ld, av, 0) || return false"),
    dict(id="RDF30-12 a released snapshot is taken as anonymous", file=A, targets=TARGETS,
         old='if a !== nothing && sym_text(a) == "true"', new="if true"),
    dict(id="RDF30-13 the module of a monitor is not compared", file=S, targets=TARGETS,
         old="if cb.functor == p && cb.module_ == m", new="if cb.functor == p"),
    dict(id="RDF30-14 the joined mask keeps the old bits", file=S, targets=TARGETS,
         old="            db.joined_mask = 0\n", new=""),
    dict(id="RDF30-15 the same subject makes a new triple", file=S, targets=TARGETS,
         old="subject_id == w && return (true, nothing)", new="false && return (true, nothing)"),
]
