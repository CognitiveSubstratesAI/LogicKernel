# ORIGINAL: ARITH2 — the pl-gmp.c rows mpz_wsize, load_mpz_size, mp_on_stack, strnlen, __GSHandlerCheck (white-box); swipl's C interface is not queryable from Prolog, so the expected values are the C text's own (read at the pin 18168e62) and plain arithmetic, except the flag's start value (swipl 10.1.20: `current_prolog_flag(atom_normalize_hook, X)` gives `false`).
# test/core_lang/test_arith2_gmp_atom.jl — on every term type (the database and the local data are built over it):
#   * `mpz_wsize`: the words and bytes of the limbs of a `BigInt` (8-byte limbs, 8-byte words), signs ignored;
#   * `load_mpz_size`: the signed big-endian 32-bit size and the index after it, at any offset;
#   * `mp_on_stack`: the unit before a unit inside the buffer, `nothing` outside it;
#   * `strnlen`, `__GSHandlerCheck` (MSVC-only upstream) as the C text;
using Test, LogicKernel

# TERM TYPES PER CHUNK: ALL — the flag write side rides the term layer: src/pl-gmp.jl, src/os/pl-prologflag.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _A2G = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const LK = LogicKernel

@testset "ARITH2 pl-gmp.c and pl-atom.c rows ($(LK_TERM_IMPL))" begin
    @testset "mpz_wsize" begin
        # limbs are 8 bytes, a word is 8 bytes: (words, bytes); GMP's `_mp_size` sign is dropped
        @test LK.mpz_wsize(BigInt(0)) == (0, 0)
        @test LK.mpz_wsize(BigInt(1)) == (1, 8)
        @test LK.mpz_wsize(BigInt(-1)) == (1, 8)
        @test LK.mpz_wsize(BigInt(2)^64 - 1) == (1, 8)
        @test LK.mpz_wsize(BigInt(2)^64) == (2, 16)
        @test LK.mpz_wsize(-(BigInt(2)^64)) == (2, 16)
        @test LK.mpz_wsize(BigInt(10)^40) == (3, 24)             # 133 bits
        @test LK.mpz_wsize(BigInt(2)^128) == (3, 24)
    end

    @testset "load_mpz_size" begin
        @test LK.load_mpz_size(UInt8[0, 0, 0, 5], 1) == (5, 5)
        @test LK.load_mpz_size(UInt8[0xff, 0xff, 0xff, 0xfb], 1) == (-5, 5)
        @test LK.load_mpz_size(UInt8[0x80, 0, 0, 0], 1) == (-2147483648, 5)
        @test LK.load_mpz_size(UInt8[0x7f, 0xff, 0xff, 0xff], 1) == (2147483647, 5)
        @test LK.load_mpz_size(UInt8[0x01, 0x02, 0x03, 0x04], 1) == (16909060, 5)
        # at an offset: the bytes before and after are not read into the size
        @test LK.load_mpz_size(UInt8[9, 9, 0, 0, 1, 0, 7], 3) == (256, 7)
    end

    @testset "mp_on_stack" begin
        @test LK.mp_on_stack(1024, 1) === nothing                # the buffer's own start: `ptr > alloc_buf` fails
        @test LK.mp_on_stack(1024, 0) === nothing
        @test LK.mp_on_stack(1024, 2) == 1
        @test LK.mp_on_stack(1024, 1024) == 1023
        @test LK.mp_on_stack(1024, 1025) === nothing             # the end: `ptr < &alloc_buf[N]` fails
        @test LK.mp_on_stack(1024, 5000) === nothing
    end

    @testset "strnlen, __GSHandlerCheck" begin
        @test LK.strnlen(UInt8[0x61, 0x62, 0x63, 0x00, 0x64, 0x65, 0x66], 10) == 3
        @test LK.strnlen(UInt8[0x61, 0x62, 0x63, 0x64, 0x65, 0x66, 0x00], 3) == 3
        @test LK.strnlen(UInt8[0x61, 0x62, 0x63, 0x64, 0x65, 0x66, 0x00], 10) == 6
        @test LK.strnlen(UInt8[0x00], 5) == 0
        @test LK.strnlen(UInt8[0x61, 0x62, 0x00], 0) == 0
        @test LK.strnlen(UInt8[], 5) == 0
        @test LK.strnlen(UInt8[0x61, 0x62, 0x63], 10) == 3       # no NUL at all: the vector's last byte ends it (kills `i < length(s)`)
        @test LK.__GSHandlerCheck() === nothing
    end
end
