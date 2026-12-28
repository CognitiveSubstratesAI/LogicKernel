# ORIGINAL: white-box rows of the functions of pl-arith.c and pl-gmp.c that changed between swipl 10.1.20 and 10.1.21: shift_to_far, ar_shift, ar_integer,
# toIntegerNumber, get_int_exponent, between/3, checkMPZOnCharp and checkMPQOnCharp.
# test/core_lang/test_sync10121_arith.jl — 10.1.21; the installed swipl is 10.1.20 and answers differently where a comment says so. The
# expected values are those of upstream's tests (named at the row) or HAND-WRITTEN from the C.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# Mutation-tested by tools/mutants/SYNC10121C.py.
using Test, LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-arith.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SA = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const LK = LogicKernel

_san(i::Int64) = (n=LK.number(); n.type=LK.V_INTEGER; n.i=i; n)
_san(z::BigInt) = (n=LK.number(); n.type=LK.V_MPZ; n.mpz=z; n)
_san(f::Float64) = (n=LK.number(); n.type=LK.V_FLOAT; n.f=f; n)
_sav(n) =
    if n.type === LK.V_INTEGER
        big(n.i)
    elseif n.type === LK.V_MPZ
        n.mpz
    else
        n.f
    end
_sa_ld() = LK.PL_local_data{_SA}(LK.PL_global_data{_SA}())

@testset "a shift by more than a long rounds towards -inf (shift_to_far)" begin
    ld = _sa_ld()
    r = LK.number()
    far = big(2)^100
    shl(a, b) = (LK.ar_shift_left(ld, _san(a), _san(b), r); _sav(r))
    shr(a, b) = (LK.ar_shift_right(ld, _san(a), _san(b), r); _sav(r))
    @test shr(-5, far) == -1                                # shift_right_large; 10.1.20: 0
    @test shr(-far, far) == -1                              # shift_right_large
    @test shl(-5, -far) == -1                               # shift_left_negative
    @test shr(5, far) == 0
    @test shl(5, typemin(Int64)) == 0                       # shift_minint
    @test shl(-5, typemin(Int64)) == -1                     # shift_minint
    @test shl(-far, typemin(Int64)) == -1
end

@testset "integer/1 and round/1 of 2.0^63 (ar_integer)" begin
    r = LK.number()
    int(f) = (LK.ar_integer(_san(f), r); _sav(r))
    @test int(9223372036854775808.0) == big(2)^63           # round_2, integer_2; 10.1.20: 9223372036854775807
    @test int(9223372036854774784.0) == 9223372036854774784 # maxint: the largest float < 2^63
    @test r.type === LK.V_INTEGER
    @test int(-9223372036854775808.0) == typemin(Int64) && r.type === LK.V_INTEGER
    @test int(-9223372036854777856.0) == -big(9223372036854777856)
    @test int(2.5) == 3 && int(-2.5) == -3
end

@testset "toIntegerNumber: an infinite float is no integer; get_int_exponent: -2^63" begin
    ld = _sa_ld()
    ld.arith_f_flags |= LK.FLT_OVERFLOW                     # float_overflow = infinity: check_float accepts inf
    n = _san(Inf)
    @test !LK.toIntegerNumber(ld, n, LK.TOINT_CONVERT_FLOAT | LK.TOINT_TRUNCATE)
    @test n.type === LK.V_FLOAT && n.f == Inf
    n = _san(1.0e30)
    @test LK.toIntegerNumber(ld, n, LK.TOINT_CONVERT_FLOAT) && n.mpz == BigInt(1.0e30)
    @test LK.get_int_exponent(ld, _san(-7)) == (true, UInt64(7))
    @test LK.get_int_exponent(ld, _san(typemin(Int64) + 1)) ==
        (true, UInt64(typemax(Int64)))
end

"The bytes of `v` as a record holds them, `pre` bytes before them: `(data, pos)`."
function _sa_bytes(v, pre::Int=3)
    b = fill(0xaa, pre)
    v isa BigInt ? LK.addMPZToBuffer(b, v) : LK.addMPQToBuffer(b, v)
    return b, pre + 1
end

@testset "checkMPZOnCharp: a canonical integer, within its bytes" begin
    for v in (
        big(2)^70,
        -big(2)^70,
        big(2)^63,
        big(LK.PLMAXTAGGEDINT) + 1,
        big(LK.PLMINTAGGEDINT) - 1
    )
        b, p = _sa_bytes(v)
        pos, gsize = LK.checkMPZOnCharp(b, p, length(b) + 1)
        @test pos == length(b) + 1 == LK.skipMPZOnCharp(b, p)
        @test gsize == length(LK.globalMPZ(v))
        @test LK.checkMPZOnCharp(b, p, length(b)) == (0, 0) # one byte short
        @test LK.checkMPZOnCharp(b, p, p + 3) == (0, 0)     # not even the count
    end
    for v in (big(LK.PLMAXTAGGEDINT), big(LK.PLMINTAGGEDINT), big(5), big(-5))
        b, p = _sa_bytes(v)                                 # a tagged integer is never stored so
        @test LK.checkMPZOnCharp(b, p, length(b) + 1) == (0, 0)
    end
    bad(bytes) = LK.checkMPZOnCharp(UInt8[bytes...], 1, length(bytes) + 1) == (0, 0)
    @test bad((0, 0, 0, 0))                                 # zero
    @test bad((0x80, 0, 0, 0, 1, 1, 1))                     # the count INT_MIN
    @test bad((0, 0, 0, 9, 0, 1, 1, 1, 1, 1, 1, 1, 1))      # not normalized: the first byte is 0
end

@testset "checkMPQOnCharp: lowest terms, a denominator above 1" begin
    for v in (1 // big(3), -2 // big(3), (big(10)^29) // 7)
        b, p = _sa_bytes(v)
        pos, gsize = LK.checkMPQOnCharp(b, p, length(b) + 1)
        @test pos == length(b) + 1 == LK.skipMPQOnCharp(b, p)
        @test gsize == length(LK.globalMPQ(v))
        @test LK.checkMPQOnCharp(b, p, length(b)) == (0, 0)
        @test LK.checkMPQOnCharp(b, p, p + 7) == (0, 0)
    end
    q(n, d) = UInt8[0, 0, 0, 1, 0, 0, 0, 1, n, d]
    @test LK.checkMPQOnCharp(q(1, 3), 1, 11)[1] == 11
    @test LK.checkMPQOnCharp(q(2, 4), 1, 11) == (0, 0)      # a common factor
    @test LK.checkMPQOnCharp(q(3, 1), 1, 11) == (0, 0)      # an integer
    @test LK.checkMPQOnCharp(q(0, 3), 1, 11) == (0, 0)      # zero
    @test LK.checkMPQOnCharp(UInt8[0, 0, 0, 1, 255, 255, 255, 255, 1, 3], 1, 11) == (0, 0)   # a negative denominator
end
