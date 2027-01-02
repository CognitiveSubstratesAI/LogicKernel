# ORIGINAL: a differential of library(uri) (packages/clib/uri.c, uri.pl) against swipl at the pin
# test/library/test_s13curi_swipl.jl — the cases of packages/clib/test_uri.pl and further mode and error rows, through
# ONE program (test_s13curi_swipl.pl: rows t(Name, Line), each row printing its own answer), the kernel's lines compared
# with test_s13curi_swipl.out, written from swipl 10.1.20.
# NOT RUN when written (edit-only, S13CURI): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _UR = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _UR_PL = joinpath(@__DIR__, "test_s13curi_swipl.pl")
const _UR_OUT = joinpath(@__DIR__, "test_s13curi_swipl.out")
const _UR_NROWS = 77
# the rows 10.1.20 answers in the same way; the .out is written with the clib C of 10.1.21 (packages-clib 5ff56f1), t36 and
# t71..t76 by uri.c of packages-clib 158284f
const _UR_PINNED = setdiff([1:70; 77], (36, 50, 55, 57, 59, 60, 61, 62, 63, 66, 68))
const _UR_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)

# what swipl runs over the same program
const _UR_DRIVER = raw"""
main :- current_prolog_flag(argv, [P|As]), consult(P),
    forall(( member(A, As), atom_number(A, I), format(atom(N), "t~|~`0t~d~2+", [I]) ),
           ( findall(L, t(N, L), Ls), Ls \== []
           -> forall(member(L, Ls), format("~w ~w~n", [N, L]))
           ;  format("~w NOROW~n", [N]) )).
"""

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

@testset "S13CURI: library(uri) == swipl's answers (the .out), through a program" begin
    want = readlines(_UR_OUT)
    # non-vacuity: every row answered, successes, failures and errors among them
    @test length(want) == _UR_NROWS && !any(endswith("NOROW"), want)
    @test any(contains(" ex("), want) && count(contains(" yes("), want) >= 40
    _ur_same(_ur_kernel(_UR), want)
end

@testset "S13CURI oracle: swipl prints the .out again" begin
    # the inert-testset guard (audit D-0411 item 8): an assertion without swipl too
    @test length(readlines(_UR_OUT)) == _UR_NROWS
    if _UR_SWIPL === nothing
        @test_skip "swipl not on PATH (the pin: test_s13curi_swipl.out)"
    else
        drv = joinpath(mktempdir(), "drv.pl")
        write(drv, _UR_DRIVER)
        cmd = `$(_UR_SWIPL) -f none -q -g main -t halt $drv -- $(_UR_PL) $(_UR_PINNED)`
        live = String.(
            split(chomp(read(pipeline(cmd; stdin=devnull, stderr=devnull), String)), '\n')
        )
        _ur_same(live, readlines(_UR_OUT)[_UR_PINNED])
    end
end
