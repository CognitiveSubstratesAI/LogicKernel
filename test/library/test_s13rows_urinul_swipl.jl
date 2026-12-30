# ORIGINAL: a differential of library(uri) (packages/clib/uri.c, uri.pl) against swipl 11.1.0
# test/library/test_s13rows_urinul_swipl.jl — a base text that holds a character of code zero (audit D-1796 item 2),
# through ONE program (test_s13rows_urinul_swipl.pl: rows t(Name, Line), asked in order), the kernel's lines compared
# with test_s13rows_urinul_swipl.out, written from swipl 11.1.0 (af9e2e7e).
# NOT RUN when written (edit-only): every expectation on the kernel is UNVERIFIED.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _UR = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _UR_PL = joinpath(@__DIR__, "test_s13rows_urinul_swipl.pl")
const _UR_OUT = joinpath(@__DIR__, "test_s13rows_urinul_swipl.out")
const _UR_NROWS = 20

# uri.c `base_ranges` keeps the thread's last base and compares the next one with `wcscmp`, which stops at the character
# of code zero; rows t18, t19, t20 answer from the earlier base, as swipl 11.1.0 does (the rows are asked in order).

"Load the program into a fresh database: its engine."
function _ur_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _UR_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_ur_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _ur_kernel(::Type{T}) where {T}
    ld = _ur_load(T)
    lines = String[]
    for i in 1:_UR_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _ur_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _ur_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13ROWS1230: uri with a zero character in the base == swipl's answers (the .out)" begin
    want = readlines(_UR_OUT)
    @test length(want) == _UR_NROWS && all(contains(" yes("), want)
    _ur_same(_ur_kernel(_UR), want)
end
