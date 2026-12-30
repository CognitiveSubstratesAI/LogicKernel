# ORIGINAL: S13INCL, a differential of packages/inclpr/inclpr.c @ 3c7a2c7064a7 against swipl.
#
# S13INCL: the interval arithmetic predicates of library(inclpr) (packages/inclpr/inclpr.jl) against swipl 11.1.0.
# One program (test_s13incl_swipl.pl: rows t(Name, Line)), the kernel's lines compared with test_s13incl_swipl.out, which
# that swipl wrote with the package's inclpr.so loaded by its path. library(inclpr) itself needs CHR, which is not here,
# so the predicates are called directly.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const _INCL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _INCL_PL = joinpath(@__DIR__, "test_s13incl_swipl.pl")
const _INCL_OUT = joinpath(@__DIR__, "test_s13incl_swipl.out")
const _INCL_NROWS = 74

# Rows whose bounds are NOT the installed swipl's (DIVERGES (2), (3) of packages/inclpr/inclpr.jl). Each bound here is
# the directed rounding of the exact result. Each row's comment names the pin it follows (swipl 18168e62, inclpr
# 3c7a2c70) and holds swipl 10.1.20's answer.
const _INCL_OURS = """
:- use_foreign_library(foreign(inclpr)).
% pin 18168e62, inclpr 3c7a2c70; swipl 10.1.20: i(0.30000000000000004,0.30000000000000004)
o(o1, R) :- ia_sum(i(0.1,0.1), i(0.2,0.2), R).
% pin 18168e62, inclpr 3c7a2c70; swipl 10.1.20: i(0.3333333333333333,0.3333333333333333)
o(o2, R) :- ia_quotient(i(1.0,1.0), i(3.0,3.0), R).
% pin 18168e62, inclpr 3c7a2c70; swipl 10.1.20: i(1.0,1.0)
o(o3, R) :- ia_center(i(1.0,1.0000000000000002), R).
% pin 18168e62, inclpr 3c7a2c70; swipl 10.1.20: 0.33333333333333337, the mode stays upward after ia_sum/3
o(o4, X) :- ia_sum(i(0.1,0.1), i(0.2,0.2), _), X is 1/3.
% what loading the library needs: library(inclpr) and library(chr) are found (packages/inclpr, packages/chr)
% pin 18168e62, inclpr 3c7a2c70; swipl 10.1.20: none (no library(inclpr) installed)
o(o5, found) :- absolute_file_name(library(inclpr), _, [file_type(prolog), access(read), file_errors(fail)]).
% pin 18168e62, inclpr 3c7a2c70; swipl 10.1.20: none (no library(chr) installed)
o(o6, R) :-
    ( absolute_file_name(library(chr), _, [file_type(prolog), access(read), file_errors(fail)])
    -> R = chr ; R = no_chr ).
line(N, L) :- o(N, R), format(atom(L), "~q", [R]).
"""

"Load the program `file` into a fresh database: its engine."
function _incl_load(::Type{T}, file::String) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, file)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_incl_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows `names`, each answered by `pred(Name, Line)`."
function _incl_lines(::Type{T}, ld, pred::Symbol, names::Vector{String}) where {T}
    lines = String[]
    for name in names
        g = LK.mk_expr(
            T, T[lk_sym(T, pred), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _incl_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

# `pow` of libm is not exact in the directed modes, and its last bit there depends on the processor: glibc 2.39 answers
# 64.00000000000001 for pow(4.0, 3.0) rounding upward where the machine has no FMA (the .out's machine) and 64.0 on a CI
# runner. inclpr.c calls it as it is, so swipl's own answer moves with the machine too. These rows are therefore the C's
# formula with THIS machine's libm, compared exactly.
# KNOWN DIFFERENCE, t44: swipl 10.1.20 as built here prints `0.0-0.0`. fmin/fmax of 0.0 and -0.0 may give either zero (C17
# F.10.9.2); libm gives its second operand, and the C compiler hands fmax its two operands the other way round.
"`pow(x, y)` of this machine's libm in the rounding mode `mode`."
function _incl_pow(mode, x::Float64, y::Float64)::Float64
    LK.fesetround(mode)
    r = ccall((:pow, LK.LIBM), Float64, (Float64, Float64), x, y)
    LK.fesetround(LK.FE_TONEAREST)
    return r
end

"The rows of the .out whose bounds come out of `pow`, `fmin` and `fmax`: name => the answer inclpr.c gives on this machine."
function _incl_libm_rows()::Dict{String, String}
    up(x, y) = _incl_pow(LK.FE_UPWARD, x, y)
    dn(x, y) = _incl_pow(LK.FE_DOWNWARD, x, y)
    i(l, r) = "i($l,$r)"
    lo = ccall((:fmin, LK.LIBM), Float64, (Float64, Float64), -0.0, 0.0)     # ia_union: fmin(i1.l, i2.l)
    hi = ccall((:fmax, LK.LIBM), Float64, (Float64, Float64), 0.0, -0.0)     # fmax(i1.r, i2.r)
    root = up(16.0, 0.5)
    r60, l60 = up(16.0, 0.5) / 2, dn(16.0, 0.5) / 2                         # (halving is exact)
    powers = [
        "0.0-i(1.0,1.0)", "0.0-i(1.0,1.0)", "0.0-i(1.0,1.0)",
        "2.0-" * i(dn(-4.0, 2.0), up(-8.0, 2.0)), "2.0-" * i(-0.0, up(16.0, 2.0)),
        "2.0-" * i(dn(2.0, 2.0), up(4.0, 2.0)),
        "3.0-" * i(dn(-8.0, 3.0), up(-4.0, 3.0)), "3.0-" * i(dn(-2.0, 3.0), up(16.0, 3.0)),
        "3.0-" * i(dn(2.0, 3.0), up(4.0, 3.0))
    ]
    return Dict(
        "t11" => "yes([" * join(powers, ",") * "])",
        "t20" => "yes(" * i(-root, root) * ")",
        "t21" => "yes(" * i(-root, root) * ")",
        "t22" => "yes(" * i(-up(8.0, 1.0), -dn(2.0, 1.0)) * ")",
        "t23" => "yes(" * i(-up(8.0, 1.0), up(2.0, 1.0)) * ")",
        "t24" => "yes(" * i(dn(2.0, 1.0), up(8.0, 1.0)) * ")",
        "t44" => "yes($lo-" * (signbit(hi) ? " " : "") * "$hi)",
        "t60" => "yes(u(" * i(-r60, -l60) * "," * i(l60, r60) * "))"
    )
end

"Print the lines that differ, whole, then require the two equal."
function _incl_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13INCL: the inclpr predicates == swipl's answers (the .out), through a program" begin
    want = readlines(_INCL_OUT)
    @test length(want) == _INCL_NROWS
    @test count(contains(" yes("), want) >= 40
    @test count(contains(" no"), want) >= 15
    libm = _incl_libm_rows()
    if _incl_pow(LK.FE_UPWARD, 4.0, 3.0) == 64.00000000000001 # a libm as the .out's: the formulas give the .out itself
        for k in ("t11", "t20", "t21", "t22", "t23", "t24", "t60")
            @test (k * " " * libm[k]) in want
        end
    end
    want = [haskey(libm, l[1:3]) ? l[1:3] * " " * libm[l[1:3]] : l for l in want]
    ld = _incl_load(_INCL, _INCL_PL)
    names = ["t" * lpad(i, 2, '0') for i in 1:_INCL_NROWS]
    _incl_same(_incl_lines(_INCL, ld, :t, names), want)
    @test LK.fegetround() == LK.FE_TONEAREST
end

@testset "S13INCL: directed bounds, the mode put back, and what the library needs" begin
    mktempdir() do dir
        file = joinpath(dir, "s13incl_ours.pl")
        write(file, _INCL_OURS)
        ld = _incl_load(_INCL, file)
        names = ["o1", "o2", "o3", "o4", "o5", "o6"]
        _incl_same(
            _incl_lines(_INCL, ld, :line, names),
            [
                "o1 i(0.3,0.30000000000000004)",
                "o2 i(0.3333333333333333,0.33333333333333337)",
                "o3 i(1.0,1.0000000000000002)",
                "o4 0.3333333333333333",
                "o5 found",
                "o6 chr"
            ]
        )
        @test LK.fegetround() == LK.FE_TONEAREST
    end
end

# The processor's mode, not the flag (audit D-1796 item 1, DIVERGES (2)): a mode other than to nearest, set before a call
# of each group (test_s13incl_swipl.pl `group/1`), is the mode found after it. swipl's inclpr leaves its own last mode.
@testset "S13INCL: each group of predicates leaves the processor's rounding mode as it found it" begin
    ld = _incl_load(_INCL, _INCL_PL)
    for name in ("g1", "g2", "g3", "g4", "g5", "g6")
        g = LK.mk_expr(_INCL, _INCL[lk_sym(_INCL, :group), lk_sym(_INCL, Symbol(name))])
        for mode in (LK.FE_UPWARD, LK.FE_DOWNWARD, LK.FE_TOWARDZERO)
            n, after = 0, LK.FE_TONEAREST
            try
                LK.fesetround(mode)
                for _ in LK.query_answers(ld, _incl_qualified(_INCL, :user, g))
                    n += 1
                end
                after = LK.fegetround()
            finally
                LK.fesetround(LK.FE_TONEAREST)
            end
            @test (name, n, after) == (name, 1, mode)
        end
    end
end

# The predicates are called directly, on a term type that holds no float (unbooted, as test_typetests_swipl.jl's):
# `ia_quotient/3` computes its bounds, the last one rounding upward, and then throws out of `c_to_p`, which cannot
# build a float. Fixed to `Term`: the alternative implementations hold any value, so nothing throws there.
@testset "S13INCL: the mode is restored after a call, a call that throws included" begin
    # payload: no Float64, so that `c_to_p` throws
    O = Term{Union{Int64, Bool}}
    ld = LK.PL_local_data{O}(LK.setupProlog(O))
    interval(l::Int, r::Int) =
        LK.mk_expr(O, O[sym_term(O, :i), gnd_term(O, l), gnd_term(O, r)])
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 3)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, interval(1, 1), pvm)
    LK.putSlotValue!(ld, a + 2, interval(3, 3), pvm)
    ctx = LK.foreign_context{O}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    @test LK.fegetround() == LK.FE_TONEAREST
    try
        @test_throws MethodError LK.pl_ia_quotient3_va(ld, a, 3, ctx)
        @test LK.fegetround() == LK.FE_TONEAREST
    finally
        LK.fesetround(LK.FE_TONEAREST)
        LK.PL_close_foreign_frame(ld, fid)
    end
end
