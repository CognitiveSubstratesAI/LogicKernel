# ORIGINAL: white-box tests of packages/semweb/rdf_db_hash.jl (S13RDF16): named graphs, literals, the literal table
# and the triple hash. swipl answers none of these C functions; the expectations are read off rdf_db.c.
# NOT RUN when written (edit-only): every expectation is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RDF16 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"An engine, a new database and the lookup of an atom's word by its text."
function _rdf16_setup()
    ld = LK.PL_local_data{_RDF16}(LK.PL_global_data{_RDF16}())
    db = LK.new_db()
    atom(s) = LK._atom_word!(ld, LK.mk_sym(_RDF16, Symbol(s)))
    return ld, db, atom
end

"A literal with the given fields set."
function _rdf16_lit(
    db; objtype, integer=0, real=0.0, string=nothing, q=LK.Q_NONE, tl=nothing
)
    l = LK.new_literal(db)
    l.objtype = objtype
    l.integer = integer
    l.real = real
    string === nothing || (l.string = string)
    tl === nothing || (l.type_or_lang = tl)
    l.qualifier = q
    return l
end

"`compare_literals` of `a` against `b`."
function _rdf16_cmp(ld, a, b)
    lex = LK.literal_ex(a, LK.rdf_atom_info(LK.word(0)))
    LK.prepare_literal_ex(lex)
    return LK.compare_literals(ld, lex, b)
end

# ORIGINAL: S13RDF16's mutant list — no swipl-devel counterpart.
@testset "s13rdf16: the graph table" begin
    ld, db, atom = _rdf16_setup()
    c0 = @atomic db.graphs.bucket_count
    names = [atom("g$i") for i in 1:(4 * c0)]
    @test LK.existing_graph(db, names[1]) === nothing
    made = [LK.lookup_graph(ld, db, n) for n in names]
    @test db.graphs.count == length(names)
    @test (@atomic db.graphs.bucket_count) > c0      # doubled on the way
    @test all(LK.existing_graph(db, names[i]) === made[i] for i in eachindex(names))
    @test all(LK.lookup_graph(ld, db, names[i]) === made[i] for i in eachindex(names))
    @test db.graphs.count == length(names)
    @test LK.existing_graph(db, atom("other")) === nothing

    g = made[1]                                      # an erased graph is revived
    g.erased, g.md5 = true, false
    g.digest[1] = g.unmodified_digest[1] = 0x07
    db.graphs.erased = 1
    @test LK.lookup_graph(ld, db, names[1]) === g
    @test !g.erased && g.md5 && g.digest[1] == 0x00 && g.unmodified_digest[1] == 0x00
    @test db.graphs.erased == 0 && db.graphs.count == length(names)
end

@testset "s13rdf16: graph enumeration, collection and erasure" begin
    ld, db, atom = _rdf16_setup()
    names = [atom("g$i") for i in 1:30]
    made = [LK.lookup_graph(ld, db, n) for n in names]
    walk() = begin
        eg = LK.enum_graph()
        seen = LK.word[]
        while (g = LK.advance_graph_enum(db, eg)) !== nothing
            push!(seen, g.name)
        end
        sort(seen)
    end
    @test walk() == sort(names)
    for g in made[1:10]
        g.erased = true
    end
    db.graphs.erased = 10
    @atomic made[1].triple_count = 1                 # erased, its triples not yet gone
    @test walk() == sort([names[1]; names[11:30]])
    @test LK.gc_graphs(db, LK.gen_t(0)) == 0         # too few erased to collect
    @test db.graphs.count == 30
    for g in made
        g.erased = true
    end
    db.graphs.erased = 30
    @test LK.gc_graphs(db, LK.gen_t(0)) == 29
    @test db.graphs.count == 1 && db.graphs.erased == 1
    @test LK.existing_graph(db, names[1]) === made[1]
    @test LK.existing_graph(db, names[2]) === nothing

    LK.erase_graphs(ld, db)
    @test db.graphs.count == 0 && db.graphs.erased == 0 && db.last_graph === nothing
    @test LK.existing_graph(db, names[1]) === nothing
end

@testset "s13rdf16: the triples of a graph" begin
    ld, db, atom = _rdf16_setup()
    name = atom("g")
    g = LK.lookup_graph(ld, db, name)
    g.md5 = false
    t = LK.triple()
    LK.register_graph(ld, db, t)                     # no graph named
    @test (@atomic g.triple_count) == 0 && db.last_graph === nothing
    t.graph_id = name
    LK.register_graph(ld, db, t)
    LK.register_graph(ld, db, t)
    @test (@atomic g.triple_count) == 2 && db.last_graph === g
    LK.unregister_graph(ld, db, t)
    @test (@atomic g.triple_count) == 1
    db.last_graph = nothing                          # the other way to find it
    LK.unregister_graph(ld, db, t)
    @test (@atomic g.triple_count) == 0
end

@testset "s13rdf16: literal references" begin
    ld, db, atom = _rdf16_setup()
    l = LK.new_literal(db)
    @test l.objtype == LK.OBJ_UNTYPED && l.references == 1 && !l.shared
    l.objtype = LK.OBJ_INTEGER
    @test LK.copy_literal(db, l) === l && l.references == 2
    @test LK.free_literal(ld, db, l)
    @test l.references == 1 && l.objtype == LK.OBJ_INTEGER
    @test LK.free_literal(ld, db, l)
    @test l.references == 0 && l.objtype == LK.OBJ_UNTYPED

    t = LK.triple()
    LK.alloc_literal_triple(db, t)
    obj = t.object_literal
    @test t.object_is_literal && obj !== nothing
    LK.alloc_literal_triple(db, t)
    @test t.object_literal === obj

    s = _rdf16_lit(db; objtype=LK.OBJ_STRING, string=atom("a"))
    LK.lock_atoms_literal(ld, s)
    @test s.atoms_locked
    LK.unlock_atoms_literal(ld, s)
    @test !s.atoms_locked
end

@testset "s13rdf16: the order of literals" begin
    ld, db, atom = _rdf16_setup()
    xsd_string = atom("http://www.w3.org/2001/XMLSchema#string")
    xsd_integer = atom("http://www.w3.org/2001/XMLSchema#integer")
    other = atom("http://example.org/t")

    @test LK.same_type(ld, other, other)
    @test LK.same_type(ld, xsd_string, LK.atom_id(0))
    @test LK.same_type(ld, LK.atom_id(0), xsd_string)
    @test !LK.same_type(ld, other, LK.atom_id(0))

    int(i) = _rdf16_lit(db; objtype=LK.OBJ_INTEGER, integer=i)
    flt(x) = _rdf16_lit(db; objtype=LK.OBJ_DOUBLE, real=x)
    str(s; kw...) = _rdf16_lit(db; objtype=LK.OBJ_STRING, string=atom(s), kw...)

    @test LK.cmp_qualifier(ld, int(1), int(1)) == 0  # no qualifier is xsd:string
    lang = _rdf16_lit(db; objtype=LK.OBJ_STRING, string=atom("a"), q=LK.Q_LANG)
    @test LK.cmp_qualifier(ld, int(1), lang) < 0
    @test LK.cmp_qualifier(ld, lang, int(1)) > 0
    @test LK.cmp_qualifier(ld, lang, lang) == -1     # no language atom

    @test _rdf16_cmp(ld, int(1), int(2)) == -1
    @test _rdf16_cmp(ld, int(2), int(1)) == 1
    @test _rdf16_cmp(ld, int(2), int(2)) == 0
    @test _rdf16_cmp(ld, flt(1.0), flt(2.0)) == -1
    @test _rdf16_cmp(ld, flt(2.0), flt(1.0)) == 1
    @test _rdf16_cmp(ld, int(1), flt(1.0)) == -1     # equal values: the integer first
    @test _rdf16_cmp(ld, flt(1.0), int(1)) == 1
    @test _rdf16_cmp(ld, int(2), flt(1.0)) == 1
    @test _rdf16_cmp(ld, flt(2.0), int(1)) == 1
    @test _rdf16_cmp(ld, flt(9.0), str("a")) < 0     # by the kind of object

    @test _rdf16_cmp(ld, str("a"), str("a")) == 0
    @test _rdf16_cmp(ld, str("a"), str("a"; q=LK.Q_TYPE, tl=xsd_string)) == 0
    @test _rdf16_cmp(ld, str("a"), str("b")) < 0
    @test _rdf16_cmp(ld, str("b"), str("a")) > 0
    num = str("5"; q=LK.Q_TYPE, tl=xsd_integer)
    @test LK.is_numerical_string(ld, num) != LK.XSD_NONNUMERIC
    @test LK.is_numerical_string(ld, str("5")) == LK.XSD_NONNUMERIC
    @test _rdf16_cmp(ld, num, str("1")) == -1        # numeric before the others
    @test _rdf16_cmp(ld, str("1"), num) == 1
end

@testset "s13rdf16: the literal table" begin
    ld, db, _ = _rdf16_setup()
    function fresh(i)
        l = _rdf16_lit(db; objtype=LK.OBJ_INTEGER, integer=i)
        LK.lock_atoms_literal(ld, l)
        return l
    end
    a = fresh(7)
    @test LK.share_literal(ld, db, a) === a
    @test a.shared && a.references == 1 && (@atomic db.literals.count) == 1
    @test LK.share_literal(ld, db, a) === a && a.references == 1
    b = fresh(7)
    @test LK.share_literal(ld, db, b) === a
    @test a.references == 2 && b.objtype == LK.OBJ_UNTYPED
    c = fresh(8)
    @test LK.share_literal(ld, db, c) === c && (@atomic db.literals.count) == 2
    @test LK.free_literal(ld, db, a)
    @test a.shared && a.references == 1 && (@atomic db.literals.count) == 2
    @test LK.free_literal(ld, db, a)
    @test !a.shared && (@atomic db.literals.count) == 1
end

@testset "s13rdf16: the triple hash" begin
    ld, db, atom = _rdf16_setup()
    icol = LK.index_col[LK.BY_P + 1]
    hash = db.hash[icol + 1]
    c0 = @atomic hash.bucket_count
    @test !hash.created
    @test LK.size_triple_hash(ld, db, icol, c0)
    @test (@atomic hash.bucket_count) == c0
    @test LK.size_triple_hash(ld, db, icol, 4 * c0)
    @test (@atomic hash.bucket_count) == 4 * c0 && hash.bucket_count_epoch == 4 * c0
    LK.reset_triple_hash(db, hash)
    @test (@atomic hash.bucket_count) == c0 && hash.bucket_count_epoch == c0
    @test hash.blocks[LK.rdf_MSB(c0) + 1] === nothing

    hash.avg_chain_len = 1
    for i in 1:(4 * c0)
        LK.lookup_predicate(ld, db, atom("p$i"))
    end
    LK.initial_size_triple_hash(ld, db, icol)        # sized from the predicate count
    @test (@atomic hash.bucket_count) == 4 * c0

    @test LK.distinct_hash_values(ld, db, icol) == 0
    @test LK.triple_hash_quality(ld, db, 0, 0) == 1.0f0
    @test LK.triple_hash_quality(ld, db, icol, 0) == 1.0f0

    t = LK.triple()
    lingering = @atomic db.lingering
    LK.unalloc_triple(ld, db, nothing, true)
    @test (@atomic db.lingering) == lingering
    LK.unalloc_triple(ld, db, t, true)               # never linked: counted only
    @test (@atomic db.lingering) == lingering + 1

    # expected: the C of deferfree.h exit_scan and rdf_db.c finalize_triple: the last reader releases the triple
    t3 = LK.triple()
    LK.register_triple(db, t3)
    LK.enter_scan(db.defer_all)
    LK.unalloc_triple(ld, db, t3, true)
    @test (@atomic db.lingering) == lingering + 2
    @test (@atomic t3.id) != LK.TRIPLE_NO_ID
    LK.exit_scan(db.defer_all, ld, db)
    @test (@atomic db.lingering) == lingering + 1
    @test (@atomic t3.id) == LK.TRIPLE_NO_ID
end
