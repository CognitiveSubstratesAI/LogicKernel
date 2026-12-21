# ORIGINAL: LEFTROWS6 — the pl-arith.c rows signbit, copysign, mpz_set_num, clearInteger, freeArithLocalData and growArithStack (white-box on the numbers and the local data); the expected values are swipl 10.1.20's.
# test/core_lang/test_arith_leftrows6.jl — on every term type (the local data is built over it):
#   * `c_signbit` / `c_copysign` (upstream's IEEE754 fallbacks of signbit()/copysign()) agree with
#     Julia's `signbit`/`copysign` on the special doubles, and `copysign/2` through `ar_copysign`
#     gives swipl's answers (quoted in the comments);
#   * `mpz_set_num` (the rational power's numerator/denominator pick): `(2r3)^2`, `(2r3)^(-2)` as swipl;
#   * `clearInteger` is a no-op, `_number_alloc!` (growArithStack) hands out distinct pooled numbers
#     past the first 16, `freeArithLocalData` empties the pool and the random state.
using Test, LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _L6T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const LK = LogicKernel

_l6num(f::Float64) = (n=LK.number(); n.type=LK.V_FLOAT; n.f=f; n)
_l6num(i::Int) = (n=LK.number(); n.type=LK.V_INTEGER; n.i=Int64(i); n)
_l6num(q::Rational{BigInt}) = (n=LK.number(); n.type=LK.V_MPQ; n.mpq=q; n)

@testset "LEFTROWS6 pl-arith.c rows ($(LK_TERM_IMPL))" begin
    specials = [
        0.0,
        -0.0,
        1.5,
        -1.5,
        Inf,
        -Inf,
        NaN,
        -NaN,
        floatmin(Float64),
        -floatmax(Float64),
        5.0e-324
    ]

    @testset "c_signbit, c_copysign = the C library's" begin
        for x in specials
            @test LK.c_signbit(x) === signbit(x)
            for y in specials
                z = LK.c_copysign(x, y)
                @test reinterpret(UInt64, z) === reinterpret(UInt64, copysign(x, y))
            end
        end
        @test LK.c_signbit(-0.0)
        @test !LK.c_signbit(0.0)
    end

    @testset "copysign/2 = swipl 10.1.20" begin
        # ar_copysign takes the local data (its ar_u_minus path reaches check_mpq, which reads LD)
        gd = LK.PL_global_data{_L6T}()
        ld = LK.PL_local_data{_L6T}(gd)
        r = LK.number()
        # copysign(2.0,-0.0) = -2.0   copysign(2.0,0.0) = 2.0   copysign(-2.0,0.0) = 2.0
        @test LK.ar_copysign(ld, _l6num(2.0), _l6num(-0.0), r) && r.type === LK.V_FLOAT &&
            r.f === -2.0
        @test LK.ar_copysign(ld, _l6num(2.0), _l6num(0.0), r) && r.f === 2.0
        @test LK.ar_copysign(ld, _l6num(-2.0), _l6num(0.0), r) && r.f === 2.0
        # copysign(1,-0.0) = -1   copysign(5,3) = 5   copysign(-5,3) = 5   copysign(7,-2) = -7
        @test LK.ar_copysign(ld, _l6num(1), _l6num(-0.0), r) && r.type === LK.V_INTEGER &&
            r.i == -1
        @test LK.ar_copysign(ld, _l6num(5), _l6num(3), r) && r.i == 5
        @test LK.ar_copysign(ld, _l6num(-5), _l6num(3), r) && r.i == 5
        @test LK.ar_copysign(ld, _l6num(7), _l6num(-2), r) && r.i == -7
        # copysign(2.0,-3) = -2.0
        @test LK.ar_copysign(ld, _l6num(2.0), _l6num(-3), r) && r.type === LK.V_FLOAT &&
            r.f === -2.0
        # copysign(nan,-1.0) = 1.5NaN (the constant NaN, sign bit clear)
        @test LK.ar_copysign(ld, _l6num(NaN), _l6num(-1.0), r) && isnan(r.f) &&
            !signbit(r.f)
        @test LK.is_min_zero(_l6num(-0.0)) && !LK.is_min_zero(_l6num(0.0))
    end

    @testset "mpz_set_num and the rational power = swipl 10.1.20" begin
        @test LK.mpz_set_num(_l6num(-7)) == BigInt(-7)
        big = LK.number()
        big.type = LK.V_MPZ
        big.mpz = BigInt(2)^100
        @test LK.mpz_set_num(big) == BigInt(2)^100
        @test_throws ErrorException LK.mpz_set_num(_l6num(1.5))
        gd = LK.PL_global_data{_L6T}()
        ld = LK.PL_local_data{_L6T}(gd)
        r = LK.number()
        # (2r3)^2 = 4r9   (2r3)^(-2) = 9r4   (-2r3)^3 = -8r27   (3r5)^1 = 3r5
        @test LK.ar_pow(ld, _l6num(BigInt(2) // BigInt(3)), _l6num(2), r) &&
            r.type === LK.V_MPQ && r.mpq == BigInt(4) // BigInt(9)
        @test LK.ar_pow(ld, _l6num(BigInt(2) // BigInt(3)), _l6num(-2), r) &&
            r.mpq == BigInt(9) // BigInt(4)
        @test LK.ar_pow(ld, _l6num(BigInt(-2) // BigInt(3)), _l6num(3), r) &&
            r.mpq == BigInt(-8) // BigInt(27)
        @test LK.ar_pow(ld, _l6num(BigInt(3) // BigInt(5)), _l6num(1), r) &&
            r.mpq == BigInt(3) // BigInt(5)
        @test ld.arith_top == 0                               # the pool is level again
    end

    @testset "clearInteger, growArithStack (_number_alloc!), freeArithLocalData" begin
        gd = LK.PL_global_data{_L6T}()
        ld = LK.PL_local_data{_L6T}(gd)
        @test LK.clearInteger(_l6num(3)) === nothing
        top0 = ld.arith_top
        ns = [LK._number_alloc!(ld) for _ in 1:40]            # past upstream's first block of 16
        @test ld.arith_top == top0 + 40
        @test length(unique(objectid.(ns))) == 40             # distinct records
        @test all(n -> n isa LK.number, ns)
        LK._number_free!(ld, 40)
        @test ld.arith_top == top0
        resize!(ld.random_state, 5)                           # "initialised"
        LK._number_alloc!(ld)
        LK._number_alloc!(ld)          # two records IN USE: the pool's top is 2, not 0
        @test ld.arith_top == top0 + 2
        @test LK.freeArithLocalData(ld) === nothing
        @test isempty(ld.arith_numbers) && ld.arith_top == 0 && isempty(ld.random_state)
        @test LK._number_alloc!(ld) isa LK.number              # still usable after the free
    end

    # The sign of the infinity under `float_zero_div=infinity` (`ld.arith_f_flags` has FLT_ZERO_DIV set, what set_prolog_flag does):
    # pl-arith.c ar_divide: `check_zero_div((signbit(n1)==signbit(n2)) ? 1 : -1, ..)`, check_zero_div: `copysign(const_inf, sign_n)`;
    # ar_pow's doreal: `zero_div_sign = (n2 is an odd integer && signbit(n1)) ? -1 : 1`. The values are those two C lines'
    # (swipl: `set_prolog_flag(float_zero_div,infinity), X is 1/0.0` gives inf, `-1/0.0` and `1/(-0.0)` give -inf).
    @testset "zero-divide signs under float_zero_div=infinity" begin
        gd = LK.PL_global_data{_L6T}()
        ld = LK.PL_local_data{_L6T}(gd)
        ld.arith_f_flags |= LK.FLT_ZERO_DIV
        r = LK.number()
        @test LK.ar_divide(ld, _l6num(1.0), _l6num(0.0), r) && r.type === LK.V_FLOAT &&
            r.f === Inf
        @test LK.ar_divide(ld, _l6num(-1.0), _l6num(0.0), r) && r.f === -Inf
        @test LK.ar_divide(ld, _l6num(1.0), _l6num(-0.0), r) && r.f === -Inf
        @test LK.ar_divide(ld, _l6num(-1.0), _l6num(-0.0), r) && r.f === Inf
        @test LK.ar_divide(ld, _l6num(1), _l6num(0.0), r) && r.f === Inf
        # (-0.0)**(-1): an odd integer exponent and a negative zero base: -inf; an even one, or a positive zero: +inf
        @test LK.ar_pow(ld, _l6num(-0.0), _l6num(-1), r) && r.type === LK.V_FLOAT &&
            r.f === -Inf
        @test LK.ar_pow(ld, _l6num(-0.0), _l6num(-3), r) && r.f === -Inf
        @test LK.ar_pow(ld, _l6num(-0.0), _l6num(-2), r) && r.f === Inf
        @test LK.ar_pow(ld, _l6num(0.0), _l6num(-1), r) && r.f === Inf
    end
end
