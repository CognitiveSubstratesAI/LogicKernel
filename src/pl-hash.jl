# UPSTREAM: swipl-devel src/pl-hash.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-hash.h @ b610936f1d70
# CLASS: code
# COPYRIGHT: Author:	Austin Appleby
# COPYRIGHT: License:	Public domain
#
# MurmurHash2 as SWI-Prolog uses it. `join_multi_arg_keys` (src/pl-index.jl) combines the keys of a
# multi-argument index with it, so the combined key is the one SWI computes from the same words.
#
# Upstream has two bodies: a byte-wise one for big-endian machines and an alignment-juggling one for
# little-endian machines. Its own comment: the first "produces the same hash as
# MurmurHashAligned2() on little endian machines". This is the byte-wise body, reading the data in
# little-endian byte order — the hash SWI computes on the machines it runs on.

# PORT: pl-hash.h MURMUR_SEED
"The seed SWI-Prolog passes to `MurmurHashAligned2` (pl-hash.h)."
const MURMUR_SEED = 0x1a3be34a

"Byte `j` (0-based) of the little-endian bytes of `key`'s words."
_le_byte(key::NTuple{N, UInt64}, j::Int) where {N} =
    UInt32((key[(j >> 3) + 1] >> (8 * (j & 7))) & 0xff)
"Byte `j` (0-based) of a byte buffer."
_le_byte(key::AbstractVector{UInt8}, j::Int) = UInt32(key[j + 1])

# PORT: pl-hash.c MurmurHashAligned2
# DIVERGES: hashes the first `len` bytes of a tuple of words or of a byte buffer (the data the
# kernel hashes) rather than a `void*`, so no pointer or alignment is involved.
"""
    MurmurHashAligned2(key, len, seed) -> UInt32

MurmurHash2 of the first `len` bytes of `key` — a tuple of words (little-endian) or a byte
buffer — as pl-hash.c computes it.
"""
function MurmurHashAligned2(key, len::Int, seed::UInt32)::UInt32
    m = 0x5bd1e995
    r = 24
    h = seed ⊻ (len % UInt32)
    j = 0
    while len >= 4
        k = _le_byte(key, j)
        k |= _le_byte(key, j + 1) << 8
        k |= _le_byte(key, j + 2) << 16
        k |= _le_byte(key, j + 3) << 24
        k *= m                                  # MIX(h,k,m)
        k ⊻= k >> r
        k *= m
        h *= m
        h ⊻= k
        j += 4
        len -= 4
    end
    if len == 3                                 # the switch falls through, as upstream's does
        h ⊻= _le_byte(key, j + 2) << 16
    end
    if len >= 2
        h ⊻= _le_byte(key, j + 1) << 8
    end
    if len >= 1
        h ⊻= _le_byte(key, j)
        h *= m
    end
    h ⊻= h >> 13
    h *= m
    h ⊻= h >> 15
    return h
end

# PORT: pl-hash.c swap_bytes
# DIVERGES: upstream compiles it under `WORDS_BIGENDIAN` only, for `MurmurHashWord`, and reads the bytes of `v` through a union in the
# host's memory order (`u.c[0]` is the most significant byte on a big-endian host, the least significant on a little-endian one), so
# on a big-endian host it reverses the bytes and on a little-endian one it returns `v` unaltered. It is written the same way here: the
# bytes are those `reinterpret` gives (the host's order), and the result is the C `int` (signed 32 bits, as the shifts of `unsigned char`
# promoted to `int` make it).
"""
    swap_bytes(v) -> Int32

The 32-bit word whose byte 0 is the first byte of `v` in memory, byte 1 the second, … (pl-hash.c): `v` reversed on a big-endian host,
`v` itself on a little-endian one.
"""
function swap_bytes(v::UInt32)::Int32
    c = reinterpret(NTuple{4, UInt8}, v)        # union { unsigned int i; const unsigned char c[4]; } u; u.i = v
    r = UInt32(c[1]) | UInt32(c[2]) << 8 | UInt32(c[3]) << 16 | UInt32(c[4]) << 24
    return reinterpret(Int32, r)
end

# PORT: pl-hash.c MurmurHashWord
# (the little-endian body: `k = v & 0xffffffff` first, then `(unsigned int)(v>>32)`; the big-endian body swaps the bytes of each half and
# computes the same hash. No caller upstream or here: swipl's only use is its own `DEBUG(CHK_SECURE, assert(MurmurHashAligned2(&v, sizeof(v),
# seed) == h))`, which the test file makes a row.)
# DIVERGES: the CHK_SECURE assertion is not compiled in (the test row compares the two functions).
"""
    MurmurHashWord(v::UInt64, seed::UInt32) -> UInt32

MurmurHash2 of the 8 bytes of the word `v` from `seed` (pl-hash.c): `MurmurHashAligned2` specialised for one word, two MIX steps
(low half, high half) then the final mixing.
"""
function MurmurHashWord(v::UInt64, seed::UInt32)::UInt32          # `word v`: `word` (UInt64) is defined in pl-incl.jl, loaded later
    m = 0x5bd1e995
    r = 24
    h = seed ⊻ UInt32(8)                                        # seed ^ sizeof(v)
    k = v % UInt32                                              # k = v & 0xffffffff
    k *= m                                                      # MIX(h,k,m)
    k ⊻= k >> r
    k *= m
    h *= m
    h ⊻= k
    k = (v >> 32) % UInt32                                      # k = (unsigned int)(v>>32) & 0xffffffff
    k *= m                                                      # MIX(h,k,m)
    k ⊻= k >> r
    k *= m
    h *= m
    h ⊻= k
    h ⊻= h >> 13
    h *= m
    h ⊻= h >> 15
    return h
end

# PORT: pl-hash.c MurmurHashWide
# SYNC: 10.1.21
# DIVERGES: `s` is the byte form of the text, 4 bytes a code point, least significant first, so it is `MurmurHashAligned2` on every host
# (upstream: with a 4-byte `wchar_t` on a little-endian machine; it converts elsewhere). `len` is in bytes.
"Hash wide text of `len` bytes as little-endian 32-bit code points (pl-hash.c)."
MurmurHashWide(s, len::Int, seed::UInt32)::UInt32 = MurmurHashAligned2(s, len, seed)
