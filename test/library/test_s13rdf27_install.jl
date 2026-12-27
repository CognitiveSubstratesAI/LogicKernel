# ORIGINAL: the last predicates of rdf_db.c and rdf_resource/1 (packages/semweb) through the static extension rdf_db.
# The expected lines are the output of swipl 10.1.12 (its packages/semweb Prolog files are those of the pin) on the .pl file.
# Row t10: rdf_db.c match_label raises for `exact` (its test is a statement of its own before the chain).
# NOT RUN when written (edit-only, S13RDF27): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RDF27 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _RDF27_PL = joinpath(@__DIR__, "test_s13rdf27_install.pl")
const _RDF27_WANT = [
    "t01 true",
    "t02 false",
    "t03 false",
    "t04 true",
    "t05 true",
    "t06 true",
    "t07 false",
    "t08 false",
    "t09 false",
    "t10 domain_error(search_method,exact)",
    "t11 true",
    "t12 true",
    "t13 false",
    "t14 true",
    "t15 true",
    "t16 domain_error(search_method,foo)",
    "t17 type_error(f(x))",
    "t18 <",
    "t19 <",
    "t20 >",
    "t21 <",
    "t22 =",
    "t23 30000",
    "t24 type_error(123)",
    "t25 false",
    "t26 false",
    "t27 type_error(foo)",
    "t28 true"
]

"Load the program into a fresh database: its engine."
function _rdf27_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _RDF27_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_rdf27_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _rdf27_kernel(::Type{T}) where {T}
    ld = _rdf27_load(T)
    lines = String[]
    for i in 1:length(_RDF27_WANT)
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _rdf27_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

@testset "packages/semweb: the last predicates of rdf_db [$(nameof(_RDF27))]" begin
    got = _rdf27_kernel(_RDF27)
    for (g, w) in zip(got, _RDF27_WANT)
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == _RDF27_WANT
end

# An extension's entry is called by `_fcall_va` (src/pl-ext.jl): one registered without the varargs flag reached the table of the built-ins
# with one argument per term, whose index it does not have.
@testset "every static extension's entry has the varargs flag and a varargs method" begin
    T = _RDF27
    VA = Tuple{LK.PL_local_data{T}, LK.term_t, Int, LK.control_t{T}}
    entries = LK._FOREIGN_VA[(LK._N_BUILTIN_VA + 1):end]
    @test length(entries) > 400
    @test isempty([
        (e.predicate_name, e.arity) for e in entries if
        (e.flags & LK.PL_FA_VARARGS) == 0 || !hasmethod(e.function_, VA)
    ])
end
