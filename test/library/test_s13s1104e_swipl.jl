# ORIGINAL: a differential of what the .pl files of packages/http, pengines, pldoc, sgml and clib do since swipl 11.0.4 where upstream
# has no test of it (S13S1104E)
# test/library/test_s13s1104e_swipl.jl — one program (test_s13s1104e_swipl.pl: rows t(Name, Line)), the kernel's lines compared with
# test_s13s1104e_swipl.out. The .out is swipl 11.0.4's (a full build). The swipl on PATH has no http, pengines or
# pldoc package, so no live run.
# NOT RUN on the kernel when written (edit-only, S13S1104E): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _S04E = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _S04E_PL = joinpath(@__DIR__, "test_s13s1104e_swipl.pl")
const _S04E_OUT = joinpath(@__DIR__, "test_s13s1104e_swipl.out")
const _S04E_NROWS = 32

"Load the program into a fresh database: its engine."
function _s04e_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _S04E_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_s04e_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _s04e_kernel(::Type{T}) where {T}
    ld = _s04e_load(T)
    lines = String[]
    for i in 1:_S04E_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _s04e_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _s04e_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13S1104E: the packages' libraries at 11.0.4 == swipl's answers (the .out), through a program" begin
    want = readlines(_S04E_OUT)
    # non-vacuity: every row answered, successes, failures and errors among them
    @test length(want) == _S04E_NROWS
    @test count(contains(" yes("), want) == 25 && count(endswith(" no"), want) == 2
    @test count(contains(" ex("), want) == 5
    cd(mktempdir()) do
        _s04e_same(_s04e_kernel(_S04E), want)
    end
end
