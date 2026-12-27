# ORIGINAL: white-box rows of S13RDFROWS; the expected values are read off packages/semweb error.c, error.h at
# 273ae2b588c1 (swipl reaches get_prefixed_iri only through the foreign predicates, which the ported tests run).
# test/library/test_s13rdfrows_wb.jl — get_prefixed_iri, get_iri_ex, get_resource_or_var_ex (packages/semweb/error.jl).
# NOT RUN when written (edit-only): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RDFRW = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_rdfrw_word(ld::LK.PL_local_data{T}, s::AbstractString) where {T} =
    LK._atom_word!(ld, lk_sym(T, Symbol(s)))

"A term reference holding `alias:loc`; an `Int` argument is put as an integer."
function _rdfrw_colon(ld::LK.PL_local_data{T}, alias, loc) where {T}
    h = LK.PL_new_term_refs(ld, 2)
    for (i, x) in enumerate((alias, loc))
        if x isa Int
            @test LK.PL_put_integer(ld, h + (i - 1), x)
        else
            @test LK.PL_put_atom(ld, h + (i - 1), lk_sym(T, Symbol(x)))
        end
    end
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_cons_functor(ld, t, LK._err_functor(ld, Symbol(":"), 2), h, h + 1)
    return t
end

"The printed pending exception, which is then cleared; `\"\"` if there is none."
function _rdfrw_ball(ld)
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return ""
    ball = sprint(print, lk_answer(ld, ex))
    LK.PL_clear_exception(ld)
    return ball
end

"An engine and a database that knows the prefixes `ex` and the empty one `e`."
function _rdfrw_setup()
    T = _RDFRW
    ld = LK.PL_local_data{T}(LK.PL_global_data{T}())
    LK.PL_open_foreign_frame(ld)
    db = LK.new_db()
    LK.add_prefix(ld, db, _rdfrw_word(ld, "ex"), _rdfrw_word(ld, "http://example.org/"))
    LK.add_prefix(ld, db, _rdfrw_word(ld, "e"), _rdfrw_word(ld, ""))
    return T, ld, db
end

@testset "s13rdfrows: get_prefixed_iri" begin
    T, ld, db = _rdfrw_setup()
    ex = _rdfrw_word(ld, "ex")
    a = _rdfrw_word(ld, "a")
    full = _rdfrw_word(ld, "http://example.org/a")
    t = _rdfrw_colon(ld, "ex", "a")
    @test LK.cached_expansion(db.prefix_caches, ex, a) == 0
    @test LK.get_prefixed_iri(ld, db, t) == full
    @test LK.cached_expansion(db.prefix_caches, ex, a) == full  # it was cached
    b = _rdfrw_word(ld, "b")
    other = _rdfrw_word(ld, "urn:other")
    LK.cache_expansion(ld, db.prefix_caches, ex, b, other)
    # the cache is asked before the prefix is expanded
    @test LK.get_prefixed_iri(ld, db, _rdfrw_colon(ld, "ex", "b")) == other
    @test LK.get_prefixed_iri(ld, db, _rdfrw_colon(ld, "e", "")) === nothing  # an empty IRI
    @test LK.get_prefixed_iri(ld, db, _rdfrw_colon(ld, 1, "a")) === nothing
    @test LK.get_prefixed_iri(ld, db, _rdfrw_colon(ld, "ex", 1)) === nothing
    v = LK.PL_new_term_ref(ld)
    @test LK.get_prefixed_iri(ld, db, v) === nothing
    @test _rdfrw_ball(ld) == ""                                 # none of them raises
end

@testset "s13rdfrows: get_iri_ex" begin
    T, ld, db = _rdfrw_setup()
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_atom(ld, t, lk_sym(T, :a))
    @test LK.get_iri_ex(ld, db, t) == _rdfrw_word(ld, "a")
    @test LK.get_iri_ex(ld, db, _rdfrw_colon(ld, "ex", "a")) ==
        _rdfrw_word(ld, "http://example.org/a")
    @test _rdfrw_ball(ld) == ""
    @test LK.PL_put_integer(ld, t, 3)
    @test LK.get_iri_ex(ld, db, t) === nothing
    ball = _rdfrw_ball(ld)
    @test occursin("type_error", ball) && occursin("iri", ball)
    v = LK.PL_new_term_ref(ld)
    @test LK.get_iri_ex(ld, db, v) === nothing                  # a variable is no IRI
    @test occursin("instantiation_error", _rdfrw_ball(ld))
end

@testset "s13rdfrows: get_resource_or_var_ex" begin
    T, ld, db = _rdfrw_setup()
    v = LK.PL_new_term_ref(ld)
    @test LK.get_resource_or_var_ex(ld, db, v) == 0
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_atom(ld, t, lk_sym(T, :a))
    @test LK.get_resource_or_var_ex(ld, db, t) == _rdfrw_word(ld, "a")
    @test LK.get_resource_or_var_ex(ld, db, _rdfrw_colon(ld, "ex", "a")) ==
        _rdfrw_word(ld, "http://example.org/a")
    lit = LK.PL_new_term_ref(ld)
    @test LK.PL_cons_functor(ld, lit, LK._err_functor(ld, :literal, 1), t)
    @test LK.get_resource_or_var_ex(ld, db, lit) === nothing    # fails, no error
    @test _rdfrw_ball(ld) == ""
    @test LK.PL_put_integer(ld, t, 3)
    @test LK.get_resource_or_var_ex(ld, db, t) === nothing
    ball = _rdfrw_ball(ld)
    @test occursin("type_error", ball) && occursin("atom", ball)
end
