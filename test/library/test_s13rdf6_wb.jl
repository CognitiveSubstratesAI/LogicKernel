# ORIGINAL: white-box tests of packages/semweb/rdf_db.jl (S13RDF6): the triple hashes, the sets of triples, the
# triple array and the walker. swipl answers none of these C functions; the expectations are read off rdf_db.c.
# NOT RUN when written (edit-only): every expectation is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RDF6 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A predicate record with the hash `h`."
_rdf6_predicate(h::Integer) = LK.predicate(
    LK.word(1), nothing, LK.rdf_list{LK.predicate}(), LK.rdf_list{LK.predicate}(),
    nothing,
    nothing, nothing, UInt32(h), UInt32(0), false, 0, zeros(Int, 2), zeros(Int, 2),
    zeros(Int, 2), zeros(Int, 2)
)

"A literal of the objtype `objtype` holding `integer`."
_rdf6_literal(objtype, integer) = LK.literal(
    LK.word(0), Int64(integer), 0.0, UInt8[], LK.atom_id(0), UInt32(0), UInt32(1),
    UInt8(objtype), UInt8(0), false, false, false
)

"A triple with the subject `s`, the predicate `p` and the resource object `o`."
function _rdf6_triple(s::Integer, p, o::Integer=7)::LK.triple
    t = LK.triple()
    t.subject_id = LK.atom_id(s)
    t.predicate_r = p
    t.object_resource = LK.word(o)
    return t
end

"Subjects whose triples fall in different buckets of a table of `n`."
function _rdf6_spread(ld, p, n::Int)::Vector{LK.triple}
    found = Dict{Int, LK.triple}()
    s = 1
    while length(found) < n
        t = _rdf6_triple(s, p)
        get!(found, LK.triple_hash_key(ld, t, LK.BY_SPO) & (n - 1), t)
        s += 1
    end
    return [found[i] for i in 0:(n - 1)]
end

@testset "s13rdf6: triple hashes" begin
    ld = LK.PL_local_data{_RDF6}(LK.PL_global_data{_RDF6}())
    p = _rdf6_predicate(0x1234)
    t = _rdf6_triple(3, p, 9)
    t.graph_id = LK.atom_id(4)
    s = Int(LK.rdf_atom_hash(LK.word(3), LK.SUBJ_MURMUR_SEED))
    o = Int(LK.rdf_atom_hash(LK.word(9), LK.OBJ_MURMUR_SEED))
    g = Int(LK.rdf_atom_hash(LK.word(4), LK.GRAPH_MURMUR_SEED))
    @test LK.triple_hash_key(ld, t, LK.BY_NONE) == 0
    @test LK.triple_hash_key(ld, t, LK.BY_S) == s
    @test LK.triple_hash_key(ld, t, LK.BY_P) == 0x1234
    @test LK.triple_hash_key(ld, t, LK.BY_SPO) == xor(s, 0x1234, o)
    @test LK.triple_hash_key(ld, t, LK.BY_SPOG) == xor(s, 0x1234, o, g)

    lit = _rdf6_literal(LK.OBJ_INTEGER, 5)
    h = LK.literal_hash(ld, lit)
    @test h == LK.rdf_murmer_hash((UInt64(5),), 8, LK.MURMUR_SEED) && lit.hash == h
    lit.integer = 6                                     # the kept hash is answered
    @test LK.literal_hash(ld, lit) == h
    t.object_is_literal = true
    t.object_literal = lit
    @test LK.triple_hash_key(ld, t, LK.BY_O) == Int(h)
end

@testset "s13rdf6: triple sets" begin
    ld = LK.PL_local_data{_RDF6}(LK.PL_global_data{_RDF6}())
    db = LK.new_db()
    p = _rdf6_predicate(0)
    ts = LK.tripleset(Union{Nothing, LK.triple_cell}[], 0, 0)
    spread = _rdf6_spread(ld, p, LK.TRIPLESET_INITIAL_ENTRIES)
    for t in spread
        @test LK.add_tripleset(ld, db, nothing, ts, t)
    end
    @test ts.count == 4 && ts.size == 4
    @test [c.triple for c in ts.entries] == spread
    # a duplicate of a triple of the chain is not added
    @test !LK.add_tripleset(ld, db, nothing, ts, spread[1])
    @test ts.count == 4

    LK.rehash_triple_set(ld, ts)
    @test ts.size == 8 && length(ts.entries) == 8
    for t in spread
        i = (LK.triple_hash_key(ld, t, LK.BY_SPO) & 7) + 1
        c = ts.entries[i]
        while c !== nothing && c.triple !== t
            c = c.next
        end
        @test c !== nothing
    end
    LK.destroy_tripleset(ts)
    @test isempty(ts.entries)
    @test LK.add_tripleset(ld, db, nothing, ts, spread[1])
    @test ts.count == 1 && ts.size == 4
end

@testset "s13rdf6: triple array" begin
    db = LK.new_db()
    a = db.triple_array
    @test (@atomic a.size) == LK.TRIPLE_ARRAY_PREINIT
    @test count(!isnothing, a.blocks) == 10
    @test LK.fetch_triple(a, LK.TRIPLE_NO_ID) === nothing

    p = _rdf6_predicate(0)
    t = _rdf6_triple(1, p)
    @test LK.register_triple(db, t) == 1 && (@atomic t.id) == 1
    @test LK.fetch_triple(a, LK.triple_id(1)) === t
    @test LK.T_ID(t) == 1 && LK.T_ID(nothing) == LK.TRIPLE_NO_ID
    LK.unregister_triple(db, t)
    @test (@atomic t.id) == LK.TRIPLE_NO_ID
    LK.unregister_triple(db, t)                         # no id: nothing to give back

    triples = [_rdf6_triple(i, p) for i in 1:512]
    ids = [LK.register_triple(db, x) for x in triples]
    @test ids == LK.triple_id.(1:512)
    @test (@atomic a.size) == 1024
    @test all(LK.fetch_triple(a, ids[i]) === triples[i] for i in 1:512)

    LK.reset_triple_array(db)
    @test (@atomic a.size) == LK.TRIPLE_ARRAY_PREINIT
    @test LK.fetch_triple(a, LK.triple_id(1)) === nothing
    LK.destroy_triple_array(db)
    @test (@atomic a.size) == 0 && all(isnothing, a.blocks)
end

@testset "s13rdf6: walker" begin
    ld = LK.PL_local_data{_RDF6}(LK.PL_global_data{_RDF6}())
    db = LK.new_db()
    a = db.triple_array
    p = _rdf6_predicate(0)
    ic = LK.index_col[LK.BY_S + 1]
    pattern = _rdf6_triple(1, p)
    tw = LK.triple_walker(0, 0, 0, nothing, nothing, nothing)
    other = LK.new_db()                                 # a walk makes the hash it needs
    LK.init_triple_walker(ld, tw, other, pattern, LK.BY_S)
    @test other.hash[ic + 1].created

    h = db.hash[ic + 1]
    h.created = true
    t1, t2, t3 = _rdf6_triple(1, p), _rdf6_triple(1, p), _rdf6_triple(1, p)
    foreach(t -> LK.register_triple(db, t), (t1, t2, t3))
    bucket = LK.triple_hash_bucket(h, 5)
    @atomic bucket.head = (@atomic t1.id)
    @atomic t1.tp_next[ic + 1] = (@atomic t2.id)

    LK.init_triple_literal_walker(ld, tw, db, pattern, LK.BY_S, 5)
    @test LK.next_triple(tw) === t1
    @test LK.next_triple(tw) === t2
    @test LK.next_triple(tw) === nothing
    LK.rewind_triple_walker(tw)
    @test LK.next_triple(tw) === t1

    # a table that was doubled once: the walk reads the old bucket, then the new one
    h.blocks[LK.rdf_MSB(LK.INITIAL_TABLE_SIZE) + 1] = [
        LK.triple_bucket() for _ in 1:LK.INITIAL_TABLE_SIZE
    ]
    @atomic h.bucket_count = 2 * LK.INITIAL_TABLE_SIZE
    moved = LK.triple_hash_bucket(h, LK.INITIAL_TABLE_SIZE + 5)
    @test moved !== bucket
    @atomic moved.head = (@atomic t3.id)
    LK.init_triple_literal_walker(ld, tw, db, pattern, LK.BY_S, LK.INITIAL_TABLE_SIZE + 5)
    @test [LK.next_triple(tw) for _ in 1:4] == [t1, t2, t3, nothing]

    key = LK.triple_hash_key(ld, pattern, LK.BY_S)
    LK.init_triple_walker(ld, tw, db, pattern, LK.BY_S)
    @test tw.unbounded_hash == key && tw.icol == ic && tw.bcount == LK.INITIAL_TABLE_SIZE
    @test LK.destroy_triple_walker(db, tw) === nothing
end

# S13SUSPP: both ended in `destroy_atomset`, which no file defines.
@testset "s13rdf6: counting the different hashes drops its set of atoms" begin
    ld = LK.PL_local_data{_RDF6}(LK.PL_global_data{_RDF6}())
    db = LK.new_db()
    @test LK.distinct_hash_values(ld, db, 1) == 0
    tb = LK.triple_bucket()
    @atomic tb.count = LK.COUNT_DIFF_NOHASH              # the walk over a set, not over the array
    @test LK.count_different(ld, db, tb, 1) == (0, 0)
end
