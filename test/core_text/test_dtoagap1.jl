# ORIGINAL: DTOAGAP1's gate for src/os/dtoa.jl (David Gay's dtoa.c as pl-dtoa.c compiles it): dtoa modes 0, 2 and 3 against swipl 11.1.0, gethex against Julia's own hexadecimal-float parser, the Bigint helpers against BigInt
# test/core_text/test_dtoagap1.jl — UNTESTED when written (DTOAGAP1 test writer, edit-only: no Julia was run).
#   * dtoa mode 0 / 2 / 3: test_dtoagap1.out is swipl 11.1.0's answer (evidence/DTOAGAP1/probe_dtoa.pl): `write/1` of a float is mode 0,
#     `format("~Ne")` mode 2 with N+1 digits, `format("~Nf")` mode 3 with N digits past the point. Each line is read back to (digits, decpt)
#     and compared with `dtoa` of the same float;
#   * the Ryu digit source of src/pl-write.jl (`_dtoa_mode0`, a declared DIVERGES of the digit source only) against `dtoa(d, 0, 0)` on a fixed
#     list of floats: the evidence that the two shortest-digit sources agree;
#   * gethex: swipl's reader does not read a hexadecimal float (evidence/DTOAGAP1/probe_hexfloat_reader.out: syntax errors), so the expected
#     values are Julia's `parse(Float64, ...)` (glibc strtod: correctly rounded) and the hand-computed ones;
#   * the Bigint helpers, hi0bits/lo0bits, nrv_alloc: checked against BigInt arithmetic and the C's own definitions.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.
using Test, LogicKernel, Random
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones

# the digits, the decimal point position and the sign of `d` by dtoa
function _dg(d::Float64, mode::Int, nd::Int)
    s, decpt, sg, rve = LK.dtoa(d, mode, nd)
    return (String(s[1:rve]), decpt, sg)
end

# swipl's text of a float (`1.0e+22`, `123.456`, `1e-05`, `-0.5`) as (digits without zeros at either end, decpt); zero is ("0", 1)
function _text_digits(txt::AbstractString)
    t = lstrip(txt, '-')
    m, ex = occursin('e', t) ? split(t, 'e') : (t, "0")
    ex = parse(Int, ex)
    ip, fp = occursin('.', m) ? split(m, '.') : (m, "")
    all = String(ip) * String(fp)
    pt = length(ip) + ex
    lead = length(all) - length(lstrip(all, '0'))
    all = all[(lead + 1):end]
    pt -= lead
    all = rstrip(all, '0')
    isempty(all) && return ("0", 1)
    return (String(all), pt)
end

# the `~Nf` text built from dtoa mode 3's answer: integer part, then N digits past the point, `-` by the sign bit
function _fixed_text(d::Float64, nd::Int)
    digs, decpt, sg = _dg(d, 3, nd)
    ip = decpt <= 0 ? "0" : rpad(digs, decpt, '0')[1:decpt]
    fr = if decpt <= 0
        "0"^(-decpt) * digs
    else
        (length(digs) > decpt ? digs[(decpt + 1):end] : "")
    end
    fr = rpad(fr, nd, '0')[1:nd]
    return (sg == 1 ? "-" : "") * ip * (nd > 0 ? "." * fr : "")
end

# the value of a Bigint
_big(b) = sum((BigInt(b.x[i]) << (32 * (i - 1)) for i in 1:b.wds); init=BigInt(0))
function _mk(v::BigInt)
    words = cld(max(1, ndigits(v; base=2)), 32) + 1
    k = 0
    while (1 << k) < words
        k += 1
    end
    b = LK.Balloc(k)
    i = 0
    while v > 0
        i += 1
        b.x[i] = UInt32(v & 0xffffffff)
        v >>= 32
    end
    b.wds = max(i, 1)
    return b
end

const _ROWS = [
    split(l, '\t') for l in eachline(joinpath(@__DIR__, "test_dtoagap1.out")) if !isempty(l)
]

@testset "DTOAGAP1 dtoa.c" begin
    @testset "swipl rows: the file is not empty and has every kind" begin
        @test length(_ROWS) > 300
        @test all(length(r) == 4 for r in _ROWS)
        @test Set(r[1] for r in _ROWS) == Set(["w", "e", "f"])
    end

    @testset "mode 0 against write/1" begin
        n = 0
        for r in _ROWS
            r[1] == "w" || continue
            v = parse(Float64, r[2])
            dg, dp, _ = _dg(v, 0, 0)
            @test (dg, dp) == _text_digits(r[4])
            @test _dg(v, 0, 0)[3] == (signbit(v) ? 1 : 0)
            n += 1
        end
        @test n >= 30
    end

    @testset "mode 2 against ~Ne" begin
        n = 0
        for r in _ROWS
            r[1] == "e" || continue
            v = parse(Float64, r[2])
            nd = parse(Int, r[3])
            @test _dg(v, 2, nd + 1)[1:2] == _text_digits(r[4])
            n += 1
        end
        @test n >= 150
    end

    @testset "mode 3 against ~Nf" begin
        n = 0
        for r in _ROWS
            r[1] == "f" || continue
            v = parse(Float64, r[2])
            @test _fixed_text(v, parse(Int, r[3])) == r[4]
            n += 1
        end
        @test n >= 150
    end

    @testset "mode 1, 4 to 9 and the answers for 0, Infinity and NaN" begin
        @test _dg(1.0e23, 0, 0)[1:2] == ("1", 24)             # mode 0: 1e23 (swipl: 1.0e23)
        @test _dg(1.0e23, 1, 0)[1:2] == ("9999999999999999", 23)  # the Steele & White rule (dtoa.c's own comment: 9.999999999999999e22)
        @test _dg(123.456, 4, 4)[1:2] == ("1235", 3)
        @test _dg(123.456, 5, 1)[1:2] == ("1235", 3)
        @test _dg(123.456, 6, 4)[1:2] == _dg(123.456, 2, 4)[1:2]   # 6 to 9: no floating-point estimate, same digits
        @test _dg(123.456, 7, 1)[1:2] == _dg(123.456, 3, 1)[1:2]
        @test _dg(123.456, 42, 3) == _dg(123.456, 0, 0)            # a mode outside 0..9 is mode 0
        @test _dg(0.0, 0, 0) == ("0", 1, 0)
        @test _dg(-0.0, 2, 5) == ("0", 1, 1)
        @test _dg(Inf, 0, 0) == ("Infinity", 9999, 0)
        @test _dg(-Inf, 0, 0) == ("Infinity", 9999, 1)
        @test _dg(NaN, 0, 0)[1:2] == ("NaN", 9999)
        @test _dg(-NaN, 3, 4)[1:2] == ("NaN", 9999)
        @test _dg(0.5, 3, -1)[1:2] == ("", 1)                  # fcvt style: no digits at all
        # ilim == 0 on an exact half, past the quick path: the tie takes no digits (format("~0f", [0.5]) is "0" in swipl)
        @test _dg(0.5, 3, 0)[1:2] == ("", 0)
        @test _dg(5.0, 3, -1)[1:2] == ("", 1)                  # 5 is not above 5: `u <= 5*ds` is no_digits
        @test _dg(6.0, 3, -1)[1:2] == ("1", 2)                 # above 5 of 10: one_digit
    end

    @testset "dtoa(d, 0, 0) digits equal the Ryu digit source of pl-write.jl" begin
        rng = MersenneTwister(20261213)
        fl = Float64[0.1, 0.2, 0.3, 1.0, 2.0, 5.0e-324, 2.2250738585072014e-308,
            1.7976931348623157e308, 1.0e22, 1.0e23, 9007199254740992.0,
            9007199254740993.0, 4.35, 123.456, 1.0e-7, 100.0, 0.001, 6.02214076e23,
            3.141592653589793, 2.0 ^ -1022, 2.0 ^ -1074,
            2.0 ^ 52, 2.0 ^ 53, 2.0 ^ 100, 2.0 ^ -100, prevfloat(1.0), nextfloat(1.0),
            prevfloat(2.0^-1022), nextfloat(2.0^-1022)]
        for _ in 1:1500
            f = reinterpret(Float64, rand(rng, UInt64))
            (isfinite(f) && f != 0.0) && push!(fl, abs(f))
        end
        for _ in 1:500
            push!(fl, parse(Float64, string(rand(rng, 1:99999), "e", rand(rng, -30:30))))
        end
        bad = 0
        for f in fl
            dg, dp, sg = _dg(f, 0, 0)
            rs, rp, rsg = LK._dtoa_mode0(f)
            (dg, dp) == (rs, rp) || (bad += 1)
        end
        @test bad == 0
        @test length(fl) > 1900
    end

    @testset "gethex" begin
        function hx(str; rounding=LK.Round_near, sign=0)
            sp, rv, er = LK.gethex(codeunits(str), 1, rounding, sign)
            return (sp, rv, er)
        end
        for (str, v) in
            (("0x1.8p3", 12.0), ("0x1p-1074", 5.0e-324), ("0x.8p1", 1.0), ("0xAp0", 10.0),
            ("0xa.8P1", 21.0),
            ("0x1p+4", 16.0), ("0x1p0", 1.0), ("0x10", 16.0),
            ("0x1.fffffffffffffp1023", floatmax(Float64)),
            ("0x0.0000000000001p-1022", 5.0e-324), ("0x1p-1022", 2.0^-1022))
            sp, rv, er = hx(str)
            @test rv === v
            @test sp == ncodeunits(str) + 1
            @test !er
        end
        # against Julia's correctly rounded hexadecimal parser (glibc strtod): rounding to nearest even, denormals, ties
        # (that parser throws where the result leaves the range: those strings have their own rows below)
        for str in ("0x1.0000000000001p0", "0x1.00000000000008p0", "0x1.00000000000018p0",
            "0x1.00000000000008000001p0",
            "0x1.8p-1074", "0x1.8p-1075", "0x1.0000000000001p-1075",
            "0x1.fffffffffffff7p1023",
            "0x1.fffffffffffff8p-1030", "0x123456789abcdefp-60", "0xfedcba9876543210p-70",
            "0x.000000000000001p-1000",
            "0x3.ffffffffffffffp-1", "0x1p1023", "0x0.1p-1070", "0x5p-1076", "0x7p-1076")
            sp, rv, er = hx(str)
            @test rv === parse(Float64, str)
        end
        # overflow: infinity (Round_near); the sign is the caller's. ERANGE comes with an exponent above `Emax` (1023) after the
        # 53-bit mantissa is taken off (dtoa.c: `if (e > Emax)`), so the first two give infinity without it, as in the C.
        for (str, erange) in
            (("0x1p1024", false), ("0x1.fffffffffffff8p1023", false), ("0x1p1076", true),
            ("0x1p99999999999", true))
            sp, rv, er = hx(str)
            @test rv === Inf
            @test er == erange
        end
        # underflow to zero: ERANGE, and the smallest denormal when the value is above half of it
        sp, rv, er = hx("0x1p-1075")
        @test rv === 0.0 && er
        sp, rv, er = hx("0x1.0000000000001p-1075")
        @test rv === 5.0e-324 && er
        sp, rv, er = hx("0x1p-99999999999")
        @test rv === 0.0 && er
        # the directed modes
        @test hx("0x1p-1100"; rounding=LK.Round_up)[2] === 5.0e-324
        @test hx("0x1p-1100"; rounding=LK.Round_down)[2] === 0.0
        @test hx("0x1p-1100"; rounding=LK.Round_down, sign=1)[2] === 5.0e-324
        @test hx("0x1.00000000000001p0"; rounding=LK.Round_up)[2] === nextfloat(1.0)
        @test hx("0x1.00000000000001p0"; rounding=LK.Round_zero)[2] === 1.0
        @test hx("0x1.00000000000001p0"; rounding=LK.Round_down, sign=1)[2] ===
            nextfloat(1.0)
        @test isinf(hx("0x1p1024"; rounding=LK.Round_up)[2])
        @test isinf(hx("0x1p1024"; rounding=LK.Round_zero)[2])      # the exponent field is full whatever the mode
        @test hx("0x1p99999999999"; rounding=LK.Round_zero)[2] === floatmax(Float64)   # the `big` exponent honours it: ret_big
        @test !hx("0x1p99999999999"; rounding=LK.Round_zero)[3]
        # where the number ends: no digit, no exponent digit, trailing text
        @test hx("0xg")[1] == 2                                 # `*sp = s0 - 1`: no digit, the 0 is the number
        @test hx("0x1p")[1] == 4                                # `p` without a digit is not consumed
        @test hx("0x1.8p3zz")[1] == 8
        @test hx("0x1.8pz")[1] == 6
        @test hx("0x0")[2] === 0.0 && hx("0x0.0p5")[2] === 0.0
        @test hx("0x.p0")[1] == 2
    end

    @testset "bit helpers" begin
        @test LK.hi0bits(UInt32(1)) == 31
        @test LK.hi0bits(0x80000000) == 0
        @test LK.hi0bits(UInt32(0)) == 32
        @test LK.hi0bits(0x00ff0000) == 8
        @test LK.hi0bits(0x40000000) == 1
        @test LK.lo0bits(UInt32(8)) == (3, UInt32(1))
        @test LK.lo0bits(UInt32(1)) == (0, UInt32(1))
        @test LK.lo0bits(UInt32(2)) == (1, UInt32(1))
        @test LK.lo0bits(UInt32(4)) == (2, UInt32(1))
        @test LK.lo0bits(UInt32(0)) == (32, UInt32(0))
        @test LK.lo0bits(0x80000000) == (31, UInt32(1))
        @test LK.lo0bits(0x00010000) == (16, UInt32(1))
        h = LK.hexdig_init()
        @test length(h) == 256
        @test h[UInt8('0') + 1] == 0x10 && h[UInt8('9') + 1] == 0x19
        @test h[UInt8('a') + 1] == 0x1a && h[UInt8('F') + 1] == 0x1f
        @test h[UInt8('g') + 1] == 0 && h[UInt8('.') + 1] == 0 && h[1] == 0
        @test count(!=(0), h) == 22
    end

    @testset "Bigint arithmetic against BigInt" begin
        rng = MersenneTwister(77)
        for _ in 1:200
            a = rand(rng, BigInt(1):(BigInt(1) << rand(rng, 1:150)))
            c = rand(rng, BigInt(1):(BigInt(1) << rand(rng, 1:100)))
            A = _mk(a)
            C = _mk(c)
            @test _big(A) == a
            @test _big(LK.mult(_mk(a), _mk(c))) == a * c
            m = rand(rng, 1:1000)
            ad = rand(rng, 0:1000)
            @test _big(LK.multadd(_mk(a), m, ad)) == a * m + ad
            k = rand(rng, 0:70)
            @test _big(LK.lshift(_mk(a), k)) == a << k
            @test sign(LK.cmp_Bigint(_mk(a), _mk(c))) == sign(a - c)
            D = LK.diff_Bigint(_mk(a), _mk(c))
            @test _big(D) == abs(a - c)
            @test D.sign == (a < c ? 1 : 0) || a == c
            if a > 0
                B = _mk(a)
                kk = rand(rng, 0:70)
                LK.rshift(B, kk)
                @test _big(B) == a >> kk
                @test LK.any_on(_mk(a), kk) == (a & ((BigInt(1) << kk) - 1) != 0 ? 1 : 0)
                I = LK.increment(_mk(a))
                @test _big(I) == a + 1
            end
        end
        @test _big(LK.pow5mult(LK.i2b(1), 27)) == big(5)^27
        @test _big(LK.pow5mult(LK.i2b(3), 5)) == 3 * big(5)^5
        @test _big(LK.pow5mult(LK.i2b(1), 0)) == 1
        @test _big(LK.i2b(12345)) == 12345
        @test LK.increment(_mk(BigInt(0xffffffff))).wds == 2
        @test _big(LK.increment(_mk(BigInt(2)^64 - 1))) == BigInt(2)^64
        b = _mk(BigInt(1))
        @test LK.dshift(b, 0) == 27
        @test LK.dshift(b, 3) == 24
        @test LK.dshift(b, -3) == 27
        # quorem where the estimate leaves a remainder equal to S: `cmp(b, S) >= 0` corrects it (one word, two words, a quotient of 3)
        for (v, k) in ((big(5), 1), (big(2)^40 + 7, 1), (big(2)^40 + 7, 3))
            B, S = _mk(v * k), _mk(v)
            @test LK.quorem(B, S) == k
            @test _big(B) == 0
        end
        # quorem: S has its top four bits clear
        for (bv, sv) in (
            (73, 10),
            (9, 10),
            (99, 10),
            (BigInt(10)^20 * 7 + 5, BigInt(10)^20),
            (BigInt(2)^70 + 1, BigInt(2)^68)
        )
            B = _mk(BigInt(bv))
            S = _mk(BigInt(sv))
            q = LK.quorem(B, S)
            @test q == div(BigInt(bv), BigInt(sv))
            @test _big(B) == mod(BigInt(bv), BigInt(sv))
        end
        # d2b
        for d in (1.0, 0.1, 5.0e-324, floatmax(Float64), 2.0^-1022, 3.0, 12345.678)
            b, e, bits = LK.d2b(d)
            @test ldexp(Float64(_big(b)), e) == d
            @test bits == ndigits(_big(b), base=2)
        end
    end

    @testset "rv_alloc, nrv_alloc, freedtoa" begin
        buf, e = LK.nrv_alloc(codeunits("NaN"), 3)
        @test e == 3 && String(buf[1:3]) == "NaN" && buf[4] == 0
        buf, e = LK.nrv_alloc(codeunits("Infinity"), 8)
        @test e == 8 && String(buf[1:8]) == "Infinity" && buf[9] == 0
        @test length(LK.rv_alloc(0)) == 24
        @test length(LK.rv_alloc(18)) >= 19
        @test length(LK.rv_alloc(1000)) >= 1001
        @test length(LK.rv_alloc(17)) == 24                  # 16 + 4 > 17: k = 0
        @test length(LK.rv_alloc(20)) == 28                  # 16 + 4 <= 20: j = 8, k = 1
        @test LK.freedtoa(LK.rv_alloc(3)) === nothing
        @test LK.Bfree(LK.Balloc(2)) === nothing
        b = LK.Balloc(3)
        @test b.maxwds == 8 && length(b.x) == 8 && b.wds == 0
        c = LK.Balloc(3)
        b.x[1] = 5
        b.x[2] = 6
        b.wds = 2
        b.sign = 1
        LK.Bcopy(c, b)
        @test c.x[1:2] == UInt32[5, 6] && c.wds == 2 && c.sign == 1
    end

    @testset "pl-dtoa.c ACQUIRE_DTOA_LOCK / FREE_DTOA_LOCK: no lock to take, both locks answer nothing (D-1445 item 2)" begin
        # pl-dtoa.c:62-77 takes `mutex_0` for n == 0 and `mutex_1` otherwise; the Julia keeps the statics they guard in no module state,
        # so a pair of calls leaves everything as it was: dtoa's answer for the same float is the same before, between and after.
        d = 0.1
        before = _dg(d, 0, 0)
        for n in (0, 1)
            @test LK.ACQUIRE_DTOA_LOCK(n) === nothing
            @test _dg(d, 0, 0) == before                     # holding "the lock" does not stop another call (nothing is held)
            @test LK.FREE_DTOA_LOCK(n) === nothing
        end
        @test _dg(d, 0, 0) == before == ("1", 0, 0)
    end
end
