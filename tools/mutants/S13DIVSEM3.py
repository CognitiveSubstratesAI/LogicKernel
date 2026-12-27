# ORIGINAL: S13DIVSEM3's mutant list — no swipl-devel counterpart.
# tools/mutants/S13DIVSEM3.py — the mutation battery of S13DIVSEM3 (packages/semweb: turtle.jl's names, rdf_db*.jl against
# rdf_db.c). Format: tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
TTL = ["test/library/test_s13ttl2_wb.jl"]
RDF = ["test/library/test_s13rdf34_swipl.jl", "test/library/test_s13rdf16_wb.jl", "test/library/test_s13rdf30_wb.jl",
       "test/library/test_s13rdf15_wb.jl", "test/library/test_s13rdf31_wb.jl"]
TARGETS = TTL + RDF
F = "packages/semweb/turtle.jl"
D = "packages/semweb/"

MUTANTS = [
    dict(id="DIVSEM3-1 a name is not cut at 255 bytes", file=F, targets=TTL,
         old="    SsnprintfX(buf, 256, fm, args...)\n",
         new="    SsnprintfX(resize!(buf, 1024), 1024, fm, args...)\n"),
    dict(id="DIVSEM3-2 a finalized triple stays on the lingering count", file=D + "rdf_db_gc.jl", targets=RDF,
         old="    @atomic db.lingering -= 1\n", new=""),
    dict(id="DIVSEM3-3 a lingering triple is not finalized", file=D + "rdf_db_hash.jl", targets=RDF,
         old="deferred_finalize(db.defer_all, t)", new="deferred_free(db.defer_all, t)"),
    dict(id="DIVSEM3-4 a predicate counts no triple", file=D + "rdf_db.jl", targets=RDF,
         old="    @atomic p.triple_count += 1\n", new="    @atomic p.triple_count += 0\n"),
    dict(id="DIVSEM3-5 the triples of an unknown graph", file=D + "rdf_db_info.jl", targets=RDF,
         old="v = src === nothing ? 0 : @atomic src.triple_count", new="v = src === nothing ? 1 : @atomic src.triple_count"),
]
