# ORIGINAL: a differential of library(memory_file)'s foreign predicates (packages/clib/memfile.c) against swipl at the pin
# test/library/test_s13cmemf_swipl.jl — creation, the four stream modes, insert/delete, atom files, substring,
# line_position, utf8_position, seek and the errors, through ONE program (test_s13cmemf_swipl.pl: rows t(Name, Line),
# each row printing its own answer), the kernel's lines compared with test_s13cmemf_swipl.out, written from swipl 10.1.20;
# rows t38, t39, t44 and t47..t62 by the memfile.c of 10.1.21 (packages-clib 5ff56f1), loaded in swipl 10.1.20.
# NOT RUN when written (edit-only, S13CMEMF): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _MF = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _MF_PL = joinpath(@__DIR__, "test_s13cmemf_swipl.pl")
const _MF_OUT = joinpath(@__DIR__, "test_s13cmemf_swipl.out")
const _MF_NROWS = 63
const _MF_PINNED = setdiff(1:46, (38, 39, 44))   # the rows 10.1.20 answers in the same way
const _MF_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)

# what swipl runs over the same program
const _MF_DRIVER = raw"""
main :- current_prolog_flag(argv, [P]), consult(P),
    forall(( between(1, 46, I), format(atom(N), "t~|~`0t~d~2+", [I]) ),
           ( findall(L, t(N, L), Ls), Ls \== []
           -> forall(member(L, Ls), format("~w ~w~n", [N, L]))
           ;  format("~w NOROW~n", [N]) )).
"""

"Load the program into a fresh database: its engine."
function _mf_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _MF_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_mf_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _mf_kernel(::Type{T}) where {T}
    ld = _mf_load(T)
    lines = String[]
    for i in 1:_MF_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _mf_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _mf_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13CMEMF: memfile.c's predicates == swipl's answers (the .out), through a program" begin
    want = readlines(_MF_OUT)
    # non-vacuity: every row answered, successes, failures and errors among them
    @test length(want) == _MF_NROWS && !any(endswith("NOROW"), want)
    @test count(contains(" yes("), want) == 42 && count(endswith(" no"), want) == 0
    @test count(contains(" ex("), want) == 21
    _mf_same(_mf_kernel(_MF), want)
end

@testset "S13CMEMF oracle: swipl prints the .out again" begin
    # the inert-testset guard (audit D-0411 item 8): an assertion without swipl too
    @test length(readlines(_MF_OUT)) == _MF_NROWS
    if _MF_SWIPL === nothing
        @test_skip "swipl not on PATH (the pin: test_s13cmemf_swipl.out)"
    else
        drv = joinpath(mktempdir(), "drv.pl")
        write(drv, _MF_DRIVER)
        cmd = `$(_MF_SWIPL) -f none -q -g main -t halt $drv -- $(_MF_PL)`
        live = String.(
            split(chomp(read(pipeline(cmd; stdin=devnull, stderr=devnull), String)), '\n')
        )
        _mf_same(live[_MF_PINNED], readlines(_MF_OUT)[_MF_PINNED])
    end
end

# KNOWN DIFFERENCE: the size of a UTF-8 memory file that free_on_close cleaned has no row in the .out; the kernel
# refuses it by name (DIVERGES (7) of packages/clib/memfile.jl).
@testset "S13CMEMF: the size of a file that free_on_close cleaned is refused by name" begin
    ld = _mf_load(_MF)
    g = LK.mk_expr(_MF, _MF[lk_sym(_MF, :freed_size), lk_var(_MF, UInt64(1))])
    @test_throws LK.NotPortedError{_MF} collect(
        LK.query_answers(ld, _mf_qualified(_MF, :user, g))
    )
end

# swipl 10.1.20: `freed_nothing(0, 0)`, `freed_cached(5, 5)`. `size_memory_file/3` with `text` has no size
# defined for that encoding: swipl ends the process on `assert(0)` in `get_size_mf` (memfile.c:753), and the
# kernel calls `__assert_fail`, which with `halt_exit` false records 128+SIGABRT and lets the call fail.
@testset "S13CMEMF: sizes after free_on_close that need no data, and the text encoding" begin
    ld = _mf_load(_MF)
    for (name, n) in ((:freed_nothing, 0), (:freed_cached, 5))
        g = LK.mk_expr(
            _MF,
            _MF[lk_sym(_MF, name), lk_var(_MF, UInt64(1)), lk_var(_MF, UInt64(2))]
        )
        answers = collect(LK.query_answers(ld, _mf_qualified(_MF, :user, g)))
        @test length(answers) == 1
        p = LK.child(only(answers), 3)
        @test lk_value(LK.child(p, 2)) == n && lk_value(LK.child(p, 3)) == n
    end
    g = LK.mk_expr(_MF, _MF[lk_sym(_MF, :text_size), lk_var(_MF, UInt64(1))])
    ld.GD.halt_exit = false
    n = length(ld.GD.halt_exited)
    @test isempty(collect(LK.query_answers(ld, _mf_qualified(_MF, :user, g))))
    @test ld.GD.halt_exited[(n + 1):end] == [128 + 6]
    @test any(m -> occursin("get_size_mf: Assertion failed: 0", string(m[2])), ld.messages)
end
