# ORIGINAL: a differential of the foreign libraries of packages/nlp (isub.c, pl-isub.c) against swipl 11.1.0 with
# these C files built by swipl-ld.
# test/library/test_s13nlp_swipl.jl — one program (test_s13nlp_swipl.pl: rows t(Name, Line)), the kernel's lines compared
# with test_s13nlp_swipl.out. The .out is written by that swipl; the swipl on PATH has no nlp package, so no live run.
# NOT RUN when written (edit-only, S13NLP): every expectation on the kernel is UNVERIFIED: gate decides.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _NLP = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _NLP_PL = joinpath(@__DIR__, "test_s13nlp_swipl.pl")
const _NLP_OUT = joinpath(@__DIR__, "test_s13nlp_swipl.out")
const _NLP_NROWS = 25

"Load the program into a fresh database: its engine."
function _nlp_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _NLP_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_nlp_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _nlp_kernel(::Type{T}) where {T}
    ld = _nlp_load(T)
    lines = String[]
    for i in 1:_NLP_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _nlp_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _nlp_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13NLP: isub == swipl's answers (the .out), through a program" begin
    want = readlines(_NLP_OUT)
    # non-vacuity: every row answered, successes and errors among them
    @test length(want) == _NLP_NROWS
    @test count(contains(" yes("), want) >= 18
    @test count(contains(" ex("), want) >= 5
    _nlp_same(_nlp_kernel(_NLP), want)
end

# 10.1.21 (packages-nlp f162d40), from the C: the installed swipl is 10.1.20 and looks for no signal here.
@testset "S13SYNCP: isub looks for signals while it computes" begin
    a = UInt32[fill(UInt32('a'), 200); UInt32(0)]
    b = UInt32[fill(UInt32('b'), 200); UInt32(0)]
    calls = Ref(0)
    never() = (calls[] += 1; false)
    second() = (calls[] += 1; calls[] == 2)
    want = LK.isub_score(a, b, 0, 2)
    @test want == -1.0                                      # nothing in common: not the 0.0 of an interrupt
    @test LK.isub_score_inplace(copy(a), copy(b), 0, 2, never) == want
    @test calls[] == 4                                      # at 0, 64, 128 and 192 of the one pass
    calls[] = 0
    @test LK.isub_score_inplace(copy(a), copy(b), 0, 2, second) == 0.0
    @test calls[] == 2

    # `'$isub'/5` itself: SIGALRM's entry of initSignals has PLSIG_THROW, so serving it raises
    gd = LK.PL_global_data{_NLP}()
    ld = LK.PL_local_data{_NLP}(gd)
    LK.PL_open_foreign_frame(ld)
    @test (gd.signals_handlers[LK.SIGNAL_INDEX(14)].flags & LK.PLSIG_THROW) != 0
    ctx = LK.foreign_context{_NLP}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    function args()
        t = LK.PL_new_term_refs(ld, 5)
        LK.PL_put_atom(ld, t, lk_sym(_NLP, :abc))
        LK.PL_put_atom(ld, t + 1, lk_sym(_NLP, :abd))
        LK.PL_put_int64(ld, t + 3, 0)
        LK.PL_put_int64(ld, t + 4, 2)
        return t
    end
    t = args()
    @test !LK.isub_interrupted(ld)
    @test LK.pl_isub5_va(ld, t, 5, ctx) == LK.FTRUE
    @test ld.exception_term == 0 && !LK.PL_is_variable(ld, t + 2)
    t = args()
    LK.raiseSignal(ld, 14)
    @test LK.pl_isub5_va(ld, t, 5, ctx) == LK.FFALSE
    @test ld.exception_term != 0 && LK.PL_is_variable(ld, t + 2)
end
