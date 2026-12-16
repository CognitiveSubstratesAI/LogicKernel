# UPSTREAM: swipl-devel src/pl-hash.c @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-hash.h @ 18168e629eab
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

# PORT: pl-hash.c MurmurHashWide
# DIVERGES: takes the code points themselves (an `AbstractVector` of integer scalar values) instead of a `wchar_t` buffer and
# its byte length `len`; upstream's `len` is `4*length(cps)` (the `n*4` of its portable branch, which is also what
# `MurmurHashAligned2()` computes on a little-endian machine with a 4-byte `wchar_t`, the branch ported here). The surrogate-pair
# joining of upstream's `SIZEOF_WCHAR_T == 2` build has no case: Julia's text is code points. Callers upstream (swipl-devel
# af9e2e7e): `pl-atom.c` (the hash of a wide atom's text) and `pl-termhash.c` (wide text of term_hash/2 and variant_sha1/2);
# the kernel's two callers hash the text as `MurmurHashAligned2` of a byte buffer today and do not call this function yet.
"""
    MurmurHashWide(cps, seed) -> UInt32

MurmurHash2 of the code points `cps` taken as little-endian 32-bit blocks, so the hash does not depend on the byte order or
on the size of `wchar_t` (pl-hash.c, swipl-devel af9e2e7e).
"""
function MurmurHashWide(cps::AbstractVector{<:Integer}, seed::UInt32)::UInt32
    m = 0x5bd1e995
    r = 24
    h = seed ⊻ ((length(cps) * 4) % UInt32)             # h = seed ^ (unsigned int)(n*4)
    for c in cps
        k = c % UInt32                                  # unsigned int k = (unsigned int)*s++
        k *= m                                          # MIX(h,k,m)
        k ⊻= k >> r
        k *= m
        h *= m
        h ⊻= k
    end
    h ⊻= h >> 13
    h *= m
    h ⊻= h >> 15
    return h
end
