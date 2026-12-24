# ORIGINAL: a differential of library(sched) (packages/clib/sched.c) and of library(desktop) against swipl at the pin
# test/library/test_s13cschd_swipl.jl — setpriority/3, getpriority/3, and desktop_open/1,2 where neither a display nor a
# network is needed (errors, and the openers `true` and `false`), through ONE program (test_s13cschd_swipl.pl: rows
# t(Name, Line)), the kernel's lines compared with test_s13cschd_swipl.out, written from swipl 10.1.20. Row t18 expects a
# user that is not root.
# NOT RUN when written (edit-only, S13CSCHD): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SC = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _SC_PL = joinpath(@__DIR__, "test_s13cschd_swipl.pl")
const _SC_OUT = joinpath(@__DIR__, "test_s13cschd_swipl.out")
const _SC_NROWS = 26
const _SC_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)

# what swipl runs over the same program
const _SC_DRIVER = raw"""
main :- current_prolog_flag(argv, [P]), consult(P),
    forall(( between(1, 26, I), format(atom(N), "t~|~`0t~d~2+", [I]) ),
           ( findall(L, t(N, L), Ls), Ls \== []
           -> forall(member(L, Ls), format("~w ~w~n", [N, L]))
           ;  format("~w NOROW~n", [N]) )).
"""

"Load the program into a fresh database: its engine."
function _sc_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _SC_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_sc_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _sc_kernel(::Type{T}) where {T}
    ld = _sc_load(T)
    lines = String[]
    for i in 1:_SC_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _sc_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _sc_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13CSCHD: sched.c and desktop.pl == swipl's answers (the .out), through a program" begin
    want = readlines(_SC_OUT)
    # non-vacuity: every row answered, successes, failures and errors among them
    @test length(want) == _SC_NROWS && !any(endswith("NOROW"), want)
    @test count(contains(" yes("), want) == 7 && count(endswith(" no"), want) == 1
    @test count(contains(" ex("), want) == 18
    _sc_same(_sc_kernel(_SC), want)
end

@testset "S13CSCHD oracle: swipl prints the .out again" begin
    # the inert-testset guard (audit D-0411 item 8): an assertion without swipl too
    @test length(readlines(_SC_OUT)) == _SC_NROWS
    if _SC_SWIPL === nothing
        @test_skip "swipl not on PATH (the pin: test_s13cschd_swipl.out)"
    else
        drv = joinpath(mktempdir(), "drv.pl")
        write(drv, _SC_DRIVER)
        cmd = `$(_SC_SWIPL) -f none -q -g main -t halt $drv -- $(_SC_PL)`
        live = String.(
            split(chomp(read(pipeline(cmd; stdin=devnull, stderr=devnull), String)), '\n')
        )
        _sc_same(live, readlines(_SC_OUT))
    end
end
