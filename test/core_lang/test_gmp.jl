# ORIGINAL: the unit test of the pl-gmp.c ports of LEFT-ROWS4 (src/pl-gmp.jl); swipl's C interface (PL_get_mpz, put_int64, ...) is not
# queryable from Prolog, so the expected values are the C text's own (read at the pin 18168e62) and plain arithmetic.
# test/core_lang/test_gmp.jl — get_bigint, get_rational_no_int, get_int64, put_int64, put_uint64, PL_put_number, PL_get_mpz,
# PL_get_mpq, PL_unify_mpz, PL_unify_mpq, mpz_wsize, mpz_init_set_si64, mpz_init_set_uint64, mpz_init_max_uint, clearGMPNumber, ensureWritableNumber,
# and get_rational after its refactor to call get_rational_no_int. NOT RUN when written (edit-only lane, nothing compiled).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _G = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_gnew() = (gd=LK.PL_global_data{_G}(); (gd, LK.PL_local_data{_G}(gd)))
_gvar(ld) = (t=LK.PL_new_term_ref(ld); LK.PL_put_variable(ld, t); t)

@testset "pl-gmp.c: mpz_init_set_si64, mpz_init_set_uint64, mpz_init_max_uint" begin
    @test LK.mpz_init_set_si64(Int64(0)) == 0
    @test LK.mpz_init_set_si64(typemin(Int64)) == BigInt(typemin(Int64))
    @test LK.mpz_init_set_si64(typemax(Int64)) == BigInt(typemax(Int64))
    @test LK.mpz_init_set_uint64(typemax(UInt64)) == BigInt(2)^64 - 1
    @test LK.mpz_init_set_uint64(UInt64(0)) == 0
    @test LK.mpz_init_max_uint(64) == BigInt(typemax(UInt64))
    @test LK.mpz_init_max_uint(0) == 0
    @test LK.mpz_init_max_uint(1) == 1
    @test LK.mpz_init_max_uint(3) == 7
    @test LK.mpz_init_max_uint(100) == BigInt(2)^100 - 1
end

@testset "pl-gmp.c: get_bigint, get_rational_no_int, get_rational" begin
    big = BigInt(2)^70
    n = LK.number()
    @test LK.get_bigint(lk_gnd(_G, big), n) === nothing
    @test n.type === LK.V_MPZ
    @test n.mpz == big
    n = LK.number()
    @test LK.get_rational_no_int(lk_gnd(_G, -big), n) === nothing
    @test n.type === LK.V_MPZ
    @test n.mpz == -big
    n = LK.number()
    @test LK.get_rational_no_int(lk_gnd(_G, Rational{BigInt}(big, 3)), n) === nothing
    @test n.type === LK.V_MPQ
    @test n.mpq == Rational{BigInt}(big, 3)
    # get_rational: a tagged integer, a big integer, a rational (the three branches)
    n = LK.number()
    LK.get_rational(lk_gnd(_G, 42), n)
    @test n.type === LK.V_INTEGER && n.i == 42
    LK.get_rational(lk_gnd(_G, big), n)
    @test n.type === LK.V_MPZ && n.mpz == big
    LK.get_rational(lk_gnd(_G, Rational{BigInt}(1, 3)), n)
    @test n.type === LK.V_MPQ && n.mpq == Rational{BigInt}(1, 3)
end

@testset "pl-gmp.c: get_int64" begin
    @test LK.get_int64(lk_gnd(_G, 0)) == (true, 0)
    @test LK.get_int64(lk_gnd(_G, -7)) == (true, -7)
    @test LK.get_int64(lk_gnd(_G, typemax(Int64))) == (true, typemax(Int64))
    @test LK.get_int64(lk_gnd(_G, typemin(Int64))) == (true, typemin(Int64))
    @test LK.get_int64(lk_gnd(_G, BigInt(typemax(Int64)))) == (true, typemax(Int64))   # an integer is an integer, stored either way
    @test LK.get_int64(lk_gnd(_G, BigInt(typemax(Int64)) + 1)) == (false, 0)
    @test LK.get_int64(lk_gnd(_G, BigInt(typemin(Int64)) - 1)) == (false, 0)
    @test LK.get_int64(lk_gnd(_G, BigInt(2)^70)) == (false, 0)
    @test LK.get_int64(lk_gnd(_G, 1.5)) == (false, 0)                                   # not an integer
    @test LK.get_int64(lk_gnd(_G, Rational{BigInt}(1, 3))) == (false, 0)
    @test LK.get_int64(lk_sym(_G, :a)) == (false, 0)
end

@testset "pl-gmp.c: put_int64, put_uint64" begin
    @test lk_value(LK.put_int64(_G, Int64(5))) == 5
    @test lk_value(LK.put_int64(_G, typemin(Int64))) == typemin(Int64)
    @test lk_value(LK.put_int64(_G, typemax(Int64))) == typemax(Int64)
    @test lk_value(LK.put_uint64(_G, UInt64(5))) == 5
    @test lk_value(LK.put_uint64(_G, UInt64(typemax(Int64)))) == typemax(Int64)         # (int64_t)l >= 0
    @test lk_value(LK.put_uint64(_G, UInt64(typemax(Int64)) + 1)) == BigInt(2)^63       # (int64_t)l < 0: the big branch
    @test lk_value(LK.put_uint64(_G, typemax(UInt64))) == BigInt(2)^64 - 1
end

@testset "pl-gmp.c: clearGMPNumber and ensureWritableNumber leave the number as it is" begin
    n = LK.number()
    n.type = LK.V_MPZ
    n.mpz = BigInt(2)^70
    @test LK.clearGMPNumber(n) === nothing
    @test LK.ensureWritableNumber(n) === nothing
    @test n.type === LK.V_MPZ && n.mpz == BigInt(2)^70
    m = LK.number()
    m.type = LK.V_MPQ
    m.mpq = Rational{BigInt}(1, 3)
    @test LK.ensureWritableNumber(m) === nothing
    @test LK.clearGMPNumber(m) === nothing
    @test m.type === LK.V_MPQ && m.mpq == Rational{BigInt}(1, 3)
end

@testset "pl-gmp.c: PL_put_number" begin
    _, ld = _gnew()
    for (ty, setv, want) in (
        (LK.V_INTEGER, n -> (n.i = 42), 42),
        (LK.V_MPZ, n -> (n.mpz = BigInt(2)^70), BigInt(2)^70),
        (LK.V_MPQ, n -> (n.mpq = Rational{BigInt}(1, 3)), Rational{BigInt}(1, 3)),
        (LK.V_FLOAT, n -> (n.f = 2.5), 2.5)
    )
        n = LK.number()
        n.type = ty
        setv(n)
        t = LK.PL_new_term_ref(ld)
        @test LK.PL_put_number(ld, t, n) === true
        m = LK.number()
        @test LK.PL_get_number(ld, t, m)
        @test m.type === ty
        got = if ty === LK.V_INTEGER
            m.i
        elseif ty === LK.V_MPZ
            m.mpz
        elseif ty === LK.V_MPQ
            m.mpq
        else
            m.f
        end
        @test got == want
    end
    # a big integer that fits the small range is put as the small integer (put_number's most compact form)
    n = LK.number()
    n.type = LK.V_MPZ
    n.mpz = BigInt(7)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_number(ld, t, n)
    m = LK.number()
    @test LK.PL_get_number(ld, t, m)
    @test m.type === LK.V_INTEGER && m.i == 7
end

@testset "pl-gmp.c: PL_unify_mpz and PL_get_mpz" begin
    _, ld = _gnew()
    big = BigInt(2)^70
    t = _gvar(ld)
    @test LK.PL_unify_mpz(ld, t, big)
    @test LK.PL_get_mpz(ld, t) == big
    @test LK.PL_unify_mpz(ld, t, big)                       # the same value: unifies
    @test !LK.PL_unify_mpz(ld, t, big + 1)                  # another: fails
    @test LK.PL_get_mpz(ld, t) == big
    t2 = _gvar(ld)
    @test LK.PL_unify_mpz(ld, t2, BigInt(-7))               # a small value is the small integer
    @test LK.PL_get_mpz(ld, t2) == -7
    m = LK.number()
    @test LK.PL_get_number(ld, t2, m)
    @test m.type === LK.V_INTEGER && m.i == -7
    # PL_get_mpz: an integer only
    t3 = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t3, lk_sym(_G, :a))
    @test LK.PL_get_mpz(ld, t3) === nothing
    t4 = LK.PL_new_term_ref(ld)
    LK.PL_put_float(ld, t4, 1.5)
    @test LK.PL_get_mpz(ld, t4) === nothing
    t5 = LK.PL_new_term_ref(ld)
    n = LK.number()
    n.type = LK.V_MPQ
    n.mpq = Rational{BigInt}(1, 3)
    LK.PL_put_number(ld, t5, n)
    @test LK.PL_get_mpz(ld, t5) === nothing                 # a rational that is not an integer
    # each call returns a fresh integer (upstream's mpz_set copies into the caller's)
    @test LK.PL_get_mpz(ld, t) !== LK.PL_get_mpz(ld, t)
end

@testset "pl-gmp.c: PL_unify_mpq and PL_get_mpq" begin
    _, ld = _gnew()
    q = Rational{BigInt}(BigInt(2)^70, 3)
    t = _gvar(ld)
    @test LK.PL_unify_mpq(ld, t, q)
    @test LK.PL_get_mpq(ld, t) == q
    @test !LK.PL_unify_mpq(ld, t, q + 1)
    @test LK.PL_unify_mpq(ld, t, q)
    # an integer is the rational over 1
    t2 = _gvar(ld)
    @test LK.PL_unify_mpz(ld, t2, BigInt(5))
    r = LK.PL_get_mpq(ld, t2)
    @test r == 5 // 1 && denominator(r) == 1
    t3 = _gvar(ld)
    @test LK.PL_unify_mpz(ld, t3, BigInt(2)^70)
    @test LK.PL_get_mpq(ld, t3) == Rational{BigInt}(BigInt(2)^70, 1)
    # not a rational: a float, an atom
    t4 = LK.PL_new_term_ref(ld)
    LK.PL_put_float(ld, t4, 1.5)
    @test LK.PL_get_mpq(ld, t4) === nothing
    t5 = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t5, lk_sym(_G, :a))
    @test LK.PL_get_mpq(ld, t5) === nothing
end

@testset "pl-gmp.c: mpz_wsize (the limbs of an mpz in words, GMP build: 64-bit limbs)" begin
    # pl-gmp.c:432-445 (O_GMP): wsz = (8*abs(_mp_size) + 7) / 8 = the limb count; 0 has no limbs
    @test LK.mpz_wsize(BigInt(0))[1] == 0
    @test LK.mpz_wsize(BigInt(1))[1] == 1
    @test LK.mpz_wsize(BigInt(-1))[1] == 1
    @test LK.mpz_wsize(BigInt(2)^64 - 1)[1] == 1
    @test LK.mpz_wsize(BigInt(2)^64)[1] == 2
    @test LK.mpz_wsize(-(BigInt(2)^64))[1] == 2
    @test LK.mpz_wsize(BigInt(10)^20)[1] == 2                       # 10^20 < 2^67: two limbs (the external record's cells: 2 + 1 + 2)
    @test LK.mpz_wsize(BigInt(2)^128 - 1)[1] == 2
    @test LK.mpz_wsize(BigInt(2)^128)[1] == 3
end
