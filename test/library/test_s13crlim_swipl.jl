# ORIGINAL: a differential of library(rlimit), library(syslog) and library(mallocinfo) (packages/clib) against swipl at the pin
# test/library/test_s13crlim_swipl.jl — rlimit/3, openlog/3, syslog/2,3, closelog/0 and the mallinfo predicates,
# through ONE program (test_s13crlim_swipl.pl: rows t(Name, Line), each row printing its own answer), the kernel's
# lines compared with test_s13crlim_swipl.out, written from swipl 10.1.20. No row changes a limit: a soft limit is
# read, set to its present value, or refused. malloc_info/1 has no row: it loads its XML with library(sgml).
# NOT RUN when written (edit-only, S13CRLIM): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _RL_PL = joinpath(@__DIR__, "test_s13crlim_swipl.pl")
const _RL_OUT = joinpath(@__DIR__, "test_s13crlim_swipl.out")
const _RL_NROWS = 39
const _RL_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)

# what swipl runs over the same program
const _RL_DRIVER = raw"""
main :- current_prolog_flag(argv, [P]), consult(P),
    forall(( between(1, 39, I), format(atom(N), "t~|~`0t~d~2+", [I]) ),
           ( findall(L, t(N, L), Ls), Ls \== []
           -> forall(member(L, Ls), format("~w ~w~n", [N, L]))
           ;  format("~w NOROW~n", [N]) )).
"""

"Load the program into a fresh database: its engine."
function _rl_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _RL_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_rl_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _rl_kernel(::Type{T}) where {T}
    ld = _rl_load(T)
    lines = String[]
    for i in 1:_RL_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _rl_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _rl_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13CRLIM: the three libraries' predicates == swipl's answers (the .out), through a program" begin
    want = readlines(_RL_OUT)
    # non-vacuity: every row answered, successes, failures and errors among them
    @test length(want) == _RL_NROWS && !any(endswith("NOROW"), want)
    @test count(contains(" yes("), want) == 17 && count(endswith(" no"), want) == 4
    @test count(contains(" ex("), want) == 18
    _rl_same(_rl_kernel(_RL), want)
end

@testset "S13CRLIM oracle: swipl prints the .out again" begin
    # the inert-testset guard (audit D-0411 item 8): an assertion without swipl too
    @test length(readlines(_RL_OUT)) == _RL_NROWS
    if _RL_SWIPL === nothing
        @test_skip "swipl not on PATH (the pin: test_s13crlim_swipl.out)"
    else
        drv = joinpath(mktempdir(), "drv.pl")
        write(drv, _RL_DRIVER)
        cmd = `$(_RL_SWIPL) -f none -q -g main -t halt $drv -- $(_RL_PL)`
        live = String.(
            split(chomp(read(pipeline(cmd; stdin=devnull, stderr=devnull), String)), '\n')
        )
        _rl_same(live, readlines(_RL_OUT))
    end
end
