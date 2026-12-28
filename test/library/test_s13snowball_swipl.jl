# ORIGINAL: a differential of the foreign library snowball (packages/nlp/snowball.c with libstemmer_c) against swipl
# 10.1.20 with those C files built by swipl-ld.
# test/library/test_s13snowball_swipl.jl — one program (test_s13snowball_swipl.pl: rows t(Name, Line)), the kernel's lines
# compared with test_s13snowball_swipl.out: five words of each algorithm, ISO codes, text forms, the algorithm list and
# the errors. The .out is written by that swipl; the swipl on PATH has no nlp package, so no live run. Finnish rows reach
# the `among` functions (the number dispatch of packages/nlp/snowball_runtime.jl, a forced difference from C pointers).
# NOT RUN when written (edit-only, S13SNOW1): every expectation on the kernel is UNVERIFIED: gate decides.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SNOW = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _SNOW_PL = joinpath(@__DIR__, "test_s13snowball_swipl.pl")
const _SNOW_OUT = joinpath(@__DIR__, "test_s13snowball_swipl.out")
const _SNOW_NROWS = 29

"Load the program into a fresh database: its engine."
function _snow_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _SNOW_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_snow_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _snow_kernel(::Type{T}) where {T}
    ld = _snow_load(T)
    lines = String[]
    for i in 1:_SNOW_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _snow_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _snow_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13SNOW1: snowball == swipl's answers (the .out), through a program" begin
    want = readlines(_SNOW_OUT)
    # non-vacuity: every row answered, successes and errors among them
    @test length(want) == _SNOW_NROWS
    @test count(contains(" yes("), want) >= 23
    @test count(contains(" ex("), want) >= 6
    _snow_same(_snow_kernel(_SNOW), want)
end

# White box: `PL_register_atom(lang)` of get_lang_stemmer and `stem_destroy_cache`, read from snowball.c at 7e3802e5d8ae.
@testset "S13DIVEDIT3: the cache of stemmers holds its atoms until the thread ends" begin
    T = _SNOW
    gd = LK.setupProlog(T)
    ld = LK.PL_local_data{T}(gd)
    LK.PL_open_foreign_frame(ld)
    lang = lk_sym(T, :porter)
    refs() = Int(
        LK.ATOM_REF_COUNT(
            @atomic LK.atomValue(ld.atoms, LK._atom_word!(ld, lang)).references)
    )
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_atom(ld, t, lang)
    LK.stem_destroy_cache(gd, ld, nothing)              # no cache: nothing to do
    before = refs()
    st = LK.get_lang_stemmer(ld, t)
    @test st isa LK.sb_stemmer
    @test refs() == before + 1
    @test LK.get_lang_stemmer(ld, t) === st             # cached: no second reference
    @test refs() == before + 1

    other = LK.setupProlog(T)                           # another database has a cache of its own
    ld2 = LK.PL_local_data{T}(other)
    LK.PL_open_foreign_frame(ld2)
    t2 = LK.PL_new_term_ref(ld2)
    @test LK.PL_put_atom(ld2, t2, lang)
    @test LK.get_lang_stemmer(ld2, t2) !== st
    @test LK.get_cache(other) !== LK.get_cache(gd)

    LK.stem_destroy_cache(gd, ld, nothing)
    @test refs() == before
    @test LK.get_lang_stemmer(ld, t) !== st             # made again
    LK.stem_destroy_cache(gd, ld, nothing)
    LK.stem_destroy_cache(other, ld2, nothing)
end
