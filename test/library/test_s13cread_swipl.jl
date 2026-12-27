# ORIGINAL: a differential of library(readutil)'s foreign predicates (packages/clib/readutil.c) against swipl at the pin
# test/library/test_s13cread_swipl.jl — read_line_to_codes/2,3 and read_stream_to_codes/2,3 with the case of
# test_readutil.pl, through ONE program (test_s13cread_swipl.pl: rows t(Name, Line)), the kernel's lines compared with
# test_s13cread_swipl.out, written from swipl 10.1.20.
# NOT RUN when written (edit-only, S13CREAD): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RU = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _RU_PL = joinpath(@__DIR__, "test_s13cread_swipl.pl")
const _RU_OUT = joinpath(@__DIR__, "test_s13cread_swipl.out")
const _RU_NROWS = 34
const _RU_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)

# what swipl runs over the same program
const _RU_DRIVER = raw"""
main :- current_prolog_flag(argv, [P]), consult(P),
    forall(( between(1, 34, I), format(atom(N), "t~|~`0t~d~2+", [I]) ),
           ( findall(L, t(N, L), Ls), Ls \== []
           -> forall(member(L, Ls), format("~w ~w~n", [N, L]))
           ;  format("~w NOROW~n", [N]) )).
"""

"Load the program into a fresh database: its engine."
function _ru_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _RU_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_ru_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _ru_kernel(::Type{T}) where {T}
    ld = _ru_load(T)
    lines = String[]
    for i in 1:_RU_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _ru_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _ru_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13CREAD: readutil.c's predicates == swipl's answers (the .out), through a program" begin
    want = readlines(_RU_OUT)
    # non-vacuity: every row answered, successes, a failure and errors among them
    @test length(want) == _RU_NROWS && !any(endswith("NOROW"), want)
    @test count(contains(" yes("), want) == 28 && count(endswith(" no"), want) == 1
    @test count(contains(" ex("), want) == 5
    _ru_same(_ru_kernel(_RU), want)
end

@testset "S13CREAD oracle: swipl prints the .out again" begin
    # the inert-testset guard (audit D-0411 item 8): an assertion without swipl too
    @test length(readlines(_RU_OUT)) == _RU_NROWS
    if _RU_SWIPL === nothing
        @test_skip "swipl not on PATH (the pin: test_s13cread_swipl.out)"
    else
        drv = joinpath(mktempdir(), "drv.pl")
        write(drv, _RU_DRIVER)
        cmd = `$(_RU_SWIPL) -f none -q -g main -t halt $drv -- $(_RU_PL)`
        live = String.(
            split(chomp(read(pipeline(cmd; stdin=devnull, stderr=devnull), String)), '\n')
        )
        _ru_same(live, readlines(_RU_OUT))
    end
end
