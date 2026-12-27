# ORIGINAL: S13TTL2's mutant list — no swipl-devel counterpart.
# tools/mutants/S13TTL2.py — the mutation battery of S13TTL2 (packages/semweb/turtle.c, the statement parser). Format:
# tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13ttl2_wb.jl"]
TARGETS = T
F = "packages/semweb/turtle.jl"

MUTANTS = [
    dict(id="TTL-1 case is not ignored", file=F, targets=T,
         old="n1 = i <= length(s1) ? Int(lowercase(Char(s1[i]))) : 0",
         new="n1 = i <= length(s1) ? Int(s1[i]) : 0"),
    dict(id="TTL-2 a collection ends without rdf:nil", file=F, targets=T,
         old="rc = ttl_got_next_triple(ld, ts, prev, ttl_RESOURCE(ts, RDF_NIL_INDEX))",
         new="rc = true"),
    dict(id="TTL-3 a comma does not continue the object list", file=F, targets=T,
         old="ttl_next(ts) && continue\n            return false",
         new="ttl_next(ts)\n            return false"),
    dict(id="TTL-4 a typed literal is read as plain", file=F, targets=T,
         old="rc = ttl_got_typed_triple(ld, ts, ttl_bufSize(text) - 1, text, r)",
         new="rc = ttl_got_plain_triple(ld, ts, length(text) - 1, text)"),
    dict(id="TTL-5 a graph body does not set the graph", file=F, targets=T,
         old="ttl_set_graph(ld, ts, r, nothing)\n                return",
         new="return"),
    dict(id="TTL-6 GRAPH needs no graph name", file=F, targets=T,
         old="ttl_set_subject(ld, ts, r, nothing)\n\n        graph_keyword_seen && return ttl_NO_GRAPH(ld, ts)\n",
         new="ttl_set_subject(ld, ts, r, nothing)\n\n"),
    dict(id="TTL-7 SPARQL PREFIX asks for a dot", file=F, targets=T,
         old="ttl_prefix_directive(ld, ts, false)",
         new="ttl_prefix_directive(ld, ts, true)"),
    dict(id="TTL-8 a clause needs no dot", file=F, targets=T,
         old='return ttl_syntax_error(ld, ts, "End of statement expected")',
         new="return true"),
]
