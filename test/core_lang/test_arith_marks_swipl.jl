# ORIGINAL: SURGE-S9's gate — pl-arith.c pushForMark, popForMark, nan15 (src/pl-arith.jl) and the already-ported comparison rows (ar_compare through the six comparison predicates' common function, ar_signbit, ar_copysign); upstream has no unit for these C-internal helpers (tests/core/test_arith.pl reads the predicates).
# test/core_lang/test_arith_marks_swipl.jl — on every term type (the engine `_rdb` of rules_common.jl is generic over it).
# EXPECTED VALUES. Hand-written, each with its reason: no Prolog goal reaches pushForMark/popForMark (segstack helpers, C source lines
# 911-923 of pl-arith.c at the pin: the word is `ptr2word(p)|wr`, popped back by `w & 1` and `w & ~1`) or nan15 (read of "1.5NaN": the
# canonical quiet NaN 0x7ff8000000000000 = `LK.const_nan`); the comparison, signbit and copysign values are those the swipl 10.1.20
# arithmetic gives (`1 < 2`, `NaN =:= NaN` false and `NaN =\= NaN` true, `copysign(2, -0.0) =:= -2` ...), written by hand because the
# test calls the Julia function with `number` records, not a goal. UNVERIFIED on the kernel (nothing was run): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-arith.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

_am_ld() = _rdb(Tuple{_R, Union{Nothing, _R}}[]).ld

"A `number` record holding the integer `i`."
function _am_int(i::Integer)
    n = LK.number()
    n.type = LK.V_INTEGER
    n.i = Int64(i)
    return n
end

"A `number` record holding the float `f`."
function _am_flt(f::Float64)
    n = LK.number()
    n.type = LK.V_FLOAT
    n.f = f
    return n
end

@testset "pushForMark / popForMark: the word is (loc << 1) | wr" begin
    st = Int[]
    @test LK.pushForMark(st, 10, false)
    @test LK.pushForMark(st, 10, true)
    @test LK.pushForMark(st, -3, true)       # a slot location (-i): the arithmetic shift keeps it
    @test st == [20, 21, -5]
    @test LK.popForMark(st) == (-3, true)
    @test LK.popForMark(st) == (10, true)
    @test LK.popForMark(st) == (10, false)
    @test isempty(st)
end

@testset "nan15 reads 1.5NaN: the canonical NaN" begin
    ld = _am_ld()
    x = LK.nan15(ld)
    @test isnan(x)
    @test reinterpret(UInt64, x) == reinterpret(UInt64, LK.const_nan)
    @test reinterpret(UInt64, x) == 0x7ff8000000000000
end

@testset "ar_compare: the six comparisons on integers, floats and NaN" begin
    ld = _am_ld()
    one_, two = _am_int(1), _am_int(2)
    # swipl: 1 < 2, 1 =< 2, 1 =\= 2 true; 1 > 2, 1 >= 2, 1 =:= 2 false
    @test LK.ar_compare(ld, one_, two, LK.LT)
    @test LK.ar_compare(ld, one_, two, LK.LE)
    @test LK.ar_compare(ld, one_, two, LK.NE)
    @test !LK.ar_compare(ld, one_, two, LK.GT)
    @test !LK.ar_compare(ld, one_, two, LK.GE)
    @test !LK.ar_compare(ld, one_, two, LK.EQ)
    # equal: 2 =:= 2.0 (mixed types compare by value), 2 =< 2, 2 >= 2.0
    @test LK.ar_compare(ld, two, _am_flt(2.0), LK.EQ)
    @test LK.ar_compare(ld, two, _am_flt(2.0), LK.LE)
    @test LK.ar_compare(ld, two, _am_flt(2.0), LK.GE)
    @test !LK.ar_compare(ld, two, _am_flt(2.0), LK.NE)
    # -0.0 =:= 0.0 holds in arithmetic comparison
    @test LK.ar_compare(ld, _am_flt(-0.0), _am_flt(0.0), LK.EQ)
    # a NaN is unordered and unequal to everything, itself included: only =\= holds
    nan = _am_flt(NaN)
    for what in (LK.LT, LK.GT, LK.LE, LK.GE, LK.EQ)
        @test !LK.ar_compare(ld, nan, nan, what)
        @test !LK.ar_compare(ld, nan, one_, what)
    end
    @test LK.ar_compare(ld, nan, nan, LK.NE)
    @test LK.ar_compare(ld, one_, nan, LK.NE)
end

@testset "ar_signbit and ar_copysign" begin
    @test LK.ar_signbit(_am_int(5)) == 1
    @test LK.ar_signbit(_am_int(0)) == 1
    @test LK.ar_signbit(_am_int(-5)) == -1
    @test LK.ar_signbit(_am_flt(-0.0)) == -1
    @test LK.ar_signbit(_am_flt(0.0)) == 1
    r = _am_int(0)
    # copysign(2, -0.0): a sign mismatch negates the integer
    @test LK.ar_copysign(_am_int(2), _am_flt(-0.0), r)
    @test r.type === LK.V_INTEGER && r.i == -2
    # copysign(-2, 3): negates back
    r = _am_int(0)
    @test LK.ar_copysign(_am_int(-2), _am_int(3), r)
    @test r.type === LK.V_INTEGER && r.i == 2
    # same sign: a copy
    r = _am_int(0)
    @test LK.ar_copysign(_am_int(2), _am_int(7), r)
    @test r.type === LK.V_INTEGER && r.i == 2
    # two floats: Julia's copysign (C's), the bit of the second
    r = _am_flt(0.0)
    @test LK.ar_copysign(_am_flt(1.5), _am_flt(-0.0), r)
    @test r.type === LK.V_FLOAT && r.f == -1.5
    # a NaN first argument gives the canonical NaN
    r = _am_flt(0.0)
    @test LK.ar_copysign(_am_flt(NaN), _am_flt(-1.0), r)
    @test reinterpret(UInt64, r.f) == reinterpret(UInt64, LK.const_nan)
end
