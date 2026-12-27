# ORIGINAL: white-box tests of packages/semweb/rdf_db.jl (S13RDF15): the predicate table, the clouds, the bit
# matrix and the leaf records. swipl answers none of these C functions; the expectations are read off rdf_db.c.
# NOT RUN when written (edit-only): every expectation is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RDF15 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"An engine, a new database and the lookup of the predicate named by a number."
function _rdf15_setup()
    ld = LK.PL_local_data{_RDF15}(LK.PL_global_data{_RDF15}())
    db = LK.new_db()
    pred(i) = LK.lookup_predicate(
        ld, db, LK._atom_word!(ld, LK.mk_sym(_RDF15, Symbol(:p, i)))
    )
    return ld, db, pred
end

# ORIGINAL: S13RDF15's mutant list — no swipl-devel counterpart.
@testset "s13rdf15: predicate table" begin
    ld, db, pred = _rdf15_setup()
    made = [pred(i) for i in 1:200]                  # past two doublings of the 64 buckets
    @test db.predicates.count == 200
    @test (@atomic db.predicates.bucket_count) == 256
    @test all(pred(i) === made[i] for i in 1:200)
    @test db.predicates.count == 200
    @test all(LK.existing_predicate(db, p.name) === p for p in made)
    @test LK.existing_predicate(db, LK._atom_word!(ld, LK.mk_sym(_RDF15, :none))) ===
        nothing
    p = made[1]
    @test LK.pname(ld, p) == "p1"
    @test p.cloud.size == 1 && p.label == 0 && p.hash == p.cloud.hash
end

@testset "s13rdf15: clouds" begin
    ld, db, pred = _rdf15_setup()
    a, b, c = pred(1), pred(2), pred(3)
    ha, hb = a.hash, b.hash
    kept = LK.append_clouds(db, a.cloud, b.cloud, false)
    @test kept === a.cloud === b.cloud
    @test (a.label, b.label) == (0, 1) && (a.hash, b.hash) == (ha, hb)
    @test kept.alt_hash_count == 2 && kept.alt_hashes == [ha, hb]
    LK.append_clouds(db, kept, c.cloud, true)
    @test c.cloud === kept && c.hash == kept.hash && c.label == 2 && kept.size == 3
    @test LK.check_labels_predicate_cloud(kept) == 3
    @test LK.cloud_of(c) == (kept, 2)
    @atomic a.triple_count = 2
    @atomic c.triple_count = 5
    @test LK.triples_in_predicate_cloud(kept) == 7
    @test LK.check_predicate_cloud(ld, kept) == 1    # b keeps its own hash
end

@testset "s13rdf15: bit matrix and lifespans" begin
    _, db, _ = _rdf15_setup()
    m = LK.alloc_bitmatrix(db, 7, 7)
    @test length(m.bits) == 2
    LK.setbit(m, 4, 5)                               # bit 33
    @test LK.testbit(m, 4, 5) && !LK.testbit(m, 5, 4) && !LK.testbit(m, 0, 0)
    @test m.bits == UInt32[0, 2]

    valid = LK.lifespan(1, LK.RDF_GEN_MAX)
    LK.update_valid(valid, LK.gen_t(10))
    @test valid.died == 10
    LK.update_valid(valid, LK.gen_t(20))
    @test valid.died == 10
    LK.update_valid(valid, LK.RDF_GEN_TBASE + LK.gen_t(1))
    @test valid.died == 10

    @test LK.is_transaction_start_gen(LK.RDF_GEN_TBASE + LK.RDF_GEN_TNEST)
    @test !LK.is_transaction_start_gen(LK.RDF_GEN_TBASE + LK.gen_t(1))
end

@testset "s13rdf15: leaf records and counts" begin
    ld, db, pred = _rdf15_setup()
    p = pred(1)
    q = (transaction = nothing, rd_gen = LK.gen_t(5))
    @test LK.is_leaf_predicate(ld, db, p, q)         # no rdfs:subPropertyOf at all
    @test (p.is_leaf.lifespan.born, p.is_leaf.lifespan.died) == (5, LK.RDF_GEN_MAX)
    p.is_leaf.lifespan.died = 7
    LK.gc_is_leaf(db, p, LK.gen_t(7))
    @test p.is_leaf !== nothing
    LK.gc_is_leaf(db, p, LK.gen_t(8))
    @test p.is_leaf === nothing

    @test LK.subject_branch_factor(ld, db, p, q, LK.DISTINCT_DIRECT) == 0.0
    @test LK.object_branch_factor(ld, db, p, q, LK.DISTINCT_DIRECT) == 0.0
end
