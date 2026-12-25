# tools/mutants/S13RDF16.py — the mutation battery of the graphs, literals, literal table and triple hash of
# packages/semweb/rdf_db.c (packages/semweb/rdf_db_hash.jl).
# Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T16 = "test/library/test_s13rdf16_wb.jl"
TARGETS = [T16]
F = "packages/semweb/rdf_db_hash.jl"

MUTANTS = [
    dict(id="RDF16-1 the graph table is never doubled", file=F, targets=TARGETS,
         old="            resize_graph_table(db)\n", new=""),
    dict(id="RDF16-2 an erased graph is not revived", file=F, targets=TARGETS,
         old="                g.erased = false\n", new=""),
    dict(id="RDF16-3 graphs are collected however few are erased", file=F, targets=TARGETS,
         old="if db.graphs.erased > 10 + db.graphs.count ÷ 2", new="if db.graphs.erased > 0"),
    dict(id="RDF16-4 the enumeration shows erased graphs", file=F, targets=TARGETS,
         old="while g === nothing || (g.erased && (@atomic g.triple_count) == 0)", new="while g === nothing"),
    dict(id="RDF16-5 a triple is not counted in its graph", file=F, targets=TARGETS,
         old="    @atomic src.triple_count += 1\n", new=""),
    dict(id="RDF16-6 a copy takes no reference", file=F, targets=TARGETS,
         old="    lit.references += UInt32(1)\n    @assert lit.references != 0\n", new=""),
    dict(id="RDF16-7 xsd:string differs from no type", file=F, targets=TARGETS,
         old="    id2 == 0 && ID_ATOM(id1) == _xsd_string_atom(ld) && return true\n", new=""),
    dict(id="RDF16-8 the double sorts before the equal integer", file=F, targets=TARGETS,
         old='elseif a1 > a2\n            1\n        else\n            -1\n', new='elseif a1 > a2\n            1\n        else\n            1\n'),
    dict(id="RDF16-9 a numeric literal sorts after the others", file=F, targets=TARGETS,
         old="rc = nt1 != XSD_NONNUMERIC ? -1 : 1", new="rc = nt1 != XSD_NONNUMERIC ? 1 : -1"),
    dict(id="RDF16-10 an equal literal is not shared", file=F, targets=TARGETS,
         old="            shared_literal = data.payload\n            shared_literal.references += UInt32(1)\n",
         new="            shared_literal = data.payload\n"),
    dict(id="RDF16-11 a reset hash keeps its size", file=F, targets=TARGETS,
         old="    @atomic hash.bucket_count = hash.bucket_preinit\n", new=""),
    dict(id="RDF16-12 a lingering triple is not counted", file=F, targets=TARGETS,
         old="        @atomic db.lingering += 1\n", new=""),
]
