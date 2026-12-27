# tools/mutants/S13RDF15.py — the mutation battery of the predicate and cloud part of packages/semweb/rdf_db.jl.
# Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T15 = "test/library/test_s13rdf15_wb.jl"
M17 = "test/core_lang/test_s13mut17.jl"
TARGETS = [T15, M17]
F = "packages/semweb/rdf_db.jl"

MUTANTS = [
    dict(id="RDF15-1 the predicate table is never doubled", file=F, targets=TARGETS,
         old="            resize_pred_table(db)\n", new=""),
    dict(id="RDF15-2 a new predicate is not counted", file=F, targets=TARGETS,
         old="        db.predicates.count += 1\n", new=""),
    dict(id="RDF15-3 the members are not relabelled", file=F, targets=TARGETS,
         old="        p.label = UInt32(i - 1)\n        if update_hash\n",
         new="        if update_hash\n"),
    dict(id="RDF15-4 a kept hash is overwritten", file=F, targets=TARGETS,
         old="        if update_hash\n            p.hash = c1.hash\n", new="        if true\n            p.hash = c1.hash\n"),
    dict(id="RDF15-5 the alternative hashes are not counted", file=F, targets=TARGETS,
         old="        c1.alt_hash_count = newc\n", new=""),
    dict(id="RDF15-6 testbit reads the transposed bit", file=F, targets=TARGETS,
         old="    ij = m.width * i + j\n    w = ij ÷ WBITSIZE\n    bit = ij % WBITSIZE\n\n    return",
         new="    ij = m.width * j + i\n    w = ij ÷ WBITSIZE\n    bit = ij % WBITSIZE\n\n    return"),
    dict(id="RDF15-7 a later change raises the end of a lifespan", file=F, targets=TARGETS,
         old="    if change < valid.died\n", new="    if true\n"),
    dict(id="RDF15-8 a transaction change ends a lifespan outside one", file=F, targets=[M17],
         old="           change > RDF_GEN_MAX                   # both in transaction\n",
         new="           true                                   # both in transaction\n"),
    dict(id="RDF15-9 a leaf record that died at gen is dropped", file=F, targets=TARGETS,
         old="        if il.lifespan.died < gen\n", new="        if il.lifespan.died <= gen\n"),
    dict(id="RDF15-10 the leaf record is not published", file=F, targets=TARGETS,
         old="    p.is_leaf = made\n", new=""),
]
