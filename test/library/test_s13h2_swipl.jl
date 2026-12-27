# ORIGINAL: a differential of the foreign half of library(http/websocket) (packages/http/websocket.c) against swipl
# at the pin
# test/library/test_s13h2_swipl.jl — one program (test_s13h2_swipl.pl: rows t(Name, Line), each row printing its own
# answer), the kernel's lines compared with test_s13h2_swipl.out, written from swipl 10.1.20 with the http package of
# 30b2b157e (upstream 10.1.21). Row t57 is the kernel's own (k/2 in the program).
# NOT RUN when written (edit-only, S13H2B): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _WS = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _WS_PL = joinpath(@__DIR__, "test_s13h2_swipl.pl")
const _WS_OUT = joinpath(@__DIR__, "test_s13h2_swipl.out")
const _WS_NROWS = 78
const _WS_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)

# what swipl runs over the same program
const _WS_DRIVER = raw"""
main :- current_prolog_flag(argv, [P]), consult(P),
    forall(( between(1, 78, I), format(atom(N), "t~|~`0t~d~2+", [I]) ),
           ( findall(L, t(N, L), Ls), Ls \== []
           -> forall(member(L, Ls), format("~w ~w~n", [N, L]))
           ;  format("~w NOROW~n", [N]) )).
"""

"Load the program into a fresh database: its engine."
function _ws_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _WS_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_ws_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _ws_kernel(::Type{T}) where {T}
    ld = _ws_load(T)
    lines = String[]
    for i in 1:_WS_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _ws_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

# load_foreign_library/1: use_foreign_library/1 given with -g runs as an initialization goal, whose error is printed and not raised
"Whether swipl finds the foreign library of http/websocket."
function _ws_swipl_has_foreign()
    goal = "catch(load_foreign_library(foreign(websocket)), _, halt(3))"
    cmd = `$(_WS_SWIPL) -f none -q -g $goal -t halt`
    return success(pipeline(cmd; stdin=devnull, stdout=devnull, stderr=devnull))
end

"Print the lines that differ, whole, then require the two equal."
function _ws_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13H2: library(http/websocket) == swipl's answers (the .out), through a program" begin
    want = readlines(_WS_OUT)
    # non-vacuity: every row answered, successes, a failure and errors among them
    @test length(want) == _WS_NROWS
    @test count(contains(" yes("), want) >= 40
    @test count(endswith(" no"), want) >= 1
    @test count(contains(" ex("), want) >= 30
    cd(mktempdir()) do
        _ws_same(_ws_kernel(_WS), want)
    end
end

# The kernel's own row (no row in the .out): ws_send/1 on a writing stream with no message started.
@testset "S13H2: ws_send/1 with no message started raises a permission error" begin
    cd(mktempdir()) do
        ld = _ws_load(_WS)
        g = LK.mk_expr(
            _WS,
            _WS[
                lk_sym(_WS, :k), lk_sym(_WS, :k57), lk_var(_WS, UInt64(1))
            ]
        )
        got = String[
            LK.sym_text(LK.child(LK.child(a, 3), 3)) for
            a in LK.query_answers(ld, _ws_qualified(_WS, :user, g))
        ]
        @test got == ["ex(permission_error(send,ws_stream,stream))"]
    end
end

@testset "S13H2 oracle: swipl prints the .out again" begin
    # the inert-testset guard (audit D-0411 item 8): an assertion without swipl too
    @test length(readlines(_WS_OUT)) == _WS_NROWS
    if _WS_SWIPL === nothing
        @test_skip "swipl not on PATH (the pin: test_s13h2_swipl.out)"
    elseif !_ws_swipl_has_foreign()
        @test_skip "swipl without the http package's foreign(websocket) (the pin: test_s13h2_swipl.out)"
    else
        drv = joinpath(mktempdir(), "drv.pl")
        write(drv, _WS_DRIVER)
        cd(mktempdir()) do
            cmd = `$(_WS_SWIPL) -f none -q -g main -t halt $drv -- $(_WS_PL)`
            text = read(pipeline(cmd; stdin=devnull, stderr=devnull), String)
            _ws_same(String.(split(chomp(text), '\n')), readlines(_WS_OUT))
        end
    end
end
