# ORIGINAL: a differential of library(prolog_stream) (packages/clib/prolog_stream.c and .pl) against swipl at the pin
# test/library/test_s13cpstr_swipl.jl — open_prolog_stream/4, through ONE program (test_s13cpstr_swipl.pl: rows
# t(Name, Line), each row printing its own answer; t01-t04 are the tests of packages/clib/test_stream.pl), the kernel's
# lines compared with test_s13cpstr_swipl.out, written from swipl 10.1.20.
# NOT RUN when written (edit-only, S13CPSTR): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _PST = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _PST_PL = joinpath(@__DIR__, "test_s13cpstr_swipl.pl")
const _PST_OUT = joinpath(@__DIR__, "test_s13cpstr_swipl.out")
const _PST_NROWS = 32
const _PST_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)

# what swipl runs over the same program
const _PST_DRIVER = raw"""
main :- current_prolog_flag(argv, [P]), consult(P),
    forall(( between(1, 32, I), format(atom(N), "t~|~`0t~d~2+", [I]) ),
           ( findall(L, t(N, L), Ls), Ls \== []
           -> forall(member(L, Ls), format("~w ~w~n", [N, L]))
           ;  format("~w NOROW~n", [N]) )).
"""

"Load the program into a fresh database: its engine."
function _pst_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _PST_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_pst_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _pst_kernel(::Type{T}) where {T}
    ld = _pst_load(T)
    lines = String[]
    for i in 1:_PST_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _pst_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _pst_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13CPSTR: prolog_stream.c's predicate == swipl's answers (the .out), through a program" begin
    want = readlines(_PST_OUT)
    # non-vacuity: every row answered, answers and errors among them
    @test length(want) == _PST_NROWS && !any(endswith("NOROW"), want)
    @test count(contains(" yes("), want) == 28 && count(contains(" ex("), want) == 4
    _pst_same(_pst_kernel(_PST), want)
end

"A filter whose close function fails and says nothing."
struct _PstBadClose <: LK.AbstractSfilter end
LK.Sfilter_close(::_PstBadClose)::Int = -1

# White box: no program leaves another exception pending while a stream is closed. Upstream: `S__close` reports nothing over
# a pending exception (reportStreamError), and do_close with `force` then calls PL_clear_exception (pl-file.c).
@testset "S13FR4B: a forced close of a stream that fails to close leaves no exception pending" begin
    ld = LK.PL_local_data{_PST}(LK.PL_global_data{_PST}())
    new() = LK.Snew(_PstBadClose(), LK.SIO_OUTPUT | LK.SIO_FBUF, LK.Sfilterfunctions)
    # non-vacuity: the close fails and, not forced, raises
    @test !LK.do_close(ld, new(), false)
    @test LK.PL_exception(ld, 0) != 0
    # the exception is pending still
    @test LK.do_close(ld, new(), true)
    @test LK.PL_exception(ld, 0) == 0
end

@testset "S13CPSTR oracle: swipl prints the .out again" begin
    # the inert-testset guard (audit D-0411 item 8): an assertion without swipl too
    @test length(readlines(_PST_OUT)) == _PST_NROWS
    if _PST_SWIPL === nothing
        @test_skip "swipl not on PATH (the pin: test_s13cpstr_swipl.out)"
    else
        drv = joinpath(mktempdir(), "drv.pl")
        write(drv, _PST_DRIVER)
        cmd = `$(_PST_SWIPL) -f none -q -g main -t halt $drv -- $(_PST_PL)`
        live = String.(
            split(
                chomp(
                    read(
                        pipeline(
                            addenv(cmd, "LANG" => "C.UTF-8"); stdin=devnull, stderr=devnull
                        ),
                        String
                    )
                ),
                '\n'
            )
        )
        _pst_same(live, readlines(_PST_OUT))
    end
end
