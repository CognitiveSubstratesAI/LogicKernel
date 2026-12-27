# ORIGINAL: white-box tests of packages/semweb/rdf_db_admin.jl, rdf_db_info.jl, rdf_db_cursor.jl and rdf_db_query.jl
# (S13RDF21, 23, 24, 25) through library(semweb/rdf_db). test_s13rdf31_wb.out is /usr/local/bin/swipl 10.1.12
# (its semweb library, with assertions on) on test_s13rdf31_wb.pl, one process per row; no line of it is our output.
# The rows of _RDF31_OURS are written by hand where ours differs from C, each with its reason.
# NOT RUN when written (edit-only): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RDF31 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _RDF31_ROWS = 78

const _RDF31_OURS = Dict(
    # unify_statistics: C asserts on triples/2 with an unbound key (and on duplicates not up to date it answers
    # nothing for the key); ours leaves both keys unbound. The order is that of install_rdf_db() (C 9804-9815).
    "t25" =>
        "t25 [graphs/1,triples/1,resources/1,indexed/16,hash_quality/1,predicates/1," *
        "searched_nodes/1,var,lingering/1,literals/1,var,gc/4]"
)

"The expected line of each row."
function _rdf31_want()
    lines = readlines(joinpath(@__DIR__, "test_s13rdf31_wb.out"))
    want = Dict{String, String}(String(first(split(l, ' '))) => l for l in lines)
    return merge(want, _RDF31_OURS)
end

"The goal `M:P`."
_rdf31_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's line `NAME ANSWER` of row `name`."
function _rdf31_line(ld, ::Type{T}, name::String) where {T}
    g = LK.mk_expr(T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))])
    got = String[]
    for a in LK.query_answers(ld, _rdf31_qualified(T, :user, g))
        push!(got, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
    end
    return isempty(got) ? name * " NOROW" : join(got, " | ")
end

@testset "packages/semweb: administration, statistics, search of rdf_db [$(nameof(_RDF31))]" begin
    gd = LK.PL_global_data{_RDF31}()
    ld = LK.PL_local_data{_RDF31}(gd)
    st, ball = LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13rdf31_wb.pl"))
    @test st === :ok && ball === nothing
    want = _rdf31_want()
    @test length(want) == _RDF31_ROWS
    for i in 1:_RDF31_ROWS
        name = "t" * lpad(i, 2, '0')
        got = _rdf31_line(ld, _RDF31, name)
        got == want[name] || println(stderr, "  kernel: ", got, "\n  want:   ", want[name])
        @test got == want[name]
    end
end

@testset "packages/semweb: the tables and the C strings of rdf_db [$(nameof(_RDF31))]" begin
    # install_rdf_db() (C 9804-9815)
    @test collect(first.(LK.statistics_key)) == [
        :graphs, :triples, :resources, :indexed, :hash_quality, :predicates,
        :searched_nodes,
        :duplicates, :lingering, :literals, :triples, :gc
    ]
    @test collect(last.(LK.statistics_key)) == [1, 1, 1, 16, 1, 1, 1, 1, 1, 1, 2, 4]
    # a `char *` ends at the first NUL
    @test LK._rdf_cstring(UInt8[0x73, 0x00, 0x70]) == "s"
    @test LK._rdf_cstring(UInt8[0x73, 0x70]) == "sp"
    @test LK._rdf_cstring(UInt8[]) == ""
end
