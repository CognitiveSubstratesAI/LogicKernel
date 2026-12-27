# ORIGINAL: a differential of the callers of `nul_terminated_text` (pl-fli.c, 10.1.21): a text with a 0 code, in the kernel and in library(sgml)
# test/library/test_s13nulterm_swipl.jl — one program (test_s13nulterm_swipl.pl: rows t(Name, Line)), the kernel's lines compared
# with test_s13nulterm_swipl.out. The .out is written by swipl 11.1.0 (af9e2e7e); an older swipl on PATH cuts the text at its 0
# code (`yes(made)`, `yes(set)`), so there is no live run.
# NOT RUN on the kernel when written (edit-only): every expectation on the kernel is UNVERIFIED: gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _NTS = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _NTS_PL = joinpath(@__DIR__, "test_s13nulterm_swipl.pl")
const _NTS_OUT = joinpath(@__DIR__, "test_s13nulterm_swipl.out")
const _NTS_NROWS = 30

"The kernel's lines `NAME ANSWER` of the rows, in a fresh database."
function _nts_kernel(::Type{T})::Vector{String} where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _NTS_PL)
    @test st === :ok && ball === nothing
    lines = String[]
    for i in 1:_NTS_NROWS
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

@testset "S13NULTERM: a text with a 0 code is no 0-terminated string == swipl 11.1.0's answers" begin
    want = readlines(_NTS_OUT)
    # non-vacuity: every row answered, refusals and the good texts among them
    @test length(want) == _NTS_NROWS
    @test count(contains("nul_terminated_string("), want) == 14
    @test count(contains(" yes("), want) == 7
    got = _nts_kernel(_NTS)
    for (g, w) in zip(got, want)
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end
