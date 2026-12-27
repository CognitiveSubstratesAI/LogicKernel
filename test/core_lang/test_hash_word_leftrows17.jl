# ORIGINAL: white-box rows of `MurmurHashWord` (src/pl-hash.jl, pl-hash.c at the pin 18168e62) — no swipl-devel counterpart in this file.
# swipl's tests cannot reach the function: nothing in swipl-devel calls it (its only use is the CHK_SECURE assertion
# `MurmurHashAligned2(&v, sizeof(v), seed) == h` in its own body). EXPECTED VALUES: computed on 2026-12-09 by an independent Python
# transcription of pl-hash.c's MurmurHash2 (MIX(h,k,m) = k*=m; k^=k>>24; k*=m; h*=m; h^=k over the 8 bytes of v, little-endian,
# from seed ^ 8, then h^=h>>13; h*=m; h^=h>>15; scratchpad mh.py), never from this kernel's output. The second kind of row is upstream's
# own assertion: the result equals `MurmurHashAligned2` of the same 8 bytes.
# test/core_lang/test_hash_word_leftrows17.jl
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# Mutation-tested by tools/mutants/LEFTROWS17.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — term-independent: only src/pl-hash.jl (a hash of a word); every type in CI and at milestones

@testset "MurmurHashWord: known answers (independent transcription of pl-hash.c)" begin
    rows = [
        (UInt64(0), UInt32(0), 0x93b132bc),
        (UInt64(0), LK.MURMUR_SEED, 0x2cf4f119),
        (UInt64(1), LK.MURMUR_SEED, 0xc26b170e),
        (0x0123456789abcdef, LK.MURMUR_SEED, 0x393ad97b),
        (0xffffffffffffffff, UInt32(0), 0x4bfdbb30),
        (0x0000000100000000, LK.MURMUR_SEED, 0xb7e75bfe),
        (0x00000000ffffffff, LK.MURMUR_SEED, 0xfff2b98f),
        (0x8000000000000000, UInt32(7), 0x4a44c5a2),
        (UInt64(42), 0xffffffff, 0x64200e36)
    ]
    for (v, seed, want) in rows
        got = LK.MurmurHashWord(v, seed)
        @test got isa UInt32
        @test got == want
    end
end

@testset "MurmurHashWord: the low half is mixed first and the halves cannot be swapped" begin
    s = LK.MURMUR_SEED
    @test LK.MurmurHashWord(UInt64(1), s) != LK.MurmurHashWord(UInt64(1) << 32, s)
    @test LK.MurmurHashWord(0x00000001_00000002, s) !=
        LK.MurmurHashWord(0x00000002_00000001, s)
    @test LK.MurmurHashWord(0x0123456789abcdef, s) !=
        LK.MurmurHashWord(0xefcdab8967452301, s)
end

@testset "MurmurHashWord: the seed is an input (and its xor with sizeof(v) = 8 the start)" begin
    v = 0x0123456789abcdef
    @test LK.MurmurHashWord(v, UInt32(0)) != LK.MurmurHashWord(v, UInt32(1))
    @test LK.MurmurHashWord(v, UInt32(0)) != LK.MurmurHashWord(v, UInt32(8))
    @test LK.MurmurHashWord(v, UInt32(8)) != LK.MurmurHashWord(v, UInt32(0))
end

@testset "MurmurHashWord == MurmurHashAligned2 of the same 8 bytes (pl-hash.c's CHK_SECURE assertion)" begin
    seeds = (UInt32(0), LK.MURMUR_SEED, UInt32(1), 0xffffffff, 0x80000000)
    vs = UInt64[0, 1, 2, 0xff, 0x100, 0xffff, 0x10000, 0xffffffff, 0x100000000,
        0xdeadbeefcafef00d,
        0x8000000000000000, 0xffffffffffffffff, 0x0123456789abcdef]
    x = UInt64(0x9e3779b97f4a7c15)
    for _ in 1:200                                  # a fixed xorshift sequence
        x ⊻= x << 13
        x ⊻= x >> 7
        x ⊻= x << 17
        push!(vs, x)
    end
    n = 0
    for v in vs, s in seeds
        @test LK.MurmurHashWord(v, s) == LK.MurmurHashAligned2((v,), 8, s)
        n += 1
    end
    @test n == length(vs) * length(seeds) > 1000    # the loop ran
end
