# ORIGINAL: white-box rows of packages/semweb/atom_map.jl (S13RDF11) through test_s13rdf11_wb.pl. The swipl on PATH has
# atom_map only inside rdf_db, so the expectations are read off atom_map.c.
# NOT RUN when written (edit-only): every expectation is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RDF11 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _RDF11_PL = joinpath(@__DIR__, "test_s13rdf11_wb.pl")
const _RDF11_WANT = [
    "yes([1,2])",
    "yes([1])",
    "yes([2])",
    "yes([])",
    "ex(domain_error(keywords,[not(a)]))",
    "ex(type_error(list,foo))",
    "yes([-3,5,apple,apricot,banana])",
    "yes(2)",
    "no",
    "yes([apple,apricot])",
    "yes(['Apple',apple])",
    "yes([5])",
    "yes([-3])",
    "yes([-3,5])",
    "yes(2-3)",
    "yes(2-3)",
    "yes([2]/(2-2))",
    "yes(1-1)",
    "yes((1-1)/[])",
    "yes((0-0)/[])",
    "yes([1,var,2])",
    "yes(gone)",
    "ex(type_error(atom_map,foo))",
    "ex(type_error('atom or integer',f(x)))",
    "ex(representation_error(integer_range))",
    "ex(type_error(statistics_key,foo))",
    "ex(type_error('key-specifier',foo(1,2)))",
    "yes([100,25,1300])",
    "yes([])",
    # a specification without name and arity (atom_map.jl, rdf_keys_in_literal_map_proteced)
    "ex(type_error('key-specifier',1))"
]

"The kernel's answers of the rows, in order."
function _rdf11_kernel(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _RDF11_PL)
    @test st === :ok && ball === nothing
    lines = String[]
    for i in eachindex(_RDF11_WANT)
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
        n = 0
        for a in LK.query_answers(ld, q)
            n += 1
            push!(lines, LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, "NOROW")
    end
    return lines
end

@testset "S13RDF11: the literal maps of atom_map.c" begin
    got = _rdf11_kernel(_RDF11)
    @test length(got) == length(_RDF11_WANT)
    for (i, (g, w)) in enumerate(zip(got, _RDF11_WANT))
        g == w || println(stderr, "  t", i, " kernel: ", g, "\n       want:   ", w)
        @test g == w
    end
end
