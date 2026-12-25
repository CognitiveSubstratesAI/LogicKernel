# ORIGINAL: white-box tests of packages/semweb/rdf_db.jl (S13RDF5): the lists, the sets of atoms, the defer cells,
# the prefixes and new_db. swipl answers none of these C functions; the expectations are read off rdf_db.c and
# deferfree.h.
# NOT RUN when written (edit-only): every expectation is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RDF5 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"The values of the list `l`, head first."
function _rdf5_values(l::LK.rdf_list{Int})::Vector{Int}
    out = Int[]
    c = @atomic l.head
    while c !== nothing
        push!(out, c.value)
        c = @atomic c.next
    end
    return out
end

"The number of cells of the chain that starts at `c`."
function _rdf5_length(c::Union{Nothing, LK.defer_cell})::Int
    n = 0
    while c !== nothing
        n += 1
        c = c.next
    end
    return n
end

"A graph record to defer."
_rdf5_graph() = LK.graph(
    nothing, LK.word(0), LK.word(0), 0.0, 0, false, false, zeros(UInt8, 16),
    zeros(UInt8, 16)
)

@testset "s13rdf5: new_db" begin
    db = LK.new_db()
    @test LK.check_index_tables()
    @test (@atomic db.queries.generation) == LK.RDF_GEN_EPOCH
    @test db.duplicate_admin_threshold == LK.DUPLICATE_ADMIN_THRESHOLD
    @test db.prefixes.size == LK.PREFIX_INITIAL_ENTRIES && db.prefixes.count == 0
    none = db.hash[1]
    @test none.created && (@atomic none.bucket_count) == 1
    @test none.blocks[1][1] === db.by_none
    @test length(db.hash) == LK.INDEX_TABLES
    sp = db.hash[LK.index_col[LK.BY_SP + 1] + 1]
    @test (@atomic sp.bucket_count) == 1024 && sp.bucket_preinit == 1024
    @test sp.icol == 3 && sp.avg_chain_len == 2 && sp.optimize_threshold == 2
    @test count(!isnothing, sp.blocks) == 11 && sp.blocks[11] === sp.blocks[1]
    @test (@atomic db.predicates.bucket_count) == 64
    @test count(!isnothing, db.graphs.blocks) == 7
end

@testset "s13rdf5: lists" begin
    db = LK.new_db()
    l = LK.rdf_list{Int}()
    @test LK.add_list(db, l, 1)
    @test LK.add_list(db, l, 2)
    @test LK.add_list(db, l, 3)
    @test !LK.add_list(db, l, 2)                        # already a member
    @test _rdf5_values(l) == [1, 2, 3]
    @test !LK.del_list(db, l, 4)
    @test LK.del_list(db, l, 2) && _rdf5_values(l) == [1, 3]
    @test LK.del_list(db, l, 3) && _rdf5_values(l) == [1]
    @test (@atomic l.tail).value == 1                   # the tail moved back
    @test LK.add_list(db, l, 5) && _rdf5_values(l) == [1, 5]
    @test LK.del_list(db, l, 1) && LK.del_list(db, l, 5)
    @test (@atomic l.head) === nothing && (@atomic l.tail) === nothing
    LK.add_list(db, l, 7)
    LK.free_list(db, l)
    @test isempty(_rdf5_values(l)) && (@atomic l.tail) === nothing
end

@testset "s13rdf5: atomset" begin
    as = LK.atomset(Union{Nothing, LK.atom_cell}[], 0, 0)
    LK.init_atomset(as)
    @test as.size == LK.ATOMSET_INITIAL_ENTRIES && as.count == 0
    atoms = LK.word.(1:100)
    @test all(a -> LK.add_atomset(as, a), atoms)
    @test !any(a -> LK.add_atomset(as, a), atoms)
    @test as.count == 100
    @test as.size == 64                                 # grows at the 33rd and the 65th atom
    seen = LK.word[]
    @test LK.for_atomset(a -> (push!(seen, a); true), as)
    @test sort(seen) == atoms
    n = Ref(0)
    @test !LK.for_atomset(a -> (n[] += 1; false), as)
    @test n[] == 1
end

@testset "s13rdf5: defer cells" begin
    ld = LK.PL_local_data{_RDF5}(LK.PL_global_data{_RDF5}())
    db = LK.new_db()
    df = LK.defer_free()
    LK.enter_scan(df)
    LK.enter_scan(df)
    g = _rdf5_graph()
    LK.deferred_free(df, g)
    @test df.allocated == LK.FREE_CHUNK_SIZE
    @test _rdf5_length(@atomic df.free_cells) == LK.FREE_CHUNK_SIZE - 1
    cell = @atomic df.freed
    @test cell.mem === g && !cell.finalize
    LK.exit_scan(df, ld, db)                            # a reader is left
    @test (@atomic df.freed) === cell && cell.mem === g
    LK.exit_scan(df, ld, db)
    @test (@atomic df.freed) === nothing && cell.mem === nothing
    @test _rdf5_length(@atomic df.free_cells) == LK.FREE_CHUNK_SIZE
    @test (@atomic df.active) == 0

    LK.enter_scan(df)
    LK.deferred_finalize(df, g)
    @test (@atomic df.freed).finalize
    LK.exit_scan(df, ld, db)                            # finalize_graph: the graph has no name to give up
    @test (@atomic df.freed) === nothing && (@atomic df.active) == 0
end

@testset "s13rdf5: prefixes" begin
    T = _RDF5
    ld = LK.PL_local_data{T}(LK.PL_global_data{T}())
    db = LK.new_db()
    word_of(s) = LK._atom_word!(ld, lk_sym(T, Symbol(s)))
    ex = word_of("ex")
    LK.add_prefix(ld, db, ex, word_of("http://example.org/"))
    @test db.prefixes.count == 1
    @test LK.lookup_prefix(ld, db, ex).alias == ex
    @test LK.expand_prefix(ld, db, ex, word_of("a")) == word_of("http://example.org/a")
    LK.empty_prefix_table(ld, db)
    @test db.prefixes.count == 0 && all(isnothing, db.prefixes.entries)
end
