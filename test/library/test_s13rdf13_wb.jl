# ORIGINAL: white-box tests of packages/semweb/resource.jl, snapshot.jl (S13RDF13) and query.jl (S13RDF14). swipl
# answers none of these C functions; the expectations are read off resource.c, snapshot.c, query.c and query.h.
# NOT RUN when written (edit-only): every expectation is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RDF13 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A new engine and database."
function _rdf13_new()
    ld = LK.PL_local_data{_RDF13}(LK.PL_global_data{_RDF13}())
    return (ld, LK.new_db())
end

@testset "s13rdf13: resources" begin
    ld, db = _rdf13_new()
    rdb = db.resources
    word_of(s) = LK._atom_word!(ld, lk_sym(_RDF13, Symbol(s)))
    a = word_of("rdf13_a")

    @test LK.existing_resource(rdb, a) === nothing
    r = LK.lookup_resource(ld, rdb, a)
    @test r.name == a && (@atomic r.references) == 0
    @test LK.lookup_resource(ld, rdb, a) === r
    @test LK.existing_resource(rdb, a) === r
    @test LK.register_resource(ld, rdb, a) === r && (@atomic r.references) == 1
    @test LK.register_resource(ld, rdb, a) === r && (@atomic r.references) == 2
    @test LK.unregister_resource(rdb, a) === r && (@atomic r.references) == 1

    names = [word_of("rdf13_r$i") for i in 1:200]           # more than the first table holds
    made = [LK.lookup_resource(ld, rdb, n) for n in names]
    @test all(LK.existing_resource(rdb, names[i]) === made[i] for i in 1:200)
    @test LK.existing_resource(rdb, a) === r
    @test rdb.hash.count == 201
end

@testset "s13rdf13: snapshots" begin
    ld, db = _rdf13_new()
    s1 = LK.new_snapshot(ld, db)
    @test s1.rd_gen == LK.RDF_GEN_EPOCH && s1.tr_gen == LK.RDF_GEN_TBASE && s1.id == 1
    @test LK.snapshot_thread(s1) == 0
    @test db.snapshots.keep == LK.RDF_GEN_EPOCH
    @test (@atomic db.defer_all.active) == 0                 # the query was closed

    @atomic db.queries.generation = LK.gen_t(5)
    s2 = LK.new_snapshot(ld, db)
    @test s2.rd_gen == 5 && s2.id == 2
    @test db.snapshots.head === s2 && db.snapshots.tail === s1
    @test db.snapshots.keep == LK.RDF_GEN_EPOCH

    @test !LK.free_snapshot(db, s1)                          # no symbol yet
    s1.symbol = LK.word(1)
    s2.symbol = LK.word(2)
    @test LK.free_snapshot(db, s1)
    @test db.snapshots.head === s2 && db.snapshots.tail === s2 && db.snapshots.keep == 5
    @test !LK.free_snapshot(db, s1)
    @test LK.free_snapshot(db, s2)
    @test db.snapshots.head === nothing && db.snapshots.keep == LK.RDF_GEN_MAX
end

@testset "s13rdf14: query stack" begin
    ld, db = _rdf13_new()
    tid = LK.PL_thread_self(ld)
    @test tid >= 1
    @atomic db.queries.generation = LK.gen_t(5)

    qs = [LK.open_query(ld, db) for _ in 1:20]               # past the preallocated four
    @test [q.depth for q in qs] == collect(0:19)
    @test all(q -> q.rd_gen == 5 && q.tr_gen == LK.RDF_GEN_TBASE, qs)
    @test all(q -> q.wr_gen == LK.RDF_GEN_UNDEF && q.type_ == LK.Q_NORMAL, qs)
    @test length(Set(objectid.(qs))) == 20
    stack = LK.rdf_thread_info(db, tid).queries
    @test stack.top == 20 && db.queries.thread_max == tid
    @test (@atomic db.defer_all.active) == 20

    @atomic db.queries.generation = LK.gen_t(9)
    @test LK.oldest_query_geneneration(db) == (LK.gen_t(5), LK.gen_t(0))
    for q in Iterators.reverse(qs)
        LK.close_query(ld, db, q)
    end
    @test stack.top == 0 && (@atomic db.defer_all.active) == 0
    @test LK.oldest_query_geneneration(db) == (LK.RDF_GEN_MAX, LK.RDF_GEN_MAX)
    @test LK.open_query(ld, db) === qs[1]                    # the record is used again
    LK.close_query(ld, db, qs[1])
end

@testset "s13rdf14: lifespans" begin
    ld, db = _rdf13_new()
    @atomic db.queries.generation = LK.gen_t(5)
    q = LK.open_query(ld, db)
    span(b, d) = LK.lifespan(LK.gen_t(b), LK.gen_t(d))

    @test LK.alive_lifespan(db, q, span(1, 10))
    @test !LK.alive_lifespan(db, q, span(6, 10))
    @test !LK.alive_lifespan(db, q, span(1, 5))                  # died in the generation read
    @test LK.born_lifespan(q, span(5, 10)) && !LK.born_lifespan(q, span(6, 10))
    @test LK.overlap_lifespan(span(1, 5), span(5, 9))
    @test !LK.overlap_lifespan(span(1, 4), span(5, 9))
    @test !LK.overlap_lifespan(span(5, 9), span(1, 4))
    LK.close_query(ld, db, q)
end

@testset "s13rdf14: transactions" begin
    ld, db = _rdf13_new()
    tid = LK.PL_thread_self(ld)
    base = LK.RDF_GEN_TBASE + LK.gen_t(tid) * LK.RDF_GEN_TNEST
    buffers() = (LK.triple_buffer(), LK.triple_buffer(), LK.triple_buffer())

    t = LK.open_transaction(ld, db, buffers()..., nothing)
    @test t.type_ == LK.Q_TRANSACTION && t.rd_gen == LK.RDF_GEN_EPOCH
    @test t.tr_gen == base && t.wr_gen == base && t.reindex_gen == LK.RDF_GEN_MAX
    @test LK.empty_transaction(t)
    @test LK.query_max_gen(t) == LK.RDF_GEN_MAX              # not inside a transaction itself

    q = LK.open_query(ld, db)
    @test q.transaction === t && q.tr_gen == base && q.wr_gen == base
    @test LK.queryWriteGen(db, q) == base
    @test LK.query_max_gen(q) == base + LK.RDF_GEN_TNEST - 1
    @test LK.is_wr_transaction_gen(q, base) && !LK.is_wr_transaction_gen(q, base - 1)
    # add_triples (query.c) gives a triple of a transaction `died = query_max_gen(q)`; RDF_GEN_MAX is below RDF_GEN_TBASE
    @test !LK.alive_lifespan(db, q, LK.lifespan(base, LK.RDF_GEN_MAX))
    @test LK.alive_lifespan(db, q, LK.lifespan(base, LK.query_max_gen(q)))
    @test !LK.alive_lifespan(db, q, LK.lifespan(LK.RDF_GEN_EPOCH, base))
    LK.setWriteGen(db, q, base + 1)
    @test t.wr_gen == base + 1 && (@atomic db.queries.generation) == LK.RDF_GEN_EPOCH
    LK.close_query(ld, db, q)

    inner = LK.open_transaction(ld, db, buffers()..., nothing)
    @test inner.transaction === t && inner.tr_gen == base + 1
    @test LK.discard_transaction(ld, db, inner)
    # an outer commit takes the next generation and closes the transaction (query.c)
    @test LK.commit_transaction(ld, db, t)
    @test (@atomic db.queries.generation) == LK.RDF_GEN_EPOCH + 1
    @test LK.rdf_thread_info(db, tid).queries.transaction === nothing
    @test (@atomic db.defer_all.active) == 0

    q = LK.open_query(ld, db)
    @test LK.del_triples(ld, db, q, LK.triple[], 0)          # nothing to delete
    @test LK.update_triples(ld, db, q, LK.triple[], Union{Nothing, LK.triple}[], 0)
    LK.close_query(ld, db, q)
end

# S13THIN9: a database is shared by the threads. In C no two threads have one state (it is allocated, or in the thread's
# query) nor one snapshot (its blob holds the address). The lock is held here, so that the order is the same in each run.
"Whether the task `t` still waits after a fifth of a second."
# true when the task is in the wait queue of `l`, false when it has ended without taking it: no chance in it, 30 s is far above a first compile
function _rdf13_waits(t::Task, l::ReentrantLock)::Bool
    timedwait(() -> istaskdone(t) || !isempty(l.cond_wait.waitq), 30.0; pollint=0.001)
    return !istaskdone(t) && !isempty(l.cond_wait.waitq)     # a time-out is a failure
end
_rdf13_done(t::Task) = timedwait(() -> istaskdone(t), 30.0; pollint=0.001) === :ok

@testset "s13thin9: a pool of states has one user at a time" begin
    p = LK.rdf_state_pool{LK.cl_state}()
    @test LK.alloc_foreign_state!(p) == 1
    @test LK.alloc_foreign_state!(p) == 2
    @test LK.rdf_state(p, 1) !== LK.rdf_state(p, 2)

    lock(p.lock)
    t = Threads.@spawn LK.alloc_foreign_state!(p)
    @test _rdf13_waits(t, p.lock)
    unlock(p.lock)
    @test _rdf13_done(t)
    @test fetch(t) == 3

    lock(p.lock)
    t = Threads.@spawn LK.free_foreign_state!(p, 2)
    @test _rdf13_waits(t, p.lock)
    unlock(p.lock)
    @test _rdf13_done(t)
    @test fetch(t) === nothing
    @test LK.alloc_foreign_state!(p) == 2                   # the free one is taken first

    lock(p.lock)
    t = Threads.@spawn LK.rdf_state(p, 3)
    @test _rdf13_waits(t, p.lock)
    unlock(p.lock)
    @test _rdf13_done(t)
    @test fetch(t) === LK.rdf_state(p, 3)

    s = LK.cl_state()
    lock(p.lock)
    t = Threads.@spawn LK.rdf_set_state!(p, 3, s)
    @test _rdf13_waits(t, p.lock)
    unlock(p.lock)
    @test _rdf13_done(t)
    wait(t)
    @test LK.rdf_state(p, 3) === s
end

@testset "s13thin9: two threads get two snapshots" begin
    ld, db = _rdf13_new()
    lock(db.lock_misc)
    t = Threads.@spawn LK.new_snapshot(ld, db)              # it has its query and waits for the lock
    @test _rdf13_waits(t, db.lock_misc)
    s1 = LK.new_snapshot(ld, db)
    unlock(db.lock_misc)
    @test _rdf13_done(t)
    s2 = fetch(t)
    @test (s1.id, s2.id) == (1, 2)
    @test LK._snapshot_at(db, 1) === s1 && LK._snapshot_at(db, 2) === s2
    @test db.snapshots.head === s2 && s2.next === s1
end
