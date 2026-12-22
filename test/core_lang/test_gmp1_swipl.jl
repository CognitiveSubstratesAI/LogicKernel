# ORIGINAL: white-box tests of pl-gmp.c's cells of a big number on the global stack and the clause index key of one: globalMPZ, globalMPQ, get_mpz_from_stack, get_mpq_from_stack, get_mpz_from_code, get_mpq_from_code, bignum_index (with pl-comp.h code_get_indirect, pl-inline.h murmur_key)
# test/core_lang/test_gmp1_swipl.jl — GMP1's rows. The cells are what the GMP build (`O_GMP`, 64-bit limbs) lays out at the pin
# (swipl-devel 18168e629eab, src/pl-gmp.c:466-540, 602-700, 1251-1290): the expected cell values are derived BY HAND from that C,
# and the index keys are MurmurHash2 (seed 0x1a3be34a) over the C's key words computed by an independent implementation (Python),
# not by the kernel's. The size words and the rational's header kind follow swipl-devel bb4ccf71 (in af9e2e7e): no `MP_RAT_MASK`.
# Nothing here is a swipl query: the cells are internal, and the hash is not reachable from Prolog.
# The values themselves (the integers and rationals the cells hold) are the kernel's own, read back through the term layer.
# UNTESTED on the kernel: written without a compile, the gate decides
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _W = LK.word
const _M64 = typemax(UInt64)
_hdr(wsz) = LK.mkIndHdr(wsz, LK.TAG_INTEGER)
_qhdr(wsz) = LK.mkIndHdr(wsz, LK.KIND_MPQ)

# the values, as ground terms of the type under test: what the cells hold is read back from the term
function _val(v)
    r = lk_value(lk_gnd(_TL, v))
    return v isa Rational ? Rational{BigInt}(r) : BigInt(r)
end

@testset "GMP1: globalMPZ lays out header, size word, limbs, trailer" begin
    # 5: one limb. wsizeofInd = limbs + MPZ_STACK_EXTRA = 2; the size word is 1
    c = LK.globalMPZ(_val(big(5)))
    @test c == _W[_hdr(2), UInt64(1), UInt64(5), _hdr(2)]
    @test c[1] == UInt64(4115)                  # (2 << 11) | TAG_INTEGER | STG_LOCAL
    # -5: the size word is the two's complement of -1
    c = LK.globalMPZ(_val(big(-5)))
    @test c == _W[_hdr(2), -1 % UInt64, UInt64(5), _hdr(2)]
    # 0: no limbs, an indirect of the size word only
    c = LK.globalMPZ(_val(big(0)))
    @test c == _W[_hdr(1), UInt64(0), _hdr(1)]
    # 2^64+7: two limbs, least significant first
    c = LK.globalMPZ(_val(big(2)^64 + 7))
    @test c == _W[_hdr(3), UInt64(2), UInt64(7), UInt64(1), _hdr(3)]
    # 2^64-1 is one limb of all ones, 2^64 two limbs
    @test LK.globalMPZ(_val(big(2)^64 - 1))[3] == _M64
    @test length(LK.globalMPZ(_val(big(2)^64 - 1))) == 4
    c = LK.globalMPZ(_val(big(2)^64))
    @test c == _W[_hdr(3), UInt64(2), UInt64(0), UInt64(1), _hdr(3)]
    # the header counts the cells between header and trailer, whatever the size
    for e in (0, 63, 64, 65, 127, 128, 129, 640)
        for s in (1, -1)
            c = LK.globalMPZ(s * (big(2)^e + 3))
            @test LK.wsizeofInd(c[1]) == length(c) - 2
            @test c[1] == c[end]
            @test abs(LK.mpz_stack_size(c[2])) == length(c) - 3
            @test (LK.mpz_stack_size(c[2]) < 0) == (s < 0)
        end
    end
end

@testset "GMP1: globalMPQ lays out header, two size words, limbs, trailer" begin
    # 1/3: header counts both size words and both limbs (num+den+2*MPZ_STACK_EXTRA = 4)
    c = LK.globalMPQ(_val(1 // big(3)))
    @test c == _W[_qhdr(4), UInt64(1), UInt64(1), UInt64(1), UInt64(3), _qhdr(4)]
    @test LK.indKind(c[1]) == LK.KIND_MPQ && c[1] != _hdr(4)
    # the numerator's sign is its size's
    c = LK.globalMPQ(_val(-big(2)^64 // big(3)))
    nsz = -2 % UInt64                                      # -2 limbs
    @test c == _W[_qhdr(5), nsz, UInt64(1), UInt64(0), UInt64(1), UInt64(3), _qhdr(5)]
    # a numerator of 0 has no limbs; the canonical denominator is 1
    c = LK.globalMPQ(_val(big(0) // big(1)))
    @test c == _W[_qhdr(3), UInt64(0), UInt64(1), UInt64(1), _qhdr(3)]
    pairs = ((big(7), big(2)^70 + 1), (-big(2)^130 - 5, big(2)^64 - 1), (1, big(2)^128))
    for (n, d) in pairs
        c = LK.globalMPQ(_val(n // d))
        @test LK.wsizeofInd(c[1]) == length(c) - 2
        @test c[1] == c[end]
        nw = abs(LK.mpz_stack_size(c[2]))
        dw = LK.mpz_stack_size(c[3])
        @test length(c) == nw + dw + 4
        @test dw > 0
    end
end

@testset "GMP1: get_mpz_from_stack and get_mpq_from_stack read the cells back" begin
    vals = (
        big(0), big(1), big(-1), big(5), big(-5), big(2)^63, big(2)^64 - 1, big(2)^64,
        -big(2)^64,
        big(2)^128 + 12345, -big(2)^200 - 7, big(10)^60
    )
    for v in vals
        c = LK.globalMPZ(_val(v))
        @test LK.get_mpz_from_stack(c, 2) == v
        # at an offset inside a bigger vector (the cells need not start at 1)
        pre = _W[UInt64(99), UInt64(98), UInt64(97)]
        big_c = vcat(pre, c, pre)
        @test LK.get_mpz_from_stack(big_c, 2 + length(pre)) == v
    end
    for (n, d) in (
        (big(1), big(3)),
        (big(-1), big(3)),
        (big(0), big(1)),
        (big(2)^64, big(7)),
        (-big(2)^130 - 5, big(2)^64 + 1),
        (big(7), big(2)^200)
    )
        q = _val(n // d)
        c = LK.globalMPQ(q)
        r = LK.get_mpq_from_stack(c, 2)
        @test r == q
        @test (numerator(r), denominator(r)) == (numerator(q), denominator(q))
        pre = _W[UInt64(99), UInt64(98)]
        @test LK.get_mpq_from_stack(vcat(pre, c, pre), 2 + length(pre)) == q
    end
    # a hand-built mpz: -(3*2^64 + 9) = limbs 9, 3, size word -2
    hand = _W[-2 % UInt64, 9, 3]
    @test LK.get_mpz_from_stack(hand, 1) == -(big(3) * big(2)^64 + 9)
    # a hand-built mpq: num = 2 limbs (4, 1), den = 1 limb (3): cells are size, size, num limbs, den limb
    q = LK.get_mpq_from_stack(_W[UInt64(2), UInt64(1), 4, 1, 3], 1)
    @test q == (big(2)^64 + 4) // 3
end

@testset "GMP1: code_get_indirect, get_mpz_from_code, get_mpq_from_code" begin
    # in code an indirect is its header, then the data words (no trailer); the next code follows
    code = _W[UInt64(777), _hdr(3), UInt64(2), UInt64(7), UInt64(1), UInt64(555)]
    m, data, nxt = LK.code_get_indirect(code, 2)
    @test (m, data, nxt) == (_hdr(3), 3, 6)
    @test code[nxt] == 555
    nxt2, z = LK.get_mpz_from_code(code, 2)
    @test nxt2 == 6 && z == big(2)^64 + 7
    for v in (big(0), big(5), -big(5), big(2)^64, -big(2)^100 - 1)
        c = LK.globalMPZ(_val(v))
        cd = vcat(_W[UInt64(777)], c[1:(end - 1)], _W[UInt64(555)])   # no trailer
        nx, r = LK.get_mpz_from_code(cd, 2)
        @test r == v
        @test cd[nx] == 555
    end
    for q in (1 // big(3), -big(2)^64 // big(3), big(5) // (big(2)^70 + 1))
        c = LK.globalMPQ(_val(q))
        cd = vcat(_W[UInt64(777)], c[1:(end - 1)], _W[UInt64(555)])
        nx, r = LK.get_mpq_from_code(cd, 2)
        @test r == q
        @test cd[nx] == 555
        @test nx == length(cd)
    end
end

# The key words of the C (the GMP build): n <= KEY_INDEX_MAX words: all of them; else the first, second, third data word and
# the last (a rational: the first two xored/shifted into one). The numbers below are MurmurHash2(seed 0x1a3be34a) over those
# words as little-endian bytes, with clean_index_key (bit STG_GLOBAL cleared, 0 -> 1), by an independent implementation.
@testset "GMP1: bignum_index is the key of the pinned words" begin
    @test LK.KEY_INDEX_MAX == 4
    # small: all the data words, size word included
    @test LK.bignum_index(LK.globalMPZ(_val(big(5))), 1) == 3107377271
    @test LK.bignum_index(LK.globalMPZ(_val(big(-5))), 1) == 742549140
    @test LK.bignum_index(LK.globalMPZ(_val(big(0))), 1) == 754250001
    @test LK.bignum_index(LK.globalMPZ(_val(big(2)^64 + 7)), 1) == 2394081570
    @test LK.bignum_index(LK.globalMPQ(_val(1 // big(3))), 1) == 1747011238
    # a 6-limb integer (n = 7 > 4): the size word, limbs 0 and 1 and the last limb
    limbs = _W[11, 22, 33, 44, 55, 66]
    z = sum(big(limbs[k]) << (64 * (k - 1)) for k in 1:6)
    cz = LK.globalMPZ(_val(z))
    @test LK.wsizeofInd(cz[1]) == 7
    @test LK.bignum_index(cz, 1) == 4170273124
    # ... and only those: a middle limb (3..5) changes nothing, the others and the size do
    for k in (3, 4, 5)
        zk = z + (big(1) << (64 * (k - 1)))
        @test LK.bignum_index(LK.globalMPZ(_val(zk)), 1) == 4170273124
    end
    for k in (1, 2, 6)
        zk = z + (big(1) << (64 * (k - 1)))
        @test LK.bignum_index(LK.globalMPZ(_val(zk)), 1) != 4170273124
    end
    @test LK.bignum_index(LK.globalMPZ(_val(-z)), 1) != 4170273124
    # a rational with a 6-limb numerator and denominator 5 (n = 9; 3 divides the numerator): size words xored/shifted, num limbs 0 and 1, the last limb
    q = z // big(5)
    cq = LK.globalMPQ(_val(q))
    @test LK.wsizeofInd(cq[1]) == 9
    @test LK.bignum_index(cq, 1) == 3941214983
    # the header may sit anywhere in a bigger vector
    @test LK.bignum_index(vcat(_W[UInt64(1), UInt64(2)], cq), 3) == 3941214983
    # the key of equal numbers is equal, of different ones differs, and is never 0 nor a functor-looking key (STG_GLOBAL clear)
    ks = [LK.bignum_index(LK.globalMPZ(_val(big(k))), 1) for k in 1:50]
    @test length(unique(ks)) == 50
    @test all(k -> k != 0 && k & LK.STG_GLOBAL == 0, ks)
end

@testset "GMP1: murmur_key of a long key hashes head, tail word and length" begin
    w = _W[1, 2, 3, 4, 5, 6]
    k = LK.murmur_key(w, 1, 48)
    # words 1, 2 and the last, and the byte count: a change of the middle words leaves the key alone
    @test k == LK.murmur_key(_W[1, 2, 99, 98, 97, 6], 1, 48)
    @test k != LK.murmur_key(_W[1, 2, 3, 4, 5, 7], 1, 48)
    @test k != LK.murmur_key(_W[1, 3, 3, 4, 5, 6], 1, 48)
    @test k != LK.murmur_key(_W[1, 2, 3, 4, 5, 6, 6], 1, 56)
    # up to KEY_INDEX_MAX words every word counts
    @test LK.murmur_key(_W[1, 2, 3, 4], 1, 32) != LK.murmur_key(_W[1, 2, 9, 4], 1, 32)
    @test LK.murmur_key(_W[0, 1, 2, 3, 4], 2, 32) == LK.murmur_key(_W[1, 2, 3, 4], 1, 32)
end
