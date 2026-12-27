# ORIGINAL: a differential of library(archive) (packages/archive/archive.pl over archive4pl.c) against swipl 10.1.12,
# /usr/local/bin/swipl: the 10.1.20 of ~/.local/bin was built without library(archive). test_s13arch_swipl.jl runs one
# program (test_s13arch_swipl.pl: rows t(Name, Line), each row printing its own answer) and compares the kernel's lines
# with test_s13arch_swipl.out. Needs the system's libarchive.so.13.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _S13AR = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _S13AR_PL = joinpath(@__DIR__, "test_s13arch_swipl.pl")
const _S13AR_OUT = joinpath(@__DIR__, "test_s13arch_swipl.out")
const _S13AR_LIBRARY = normpath(
    joinpath(@__DIR__, "..", "..", "packages", "archive", "archive.pl")
)
const _S13AR_NROWS = 31

"Load the program into a fresh database: its engine."
function _s13ar_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _S13AR_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_s13ar_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _s13ar_kernel(::Type{T}, ld) where {T}
    lines = String[]
    for i in 1:_S13AR_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _s13ar_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"The files `module_property(archive, file(F))` answers."
function _s13ar_library_files(::Type{T}, ld)::Vector{String} where {T}
    file = LK.mk_expr(T, T[lk_sym(T, :file), lk_var(T, UInt64(1))])
    g = LK.mk_expr(T, T[lk_sym(T, :module_property), lk_sym(T, :archive), file])
    return String[
        LK.sym_text(LK.child(LK.child(LK.child(a, 3), 3), 2)) for
        a in LK.query_answers(ld, _s13ar_qualified(T, :user, g))
    ]
end

"Print the lines that differ, whole, then require the two equal."
function _s13ar_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13ARCH: library(archive) == swipl's answers (the .out), through a program" begin
    want = readlines(_S13AR_OUT)
    # non-vacuity: every row answered, successes and errors among them
    @test length(want) == _S13AR_NROWS
    @test count(contains(" yes("), want) == 13 && count(contains(" ex("), want) == 18
    ld = _s13ar_load(_S13AR)
    # the library under test is this tree's
    @test map(realpath, _s13ar_library_files(_S13AR, ld)) == [realpath(_S13AR_LIBRARY)]
    cd(mktempdir()) do
        _s13ar_same(_s13ar_kernel(_S13AR, ld), want)
    end
end
