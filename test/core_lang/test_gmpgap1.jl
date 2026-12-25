# ORIGINAL: GMPGAP1's rows — pl-gmp.c `skipMPZOnCharp`, `skipMPQOnCharp` of swipl-devel 18168e629eab
# (src/pl-gmp.jl). The byte rows are swipl 10.1.20's own: evidence/GMPGAP1/probe_gmp_bytes.pl and .out (`fast_term_serialized(f(N), S)`, the bytes
# after the record's opcode 18 = PL_REC_MPZ / 19 = PL_REC_MPQ are the number's machine independent form). NOT RUN when written (edit-only lane, nothing compiled).
# test/core_lang/test_gmpgap1.jl — on every term type:
#   (get_mpz_from_code / get_mpq_from_code: the literal-index form was dropped in S15, the cells form of GMP1 holds the name)
#   * skipMPZOnCharp / skipMPQOnCharp: swipl's byte forms (a number inside a larger vector: bytes before and after it stay out), a zero count,
#     a negative count, agreement with what addMPZToBuffer / addMPQToBuffer write and loadMPZFromCharp / loadMPQFromCharp read.
# Mutation-tested by tools/mutants/GMPGAP1.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _G = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# swipl 10.1.20: the bytes after the opcode of f(N)'s record (probe_gmp_bytes.out)
const _GG_MPZ_ROWS = (
    (BigInt(2)^64 + 1, UInt8[0, 0, 0, 9, 1, 0, 0, 0, 0, 0, 0, 0, 1]),
    (-(BigInt(2)^64), UInt8[255, 255, 255, 247, 1, 0, 0, 0, 0, 0, 0, 0, 0]),
    (BigInt(2)^62, UInt8[0, 0, 0, 8, 64, 0, 0, 0, 0, 0, 0, 0]),
    (-(BigInt(2)^62) - 5, UInt8[255, 255, 255, 248, 64, 0, 0, 0, 0, 0, 0, 5]),
    (BigInt(typemax(Int64)), UInt8[0, 0, 0, 8, 127, 255, 255, 255, 255, 255, 255, 255])
)
const _GG_MPQ_ROWS = (
    (Rational{BigInt}(1, 3), UInt8[0, 0, 0, 1, 0, 0, 0, 1, 1, 3]),
    (Rational{BigInt}(-2, 3), UInt8[255, 255, 255, 255, 0, 0, 0, 1, 2, 3]),
    (
        Rational{BigInt}(BigInt(10)^29, 7),
        UInt8[
            0, 0, 0, 13, 0, 0, 0, 1, 1, 67, 30, 15, 174, 109, 114, 23, 202, 160, 0, 0, 0, 7
        ]
    )
)

"`pre` filler bytes, then `body`, then `post` filler: a number inside a larger vector."
_gg_embed(body::Vector{UInt8}, pre::Int, post::Int) =
    vcat(fill(UInt8(0xaa), pre), body, fill(UInt8(0xbb), post))

@testset "pl-gmp.c: skipMPZOnCharp over swipl's byte form" begin
    for (v, bytes) in _GG_MPZ_ROWS
        @test LK.skipMPZOnCharp(bytes, 1) == length(bytes) + 1              # alone: the position past the last byte
        data = _gg_embed(bytes, 3, 5)
        @test LK.skipMPZOnCharp(data, 4) == 4 + length(bytes)                # inside a larger vector: bytes after it stay out
        # the same bytes as addMPZToBuffer writes them, read back by loadMPZFromCharp to the position skipMPZOnCharp answers
        buf = UInt8[]
        LK.addMPZToBuffer(buf, v)
        @test buf == bytes
        @test LK.loadMPZFromCharp(buf, 1) == (v, LK.skipMPZOnCharp(buf, 1))
    end
    @test LK.skipMPZOnCharp(UInt8[0, 0, 0, 0], 1) == 5                       # a zero count: the four count bytes only
    @test LK.skipMPZOnCharp(UInt8[0, 0, 0, 1, 7, 99], 1) == 6                # one magnitude byte
    @test LK.skipMPZOnCharp(UInt8[255, 255, 255, 255, 7, 99], 1) == 6        # count -1: the sign does not change the length
end

@testset "pl-gmp.c: skipMPQOnCharp over swipl's byte form" begin
    for (q, bytes) in _GG_MPQ_ROWS
        @test LK.skipMPQOnCharp(bytes, 1) == length(bytes) + 1
        data = _gg_embed(bytes, 2, 6)
        @test LK.skipMPQOnCharp(data, 3) == 3 + length(bytes)
        buf = UInt8[]
        LK.addMPQToBuffer(buf, q)
        @test buf == bytes
        @test LK.loadMPQFromCharp(buf, 1) == (q, LK.skipMPQOnCharp(buf, 1))
    end
    # both counts, then both magnitudes: counts 2 and 3 (the denominator's sign bit set does not matter) step over 8 + 2 + 3 bytes
    data = vcat(UInt8[0, 0, 0, 2, 255, 255, 255, 253], fill(UInt8(1), 5), UInt8[0xcc])
    @test LK.skipMPQOnCharp(data, 1) == 14
    # two numbers one after the other: the second starts where the first's skip ends
    two = vcat(_GG_MPQ_ROWS[1][2], _GG_MPZ_ROWS[1][2])
    @test LK.skipMPQOnCharp(two, 1) == length(_GG_MPQ_ROWS[1][2]) + 1
    @test LK.skipMPZOnCharp(two, LK.skipMPQOnCharp(two, 1)) == length(two) + 1
end
