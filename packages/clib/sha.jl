# UPSTREAM: swipl-devel packages/clib/sha4pl.c @ 1bf95202fc6b
# CLASS: code
# COPYRIGHT: Copyright (c)  2007-2015, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: Copyright (c) 2002, Dr Brian Gladman, Worcester, UK (sha1/sha1.c, sha1/sha2.c, sha1/hmac.c)
#
# S13CSHA: the foreign half of library(sha): `sha_hash/3`, `sha_new_ctx/2`, `sha_hash_ctx/4`, `hmac_sha/4`
# (sha4pl.c) with the SHA-1 of sha1/sha1.c, the SHA-2 of sha1/sha2.c and the HMAC of sha1/hmac.c, registered by
# `install_sha4pl` when `use_foreign_library(foreign(sha4pl))` runs.
#
# Gladman's licence (all three sha1/ files): free distribution and use in source and binary forms, with or without
# changes, provided the copyright notice, the list of conditions and the disclaimer are kept, the holder's name is
# not used to endorse products; alternatively the GPL. THIS IS AN ALTERED (Julia) VERSION. The software is provided
# 'as is' with no explicit or implied warranties.
#
# NOT USED of sha1/: sha1b.c, sha2b.c (the bit-oriented forms), pwd2key.c, shasum.c, brg_endian.h, brg_types.h
# (the C's byte order and word types); of sha1.c and sha2.c the unrolled variants (`UNROLL_SHA2`, `five_cycle`),
# the `ARRAY` switch and the byte swaps `bsw_32`/`bsw_64`.
#
# DIVERGES (named once here, cited by the functions):
#   (1) the block buffer `wbuf` is kept as bytes and its words are assembled big-endian in the compression
#       function, on every host; the padding of the `end` functions is written byte-wise;
#   (2) the message length is one `UInt64` byte count (the C's `count[2]`: two words that carry);
#   (3) varargs registration on the static-extension route (see files.jl (2), (5)); the atoms `sha1`..`octet` are
#       compared by name where they are used, not cached by the installer;
#   (4) the context string holds this port's layout of the state, not the C struct's memory (its length and bytes
#       differ), and a context whose algorithm and digest size do not agree is rejected as a bad one.

# ------------------------------------------------------------------ sha1/sha1.c

# PORT: sha1.h sha1_ctx as clib_sha1_ctx
# DIVERGES: (1), (2); a mutable struct of vectors.
"The state of a SHA-1 computation: the message length in bytes, the digest and the pending block."
mutable struct clib_sha1_ctx
    count::UInt64
    hash::Vector{UInt32}
    wbuf::Vector{UInt8}
    clib_sha1_ctx() = new(0, zeros(UInt32, 5), zeros(UInt8, 64))
end

# PORT: sha2.c bswap_32 as sha_word32
# DIVERGES: (1) assembles the word from the bytes where the C swaps it in place.
"The big-endian 32-bit word at `b[4i+1:4i+4]`."
function sha_word32(b::Vector{UInt8}, i::Int)::UInt32
    j = 4 * i
    return (UInt32(b[j + 1]) << 24) | (UInt32(b[j + 2]) << 16) | (UInt32(b[j + 3]) << 8) |
           UInt32(b[j + 4])
end

# PORT: sha2.c bswap_64 as sha_word64
# DIVERGES: (1).
"The big-endian 64-bit word at `b[8i+1:8i+8]`."
function sha_word64(b::Vector{UInt8}, i::Int)::UInt64
    return (UInt64(sha_word32(b, 2 * i)) << 32) | UInt64(sha_word32(b, 2 * i + 1))
end

# PORT: sha1.c sha1_compile
# DIVERGES: (1); the 80 `one_cycle` rounds as one loop that rotates the variables.
"Digest the 64-byte block in `ctx.wbuf` (sha1.c)."
function sha1_compile(ctx::clib_sha1_ctx)::Nothing
    w = UInt32[sha_word32(ctx.wbuf, i) for i in 0:15]
    a, b, c, d, e = ctx.hash[1], ctx.hash[2], ctx.hash[3], ctx.hash[4], ctx.hash[5]
    for i in 0:79
        if i >= 16                                              # #define hf(i)
            w[(i & 15) + 1] = bitrotate(
                w[((i + 13) & 15) + 1] ⊻ w[((i + 8) & 15) + 1] ⊻ w[((i + 2) & 15) + 1] ⊻
                w[(i & 15) + 1], 1
            )
        end
        f, k = if i < 20
            (d ⊻ (b & (c ⊻ d))), 0x5a827999                     # ch
        elseif i < 40
            (b ⊻ c ⊻ d), 0x6ed9eba1                             # parity
        elseif i < 60
            ((b & c) | (d & (b ⊻ c))), 0x8f1bbcdc               # maj
        else
            (b ⊻ c ⊻ d), 0xca62c1d6                             # parity
        end
        t = e + bitrotate(a, 5) + f + k + w[(i & 15) + 1]
        a, b, c, d, e = t, a, bitrotate(b, 30), c, d
    end
    ctx.hash[1] += a
    ctx.hash[2] += b
    ctx.hash[3] += c
    ctx.hash[4] += d
    ctx.hash[5] += e
    return nothing
end

# PORT: sha1.c sha1_begin
"Initialize the state (sha1.c)."
function sha1_begin(ctx::clib_sha1_ctx)::Nothing
    ctx.count = 0
    ctx.hash[1] = 0x67452301
    ctx.hash[2] = 0xefcdab89
    ctx.hash[3] = 0x98badcfe
    ctx.hash[4] = 0x10325476
    ctx.hash[5] = 0xc3d2e1f0
    return nothing
end

# PORT: sha1.c sha1_hash
# DIVERGES: (1), (2).
"Add the first `len` bytes of `data` to the message (sha1.c)."
function sha1_hash(data::Vector{UInt8}, len::Int, ctx::clib_sha1_ctx)::Nothing
    pos = Int(ctx.count & 63)
    space = 64 - pos
    sp = 1
    ctx.count += len % UInt64
    while len >= space                                          # transfer whole blocks
        copyto!(ctx.wbuf, pos + 1, data, sp, space)
        sp += space
        len -= space
        space = 64
        pos = 0
        sha1_compile(ctx)
    end
    copyto!(ctx.wbuf, pos + 1, data, sp, len)
    return nothing
end

# PORT: sha1.c sha1_end
# DIVERGES: (1); returns the digest where the C fills `hval`.
"Pad the message and return its 20-byte digest (sha1.c)."
function sha1_end(ctx::clib_sha1_ctx)::Vector{UInt8}
    i = Int(ctx.count & 63)
    ctx.wbuf[i + 1] = 0x80
    if i > 64 - 9                                               # no room for the length
        ctx.wbuf[(i + 2):64] .= 0x00
        sha1_compile(ctx)
        ctx.wbuf[1:56] .= 0x00
    else
        ctx.wbuf[(i + 2):56] .= 0x00
    end
    bits = ctx.count << 3
    for j in 0:7
        ctx.wbuf[57 + j] = (bits >> (8 * (7 - j))) % UInt8
    end
    sha1_compile(ctx)
    return UInt8[(ctx.hash[(j >> 2) + 1] >> (8 * (~j & 3))) % UInt8 for j in 0:19]
end

# PORT: sha1.c sha1
"The SHA-1 digest of the first `len` bytes of `data` (sha1.c)."
function sha1(data::Vector{UInt8}, len::Int)::Vector{UInt8}
    cx = clib_sha1_ctx()
    sha1_begin(cx)
    sha1_hash(data, len, cx)
    return sha1_end(cx)
end

# ------------------------------------------------------------------ sha1/sha2.c

# PORT: sha2.h sha256_ctx
# DIVERGES: (1), (2). Also the `sha224_ctx` of the C (`#define sha224_ctx sha256_ctx`).
"The state of a SHA-224 or SHA-256 computation."
mutable struct sha256_ctx
    count::UInt64
    hash::Vector{UInt32}
    wbuf::Vector{UInt8}
    sha256_ctx() = new(0, zeros(UInt32, 8), zeros(UInt8, 64))
end

# PORT: sha2.h sha512_ctx
# DIVERGES: (1), (2). Also the `sha384_ctx` of the C.
"The state of a SHA-384 or SHA-512 computation."
mutable struct sha512_ctx
    count::UInt64
    hash::Vector{UInt64}
    wbuf::Vector{UInt8}
    sha512_ctx() = new(0, zeros(UInt64, 8), zeros(UInt8, 128))
end

# PORT: sha2.c k256 as sha_k256
"sha2.c's table `k256`."
const sha_k256 = (
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1,
    0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
    0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
    0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
    0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
    0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
    0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
    0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
    0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
)

# PORT: sha2.c k512 as sha_k512
"sha2.c's table `k512`."
const sha_k512 = (
    0x428a2f98d728ae22, 0x7137449123ef65cd, 0xb5c0fbcfec4d3b2f, 0xe9b5dba58189dbbc,
    0x3956c25bf348b538, 0x59f111f1b605d019, 0x923f82a4af194f9b, 0xab1c5ed5da6d8118,
    0xd807aa98a3030242, 0x12835b0145706fbe, 0x243185be4ee4b28c, 0x550c7dc3d5ffb4e2,
    0x72be5d74f27b896f, 0x80deb1fe3b1696b1, 0x9bdc06a725c71235, 0xc19bf174cf692694,
    0xe49b69c19ef14ad2, 0xefbe4786384f25e3, 0x0fc19dc68b8cd5b5, 0x240ca1cc77ac9c65,
    0x2de92c6f592b0275, 0x4a7484aa6ea6e483, 0x5cb0a9dcbd41fbd4, 0x76f988da831153b5,
    0x983e5152ee66dfab, 0xa831c66d2db43210, 0xb00327c898fb213f, 0xbf597fc7beef0ee4,
    0xc6e00bf33da88fc2, 0xd5a79147930aa725, 0x06ca6351e003826f, 0x142929670a0e6e70,
    0x27b70a8546d22ffc, 0x2e1b21385c26c926, 0x4d2c6dfc5ac42aed, 0x53380d139d95b3df,
    0x650a73548baf63de, 0x766a0abb3c77b2a8, 0x81c2c92e47edaee6, 0x92722c851482353b,
    0xa2bfe8a14cf10364, 0xa81a664bbc423001, 0xc24b8b70d0f89791, 0xc76c51a30654be30,
    0xd192e819d6ef5218, 0xd69906245565a910, 0xf40e35855771202a, 0x106aa07032bbd1b8,
    0x19a4c116b8d2d0c8, 0x1e376c085141ab53, 0x2748774cdf8eeb99, 0x34b0bcb5e19b48a8,
    0x391c0cb3c5c95a63, 0x4ed8aa4ae3418acb, 0x5b9cca4f7763e373, 0x682e6ff3d6b2b8a3,
    0x748f82ee5defb2fc, 0x78a5636f43172f60, 0x84c87814a1f0ab72, 0x8cc702081a6439ec,
    0x90befffa23631e28, 0xa4506cebde82bde9, 0xbef9a3f7b2c67915, 0xc67178f2e372532b,
    0xca273eceea26619c, 0xd186b8c721c0c207, 0xeada7dd6cde0eb1e, 0xf57d4f7fee6ed178,
    0x06f067aa72176fba, 0x0a637dc5a2c898a6, 0x113f9804bef90dae, 0x1b710b35131c471b,
    0x28db77f523047d84, 0x32caab7b40c72493, 0x3c9ebe0a15c9bebc, 0x431d67c49c100d4c,
    0x4cc5d4becb3e42b6, 0x597f299cfc657e2a, 0x5fcb6fab3ad6faec, 0x6c44198c4a475817
)

# PORT: sha2.c i224 as sha_i224
"sha2.c's table `i224`."
const sha_i224 = (
    0xc1059ed8, 0x367cd507, 0x3070dd17, 0xf70e5939,
    0xffc00b31, 0x68581511, 0x64f98fa7, 0xbefa4fa4
)

# PORT: sha2.c i256 as sha_i256
"sha2.c's table `i256`."
const sha_i256 = (
    0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
    0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19
)

# PORT: sha2.c i384 as sha_i384
"sha2.c's table `i384`."
const sha_i384 = (
    0xcbbb9d5dc1059ed8, 0x629a292a367cd507, 0x9159015a3070dd17, 0x152fecd8f70e5939,
    0x67332667ffc00b31, 0x8eb44a8768581511, 0xdb0c2e0d64f98fa7, 0x47b5481dbefa4fa4
)

# PORT: sha2.c i512 as sha_i512
"sha2.c's table `i512`."
const sha_i512 = (
    0x6a09e667f3bcc908, 0xbb67ae8584caa73b, 0x3c6ef372fe94f82b, 0xa54ff53a5f1d36f1,
    0x510e527fade682d1, 0x9b05688c2b3e6c1f, 0x1f83d9abfb41bd6b, 0x5be0cd19137e2179
)


# PORT: sha2.c sha256_compile
# DIVERGES: (1); the non-unrolled branch, its `v_cycle` lines as a loop.
"Digest the 64-byte block in `ctx.wbuf` (sha2.c)."
function sha256_compile(ctx::sha256_ctx)::Nothing
    p = UInt32[sha_word32(ctx.wbuf, i) for i in 0:15]
    v = copy(ctx.hash)
    for j in 0:16:48, i in 0:15
        n0 = ((0 - i) & 7) + 1                                  # #define vf(n,i)
        n1 = ((1 - i) & 7) + 1
        n2 = ((2 - i) & 7) + 1
        n3 = ((3 - i) & 7) + 1
        n4 = ((4 - i) & 7) + 1
        n5 = ((5 - i) & 7) + 1
        n6 = ((6 - i) & 7) + 1
        n7 = ((7 - i) & 7) + 1
        if j != 0                                               # #define hf(i)
            x = p[((i + 14) & 15) + 1]
            y = p[((i + 1) & 15) + 1]
            p[i + 1] +=
                (bitrotate(x, -17) ⊻ bitrotate(x, -19) ⊻ (x >> 10)) +
                p[((i + 9) & 15) + 1] +
                (bitrotate(y, -7) ⊻ bitrotate(y, -18) ⊻ (y >> 3))
        end
        e = v[n4]
        v[n7] +=
            p[i + 1] + sha_k256[i + j + 1] +
            (bitrotate(e, -6) ⊻ bitrotate(e, -11) ⊻ bitrotate(e, -25)) +
            (v[n6] ⊻ (e & (v[n5] ⊻ v[n6])))
        v[n3] += v[n7]
        a = v[n0]
        v[n7] +=
            (bitrotate(a, -2) ⊻ bitrotate(a, -13) ⊻ bitrotate(a, -22)) +
            ((a & v[n1]) | (v[n2] & (a ⊻ v[n1])))
    end
    ctx.hash .+= v
    return nothing
end

# PORT: sha2.c sha256_hash
# DIVERGES: (1), (2). Also `sha224_hash` (`#define sha224_hash sha256_hash`).
"Add the first `len` bytes of `data` to the message (sha2.c)."
function sha256_hash(data::Vector{UInt8}, len::Int, ctx::sha256_ctx)::Nothing
    pos = Int(ctx.count & 63)
    space = 64 - pos
    sp = 1
    ctx.count += len % UInt64
    while len >= space
        copyto!(ctx.wbuf, pos + 1, data, sp, space)
        sp += space
        len -= space
        space = 64
        pos = 0
        sha256_compile(ctx)
    end
    copyto!(ctx.wbuf, pos + 1, data, sp, len)
    return nothing
end

# PORT: sha2.c sha_end1
# DIVERGES: (1); returns the `hlen` bytes where the C fills `hval`.
"Pad the message and return the first `hlen` bytes of its digest (sha2.c)."
function sha_end1(ctx::sha256_ctx, hlen::Int)::Vector{UInt8}
    i = Int(ctx.count & 63)
    ctx.wbuf[i + 1] = 0x80
    if i > 64 - 9
        ctx.wbuf[(i + 2):64] .= 0x00
        sha256_compile(ctx)
        ctx.wbuf[1:56] .= 0x00
    else
        ctx.wbuf[(i + 2):56] .= 0x00
    end
    bits = ctx.count << 3
    for j in 0:7
        ctx.wbuf[57 + j] = (bits >> (8 * (7 - j))) % UInt8
    end
    sha256_compile(ctx)
    return UInt8[(ctx.hash[(j >> 2) + 1] >> (8 * (~j & 3))) % UInt8 for j in 0:(hlen - 1)]
end

# PORT: sha2.c sha224_begin
"Initialize a SHA-224 state (sha2.c)."
function sha224_begin(ctx::sha256_ctx)::Nothing
    ctx.count = 0
    for i in 1:8
        ctx.hash[i] = sha_i224[i]
    end
    return nothing
end

# PORT: sha2.c sha224_end
"The 28-byte digest (sha2.c)."
sha224_end(ctx::sha256_ctx)::Vector{UInt8} = sha_end1(ctx, 28)

# PORT: sha2.c sha256_begin
"Initialize a SHA-256 state (sha2.c)."
function sha256_begin(ctx::sha256_ctx)::Nothing
    ctx.count = 0
    for i in 1:8
        ctx.hash[i] = sha_i256[i]
    end
    return nothing
end

# PORT: sha2.c sha256_end
"The 32-byte digest (sha2.c)."
sha256_end(ctx::sha256_ctx)::Vector{UInt8} = sha_end1(ctx, 32)

# PORT: sha2.c sha512_compile
# DIVERGES: (1); the `v_cycle` lines as a loop.
"Digest the 128-byte block in `ctx.wbuf` (sha2.c)."
function sha512_compile(ctx::sha512_ctx)::Nothing
    p = UInt64[sha_word64(ctx.wbuf, i) for i in 0:15]
    v = copy(ctx.hash)
    for j in 0:16:64, i in 0:15
        n0 = ((0 - i) & 7) + 1
        n1 = ((1 - i) & 7) + 1
        n2 = ((2 - i) & 7) + 1
        n3 = ((3 - i) & 7) + 1
        n4 = ((4 - i) & 7) + 1
        n5 = ((5 - i) & 7) + 1
        n6 = ((6 - i) & 7) + 1
        n7 = ((7 - i) & 7) + 1
        if j != 0
            x = p[((i + 14) & 15) + 1]
            y = p[((i + 1) & 15) + 1]
            p[i + 1] +=
                (bitrotate(x, -19) ⊻ bitrotate(x, -61) ⊻ (x >> 6)) + p[((i + 9) & 15) + 1] +
                (bitrotate(y, -1) ⊻ bitrotate(y, -8) ⊻ (y >> 7))
        end
        e = v[n4]
        v[n7] +=
            p[i + 1] + sha_k512[i + j + 1] +
            (bitrotate(e, -14) ⊻ bitrotate(e, -18) ⊻ bitrotate(e, -41)) +
            (v[n6] ⊻ (e & (v[n5] ⊻ v[n6])))
        v[n3] += v[n7]
        a = v[n0]
        v[n7] +=
            (bitrotate(a, -28) ⊻ bitrotate(a, -34) ⊻ bitrotate(a, -39)) +
            ((a & v[n1]) | (v[n2] & (a ⊻ v[n1])))
    end
    ctx.hash .+= v
    return nothing
end

# PORT: sha2.c sha512_hash
# DIVERGES: (1), (2). Also `sha384_hash` (`#define sha384_hash sha512_hash`).
"Add the first `len` bytes of `data` to the message (sha2.c)."
function sha512_hash(data::Vector{UInt8}, len::Int, ctx::sha512_ctx)::Nothing
    pos = Int(ctx.count & 127)
    space = 128 - pos
    sp = 1
    ctx.count += len % UInt64
    while len >= space
        copyto!(ctx.wbuf, pos + 1, data, sp, space)
        sp += space
        len -= space
        space = 128
        pos = 0
        sha512_compile(ctx)
    end
    copyto!(ctx.wbuf, pos + 1, data, sp, len)
    return nothing
end

# PORT: sha2.c sha_end2
# DIVERGES: (1), (2); returns the `hlen` bytes.
"Pad the message and return the first `hlen` bytes of its digest (sha2.c)."
function sha_end2(ctx::sha512_ctx, hlen::Int)::Vector{UInt8}
    i = Int(ctx.count & 127)
    ctx.wbuf[i + 1] = 0x80
    if i > 128 - 17
        ctx.wbuf[(i + 2):128] .= 0x00
        sha512_compile(ctx)
        ctx.wbuf[1:112] .= 0x00
    else
        ctx.wbuf[(i + 2):112] .= 0x00
    end
    hi = ctx.count >> 61
    lo = ctx.count << 3
    for j in 0:7
        ctx.wbuf[113 + j] = (hi >> (8 * (7 - j))) % UInt8
        ctx.wbuf[121 + j] = (lo >> (8 * (7 - j))) % UInt8
    end
    sha512_compile(ctx)
    return UInt8[(ctx.hash[(j >> 3) + 1] >> (8 * (~j & 7))) % UInt8 for j in 0:(hlen - 1)]
end

# PORT: sha2.c sha384_begin
"Initialize a SHA-384 state (sha2.c)."
function sha384_begin(ctx::sha512_ctx)::Nothing
    ctx.count = 0
    for i in 1:8
        ctx.hash[i] = sha_i384[i]
    end
    return nothing
end

# PORT: sha2.c sha384_end
"The 48-byte digest (sha2.c)."
sha384_end(ctx::sha512_ctx)::Vector{UInt8} = sha_end2(ctx, 48)

# PORT: sha2.c sha512_begin
"Initialize a SHA-512 state (sha2.c)."
function sha512_begin(ctx::sha512_ctx)::Nothing
    ctx.count = 0
    for i in 1:8
        ctx.hash[i] = sha_i512[i]
    end
    return nothing
end

# PORT: sha2.c sha512_end
"The 64-byte digest (sha2.c)."
sha512_end(ctx::sha512_ctx)::Vector{UInt8} = sha_end2(ctx, 64)

# PORT: sha2.h sha2_ctx
# DIVERGES: the C's union of the two states is two fields.
"The state of a SHA-2 computation: its digest size in bytes and the state of that family."
mutable struct sha2_ctx
    sha2_len::Int
    ctx256::sha256_ctx
    ctx512::sha512_ctx
    sha2_ctx() = new(0, sha256_ctx(), sha512_ctx())
end

# PORT: sha2.c sha2_begin
# DIVERGES: `len` is the digest size in bytes only (the C accepts bits too; sha4pl.c passes bytes).
"Initialize `ctx` for a digest of `len` bytes (28, 32, 48 or 64); false for another size (sha2.c)."
function sha2_begin(len::Int, ctx::sha2_ctx)::Bool
    if len == 28
        sha224_begin(ctx.ctx256)
    elseif len == 32
        sha256_begin(ctx.ctx256)
    elseif len == 48
        sha384_begin(ctx.ctx512)
    elseif len == 64
        sha512_begin(ctx.ctx512)
    else
        return false
    end
    ctx.sha2_len = len
    return true
end

# PORT: sha2.c sha2_hash
"Add the first `len` bytes of `data` to the message (sha2.c)."
function sha2_hash(data::Vector{UInt8}, len::Int, ctx::sha2_ctx)::Nothing
    if ctx.sha2_len <= 32
        sha256_hash(data, len, ctx.ctx256)
    else
        sha512_hash(data, len, ctx.ctx512)
    end
    return nothing
end

# PORT: sha2.c sha2_end
"The digest of `ctx` (sha2.c)."
function sha2_end(ctx::sha2_ctx)::Vector{UInt8}
    ctx.sha2_len == 28 && return sha224_end(ctx.ctx256)
    ctx.sha2_len == 32 && return sha256_end(ctx.ctx256)
    ctx.sha2_len == 48 && return sha384_end(ctx.ctx512)
    return sha512_end(ctx.ctx512)
end

# PORT: sha2.c sha2
"The SHA-2 digest of `size` bytes of the first `len` bytes of `data` (sha2.c)."
function sha2(size::Int, data::Vector{UInt8}, len::Int)::Vector{UInt8}
    cx = sha2_ctx()
    sha2_begin(size, cx)
    sha2_hash(data, len, cx)
    return sha2_end(cx)
end

# ------------------------------------------------------------------ sha1/hmac.c

# PORT: hmac.h sha_begin as hmac_sha_start
# DIVERGES: hmac.c is compiled once per `USE_SHA*` (hmac_sha1.c, hmac_sha256.c); here the state type selects, for
# `sha_begin`, `sha_hash` and `sha_end`.
"`sha_begin` of hmac.h."
hmac_sha_start(c::clib_sha1_ctx)::Nothing = sha1_begin(c)

# PORT: hmac.h sha_begin as hmac_sha_start
"`sha_begin` of hmac.h under `USE_SHA256`."
hmac_sha_start(c::sha256_ctx)::Nothing = sha256_begin(c)

# PORT: hmac.h sha_hash as hmac_sha_update
"`sha_hash` of hmac.h."
hmac_sha_update(d::Vector{UInt8}, n::Int, c::clib_sha1_ctx)::Nothing = sha1_hash(d, n, c)

# PORT: hmac.h sha_hash as hmac_sha_update
"`sha_hash` of hmac.h under `USE_SHA256`."
hmac_sha_update(d::Vector{UInt8}, n::Int, c::sha256_ctx)::Nothing = sha256_hash(d, n, c)

# PORT: hmac.h sha_end as hmac_sha_finish
"`sha_end` of hmac.h: the digest, `HASH_OUTPUT_SIZE` bytes."
hmac_sha_finish(c::clib_sha1_ctx)::Vector{UInt8} = sha1_end(c)

# PORT: hmac.h sha_end as hmac_sha_finish
"`sha_end` of hmac.h under `USE_SHA256`."
hmac_sha_finish(c::sha256_ctx)::Vector{UInt8} = sha256_end(c)

# PORT: hmac.h HMAC_IN_DATA
"The `klen` that marks the data phase (hmac.h)."
const HMAC_IN_DATA = 0xffffffff
# PORT: hmac.h HMAC_OK
"hmac.h."
const HMAC_OK = 0
# PORT: hmac.h HMAC_BAD_MODE
"hmac.h."
const HMAC_BAD_MODE = -1

# PORT: hmac.h hmac_ctx
# DIVERGES: parametric in the state type.
"The state of an HMAC computation: the key block, the hash state and the key length (or `HMAC_IN_DATA`)."
mutable struct hmac_ctx{C <: Union{clib_sha1_ctx, sha256_ctx}}
    key::Vector{UInt8}
    ctx::C
    klen::UInt32
    hmac_ctx(c::C) where {C <: Union{clib_sha1_ctx, sha256_ctx}} =
        new{C}(zeros(UInt8, 64), c, 0)
end

# PORT: hmac.c hmac_sha_begin
"Start an HMAC (hmac.c)."
function hmac_sha_begin(cx::hmac_ctx)::Nothing
    fill!(cx.key, 0x00)
    cx.klen = 0
    return nothing
end

# PORT: hmac.c hmac_sha_key
"Add `key_len` bytes of key (hmac.c)."
function hmac_sha_key(key::Vector{UInt8}, key_len::Int, cx::hmac_ctx)::Int
    cx.klen == HMAC_IN_DATA && return HMAC_BAD_MODE
    if Int(cx.klen) + key_len > 64                              # the key has to be hashed
        if cx.klen <= 64
            hmac_sha_start(cx.ctx)
            hmac_sha_update(cx.key, Int(cx.klen), cx.ctx)
        end
        hmac_sha_update(key, key_len, cx.ctx)
    else
        copyto!(cx.key, Int(cx.klen) + 1, key, 1, key_len)
    end
    cx.klen += key_len % UInt32
    return HMAC_OK
end

# PORT: hmac.c hmac_sha_data
"Add `data_len` bytes of data (hmac.c)."
function hmac_sha_data(data::Vector{UInt8}, data_len::Int, cx::hmac_ctx)::Nothing
    if cx.klen != HMAC_IN_DATA
        if cx.klen > 64                                         # the key is being hashed
            digest = hmac_sha_finish(cx.ctx)
            copyto!(cx.key, 1, digest, 1, length(digest))
            cx.klen = length(digest) % UInt32
        end
        fill!(view(cx.key, (Int(cx.klen) + 1):64), 0x00)
        for i in 1:64
            cx.key[i] ⊻= 0x36                                   # ipad
        end
        hmac_sha_start(cx.ctx)
        hmac_sha_update(cx.key, 64, cx.ctx)
        cx.klen = HMAC_IN_DATA
    end
    data_len != 0 && hmac_sha_update(data, data_len, cx.ctx)
    return nothing
end

# PORT: hmac.c hmac_sha_end
# DIVERGES: returns the `mac_len` bytes.
"Finish the HMAC: its first `mac_len` bytes (hmac.c)."
function hmac_sha_end(mac_len::Int, cx::hmac_ctx)::Vector{UInt8}
    cx.klen != HMAC_IN_DATA && hmac_sha_data(UInt8[], 0, cx)
    dig = hmac_sha_finish(cx.ctx)                               # the inner hash
    for i in 1:64
        cx.key[i] ⊻= 0x36 ⊻ 0x5c                                # opad, removing ipad
    end
    hmac_sha_start(cx.ctx)
    hmac_sha_update(cx.key, 64, cx.ctx)
    hmac_sha_update(dig, length(dig), cx.ctx)
    out = hmac_sha_finish(cx.ctx)
    return out[1:mac_len]
end

# PORT: hmac.c hmac_sha
# DIVERGES: the hash state is an argument (`clib_sha1_ctx()` for hmac_sha1, `sha256_ctx()` for hmac_sha256).
"The HMAC of `data` under `key` (hmac.c `hmac_sha`: `hmac_sha1`, `hmac_sha256`)."
function hmac_sha(
    c::Union{clib_sha1_ctx, sha256_ctx}, key::Vector{UInt8}, key_len::Int,
    data::Vector{UInt8},
    data_len::Int,
    mac_len::Int
)::Vector{UInt8}
    cx = hmac_ctx(c)
    hmac_sha_begin(cx)
    hmac_sha_key(key, key_len, cx)
    hmac_sha_data(data, data_len, cx)
    return hmac_sha_end(mac_len, cx)
end

# ------------------------------------------------------------------ sha4pl.c

# PORT: sha4pl.c ALGORITHM_SHA1
"`ALGORITHM_SHA1` of sha4pl.c (`sha_algorithm`)."
const ALGORITHM_SHA1 = 0
# PORT: sha4pl.c ALGORITHM_SHA224
"`ALGORITHM_SHA224` of sha4pl.c."
const ALGORITHM_SHA224 = 1
# PORT: sha4pl.c ALGORITHM_SHA256
"`ALGORITHM_SHA256` of sha4pl.c."
const ALGORITHM_SHA256 = 2
# PORT: sha4pl.c ALGORITHM_SHA384
"`ALGORITHM_SHA384` of sha4pl.c."
const ALGORITHM_SHA384 = 3
# PORT: sha4pl.c ALGORITHM_SHA512
"`ALGORITHM_SHA512` of sha4pl.c."
const ALGORITHM_SHA512 = 4

# PORT: sha4pl.c CONTEXT_MAGIC
"The word a context string starts with."
const SHA_CONTEXT_MAGIC = ~UInt32(0x53484163)

# The length of a context string: magic, algorithm, digest size, encoding, count, 8 hash words, 128 block bytes.
# ORIGINAL: (4) `sizeof(struct context)` of this port's layout.
"The length of a context string."
const SHA_CONTEXT_SIZE = 4 + 1 + 1 + 4 + 8 + 8 * 8 + 128

# PORT: sha4pl.c optval
"The options of one call: algorithm, digest size, the term of `algorithm/1` (0 if none) and the encoding."
struct optval
    algorithm::Int
    digest_size::Int
    algorithm_term::Int
    encoding::UInt32
end

# PORT: sha4pl.c context
# DIVERGES: (4) both states are fields.
"A hashing context: its options and the state."
struct sha4pl_context
    opts::optval
    sha1::clib_sha1_ctx
    sha2::sha2_ctx
end

# PORT: sha4pl.c sha_option_specs
"The options of sha4pl.c."
const sha_option_specs = (
    PL_option_t(:algorithm, OPT_TERM), PL_option_t(:encoding, OPT_TERM)
)

# PORT: sha4pl.c sha_options
# DIVERGES: returns the `optval`, or `nothing` with the error raised; (3).
"Scan the options `algorithm(A)` (default `sha1`) and `encoding(E)` (default `utf8`) (sha4pl.c)."
function sha_options(
    ld::PL_local_data{T}, options::term_t
)::Union{Nothing, optval} where {T}
    algorithm = ALGORITHM_SHA1
    digest_size = 20
    encoding_flag = REP_UTF8

    vals = PL_scan_options(ld, options, 0, "sha_option", sha_option_specs)
    vals === nothing && return nothing
    algorithm_term = 0
    v = vals[1]
    if v !== nothing
        algorithm_term = v::Int
        a = PL_get_atom_ex(ld, algorithm_term)
        a === nothing && return nothing
        name = sym_text(a)
        if name == "sha1"
            algorithm = ALGORITHM_SHA1
            digest_size = 20
        elseif name == "sha224"
            algorithm = ALGORITHM_SHA224
            digest_size = 28
        elseif name == "sha256"
            algorithm = ALGORITHM_SHA256
            digest_size = 32
        elseif name == "sha384"
            algorithm = ALGORITHM_SHA384
            digest_size = 48
        elseif name == "sha512"
            algorithm = ALGORITHM_SHA512
            digest_size = 64
        else
            PL_domain_error(ld, "algorithm", algorithm_term)
            return nothing
        end
    end

    w = vals[2]
    if w !== nothing
        encoding = w::Int
        a = PL_get_atom_ex(ld, encoding)
        a === nothing && return nothing
        name = sym_text(a)
        if name == "utf8"
            encoding_flag = REP_UTF8
        elseif name == "octet"
            encoding_flag = REP_ISO_LATIN_1
        else
            PL_domain_error(ld, "encoding", encoding)
            return nothing
        end
    end

    return optval(algorithm, digest_size, algorithm_term, encoding_flag)
end

# ORIGINAL: (4) the writing half of the C's `(char*)&c`.
"The bytes of the context `c`."
function sha_context_bytes(c::sha4pl_context)::Vector{UInt8}
    out = zeros(UInt8, SHA_CONTEXT_SIZE)
    count = UInt64(0)
    hash = zeros(UInt64, 8)
    wbuf = zeros(UInt8, 128)
    if c.opts.algorithm == ALGORITHM_SHA1
        count = c.sha1.count
        copyto!(hash, 1, c.sha1.hash, 1, 5)
        copyto!(wbuf, 1, c.sha1.wbuf, 1, 64)
    elseif c.opts.digest_size <= 32
        count = c.sha2.ctx256.count
        copyto!(hash, 1, c.sha2.ctx256.hash, 1, 8)
        copyto!(wbuf, 1, c.sha2.ctx256.wbuf, 1, 64)
    else
        count = c.sha2.ctx512.count
        copyto!(hash, 1, c.sha2.ctx512.hash, 1, 8)
        copyto!(wbuf, 1, c.sha2.ctx512.wbuf, 1, 128)
    end
    for i in 0:3
        out[1 + i] = (SHA_CONTEXT_MAGIC >> (8 * i)) % UInt8
        out[7 + i] = (c.opts.encoding >> (8 * i)) % UInt8
    end
    out[5] = c.opts.algorithm % UInt8
    out[6] = c.opts.digest_size % UInt8
    for i in 0:7
        out[11 + i] = (count >> (8 * i)) % UInt8
        for k in 1:8
            out[19 + 8 * (k - 1) + i] = (hash[k] >> (8 * i)) % UInt8
        end
    end
    copyto!(out, 83, wbuf, 1, 128)
    return out
end

# ORIGINAL: (4) the reading half of `memcpy(&c, cp, sizeof(c))` and the test of `magic`.
"The context the bytes hold, or `nothing` if they are not one."
function sha_context_of(b::Vector{UInt8})::Union{Nothing, sha4pl_context}
    length(b) == SHA_CONTEXT_SIZE || return nothing
    magic = UInt32(0)
    encoding = UInt32(0)
    for i in 0:3
        magic |= UInt32(b[1 + i]) << (8 * i)
        encoding |= UInt32(b[7 + i]) << (8 * i)
    end
    magic == SHA_CONTEXT_MAGIC || return nothing
    algorithm = Int(b[5])
    digest_size = Int(b[6])
    algorithm <= ALGORITHM_SHA512 && digest_size == (20, 28, 32, 48, 64)[algorithm + 1] ||
        return nothing
    (encoding == REP_UTF8 || encoding == REP_ISO_LATIN_1) || return nothing
    count = UInt64(0)
    hash = zeros(UInt64, 8)
    for i in 0:7
        count |= UInt64(b[11 + i]) << (8 * i)
        for k in 1:8
            hash[k] |= UInt64(b[19 + 8 * (k - 1) + i]) << (8 * i)
        end
    end
    c = sha4pl_context(
        optval(algorithm, digest_size, 0, encoding), clib_sha1_ctx(), sha2_ctx()
    )
    if algorithm == ALGORITHM_SHA1
        c.sha1.count = count
        for k in 1:5
            c.sha1.hash[k] = hash[k] % UInt32
        end
        copyto!(c.sha1.wbuf, 1, b, 83, 64)
    elseif digest_size <= 32
        c.sha2.sha2_len = digest_size
        c.sha2.ctx256.count = count
        for k in 1:8
            c.sha2.ctx256.hash[k] = hash[k] % UInt32
        end
        copyto!(c.sha2.ctx256.wbuf, 1, b, 83, 64)
    else
        c.sha2.sha2_len = digest_size
        c.sha2.ctx512.count = count
        copyto!(c.sha2.ctx512.hash, 1, hash, 1, 8)
        copyto!(c.sha2.ctx512.wbuf, 1, b, 83, 128)
    end
    return c
end

# PORT: sha4pl.c pl_sha_hash as pl_sha_hash3_va
# (PL_register_foreign("sha_hash", 3, pl_sha_hash, 0))
# DIVERGES: (3) varargs.
"`sha_hash(+Data, -Hash, +Options)`: the digest of the text `Data` as a list of bytes (sha4pl.c)."
function pl_sha_hash3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    from = PL__t0
    hash = PL__t0 + 1
    options = PL__t0 + 2

    opts = sha_options(ld, options)
    opts === nothing && return FFALSE
    r = PL_get_nchars(
        ld, from, CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION | opts.encoding
    )
    r === nothing && return FFALSE
    datalen, data = r

    hval = if opts.algorithm == ALGORITHM_SHA1
        sha1(data, datalen)
    else
        sha2(opts.digest_size, data, datalen)
    end

    return PL_unify_list_ncodes(ld, hash, opts.digest_size, hval) ? FTRUE : FFALSE
end

# PORT: sha4pl.c pl_sha_new_ctx as pl_sha_new_ctx2_va
# (PL_register_foreign("sha_new_ctx", 2, pl_sha_new_ctx, 0))
# DIVERGES: (3), (4).
"`sha_new_ctx(-Context, +Options)`: a new hashing context (sha4pl.c)."
function pl_sha_new_ctx2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ctx = PL__t0
    options = PL__t0 + 1

    op = sha_options(ld, options)
    op === nothing && return FFALSE
    c = sha4pl_context(op, clib_sha1_ctx(), sha2_ctx())
    if op.algorithm == ALGORITHM_SHA1
        sha1_begin(c.sha1)
    else
        sha2_begin(op.digest_size, c.sha2)
    end
    b = sha_context_bytes(c)
    return PL_unify_string_nchars(ld, ctx, length(b), b) ? FTRUE : FFALSE
end

# PORT: sha4pl.c pl_sha_hash_ctx as pl_sha_hash_ctx4_va
# (PL_register_foreign("sha_hash_ctx", 4, pl_sha_hash_ctx, 0))
# DIVERGES: (3), (4); `PL_get_string_chars` is `PL_get_string` (it fails on what is no string of bytes).
"`sha_hash_ctx(+OldContext, +Data, -NewContext, -Hash)`: add `Data` to a context (sha4pl.c)."
function pl_sha_hash_ctx4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    old_ctx = PL__t0
    from = PL__t0 + 1
    new_ctx = PL__t0 + 2
    hash = PL__t0 + 3

    cp = PL_get_string(ld, old_ctx)
    cp === nothing && return FFALSE
    c = sha_context_of(cp)
    if c === nothing                                            # bad_context:
        return if pl_error(
            ld, CLIB_ERR_DOMAIN, old_ctx, "algorithm"; msg="Invalid OldContext passed"
        )
            FTRUE
        else
            FFALSE
        end
    end

    r = PL_get_nchars(
        ld, from, CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION | c.opts.encoding
    )
    r === nothing && return FFALSE
    datalen, data = r

    if c.opts.algorithm == ALGORITHM_SHA1
        sha1_hash(data, datalen, c.sha1)
    else
        sha2_hash(data, datalen, c.sha2)
    end
    b = sha_context_bytes(c)                                    # before `end` pads the block
    PL_unify_string_nchars(ld, new_ctx, length(b), b) || return FFALSE
    hval = c.opts.algorithm == ALGORITHM_SHA1 ? sha1_end(c.sha1) : sha2_end(c.sha2)

    return PL_unify_list_ncodes(ld, hash, c.opts.digest_size, hval) ? FTRUE : FFALSE
end

# PORT: sha4pl.c pl_hmac_sha as pl_hmac_sha4_va
# (PL_register_foreign("hmac_sha", 4, pl_hmac_sha, 0))
# DIVERGES: (3) varargs.
"`hmac_sha(+Key, +Data, -MAC, +Options)`: the HMAC with SHA-1 or SHA-256 (sha4pl.c)."
function pl_hmac_sha4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    key = PL__t0
    data = PL__t0 + 1
    mac = PL__t0 + 2
    options = PL__t0 + 3

    k = PL_get_nchars(ld, key, CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION)
    k === nothing && return FFALSE
    keylen, skey = k
    d = PL_get_nchars(ld, data, CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION)
    d === nothing && return FFALSE
    datalen, sdata = d

    opts = sha_options(ld, options)
    opts === nothing && return FFALSE

    digest = if opts.algorithm == ALGORITHM_SHA1
        hmac_sha(clib_sha1_ctx(), skey, keylen, sdata, datalen, opts.digest_size)
    elseif opts.algorithm == ALGORITHM_SHA256
        hmac_sha(sha256_ctx(), skey, keylen, sdata, datalen, opts.digest_size)
    else
        return if pl_error(
            ld, CLIB_ERR_DOMAIN, opts.algorithm_term, "algorithm";
            msg="HMAC-SHA only for SHA-1 and SHA-256"
        )
            FTRUE
        else
            FFALSE
        end
    end

    return PL_unify_list_ncodes(ld, mac, opts.digest_size, digest) ? FTRUE : FFALSE
end

# PORT: sha4pl.c install_sha4pl as clib_sha_extension
# DIVERGES: (3) the table of the static-extension route (see unix.jl (3)).
"sha4pl.c's registration table."
const clib_sha_extension = (
    PL_extension("sha_hash", 3, pl_sha_hash3_va, PL_FA_VARARGS),
    PL_extension("sha_new_ctx", 2, pl_sha_new_ctx2_va, PL_FA_VARARGS),
    PL_extension("sha_hash_ctx", 4, pl_sha_hash_ctx4_va, PL_FA_VARARGS),
    PL_extension("hmac_sha", 4, pl_hmac_sha4_va, PL_FA_VARARGS)
)

# PORT: sha4pl.c install_sha4pl
# DIVERGES: (3) binds each predicate into `m` at `_EXT_SHA_FIRST + k` (src/pl-ext.jl).
"Register the predicates of library(sha) in the module `m` (sha4pl.c `install_sha4pl`)."
function install_sha4pl(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(clib_sha_extension)
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, _EXT_SHA_FIRST + k, e.flags)
    end
    return nothing
end
