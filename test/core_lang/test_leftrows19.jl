# ORIGINAL: white-box rows of the pl-gc.c function LEFTROWS19 ported (nextStackSizeAbove) — no swipl-devel counterpart: swipl cannot be
# asked for a C call (the function is static), so the rows call the Julia function directly.
# test/core_lang/test_leftrows19.jl — the expected values are computed from src/pl-gc.c:5749-5790 at the pin 18168e62 by hand (a
# comment per row names the arithmetic: `(size_t)2 << MSB(n)`, then the floor SMALLSTACK = 32 * 1024), never from this kernel's output.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# Mutation-tested by tools/mutants/LEFTROWS19.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the function is on integers and builds no term; the include keeps the three-type rule uniform: src/pl-gc.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _L19 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "nextStackSizeAbove (pl-gc.c:5749): 2 << MSB(n), at least SMALLSTACK" begin
    @test LK.SMALLSTACK == 32 * 1024                # pl-incl.h, in bytes
    # the kernel's argument counts stack POSITIONS of 8 bytes (DIVERGES in src/pl-gc.jl), so the floor is SMALLSTACK ÷ 8 = 4096

    # below the floor: the power of two above n is smaller than 4096 positions, the floor wins
    @test LK.nextStackSizeAbove(1) == 4096          # 2 << 0 = 2
    @test LK.nextStackSizeAbove(1000) == 4096       # MSB(1000) = 9: 2 << 9 = 1024
    @test LK.nextStackSizeAbove(2047) == 4096       # MSB = 10: 2 << 10 = 2048
    @test LK.nextStackSizeAbove(4095) == 4096       # MSB = 11: 2 << 11 = 4096, equal to the floor
    @test LK.nextStackSizeAbove(4096) == 8192       # MSB = 12: above the floor
    @test LK.nextStackSizeAbove(16383) == 16384     # MSB = 13: 2 << 13
    @test LK.nextStackSizeAbove(16384) == 32768     # MSB = 14: 2 << 14

    # at and above the floor: the power of two strictly above n (n = 2^k gives 2^(k+1), n = 2^k - 1 gives 2^k)
    @test LK.nextStackSizeAbove(32767) == 32768     # MSB = 14: 2 << 14 = 32768
    @test LK.nextStackSizeAbove(32768) == 65536     # MSB = 15: 2 << 15
    @test LK.nextStackSizeAbove(65535) == 65536     # MSB = 15
    @test LK.nextStackSizeAbove(65536) == 131072    # MSB = 16
    @test LK.nextStackSizeAbove(100_000) == 131072  # MSB = 16
    @test LK.nextStackSizeAbove(1 << 20) == 1 << 21 # MSB = 20
    @test LK.nextStackSizeAbove((1 << 40) - 1) == 1 << 40
    @test LK.nextStackSizeAbove(1 << 40) == 1 << 41
end

@testset "nextStackSizeAbove: the setup sizes (pl-setup.c:1599-1605 `iglobal`, `itrail`)" begin
    # setup:1599 `iglobal = nextStackSizeAbove(minglobal-1)` with `minglobal = 8*SIZEOF_WORD K` = 64 KB: 65535 -> 65536
    @test LK.nextStackSizeAbove(8 * 8 * 1024 - 1) == 64 * 1024
    # setup:1601 `itrail = nextStackSizeAbove(mintrail-1)` with `mintrail = 4*SIZEOF_WORD K` = 32 KB: 32767 -> 32768
    @test LK.nextStackSizeAbove(4 * 8 * 1024 - 1) == 32 * 1024
end

@testset "nextStackSizeAbove: the result is a power of two above n, at least the floor, for every n in a range" begin
    for n in (
        1,
        2,
        3,
        7,
        8,
        9,
        255,
        256,
        4095,
        4096,
        32767,
        32768,
        50_000,
        65535,
        65536,
        65537,
        1_000_000
    )
        r = LK.nextStackSizeAbove(n)
        @test r > n                                 # 2 << MSB(n) is above n
        @test r >= LK.SMALLSTACK ÷ 8
        @test count_ones(r) == 1                    # a power of two
    end
end
