# ORIGINAL: a differential of library(unicode) (packages/utf8proc/unicode.pl over unicode4pl.c) against swipl 10.1.20,
# ~/.local/bin/swipl, which was built without this package: unicode4pl.c @ 670634305216 was built with `swipl-ld -shared`
# against the libutf8proc 2.11.3 of Julia 1.13.4 (the library the port calls). test_s13utf8_swipl.jl runs one program
# (test_s13utf8_swipl.pl: rows t(Name, Line), each row printing its own answer) and compares the kernel's lines with
# test_s13utf8_swipl.out. The last testset pins the two answers that have no row from swipl (packages/utf8proc/unicode4pl.jl).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _S13U8 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _S13U8_PL = joinpath(@__DIR__, "test_s13utf8_swipl.pl")
const _S13U8_OUT = joinpath(@__DIR__, "test_s13utf8_swipl.out")
const _S13U8_LIBRARY = normpath(
    joinpath(@__DIR__, "..", "..", "packages", "utf8proc", "unicode.pl")
)
const _S13U8_NROWS = 96

"Load the program into a fresh database: its engine."
function _s13u8_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _S13U8_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_s13u8_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _s13u8_kernel(::Type{T}, ld) where {T}
    lines = String[]
    for i in 1:_S13U8_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _s13u8_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"The files `module_property(unicode, file(F))` answers."
function _s13u8_library_files(::Type{T}, ld)::Vector{String} where {T}
    file = LK.mk_expr(T, T[lk_sym(T, :file), lk_var(T, UInt64(1))])
    g = LK.mk_expr(T, T[lk_sym(T, :module_property), lk_sym(T, :unicode), file])
    return String[
        LK.sym_text(LK.child(LK.child(LK.child(a, 3), 3), 2)) for
        a in LK.query_answers(ld, _s13u8_qualified(T, :user, g))
    ]
end

"Print the lines that differ, whole, then require the two equal."
function _s13u8_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13UTF8: library(unicode) == swipl's answers (the .out), through a program" begin
    want = readlines(_S13U8_OUT)
    # non-vacuity: every row answered, successes and errors among them
    @test length(want) == _S13U8_NROWS
    @test count(contains(" yes("), want) == 61 && count(contains(" ex("), want) == 22
    ld = _s13u8_load(_S13U8)
    # the library under test is this tree's
    @test map(realpath, _s13u8_library_files(_S13U8, ld)) == [realpath(_S13U8_LIBRARY)]
    _s13u8_same(_s13u8_kernel(_S13U8, ld), want)
end

"The number of answers of `unicode:P(Args...)`."
function _s13u8_count(::Type{T}, ld, p::Symbol, args::Vector{T})::Int where {T}
    g = LK.mk_expr(T, T[lk_sym(T, p); args])
    return count(_ -> true, LK.query_answers(ld, _s13u8_qualified(T, :unicode, g)))
end

@testset "S13UTF8: a class the table does not list fails; an empty mapping result fails" begin
    T = _S13U8
    ld = _s13u8_load(T)
    bidi = LK.mk_expr(T, T[lk_sym(T, :bidi_class), lk_var(T, UInt64(1))])
    # U+2066 (LEFT-TO-RIGHT ISOLATE): its bidi class is not in unicode4pl.c's table
    @test _s13u8_count(T, ld, :unicode_property, T[lk_gnd(T, Int64(0x2066)), bidi]) == 0
    # non-vacuity: a listed class answers
    @test _s13u8_count(T, ld, :unicode_property, T[lk_gnd(T, Int64(0x41)), bidi]) == 1
    # U+00AD with [ignore] maps to the empty text
    ignore = LK.mk_expr(
        T, T[lk_sym(T, LK.LIST_CONS_NAME), lk_sym(T, :ignore), LK.mk_nil(T)]
    )
    out = lk_var(T, UInt64(2))
    @test _s13u8_count(T, ld, :unicode_map, T[lk_sym(T, Symbol("\u00ad")), out, ignore]) ==
        0
    @test _s13u8_count(T, ld, :unicode_map, T[lk_sym(T, Symbol("a\u00ad")), out, ignore]) ==
        1
end
