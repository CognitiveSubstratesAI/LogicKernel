# ORIGINAL: white-box tests of packages/semweb/resource.jl, snapshot.jl and query.jl (S13RDF29). swipl answers none
# of these C functions. Each testset says where its expectations come from: resource.c, snapshot.c, query.c, query.h.
# Rows marked DIVERGES pin our own form of a forced difference named in the source.
# NOT RUN when written (edit-only): every expectation is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RDF29 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A new engine, the current database of it and the word of an atom."
function _rdf29_new()
    ld = LK.PL_local_data{_RDF29}(LK.PL_global_data{_RDF29}())
    db = LK.rdf_current_db(ld)
    atom(s) = LK._atom_word!(ld, lk_sym(_RDF29, Symbol(s)))
    return ld, db, atom
end

"The bytes `f` writes to a memory stream, as a string."
function _rdf29_written(f)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    f(s)
    LK.Sclose(s)
    b = bufp[]
    return (b === nothing || sizep[] == 0) ? "" : String(b[1:sizep[]])
end

"A new triple of `db` with the subject number `s`, the predicate `p` and the resource object `o`."
function _rdf29_triple(ld, db, s::Int, p, o)
    t = LK.new_triple(db)
    t.subject_id = LK.atom_id(s)
    t.predicate_r = LK.lookup_predicate(ld, db, p)
    t.object_resource = o
    return t
end

"Run `f(q)` with a query open on `db`."
function _rdf29_query(f, ld, db)
    q = LK.open_query(ld, db)
    try
        return f(q)
    finally
        LK.close_query(ld, db, q)
    end
end

_rdf29_add(ld, db, ts) =
    _rdf29_query(q -> LK.add_triples(ld, db, q, ts, length(ts)), ld, db)
_rdf29_del(ld, db, ts) =
    _rdf29_query(q -> LK.del_triples(ld, db, q, ts, length(ts)), ld, db)
_rdf29_update(ld, db, old, new_) =
    _rdf29_query(q -> LK.update_triples(ld, db, q, old, new_, length(old)), ld, db)

_rdf29_transaction(ld, db) = LK.open_transaction(
    ld, db, LK.triple_buffer(), LK.triple_buffer(), LK.triple_buffer(), nothing
)

# from resource.c; the block of its own entries is DIVERGES (C offsets the block pointer)
@testset "s13rdf29: resource table growth" begin
    ld, db, atom = _rdf29_new()
    rdb = db.resources
    old = rdb.hash.bucket_count
    @test old == LK.INITIAL_RESOURCE_TABLE_SIZE && rdb.hash.bucket_count_epoch == old
    names = [atom("rdf29_r$i") for i in 1:300]
    before = [LK.lookup_resource(ld, rdb, n) for n in names[1:150]]

    i = LK.rdf_MSB(old)
    @test LK.resize_resource_table(rdb)
    @test rdb.hash.bucket_count == 2old && rdb.hash.bucket_count_epoch == old
    @test length(rdb.hash.blocks[i + 1]) == old
    block, at = LK._resource_bucket(rdb, old)                     # first of the new block
    @test block === rdb.hash.blocks[i + 1] && at == 1
    block, at = LK._resource_bucket(rdb, 2old - 1)
    @test block === rdb.hash.blocks[i + 1] && at == old
    block, at = LK._resource_bucket(rdb, old - 1)
    @test block === rdb.hash.blocks[1] && at == old
    @test LK.resize_resource_table(rdb)
    @test length(rdb.hash.blocks[i + 2]) == 2old
    block, at = LK._resource_bucket(rdb, 2old)
    @test block === rdb.hash.blocks[i + 2] && at == 1

    after = [LK.lookup_resource(ld, rdb, n) for n in names[151:300]]
    made = vcat(before, after)
    @test all(LK.existing_resource(rdb, names[k]) === made[k] for k in 1:300)
    @test all(LK.lookup_resource(ld, rdb, names[k]) === made[k] for k in 1:300)
    @test rdb.hash.count == 300
    @test LK.existing_resource(rdb, atom("rdf29_absent")) === nothing

    LK.erase_resources(ld, rdb)
    @test all(isnothing, rdb.hash.blocks)
    @test rdb.hash.bucket_count == 0 && rdb.hash.bucket_count_epoch == 0
    @test rdb.hash.count == 0
end

# from snapshot.c
@testset "s13rdf29: snapshot list" begin
    ld, db, _ = _rdf29_new()
    gen(n) = (@atomic db.queries.generation = LK.gen_t(n))
    gen(5)
    s1 = LK.new_snapshot(ld, db)
    gen(3)
    s2 = LK.new_snapshot(ld, db)
    @test db.snapshots.keep == 3                                  # an older one lowers it
    gen(8)
    s3 = LK.new_snapshot(ld, db)
    @test db.snapshots.keep == 3
    @test s3.next === s2 && s2.next === s1 && s1.prev === s2 && s2.prev === s3
    for (k, s) in enumerate((s1, s2, s3))
        s.symbol = LK.word(k)
    end
    @test LK.free_snapshot(db, s2)                                # from the middle
    @test s3.next === s1 && s1.prev === s3 && db.snapshots.keep == 5
    @test db.snapshots.head === s3 && db.snapshots.tail === s1
    @test s2.symbol == 0
    LK.erase_snapshots(db)
    @test db.snapshots.head === nothing && db.snapshots.tail === nothing
    @test s1.symbol == 0 && s3.symbol == 0
    @test db.snapshots.keep == LK.RDF_GEN_MAX
end

# from snapshot.c
@testset "s13rdf29: snapshot_thread" begin
    ss(tr) = LK.snapshot(nothing, nothing, LK.gen_t(1), tr, LK.word(0), 1)
    base = LK.RDF_GEN_TBASE + 3 * LK.RDF_GEN_TNEST
    @test LK.snapshot_thread(ss(LK.RDF_GEN_TBASE)) == 0
    @test LK.snapshot_thread(ss(base)) == 0                       # not modified
    @test LK.snapshot_thread(ss(base + 2)) == 3
    @test LK.snapshot_thread(ss(LK.gen_t(7))) == 0
end

# from snapshot.c; the number in the blob, the order by number, the pair answer: DIVERGES
@testset "s13rdf29: snapshot blobs" begin
    ld, db, _ = _rdf29_new()
    LK.PL_open_foreign_frame(ld)
    @atomic db.queries.generation = LK.gen_t(5)
    s1 = LK.new_snapshot(ld, db)
    s2 = LK.new_snapshot(ld, db)
    t1, t2, n = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    @test LK.unify_snapshot(ld, db, t1, s1)
    @test LK.unify_snapshot(ld, db, t2, s2)
    @test s1.symbol != 0 && s2.symbol != 0 && s1.symbol != s2.symbol
    @test LK._snapshot_id(ld, s1.symbol) == s1.id
    @test LK._snapshot_id(ld, s2.symbol) == s2.id
    @test LK._snapshot_of(ld, s2.symbol) === s2
    @test LK.get_snapshot(ld, db, t1) == (1, s1)
    @test LK.PL_put_integer(ld, n, 3)
    @test LK.get_snapshot(ld, db, n) == (0, nothing)

    a, b = s1.symbol, s2.symbol
    @test LK.compare_snapshot(ld, b, a) == 1                      # the later record is greater
    @test LK.compare_snapshot(ld, a, a) == 0
    s1.rd_gen = LK.gen_t(9)
    @test LK.compare_snapshot(ld, a, b) == 1
    @test LK.compare_snapshot(ld, b, a) == -1
    s1.rd_gen = s2.rd_gen
    s2.tr_gen = s1.tr_gen + 1
    @test LK.compare_snapshot(ld, b, a) == 1
    @test LK.compare_snapshot(ld, a, b) == -1

    @test _rdf29_written(s -> LK.write_snapshot(ld, s, a, 0)) == "<rdf-snapshot>(5)"
    s1.tr_gen = LK.RDF_GEN_TBASE + 3 * LK.RDF_GEN_TNEST + 2
    @test _rdf29_written(s -> LK.write_snapshot(ld, s, a, 0)) == "<rdf-snapshot>(5+T3+2)"

    # a term that does not unify takes the snapshot out of use
    s3 = LK.new_snapshot(ld, db)
    @test !LK.unify_snapshot(ld, db, n, s3)
    @test s3.symbol == 0

    @test LK.free_snapshot(db, s1)
    @test LK.get_snapshot(ld, db, t1) == (-1, nothing)
    @test LK.release_snapshot(ld, b)
    @test db.snapshots.table[s2.id] === nothing
    @test LK.get_snapshot(ld, db, t2) == (-1, nothing)
    @test db.snapshots.head === nothing
end

# DIVERGES (pinned): the hooks of the blob type; unify_snapshot sets the symbol that C's acquire sets
@testset "s13rdf29: snapshot blob type" begin
    b = LK.snap_blob
    @test b.name == "rdf_snapshot"
    @test b.acquire === nothing && b.save === nothing && b.load === nothing
    @test b.release === LK.release_snapshot && b.compare === LK.compare_snapshot
    @test b.write === LK.write_snapshot
end

# from query.c
@testset "s13rdf29: generation names" begin
    base = LK.RDF_GEN_TBASE + 3 * LK.RDF_GEN_TNEST
    @test LK.gen_name(LK.RDF_GEN_UNDEF) == "GEN_UNDEF"
    @test LK.gen_name(LK.RDF_GEN_MAX) == "GEN_MAX"
    @test LK.gen_name(LK.RDF_GEN_PREHIST) == "GEN_PREHIST"
    @test LK.gen_name(LK.gen_t(42)) == "42"
    @test LK.gen_name(LK.RDF_GEN_TBASE) == "T0+0"
    @test LK.gen_name(base + 5) == "T3+5"
    @test LK.gen_name(base + LK.RDF_GEN_TNEST - 1) == "T3+GEN_TNEST"
end

# from query.c; the two answers of oldest_query_geneneration: DIVERGES
@testset "s13rdf29: threads and query depth" begin
    ld, db, _ = _rdf29_new()
    ti = [LK.rdf_thread_info(db, tid) for tid in (5, 4, 2, 1, 7)]
    @test length(Set(objectid.(ti))) == 5
    @test [LK.rdf_thread_info(db, tid) for tid in (5, 4, 2, 1, 7)] == ti
    @test db.queries.thread_max == 7
    @test ti[1].queries.tr_gen_base == LK.RDF_GEN_TBASE + 5 * LK.RDF_GEN_TNEST
    @test ti[1].queries.tr_gen_max ==
        ti[1].queries.tr_gen_base + LK.RDF_GEN_TNEST - 1

    qs = ti[5].queries
    qs.top = 1
    qs.preallocated[1].rd_gen = LK.gen_t(3)
    qs.preallocated[1].reindex_gen = LK.gen_t(2)
    @test LK.oldest_query_geneneration(db) == (LK.gen_t(3), LK.gen_t(2))
    db.snapshots.keep = LK.gen_t(1)
    @test LK.oldest_query_geneneration(db) == (LK.gen_t(1), LK.gen_t(2))

    LK.PL_open_foreign_frame(ld)
    qs.top = 1 << (LK.MAX_QBLOCKS - 1)                            # one block too deep
    @test LK.alloc_query(ld, qs) === nothing
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
end

# from query.c and query.h
@testset "s13rdf29: visibility in a transaction" begin
    ld, db, _ = _rdf29_new()
    @atomic db.queries.generation = LK.gen_t(5)
    span(b, d) = LK.lifespan(LK.gen_t(b), LK.gen_t(d))
    t = _rdf29_transaction(ld, db)
    base = t.tr_gen
    inner = LK.open_query(ld, db)
    LK.setWriteGen(db, inner, base + 4)      # through a query of the transaction: `q->transaction->wr_gen` (query.h:236)
    LK.close_query(ld, db, inner)
    q = LK.open_query(ld, db)
    @test q.tr_gen == base + 4 && q.rd_gen == 5
    @test LK.queryWriteGen(db, q) == base + 4
    # a triple added in a transaction dies at query_max_gen(q) (query.c add_triples); GEN_MAX is below GEN_TBASE (rdf_db.h:114)
    last = LK.query_max_gen(q)
    @test LK.alive_lifespan(db, q, span(base + 4, last))              # born here
    @test !LK.alive_lifespan(db, q, span(base + 5, last))
    @test !LK.alive_lifespan(db, q, span(base + 1, base + 4))         # born and died here
    @test LK.alive_lifespan(db, q, span(1, base + 5))                 # dies later
    @test !LK.alive_lifespan(db, q, span(1, base + 4))
    @test !LK.alive_lifespan(db, q, span(6, LK.RDF_GEN_MAX))          # born outside, later
    @test LK.born_lifespan(q, span(base + 4, base + 4))
    @test !LK.born_lifespan(q, span(base + 5, LK.RDF_GEN_MAX))
    @test !LK.born_lifespan(q, span(6, LK.RDF_GEN_MAX))
    @test LK.transaction_max_gen(q) == base + LK.RDF_GEN_TNEST - 1
    LK.close_query(ld, db, q)
    LK.close_transaction(ld, db, t)

    ss = LK.snapshot(nothing, nothing, LK.gen_t(4), LK.RDF_GEN_TBASE, LK.word(0), 1)
    from = LK.open_transaction(
        ld, db, LK.triple_buffer(), LK.triple_buffer(), LK.triple_buffer(), ss
    )
    @test from.rd_gen == 4 && from.tr_gen == LK.RDF_GEN_TBASE
    @test from.wr_gen == LK.RDF_GEN_TBASE
    LK.close_transaction(ld, db, from)
end

# from query.c and query.h
@testset "s13rdf29: add, delete, update" begin
    ld, db, atom = _rdf29_new()
    db.gc_thread_started = true                                   # no Prolog GC thread here
    p, o = atom("rdf29_p"), atom("rdf29_o")
    ts = [_rdf29_triple(ld, db, s, p, o) for s in 1:60]           # more than one chunk
    g0 = @atomic db.queries.generation
    @test _rdf29_add(ld, db, ts)
    @test (@atomic db.queries.generation) == g0 + 1
    @test all(t -> t.lifespan.born == g0 + 1, ts)
    @test all(t -> t.lifespan.died == LK.RDF_GEN_MAX, ts)
    @test db.created == 60

    @test _rdf29_del(ld, db, ts[1:2])
    @test (@atomic db.queries.generation) == g0 + 2
    @test ts[1].lifespan.died == g0 + 2 && ts[2].lifespan.died == g0 + 2
    @test ts[1].erased && ts[2].erased && !ts[3].erased
    @test db.erased == 2

    n = _rdf29_triple(ld, db, 100, p, o)
    old = [ts[3], ts[4]]
    @test _rdf29_update(ld, db, old, Union{Nothing, LK.triple}[n, nothing])
    @test (@atomic db.queries.generation) == g0 + 3
    @test ts[3].lifespan.died == g0 + 3 && ts[3].erased
    @test n.lifespan.born == g0 + 3 && n.lifespan.died == LK.RDF_GEN_MAX
    @test ts[4].lifespan.died == LK.RDF_GEN_MAX && !ts[4].erased

    # a reindexed triple stands for its new version
    @atomic ts[5].reindexed = (@atomic ts[6].id)
    @test LK.deref_triple(db, ts[5]) === ts[6]
    db.reindexed = g0 + 3                                         # not 0: a triple can have died before it
    _rdf29_query(ld, db) do q
        @test LK.alive_triple(db, q, ts[6]) === ts[6]
        @test LK.alive_triple(db, q, ts[1]) === nothing
        ts[5].lifespan.died = q.reindex_gen
        @test LK.alive_triple(db, q, ts[5]) === ts[6]
        ts[5].lifespan.died = q.reindex_gen - 1
        @test LK.alive_triple(db, q, ts[5]) === nothing
    end
end

# from query.c
@testset "s13rdf29: commit and discard" begin
    ld, db, atom = _rdf29_new()
    db.gc_thread_started = true                                   # no Prolog GC thread here
    p, o = atom("rdf29_p"), atom("rdf29_o")
    a, b, c = [_rdf29_triple(ld, db, s, p, o) for s in 1:3]
    @test _rdf29_add(ld, db, [a, b, c])
    g = @atomic db.queries.generation

    # discard: added never was, deleted and updated live on
    t = _rdf29_transaction(ld, db)
    gen_max = t.stack.tr_gen_max
    d = _rdf29_triple(ld, db, 4, p, o)
    e = _rdf29_triple(ld, db, 5, p, o)
    @test _rdf29_add(ld, db, [d])
    @test d.lifespan.died == gen_max
    @test _rdf29_del(ld, db, [a])
    @test !a.erased
    @test _rdf29_update(ld, db, [b], Union{Nothing, LK.triple}[e])
    @test LK.discard_transaction(ld, db, t)
    @test d.lifespan.died == LK.RDF_GEN_PREHIST && d.erased
    @test a.lifespan.died == gen_max && !a.erased
    @test b.lifespan.died == gen_max && !b.erased
    @test e.lifespan.died == LK.RDF_GEN_PREHIST && e.erased
    @test (@atomic db.queries.generation) == g

    # commit through a nested transaction: all in one generation at the outer commit
    outer = _rdf29_transaction(ld, db)
    inner = _rdf29_transaction(ld, db)
    f = _rdf29_triple(ld, db, 6, p, o)
    h = _rdf29_triple(ld, db, 7, p, o)
    @test _rdf29_add(ld, db, [f])
    @test _rdf29_del(ld, db, [a])
    @test _rdf29_update(ld, db, [c], Union{Nothing, LK.triple}[h])
    @test LK.commit_transaction(ld, db, inner)
    @test (@atomic db.queries.generation) == g
    @test !a.erased && !c.erased
    added = outer.transaction_data.added
    @test any(x -> x === f, added.items) && any(x -> x === h, added.items)
    @test LK.commit_transaction(ld, db, outer)
    @test (@atomic db.queries.generation) == g + 1
    @test f.lifespan.born == g + 1 && f.lifespan.died == LK.RDF_GEN_MAX
    @test h.lifespan.born == g + 1 && h.lifespan.died == LK.RDF_GEN_MAX
    @test a.lifespan.died == g + 1 && a.erased
    @test c.lifespan.died == g + 1 && c.erased
end
