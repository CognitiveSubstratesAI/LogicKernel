# ORIGINAL: every library of packages/ loads and answers once. test_s13pkgload_swipl.jl runs one program
# (test_s13pkgload_swipl.pl: rows t(Name, Line), one library each) and compares the kernel's lines with
# test_s13pkgload_swipl.out. The .out is /usr/local/bin/swipl's (10.1.12), except t09: that swipl has no
# library(pcre), so its line is written by hand. Needs the system's zlib, libarchive and libpcre2.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same; t09 is by hand, the build asked has no library(pcre).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _S13PL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _S13PL_PL = joinpath(@__DIR__, "test_s13pkgload_swipl.pl")
const _S13PL_OUT = joinpath(@__DIR__, "test_s13pkgload_swipl.out")
const _S13PL_NROWS = 13

"Load the program into a fresh database: its engine."
function _s13pl_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _S13PL_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The kernel's lines `NAME ANSWER` of the rows."
function _s13pl_kernel(::Type{T}, ld) where {T}
    lines = String[]
    for i in 1:_S13PL_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
        n = 0
        for a in LK.query_answers(ld, q)
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _s13pl_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13PKGLOAD: each library of packages/ loads and answers" begin
    want = readlines(_S13PL_OUT)
    # non-vacuity: every row answered, none with an error
    @test length(want) == _S13PL_NROWS
    @test count(contains(" yes("), want) == _S13PL_NROWS
    ld = _s13pl_load(_S13PL)
    cd(mktempdir()) do
        _s13pl_same(_s13pl_kernel(_S13PL, ld), want)
    end
end
