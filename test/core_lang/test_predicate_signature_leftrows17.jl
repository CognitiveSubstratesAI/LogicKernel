# ORIGINAL: white-box rows of `predicate_signature` (src/pl-ext.jl, pl-ext.c at the pin 18168e62) — no swipl-devel counterpart in this file.
# swipl-devel has no test that reaches it: the value is XORed into `GD->foreign.signature` while the saved-state signature is built.
# EXPECTED VALUES: computed on 2026-12-09 by an independent Python transcription of the C (`snprintf("%s/%zd/0x%" PRIx64)` into a 256-byte
# buffer, i.e. cut at 255 bytes, then MurmurHash2 of those bytes from SIGNATURE_SEED 0x1a3be34a; scratchpad ps.py, mh.py), never from this
# kernel's output. The cut rows pin the `char str[256]` limit.
# test/core_lang/test_predicate_signature_leftrows17.jl
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# Mutation-tested by tools/mutants/LEFTROWS17.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — term-independent: only src/pl-ext.jl (a hash of a text); every type in CI and at milestones

@testset "predicate_signature: known answers" begin
    rows = [
        ("append", 3, UInt64(0), 0xbca31a10),
        ("append", 3, UInt64(0x48000040), 0x6e3bdf35),
        ("\$btree_find_node", 5, UInt64(0x6040040), 0xc57463f6),
        ("is_list", 1, 0xffffffffffffffff, 0x71e4030d),
        ("a", 0, 0x8000000000000000, 0x719b877f),
        ("é", 2, UInt64(0x40), 0xaaba8a14)             # the UTF-8 bytes of the name (2 for the letter)
    ]
    for (name, arity, flags, want) in rows
        got = LK.predicate_signature(name, arity, flags)
        @test got isa UInt32
        @test got == want
    end
end

@testset "predicate_signature: each of the three fields is hashed" begin
    base = LK.predicate_signature("append", 3, UInt64(0x40))
    @test base != LK.predicate_signature("appendx", 3, UInt64(0x40))
    @test base != LK.predicate_signature("append", 4, UInt64(0x40))
    @test base != LK.predicate_signature("append", 3, UInt64(0x41))
    @test base != LK.predicate_signature("append", 30, UInt64(0x40))     # "3/0x40" against "30/0x40"
    @test LK.predicate_signature("append", 3, UInt64(0x40)) == base      # a pure function
end

@testset "predicate_signature: the text is cut at 255 bytes (char str[256])" begin
    # name of 253 bytes + "/" + the arity digit = 255 bytes: the arity is the last byte kept
    n253 = "x"^253
    @test LK.predicate_signature(n253, 1, UInt64(0)) == 0xd1b1f0bf
    @test LK.predicate_signature(n253, 2, UInt64(0)) == 0x0ddde30c
    # name of 254 bytes + "/": 255 bytes kept, the arity is cut off
    n254 = "x"^254
    @test LK.predicate_signature(n254, 1, UInt64(0)) == 0x7baabf66
    @test LK.predicate_signature(n254, 2, UInt64(0)) == 0x7baabf66
    # a name of 255 bytes or more: only its first 255 bytes count
    @test LK.predicate_signature("x"^255, 1, UInt64(0)) == 0xbf62456c
    @test LK.predicate_signature("x"^300, 7, UInt64(0x20)) == 0xbf62456c
    @test LK.predicate_signature("x"^300, 7, UInt64(0x1f)) == 0xbf62456c
end

@testset "predicate_signature: the flags in lower-case hex without padding, the seed 0x1a3be34a" begin
    @test LK.SIGNATURE_SEED === 0x1a3be34a
    @test LK.SIGNATURE_SEED == LK.MURMUR_SEED
    # the same text through the byte hash: "a/0/0x8000000000000000"
    txt = Vector{UInt8}(codeunits("a/0/0x8000000000000000"))
    @test LK.MurmurHashAligned2(txt, length(txt), LK.SIGNATURE_SEED) ==
        LK.predicate_signature("a", 0, 0x8000000000000000)
    txt = Vector{UInt8}(codeunits("is_list/1/0xffffffffffffffff"))
    @test LK.MurmurHashAligned2(txt, length(txt), LK.SIGNATURE_SEED) ==
        LK.predicate_signature("is_list", 1, 0xffffffffffffffff)
    # an upper-case hex or a padded one would give another text, hence another hash
    txt = Vector{UInt8}(codeunits("is_list/1/0xFFFFFFFFFFFFFFFF"))
    @test LK.MurmurHashAligned2(txt, length(txt), LK.SIGNATURE_SEED) !=
        LK.predicate_signature("is_list", 1, 0xffffffffffffffff)
end
