# tools/mutants/S13RDF29.py — mutants of packages/semweb/resource.jl, snapshot.jl and query.jl, for
# test/library/test_s13rdf29_wb.jl (and test_s13rdf13_wb.jl). Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T13 = "test/library/test_s13rdf13_wb.jl"
T29 = "test/library/test_s13rdf29_wb.jl"
TARGETS = [T13, T29]
R = "packages/semweb/resource.jl"
S = "packages/semweb/snapshot.jl"
Q = "packages/semweb/query.jl"

MUTANTS = [
    dict(id="RDF29-1 a resize keeps the bucket count", file=R, targets=TARGETS,
         old="@atomic rdb.hash.bucket_count = count * 2", new="@atomic rdb.hash.bucket_count = count"),
    dict(id="RDF29-2 a later block is indexed as if it started at 0", file=R, targets=TARGETS,
         old="? 0 : 1 << (m - 1)", new="? 0 : 0"),
    dict(id="RDF29-3 the walk stops at the first empty bucket", file=R, targets=TARGETS,
         old="(r === nothing && rw.bcount <= (@atomic rw.rdb.hash.bucket_count)) || break", new="break"),
    dict(id="RDF29-4 an older snapshot does not lower the generation kept", file=S, targets=TARGETS,
         old="db.snapshots.keep = ss.rd_gen\n            end", new="nothing\n            end"),
    dict(id="RDF29-5 unlinking leaves the previous link of the next", file=S, targets=TARGETS,
         old="next !== nothing && (next.prev = prev)", new="next !== nothing"),
    dict(id="RDF29-6 erasing keeps the oldest generation", file=S, targets=TARGETS,
         old="db.snapshots.keep = RDF_GEN_MAX\n    finally", new="nothing\n    finally"),
    dict(id="RDF29-7 the thread of an unmodified transaction is answered", file=S, targets=TARGETS,
         old=" && ((ss.tr_gen - RDF_GEN_TBASE) % RDF_GEN_TNEST) != 0", new=""),
    dict(id="RDF29-8 the transaction generation does not order snapshots", file=S, targets=TARGETS,
         old='elseif ssa.tr_gen > ssb.tr_gen\n            1\n', new='elseif ssa.tr_gen > ssb.tr_gen\n            0\n'),
    dict(id="RDF29-9 a failed unify keeps the snapshot", file=S, targets=TARGETS,
         old="rc || free_snapshot(db, ss)", new="rc"),
    dict(id="RDF29-10 a freed snapshot is still answered", file=S, targets=TARGETS,
         old="if ss !== nothing && ss.symbol != 0", new="if ss !== nothing"),
    dict(id="RDF29-11 the last nested generation is printed as a number", file=Q, targets=TARGETS,
         old="if r == RDF_GEN_TNEST - 1", new="if r == RDF_GEN_TNEST"),
    dict(id="RDF29-12 a deletion in the transaction is not seen", file=Q, targets=TARGETS,
         old="is_wr_transaction_gen(q, span.died) && q.tr_gen >= span.died && return false",
         new="false && return false"),
    dict(id="RDF29-13 a birth in the transaction is not a birth", file=Q, targets=TARGETS,
         old="is_wr_transaction_gen(q, span.born) && q.tr_gen >= span.born && return true",
         new="false && return true"),
    dict(id="RDF29-14 a reindexed triple is taken after its death", file=Q, targets=TARGETS,
         old="t.lifespan.died < q.reindex_gen && return nothing", new="false && return nothing"),
    dict(id="RDF29-15 the oldest reindex generation is not kept", file=Q, targets=TARGETS,
         old="ren = q.reindex_gen\n", new="nothing\n"),
    dict(id="RDF29-16 a discarded addition stays", file=Q, targets=TARGETS,
         old="t.lifespan.died = RDF_GEN_PREHIST\n            erase_triple(ld, db, t, q)",
         new="nothing"),
    dict(id="RDF29-17 a committed addition is born in the old generation", file=Q, targets=TARGETS,
         old="        t.lifespan.born = gen\n        add_triple_consequences",
         new="        add_triple_consequences"),
    dict(id="RDF29-18 a committed deletion is not erased", file=Q, targets=TARGETS,
         old="            erase_triple(ld, db, t, q)\n        end\n    end\n    return nothing",
         new="            nothing\n        end\n    end\n    return nothing"),
]
