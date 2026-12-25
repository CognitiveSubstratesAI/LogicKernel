# ORIGINAL: white-box tests of the atom references packages/semweb takes and drops (S13ATREF1). The expected counts follow
# the C's PL_register_atom() and PL_unregister_atom() calls. NOT RUN here: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _ATREF1 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"An engine and a turtle parser of an empty text."
function _atref1_parser(::Type{T}) where {T}
    ld = LK.PL_local_data{T}(LK.PL_global_data{T}())
    bytes = Vector{UInt8}(codeunits(" "))
    s = LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(bytes), Ref(length(bytes)), "r")
    return ld, LK.ttl_new_turtle_parser(ld, s)
end

_atref1_atom(ld, name::String) =
    LK.PL_new_atom_wchars(ld, length(name), UInt32.(collect(name)))

"The references of the atom `a`."
function _atref1_count(ld, a)
    p = LK.atomValue(ld.atoms, LK._atom_word!(ld, a))
    return Int(LK.ATOM_REF_COUNT(@atomic p.references))
end

@testset "turtle.c atom_resource, set_atom_resource, clear_handle_resource" begin
    ld, ts = _atref1_parser(_ATREF1)
    a = _atref1_atom(ld, "s13atref1_a")
    b = _atref1_atom(ld, "s13atref1_b")
    a0, b0 = _atref1_count(ld, a), _atref1_count(ld, b)

    r = LK.ttl_atom_resource(ld, ts, a)
    @test _atref1_count(ld, a) == a0 + 1
    @test LK.ttl_set_atom_resource(ld, r, a)                # the same atom: nothing changes
    @test _atref1_count(ld, a) == a0 + 1
    LK.ttl_free_resource(ld, ts, r)
    @test _atref1_count(ld, a) == a0
    @test r.handle === nothing

    r = LK.ttl_atom_resource(ld, ts, a)
    LK.PL_register_atom(ld, b)                              # the reference clear_resource drops
    @test LK.ttl_set_atom_resource(ld, r, b)                # as the C: the new atom is not registered
    @test _atref1_count(ld, a) == a0
    @test _atref1_count(ld, b) == b0 + 1
    LK.ttl_free_resource(ld, ts, r)
    @test _atref1_count(ld, b) == b0

    r = LK.ttl_atom_resource(ld, ts, a)
    r.constant = true
    LK.ttl_clear_handle_resource(ld, r)                     # a constant keeps its atom
    @test _atref1_count(ld, a) == a0 + 1
    @test r.handle !== nothing
end

@testset "turtle.c put_resource registers the atom it makes" begin
    ld, ts = _atref1_parser(_ATREF1)
    iri = "http://example.org/s13atref1"
    a = _atref1_atom(ld, iri)
    a0 = _atref1_count(ld, a)
    r = LK.ttl_new_resource(ts, LK.ttl_wcs(iri))
    t = LK.PL_new_term_ref(ld)

    @test LK.ttl_put_resource(ld, ts, t, r)
    @test _atref1_count(ld, a) == a0 + 1
    @test LK.ttl_put_resource(ld, ts, t, r)                 # the handle is kept
    @test _atref1_count(ld, a) == a0 + 1
    LK.ttl_clear_resource(ld, r)
    @test _atref1_count(ld, a) == a0
end

@testset "turtle.c clear_turtle_parser releases the graph's atom" begin
    ld, ts = _atref1_parser(_ATREF1)
    a = _atref1_atom(ld, "s13atref1_g")
    a0 = _atref1_count(ld, a)
    LK.ttl_set_graph(ld, ts, LK.ttl_atom_resource(ld, ts, a), nothing)
    @test _atref1_count(ld, a) == a0 + 1
    in = ts.input                                           # locked, as the PL_get_stream of create_turtle_parser leaves it
    in === nothing || @test LK.getStream(in) === in
    LK.ttl_clear_turtle_parser(ld, ts)
    @test _atref1_count(ld, a) == a0
end

@testset "rdf_db: a built-in atom is not counted" begin
    ld, _ = _atref1_parser(_ATREF1)
    nil = ld.atom_nil_w
    fresh = LK._atom_word!(ld, _atref1_atom(ld, "s13atref1_m"))
    count(w) = Int(LK.ATOM_REF_COUNT(@atomic LK.atomValue(ld.atoms, w).references))
    n0, f0 = count(nil), count(fresh)

    for w in (nil, fresh)
        LK.lock_datum(ld, LK.atom_to_datum(ld, w))
    end
    @test count(nil) == n0
    @test count(fresh) == f0 + 1
    LK.unlock_datum(ld, LK.atom_to_datum(ld, fresh))
    LK.unlock_datum(ld, LK.atom_to_datum(ld, nil))
    LK._rdf_unregister(ld, nil)
    @test count(nil) == n0
    @test count(fresh) == f0
end
