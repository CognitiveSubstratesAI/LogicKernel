# ORIGINAL: white-box tests of the bf_gmp.c section of src/pl-gmp.jl (the GMP API over LibBF: gcd, lcm, powers, powm, the mpq functions, the byte import/export, the random draws)
# test/core_lang/test_bfgmp1_swipl.jl — BFGMP1's rows. bf_gmp.c is compiled only into a LibBF build (swipl-devel 18168e629eab,
# src/libbf/bf_gmp.c); the kernel's numbers are GMP-backed, so the expected values are (1) swipl 10.1.20's arithmetic where the
# function computes a value swipl can answer (`gcd/2`, `**`, `powm/3`, `rational/1`, rational `+ - * /`: the tables below were produced with
# `swipl -g "X is G, print(X)"` on this machine), (2) Julia's own BigInt/Rational operations as an independent oracle over a
# deterministic sweep, (3) hand derivations from the C for what swipl cannot answer (the random byte layout, the import/export
# bytes, the limb count of an import, upstream's non-GMP corners, each marked where it is pinned).
# UNTESTED on the kernel: written without a compile, the gate decides
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# a result read back through the term layer of the type under test
_ri(v::BigInt) = BigInt(lk_value(lk_gnd(_TL, v)))
_rq(v::Rational{BigInt}) = Rational{BigInt}(lk_value(lk_gnd(_TL, v)))

# a deterministic generator (xorshift64) and random integers of at most `bits` bits
function _next!(s::Base.RefValue{UInt64})::UInt64
    x = s[]
    x ⊻= x << 13
    x ⊻= x >> 7
    x ⊻= x << 17
    s[] = x
    return x
end
function _rbig(s::Base.RefValue{UInt64}, bits::Int)::BigInt
    r = big(0)
    for _ in 1:cld(bits, 64)
        r = (r << 64) | _next!(s)
    end
    return r >> (64 * cld(bits, 64) - bits)
end

# the draw of the random functions: a list of 32-bit words, used from the front
_draw!(st::Vector{UInt32}) = popfirst!(st)

const _SIZES = (0, 1, 5, 30, 63, 64, 65, 100, 200)

@testset "BFGMP1: mpz_gcd against swipl's gcd/2" begin
    #   X is gcd(A, B)
    tab = [
        (0, 5, "5"), (5, 0, "5"), (12, 18, "6"), (-12, 18, "6"), (12, -18, "6"),
        (big(2)^100, 3 * big(2)^60, "1152921504606846976"),
        (big(10)^50, 6, "2"), (6, big(10)^50, "2"),
        (big(3)^80, big(6)^50, "717897987691852588770249"),
        (big(2)^200 + big(2)^100, big(2)^150 + big(2)^70, "1180591620717411303424"),
        (big"12345678901234567890123", big"98765432109876543210987", "3"),
        (big(7)^40, big(7)^38 * 5, "129934811447123020117172145698449"),
        (big(2)^64, big(2)^63, "9223372036854775808"),
        (100, big(2)^100, "4"),
        (-(big(2)^90), big(2)^88 * 3, "309485009821345068724781056"),
        (
            big(1000000007) * 998244353 * 10^9,
            big(998244353) * 10^9 * 3,
            "998244353000000000"
        )
    ]
    for (a, b, g) in tab
        @test _ri(LK.mpz_gcd(big(a), big(b))) == parse(BigInt, g)
    end
    @test LK.mpz_gcd(big(0), big(0)) == 0
    @test LK.mpz_gcd(big(0), big(-7)) == 7                 # the zero arms take the magnitude
    @test LK.mpz_gcd(big(-7), big(0)) == 7
end

@testset "BFGMP1: mpz_gcd sweep against Julia's gcd (the Euclid arm, the 64-bit arm, the Stein loop)" begin
    s = Ref(0x9e3779b97f4a7c15)
    for ba in _SIZES, bb in _SIZES, (sa, sb) in ((1, 1), (-1, 1), (1, -1), (-1, -1))
        a = sa * _rbig(s, ba)
        b = sb * _rbig(s, bb)
        @test LK.mpz_gcd(a, b) == gcd(a, b)
        g = _rbig(s, 70) + 1                               # a common factor, so the gcd is large too
        @test LK.mpz_gcd(g * a, g * b) == gcd(g * a, g * b)
    end
    # equal arguments (the `r == 0` exit of the Stein loop), a power of two against its multiple, a number and its multiple
    for n in (big(1), big(3), big(2)^100, big(3)^70, big(2)^70 * 3)
        @test LK.mpz_gcd(n, n) == n
        @test LK.mpz_gcd(n, -n) == n
        @test LK.mpz_gcd(n, n * 1000003) == n
        @test LK.mpz_gcd(n * 1000003, n) == n
    end
    # bit lengths differ by 6 (the Euclid arm) and by 5 (not)
    @test LK.mpz_gcd(big(2)^6 * 3, big(3)) == 3
    @test LK.mpz_gcd(big(2)^5 * 3, big(3)) == 3
    @test LK.mpz_gcd(big(3), big(2)^6 * 9) == 3
    # the result is never negative
    @test LK.mpz_gcd(big(-4), big(-6)) == 2
end

@testset "BFGMP1: mpz_lcm is n1*n2/gcd, sign of the product (not GMP's non-negative lcm)" begin
    @test LK.mpz_lcm(big(4), big(6)) == 12
    @test LK.mpz_lcm(big(-4), big(-6)) == 12
    @test LK.mpz_lcm(big(-4), big(6)) == -12               # upstream's: pinned
    @test LK.mpz_lcm(big(4), big(-6)) == -12
    @test LK.mpz_lcm(big(0), big(5)) == 0
    @test LK.mpz_lcm(big(5), big(0)) == 0
    @test LK.mpz_lcm(big(7), big(7)) == 7
    @test LK.mpz_lcm(big(1), big(-9)) == -9
    @test_throws DivideError LK.mpz_lcm(big(0), big(0))    # upstream: LibBF's 0/0
    s = Ref(0x2545f4914f6cdd1d)
    for ba in (1, 5, 40, 100), bb in (1, 7, 64, 130)
        a = _rbig(s, ba) + 1
        b = -(_rbig(s, bb) + 1)
        @test LK.mpz_lcm(a, b) == -lcm(a, b)
        @test LK.mpz_lcm(a, a) == a
    end
end

@testset "BFGMP1: mpz_pow_ui and mpz_ui_pow_ui against swipl's **" begin
    #   X is B**E
    pw = [
        (2, 200, "1606938044258990275541962092341162602522202993782792835301376"),
        (3, 100, "515377520732011331036461129765621272702107522001"),
        (7, 0, "1"), (0, 0, "1"), (0, 5, "0"), (10, 30, "1" * "0"^30),
        (2, 64, "18446744073709551616"), (3, 40, "12157665459056928801"),
        (3, 41, "36472996377170786403"), (255, 8, "17878103347812890625"),
        (2, 63, "9223372036854775808"), (2, 62, "4611686018427387904"),
        (5, 27, "7450580596923828125"), (5, 28, "37252902984619140625"),
        (1, 1000, "1"), (10, 19, "1" * "0"^19), (10, 20, "1" * "0"^20),
        (
            18446744073709551615, 2,
            "340282366920938463426481119284349108225"
        )
    ]
    for (b, e, r) in pw
        want = parse(BigInt, r)
        @test _ri(LK.mpz_ui_pow_ui(UInt64(b), UInt64(e))) == want
        @test _ri(LK.mpz_pow_ui(big(b), UInt(e))) == want
    end
    @test LK.mpz_pow_ui(big(-3), UInt(5)) == -243           # swipl: X is (-3)**5, -243
    @test LK.mpz_pow_ui(big(-3), UInt(4)) == 81
    @test LK.mpz_pow_ui(-(big(2)^70), UInt(3)) == -(big(2)^210)
    # a sweep: every exponent to 70 over bases at the word boundaries
    for n in (0, 1, 2, 3, 10, 255, 4294967296, 4294967297, typemax(UInt64)), x in 0:70
        @test LK.mpz_ui_pow_ui(UInt64(n), UInt64(x)) == big(n)^x
        @test LK.mpz_pow_ui(big(n), UInt(x)) == big(n)^x
    end
end

@testset "BFGMP1: mpz_powm against swipl's powm/3" begin
    #   X is powm(B, E, M)
    tab = [
        (2, 100, 17, "16"), (3, 0, 7, "1"), (7, 13, 1000000007, "889009735"),
        (2, 10, 1, "0"), (123456789, 987654321, 1000000007, "652541198"),
        (2, big(2)^70, big(2)^61 - 1, "281474976710656"), (0, 5, 9, "0"), (0, 0, 9, "1"),
        (10, 3, 7, "6"),
        (big(3)^50, big(2)^40 + 1, big(10)^20 + 39, "2477489119819153511")
    ]
    for (b, e, m, r) in tab
        @test _ri(LK.mpz_powm(big(b), big(e), big(m))) == parse(BigInt, r)
    end
    # swipl's powm(5, 0, 1) is 0 (GMP reduces the 1); upstream's loop never runs, so r stays 1: pinned
    @test LK.mpz_powm(big(5), big(0), big(1)) == 1
    @test LK.mpz_powm(big(5), big(0), big(0)) == 1         # no division happens
    # a negative base keeps its sign through the products and `fdiv_r` takes the modulus' sign: the result is in [0, m)
    @test LK.mpz_powm(big(-2), big(3), big(7)) == 6        # -8 mod 7
    @test LK.mpz_powm(big(-2), big(2), big(7)) == 4
    # a negative modulus (hand derivation from the C, fdiv_r): 125 mod -7 = -1
    @test LK.mpz_powm(big(5), big(3), big(-7)) == -1
    @test_throws DomainError LK.mpz_powm(big(2), big(-1), big(7))   # outside the function's domain
    @test_throws DivideError LK.mpz_powm(big(2), big(3), big(0))
    for m in (2, 3, 97, 1000000007, big(2)^61 - 1, big(10)^20 + 39),
        b in (1, 2, 3, -5, 12345),
        e in (1, 2, 3, 10, 65, big(2)^70 + 1)

        @test LK.mpz_powm(big(b), big(e), big(m)) == powermod(big(b), big(e), big(m))
    end
end

@testset "BFGMP1: mpq_canonicalize" begin
    @test LK.mpq_canonicalize(big(4), big(6)) == (2, 3)
    @test LK.mpq_canonicalize(big(4), big(-6)) == (-2, 3)  # the sign moves to the numerator
    @test LK.mpq_canonicalize(big(-4), big(-6)) == (2, 3)    # both signs cancel
    @test LK.mpq_canonicalize(big(-4), big(6)) == (-2, 3)
    @test LK.mpq_canonicalize(big(0), big(5)) == (0, 1)
    @test LK.mpq_canonicalize(big(0), big(-5)) == (0, 1)
    @test LK.mpq_canonicalize(big(7), big(1)) == (7, 1)
    @test LK.mpq_canonicalize(big(-7), big(1)) == (-7, 1)
    @test LK.mpq_canonicalize(big(5), big(5)) == (1, 1)
    @test LK.mpq_canonicalize(big(2)^100, big(2)^101 * 3) == (1, 6)
    @test LK.mpq_canonicalize(-(big(2)^100) * 3, big(2)^99 * 9) == (-2, 3)
    @test_throws DivideError LK.mpq_canonicalize(big(1), big(0))
    @test_throws DivideError LK.mpq_canonicalize(big(0), big(0))
end

@testset "BFGMP1: mpq_set_d against swipl's rational/1" begin
    #   X is rational(F)
    tab = [
        (0.0, 0 // 1), (0.5, 1 // 2), (0.1, 3602879701896397 // 36028797018963968),
        (-3.75, -15 // 4), (123456.789, 8483885939586761 // 68719476736), (1.0, 1 // 1),
        (-0.0, 0 // 1), (2.0^60, big(2)^60 // 1), (2.0^-1074, 1 // big(2)^1074),
        (5.0e-324, 1 // big(2)^1074),
        (3.0e-310, 60720675992193 // big(2)^1074)
    ]
    for (f, q) in tab
        @test _rq(LK.mpq_set_d(f)) == Rational{BigInt}(q)
    end
    q = LK.mpq_set_d(1.0e300)                              # swipl: 1000000000000000052504760255204420248704468581...
    @test numerator(q) == BigInt(1.0e300) && denominator(q) == 1
    @test startswith(string(numerator(q)), "1000000000000000052504760255204420248704468581")
    q = LK.mpq_set_d(1.7976931348623157e308)
    @test numerator(q) == BigInt(1.7976931348623157e308) && denominator(q) == 1
    # a sweep of bit patterns, against Julia's exact conversion; the pair is in lowest terms with a positive denominator
    s = Ref(0x1234567887654321)
    for _ in 1:300
        f = reinterpret(Float64, _next!(s))
        isfinite(f) || continue
        q = LK.mpq_set_d(f)
        @test q == Rational{BigInt}(f)
        @test denominator(q) > 0 && gcd(numerator(q), denominator(q)) == 1
    end
    for f in
        (1.5, -2.25, 1e-5, 6.02e23, floatmin(Float64), floatmax(Float64), nextfloat(0.0))
        @test LK.mpq_set_d(f) == Rational{BigInt}(f)
    end
    @test_throws DomainError LK.mpq_set_d(NaN)
    @test_throws DomainError LK.mpq_set_d(Inf)
    @test_throws DomainError LK.mpq_set_d(-Inf)
end

@testset "BFGMP1: mpq_add mpq_sub mpq_mul mpq_div against swipl's rational arithmetic" begin
    q(n, d) = Rational{BigInt}(big(n), big(d))
    #   X is 1r2+1r3 ... (rational_syntax compatibility)
    @test _rq(LK.mpq_add(q(1, 2), q(1, 3))) == q(5, 6)
    @test _rq(LK.mpq_sub(q(1, 2), q(1, 3))) == q(1, 6)
    @test _rq(LK.mpq_sub(q(1, 3), q(1, 2))) == q(-1, 6)
    @test _rq(LK.mpq_mul(q(1, 2), q(2, 3))) == q(1, 3)
    @test _rq(LK.mpq_div(q(1, 2), q(-1, 3))) == q(-3, 2)   # the divisor's sign goes to the numerator
    @test _rq(LK.mpq_div(q(-1, 2), q(-1, 4))) == q(2, 1)
    @test _rq(LK.mpq_add(q(1, 6), q(1, 3))) == q(1, 2)
    @test _rq(LK.mpq_sub(q(1, 2), q(1, 2))) == q(0, 1)
    @test _rq(LK.mpq_mul(q(3, 4), q(4, 3))) == q(1, 1)
    @test _rq(LK.mpq_div(q(0, 1), q(5, 7))) == q(0, 1)
    @test _rq(LK.mpq_add(q(2, 3), q(-2, 3))) == q(0, 1)
    @test _rq(LK.mpq_sub(q(7, 12), q(5, 12))) == q(1, 6)
    @test _rq(LK.mpq_add(q(1, big(2)^70), q(1, big(2)^70))) == q(1, big(2)^69)
    @test _rq(LK.mpq_mul(q(1, 3), q(3, 1))) == q(1, 1)
    @test _rq(LK.mpq_add(q(-1, 2), q(-1, 3))) == q(-5, 6)
    @test _rq(LK.mpq_mul(q(-5, 6), q(-3, 10))) == q(1, 4)
    @test _rq(LK.mpq_div(q(-5, 6), q(3, 10))) == q(-25, 9)
    @test_throws DivideError LK.mpq_div(q(1, 2), q(0, 1))
    # a sweep against Julia's Rational arithmetic; the answer is in lowest terms, denominator positive
    s = Ref(0x0123456789abcdef)
    for ba in (1, 8, 70),
        bb in (2, 16, 130),
        (sa, sb) in ((1, 1), (-1, 1), (1, -1), (-1, -1))

        x = Rational{BigInt}(sa * _rbig(s, ba), _rbig(s, bb) + 1)
        y = Rational{BigInt}(sb * _rbig(s, bb), _rbig(s, ba) + 1)
        for (got, want) in (
            (LK.mpq_add(x, y), x + y), (LK.mpq_sub(x, y), x - y), (LK.mpq_mul(x, y), x * y)
        )
            @test got == want
            @test denominator(got) > 0 && gcd(numerator(got), denominator(got)) == 1
        end
        if !iszero(y)
            got = LK.mpq_div(x, y)
            @test got == x / y
            @test denominator(got) > 0 && gcd(numerator(got), denominator(got)) == 1
        end
    end
end

@testset "BFGMP1: mpq_cmp mpq_cmp_ui mpq_cmp_si mpq_cmp_z" begin
    q(n, d) = Rational{BigInt}(big(n), big(d))
    #   1r2 > 1r3; 1r3 < 1r2; 1r2 =:= 1r2; -1r2 < 1r3; 1r3 > -1r3; 7r3 > 2
    @test LK.mpq_cmp(q(1, 2), q(1, 3)) == 1
    @test LK.mpq_cmp(q(1, 3), q(1, 2)) == -1
    @test LK.mpq_cmp(q(1, 2), q(1, 2)) == 0
    @test LK.mpq_cmp(q(-1, 2), q(1, 3)) == -1
    @test LK.mpq_cmp(q(1, 3), q(-1, 3)) == 1
    @test LK.mpq_cmp(q(7, 3), q(2, 1)) == 1
    @test LK.mpq_cmp(q(1, 2), q(1, big(2)^70)) == 1
    @test LK.mpq_cmp(q(-1, big(2)^70), q(-1, big(2)^71)) == -1
    # n/d against the rational, `d` unsigned; the C asserts (int64_t)n >= 0 and (int64_t)d >= 0
    @test LK.mpq_cmp_ui(q(1, 2), UInt64(1), UInt64(2)) == 0
    @test LK.mpq_cmp_ui(q(1, 2), UInt64(1), UInt64(3)) == 1
    @test LK.mpq_cmp_ui(q(1, 2), UInt64(2), UInt64(3)) == -1
    @test LK.mpq_cmp_ui(q(1, 2), UInt64(0), UInt64(1)) == 1
    @test LK.mpq_cmp_ui(q(-1, 2), UInt64(0), UInt64(1)) == -1
    @test LK.mpq_cmp_ui(q(3, 1), UInt64(6), UInt64(2)) == 0   # n/d need not be in lowest terms
    @test LK.mpq_cmp_ui(q(1, 2), UInt64(5), UInt64(0)) == -1   # d == 0: the cross products 0 and 10, no error
    @test LK.mpq_cmp_ui(q(1, 2), UInt64(typemax(Int64)), UInt64(1)) == -1
    @test_throws ArgumentError LK.mpq_cmp_ui(q(1, 2), UInt64(typemax(Int64)) + 1, UInt64(1))
    @test_throws ArgumentError LK.mpq_cmp_ui(q(1, 2), UInt64(1), UInt64(typemax(Int64)) + 1)
    @test LK.mpq_cmp_si(q(-1, 2), Int64(-1), UInt64(2)) == 0
    @test LK.mpq_cmp_si(q(-1, 2), Int64(-1), UInt64(3)) == -1
    @test LK.mpq_cmp_si(q(-1, 2), Int64(-1), UInt64(1)) == 1
    @test LK.mpq_cmp_si(q(1, 2), Int64(-5), UInt64(1)) == 1
    @test LK.mpq_cmp_si(q(5, 1), Int64(typemin(Int64)), UInt64(1)) == 1
    @test LK.mpq_cmp_z(q(1, 2), big(0)) == 1
    @test LK.mpq_cmp_z(q(7, 2), big(3)) == 1
    @test LK.mpq_cmp_z(q(7, 2), big(4)) == -1
    @test LK.mpq_cmp_z(q(4, 1), big(4)) == 0
    @test LK.mpq_cmp_z(q(-7, 2), big(-3)) == -1
    @test LK.mpq_cmp_z(q(-7, 2), big(-4)) == 1
    @test LK.mpq_cmp_z(q(1, big(2)^70), big(1)) == -1
    # a sweep against Julia's comparison
    s = Ref(0xfedcba9876543210)
    for ba in (1, 8, 70),
        bb in (2, 16, 130),
        (sa, sb) in ((1, 1), (-1, 1), (1, -1), (-1, -1))

        x = Rational{BigInt}(sa * _rbig(s, ba), _rbig(s, bb) + 1)
        y = Rational{BigInt}(sb * _rbig(s, ba), _rbig(s, bb) + 1)
        @test sign(LK.mpq_cmp(x, y)) == sign(cmp(x, y))    # GMP gives the sign of the difference, not -1/0/1
        @test LK.mpq_cmp(x, x) == 0
        z = sb * _rbig(s, ba)
        @test sign(LK.mpq_cmp_z(x, z)) == sign(cmp(x, z))
    end
end

@testset "BFGMP1: bf_is_exp_2" begin
    for n in (1, 2, 4, 8, big(2)^63, big(2)^64, big(2)^100, -8, -(big(2)^70), -1)
        @test LK.bf_is_exp_2(big(n))
    end
    for n in (0, 3, 5, 6, 7, big(2)^64 + 1, big(2)^100 + big(2)^50, -6, -(big(2)^70) - 1)
        @test !LK.bf_is_exp_2(big(n))
    end
    s = Ref(0x6a09e667f3bcc908)
    for ba in (1, 5, 64, 65, 130), k in 1:4
        n = _rbig(s, ba) - 3
        @test LK.bf_is_exp_2(n) == (n != 0 && ispow2(abs(n)))
    end
end

@testset "BFGMP1: bf_import_dimension (expn, limbs) of big-endian bytes" begin
    @test LK.bf_import_dimension(UInt8[]) == (typemin(Int), 0)
    @test LK.bf_import_dimension(UInt8[0, 0]) == (typemin(Int), 0)
    @test LK.bf_import_dimension(UInt8[0x01]) == (1, 1)
    @test LK.bf_import_dimension(UInt8[0x80]) == (8, 1)
    @test LK.bf_import_dimension(UInt8[0x00, 0x00, 0x01]) == (1, 1)    # leading zeros dropped
    @test LK.bf_import_dimension(UInt8[0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff]) ==
        (64, 1)
    @test LK.bf_import_dimension(vcat(UInt8[0x01], zeros(UInt8, 8))) == (65, 1)   # 2^64: no zero limb
    @test LK.bf_import_dimension(vcat(UInt8[0x01], zeros(UInt8, 7), UInt8[0x01])) == (65, 2)
    @test LK.bf_import_dimension(fill(0xff, 9)) == (72, 2)
    @test LK.bf_import_dimension(vcat(fill(0xff, 8), UInt8[0x00])) == (72, 1)   # 8 set bytes, one zero low byte: bits 8..71
    @test LK.bf_import_dimension(vcat(UInt8[0x01], zeros(UInt8, 7), UInt8[0x80])) == (65, 1)   # lowest set bit 7: 58 bits
    @test LK.bf_import_dimension(UInt8[0x12, 0x34, 0x00]) == (21, 1)   # 0x123400: 21 bits, lsb at bit 10
    @test LK.bf_import_dimension(UInt8[0x00, 0x12, 0x34, 0x00]) == (21, 1)
    # against the integer the bytes spell: expn its bit length, limbs from the lowest set bit to the top
    s = Ref(0xbb67ae8584caa73b)
    for ba in (1, 7, 8, 9, 63, 64, 65, 128, 200)
        n = _rbig(s, ba) + 1
        bytes = UInt8.(reverse(digits(n; base=256)))
        expn = ndigits(n; base=2)
        low = trailing_zeros(n)
        @test LK.bf_import_dimension(bytes) == (expn, cld(expn - low, 64))
        @test LK.bf_import_dimension(vcat(UInt8[0, 0, 0], bytes)) ==
            (expn, cld(expn - low, 64))
    end
end

@testset "BFGMP1: mpz_import and mpz_export" begin
    imp(b) = LK.mpz_import(UInt8.(b), 1, UInt(1), 1, UInt(0))
    @test imp(UInt8[]) == 0
    @test imp([0, 0]) == 0
    @test imp([0x01, 0x02, 0x03]) == 66051
    @test imp([0, 0, 5]) == 5
    @test imp(fill(0xff, 8)) == big(2)^64 - 1
    @test imp(vcat(0x01, zeros(UInt8, 8))) == big(2)^64
    @test imp([0xaa, 0xbb]) == 0xaabb
    @test imp(vcat(0x80, zeros(UInt8, 15))) == big(2)^127          # never negative
    @test_throws ArgumentError LK.mpz_import(UInt8[1], -1, UInt(1), 1, UInt(0))   # assert(ORDER==1)
    @test_throws ArgumentError LK.mpz_import(UInt8[1], 1, UInt(1), 1, UInt(1))    # assert(NAILS==0)
    @test_throws ErrorException LK.mpz_import(UInt8[1], 1, UInt(2), 1, UInt(0))   # SIZE != 1
    exb(n) = LK.mpz_export(big(n), 1, UInt(1), 1, UInt(0))
    @test exb(0) == UInt8[]
    @test exb(1) == UInt8[0x01]
    @test exb(255) == UInt8[0xff]
    @test exb(256) == UInt8[0x01, 0x00]
    @test exb(-256) == UInt8[0x01, 0x00]                           # the sign is dropped
    @test exb(big(2)^64) == vcat(0x01, zeros(UInt8, 8))
    @test exb(big(2)^64 - 1) == fill(0xff, 8)
    @test exb(big(2)^127) == vcat(0x80, zeros(UInt8, 15))
    @test exb(65535) == UInt8[0xff, 0xff]
    @test exb(65536) == UInt8[0x01, 0x00, 0x00]
    @test_throws ErrorException LK.mpz_export(big(1), 1, UInt(4), 1, UInt(0))
    s = Ref(0x3c6ef372fe94f82b)
    for ba in (1, 8, 9, 31, 32, 63, 64, 65, 100, 255)
        n = _rbig(s, ba) + 1
        b = exb(n)
        @test b == UInt8.(reverse(digits(n; base=256)))
        @test imp(b) == n
        @test length(b) == cld(ndigits(n; base=2), 8)
        @test exb(-n) == b
    end
end

@testset "BFGMP1: random_double and mpf_urandomb" begin
    r(w) = LK.random_double(_draw!, UInt32.(w))
    @test r([0x00000000, 0x00000000]) == 0.0
    @test r([0xffffffff, 0xffffffff]) == 1.0                  # (double)(2^64-1) is 2^64
    @test r([0x80000000, 0x00000000]) == 0.5                  # the FIRST draw is the high half
    @test r([0x00000000, 0x80000000]) == 2.0^-33
    @test r([0x00000001, 0x00000000]) == 2.0^-32
    @test r([0x00000000, 0x00000001]) == 2.0^-64
    @test r([0x12345678, 0x9abcdef0]) == Float64(0x123456789abcdef0) / 2.0^64
    @test 0.0 < r([0x12345678, 0x9abcdef0]) < 0.5
    st = UInt32[1, 2, 3, 4, 5]                                  # two draws consumed per call
    LK.random_double(_draw!, st)
    @test st == UInt32[3, 4, 5]
    # `bits` is ignored
    for bits in (UInt(1), UInt(53), UInt(64), UInt(1000))
        st = UInt32[0x40000000, 0x00000000, 9]
        @test LK.mpf_urandomb(_draw!, st, bits) == 0.25
        @test st == UInt32[9]
    end
end

@testset "BFGMP1: mpz_urandom_2exp (three bytes of each draw, the high byte masked to bits-1)" begin
    u(w, bits) = LK.mpz_urandom_2exp(_draw!, UInt32.(w), UInt(bits))
    d = [0xaabbccdd, 0x11223344, 0x55667788]
    # a draw gives the bytes at shifts 24, 16, 8: aa bb cc; the low byte (dd) is never read
    @test u(d, 8) == 0xaa
    @test u(d, 16) == 0xaabb
    @test u(d, 24) == 0xaabbcc
    @test u(d, 32) == 0xaabbcc11                               # the 4th byte is the next draw's first
    @test u(d, 48) == 0xaabbcc112233
    @test u(d, 56) == 0xaabbcc11223355
    # a partial high byte keeps bits_in_high_byte - 1 bits (mask (1<<(b-1))-1), as upstream
    @test u(d, 3) == 2                                         # 0xaa & 0b11
    @test u(d, 7) == 0x2a                                      # 0xaa & 0b111111
    @test u(d, 9) == 0xbb                                      # the high byte & 0
    @test u(d, 12) == 0x2bb                                    # 0xaa & 0b111, then bb
    @test u(d, 25) == 0xbbcc11                                 # 4 bytes, the high one masked away
    # the number of draws used: one for 1..3 bytes, two for 4..6
    st = UInt32[1, 2, 3, 4, 5]
    LK.mpz_urandom_2exp(_draw!, st, UInt(24))
    @test st == UInt32[2, 3, 4, 5]
    st = UInt32[1, 2, 3, 4, 5]
    LK.mpz_urandom_2exp(_draw!, st, UInt(32))
    @test st == UInt32[3, 4, 5]
    st = UInt32[1, 2, 3, 4, 5]
    LK.mpz_urandom_2exp(_draw!, st, UInt(8))
    @test st == UInt32[2, 3, 4, 5]
    @test_throws ArgumentError u(d, 0)
    # a larger size: 17 bytes needs 6 draws (3 bytes each)
    st = UInt32[
        0x01020304, 0x05060708, 0x090a0b0c, 0x0d0e0f10, 0x11121314, 0x15161718, 0x00
    ]
    n = LK.mpz_urandom_2exp(_draw!, st, UInt(136))
    @test length(st) == 1
    @test LK.mpz_export(n, 1, UInt(1), 1, UInt(0)) ==
        UInt8[0x01, 0x02, 0x03, 0x05, 0x06, 0x07, 0x09, 0x0a, 0x0b, 0x0d, 0x0e, 0x0f,
        0x11, 0x12, 0x13, 0x15, 0x16]
end
