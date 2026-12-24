# ORIGINAL: white-box tests of packages/semweb/rdf_db_collect.jl (S13RDF26): reindexing and garbage collection
# of triples. swipl answers none of these C functions; the expectations are read off rdf_db.c.
# NOT RUN when written (edit-only): every expectation is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RDF26 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"An engine and a new database."
function _rdf26_setup()
    ld = LK.PL_local_data{_RDF26}(LK.PL_global_data{_RDF26}())
    return ld, LK.new_db()
end

"A triple in the plain list, dead at `died` when that is given."
function _rdf26_triple(ld, db; died=nothing)
    t = LK.alloc_triple()
    t.allocated = true
    t.lifespan.died = LK.RDF_GEN_MAX
    LK.register_triple(db, t)
    LK.link_triple_hash(ld, db, t)
    db.created += 1
    if died !== nothing
        t.lifespan.died = LK.gen_t(died)
        t.erased = true
        db.erased += 1
    end
    return t
end

_rdf26_head(db) = @atomic db.by_none.head
_rdf26_tail(db) = @atomic db.by_none.tail

@testset "s13rdf26: garbage" begin
    ld, db = _rdf26_setup()
    g(n) = LK.gen_t(n)
    t = LK.alloc_triple()
    t.lifespan.died = g(5)
    @test LK.is_garbage_triple(t, g(6), g(0))
    @test !LK.is_garbage_triple(t, g(5), g(9))
    @atomic t.reindexed = LK.triple_id(1)
    @test LK.is_garbage_triple(t, g(0), g(6))
    @test !LK.is_garbage_triple(t, g(9), g(5))
    t.has_reindex_prev = true
    @test !LK.is_garbage_triple(t, g(9), g(9))

    a = _rdf26_triple(ld, db; died=5)
    b = _rdf26_triple(ld, db)
    c = _rdf26_triple(ld, db; died=20)
    d = _rdf26_triple(ld, db; died=5)
    ida, idb, idc = LK.T_ID(a), LK.T_ID(b), LK.T_ID(c)
    @test _rdf26_head(db) == ida
    @test LK.gc_hash_chain(ld, db, 0, 0, g(10), g(0)) == 2
    @test _rdf26_head(db) == idb && _rdf26_tail(db) == idc
    @test (@atomic b.tp_next[1]) == idc
    @test db.gc_reclaimed_triples == 2 && db.gc_uncollectable == 1
    @test a.linked == 0 && d.linked == 0 && c.linked == 1
end

@testset "s13rdf26: reindexing" begin
    ld, db = _rdf26_setup()
    t = _rdf26_triple(ld, db)
    t.atoms_locked = true
    LK.reindex_triple(ld, db, t)
    id2 = @atomic t.reindexed
    t2 = LK.fetch_triple(db.triple_array, id2)
    @test t2 !== t && t2.has_reindex_prev && t2.atoms_locked && !t.atoms_locked
    @test t2.lifespan.died == LK.RDF_GEN_MAX && t.lifespan.died == LK.gen_t(0)
    @test db.reindexed == 1 && _rdf26_tail(db) == id2

    @test LK.gc_hash_chain(ld, db, 0, 0, LK.gen_t(0), LK.gen_t(1)) == 1
    @test db.gc_reclaimed_reindexed == 1 && db.gc_reclaimed_triples == 0
    @test !t2.has_reindex_prev && _rdf26_head(db) == id2
end

@testset "s13rdf26: optimizable hashes" begin
    _, db = _rdf26_setup()
    h = db.hash[2]
    h.created = false
    h.optimize_threshold = UInt32(2)
    h.bucket_count_epoch = 4
    @atomic h.bucket_count = 32
    @test LK.optimizable_triple_hash(db, 1) == 0
    h.created = true
    @test LK.optimizable_triple_hash(db, 1) == 1
    @atomic h.bucket_count = 8
    @test LK.optimizable_triple_hash(db, 1) == 0
end

@testset "s13rdf26: collector state" begin
    ld, db = _rdf26_setup()
    @test LK.gc_set_busy(db)
    @test !LK.gc_set_busy(db)
    @test !LK.gc_db(ld, db, LK.gen_t(3), LK.gen_t(2))
    @test db.gc_count == 0
    LK.gc_clear_busy(db)
    @test LK.gc_db(ld, db, LK.gen_t(3), LK.gen_t(2))
    @test db.gc_count == 1 && db.gc_last_gen == 3 && db.gc_last_reindex_gen == 2
    @test !db.gc_busy

    db.reindexed = 4
    db.gc_time = 1.5
    @test LK.suspend_gc(db)
    @test db.gc_count == 0 && db.gc_time == 0.0 && db.reindexed == 0 && db.gc_last_gen == 0
    @test db.gc_last_reindex_gen == 2 && !db.gc_busy
    LK.resume_gc(db)
    @test !islocked(db.lock_gc)

    db.gc_thread_started = true
    @test LK.rdf_create_gc_thread(ld, db)
end
