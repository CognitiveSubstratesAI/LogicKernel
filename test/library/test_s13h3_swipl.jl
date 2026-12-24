# ORIGINAL: a differential of the foreign library http_stream (packages/http/multipart.c, cgi_stream.c) against swipl
# 10.1.20 built with these C files.
# test/library/test_s13h3_swipl.jl — one program (test_s13h3_swipl.pl: rows t(Name, Line)), the kernel's lines compared
# with test_s13h3_swipl.out. The .out is written by that swipl; the swipl on PATH has no http package, so no live run.
# The rows write their files in the working directory: a temporary one.
# NOT RUN when written (edit-only, S13H3B): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _H3 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _H3_PL = joinpath(@__DIR__, "test_s13h3_swipl.pl")
const _H3_OUT = joinpath(@__DIR__, "test_s13h3_swipl.out")
const _H3_NROWS = 69

"Load the program into a fresh database: its engine."
function _h3_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _H3_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_h3_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _h3_kernel(::Type{T}) where {T}
    ld = _h3_load(T)
    lines = String[]
    for i in 1:_H3_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _h3_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _h3_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13H3B: the multipart and CGI streams == swipl's answers (the .out), through a program" begin
    want = readlines(_H3_OUT)
    # non-vacuity: every row answered, successes and errors among them
    @test length(want) == _H3_NROWS
    @test count(contains(" yes("), want) >= 14
    @test count(contains(" ex("), want) >= 6
    @test count(contains(" io("), want) >= 5
    cd(mktempdir()) do
        _h3_same(_h3_kernel(_H3), want)
    end
end

# DIVERGES (packages/http/multipart.jl, multipart_parser_execute): a stream opened without boundary/1 has no lookbehind
# buffer; upstream gives no answer to compare with, so the kernel's answer is pinned.
@testset "S13H3B: multipart_open/3 without boundary: a CR in the data is refused" begin
    cd(mktempdir()) do
        ld = _h3_load(_H3)
        g = LK.mk_expr(
            _H3, _H3[lk_sym(_H3, :no_boundary), lk_var(_H3, UInt64(1))]
        )
        got = [
            LK.sym_text(LK.child(LK.child(a, 3), 2)) for
            a in LK.query_answers(ld, _h3_qualified(_H3, :user, g))
        ]
        @test got == ["io(read)"]
    end
end
