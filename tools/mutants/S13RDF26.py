# tools/mutants/S13RDF26.py — the mutation battery of the reindexing and triple garbage collection of
# packages/semweb/rdf_db.c (packages/semweb/rdf_db_collect.jl).
# Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T26 = "test/library/test_s13rdf26_wb.jl"
TARGETS = [T26]
F = "packages/semweb/rdf_db_collect.jl"

MUTANTS = [
    dict(id="RDF26-1 the copy does not say something points to it", file=F, targets=TARGETS,
         old="    t2.has_reindex_prev = true\n", new="    t2.has_reindex_prev = false\n"),
    dict(id="RDF26-2 the old triple keeps its atom locks", file=F, targets=TARGETS,
         old="        t.atoms_locked = false                       # same", new="        #"),
    dict(id="RDF26-3 the threshold is not subtracted", file=F, targets=TARGETS,
         old="    opt -= Int(hash.optimize_threshold)\n", new=""),
    dict(id="RDF26-4 a triple with a predecessor is garbage", file=F, targets=TARGETS,
         old="    t.has_reindex_prev && return false\n", new=""),
    dict(id="RDF26-5 the tail is not moved back", file=F, targets=TARGETS,
         old="                    @atomic bucket.tail = T_ID(prev)\n", new=""),
    dict(id="RDF26-6 uncollectable triples are not counted", file=F, targets=TARGETS,
         old="                uncollectable += 1\n", new=""),
    dict(id="RDF26-7 the successor keeps its mark", file=F, targets=TARGETS,
         old="                        t2.has_reindex_prev = false\n", new=""),
    dict(id="RDF26-8 the collector is never busy", file=F, targets=TARGETS,
         old="        busy || (db.gc_busy = true)\n", new=""),
    dict(id="RDF26-9 a collection is not counted", file=F, targets=TARGETS,
         old="            db.gc_count += 1\n", new=""),
    dict(id="RDF26-10 suspend_gc keeps the reindex count", file=F, targets=TARGETS,
         old="    db.reindexed = 0\n", new=""),
]
