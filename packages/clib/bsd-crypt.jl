# UPSTREAM: swipl-devel packages/clib/bsd-crypt.c @ ed3593ebb246
# CLASS: code
# COPYRIGHT: Copyright (c) 1989, 1993
# COPYRIGHT: 	The Regents of the University of California.  All rights reserved.
# COPYRIGHT:
# COPYRIGHT: This code is derived from software contributed to Berkeley by
# COPYRIGHT: Tom Truscott.
# COPYRIGHT:
# COPYRIGHT: Redistribution and use in source and binary forms, with or without
# COPYRIGHT: modification, are permitted provided that the following conditions
# COPYRIGHT: are met:
# COPYRIGHT: 1. Redistributions of source code must retain the above copyright
# COPYRIGHT:    notice, this list of conditions and the following disclaimer.
# COPYRIGHT: 2. Redistributions in binary form must reproduce the above copyright
# COPYRIGHT:    notice, this list of conditions and the following disclaimer in the
# COPYRIGHT:    documentation and/or other materials provided with the distribution.
# COPYRIGHT: 3. Neither the name of the University nor the names of its contributors
# COPYRIGHT:    may be used to endorse or promote products derived from this software
# COPYRIGHT:    without specific prior written permission.
# COPYRIGHT:
# COPYRIGHT: THIS SOFTWARE IS PROVIDED BY THE REGENTS AND CONTRIBUTORS ``AS IS'' AND
# COPYRIGHT: ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
# COPYRIGHT: IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
# COPYRIGHT: ARE DISCLAIMED.  IN NO EVENT SHALL THE REGENTS OR CONTRIBUTORS BE LIABLE
# COPYRIGHT: FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
# COPYRIGHT: DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS
# COPYRIGHT: OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION)
# COPYRIGHT: HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT
# COPYRIGHT: LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY
# COPYRIGHT: OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF
# COPYRIGHT: SUCH DAMAGE.
# COPYRIGHT:
#
# S13CLIBC: the traditional (DES) `crypt(3)` that packages/clib/CMakeLists.txt compiles into library(crypt) where the
# system has no `crypt` (`CRYPT_SOURCE bsd-crypt.c`; `DES_ONLY`, `CRYPT_ONLY`). Only `bsd_crypt` is used by crypt.jl.
#
# DIVERGES (named once here, cited by the functions):
#   (1) a `C_block` (8 bytes) is a UInt64 whose byte `k` is `b[k]`, so `b32.i0` is the low half; the C's little-endian
#       representation on every host;
#   (2) the run-time tables are built when the file is loaded; upstream builds them at the first `des_setkey`
#       (`des_ready`);
#   (3) the key schedule `KS` and the result `cryptresult` are values of the call, not static storage;
#   (4) none since 10.1.21: `a64toi` has 256 entries, so a byte of 128 or more of a setting reads as 0 in the C too.
# NOT PORTED: `setkey` and `encrypt`, the C is under `#ifndef CRYPT_ONLY` and bsd-crypt.c defines CRYPT_ONLY (line 39).
# NOT PORTED: `prtab` (`#ifdef DEBUG`) and `main` (`MAIN` or `UNIT_TEST`): the package's build defines none of the three.
# NOT PORTED: `__RCSID`, a macro that expands to a comment.
# No code: `errx`, which bsd-crypt.c defines on Windows for that test program.

# PORT: bsd-crypt.c IP as bsd_IP
# The initial permutation (bsd-crypt.c `IP`).
const bsd_IP = UInt8[
    58, 50, 42, 34, 26, 18, 10, 2, 60, 52, 44, 36, 28, 20, 12, 4, 62, 54, 46, 38, 30, 22,
    14, 6, 64, 56, 48, 40, 32, 24, 16, 8, 57, 49, 41, 33, 25, 17, 9, 1, 59, 51, 43, 35,
    27, 19, 11, 3, 61, 53, 45, 37, 29, 21, 13, 5, 63, 55, 47, 39, 31, 23, 15, 7
]

# PORT: bsd-crypt.c ExpandTr as bsd_ExpandTr
# The expansion operation (bsd-crypt.c `ExpandTr`).
const bsd_ExpandTr = UInt8[
    32, 1, 2, 3, 4, 5, 4, 5, 6, 7, 8, 9, 8, 9, 10, 11, 12, 13, 12, 13, 14, 15, 16, 17, 16,
    17, 18, 19, 20, 21, 20, 21, 22, 23, 24, 25, 24, 25, 26, 27, 28, 29, 28, 29, 30, 31,
    32, 1
]

# PORT: bsd-crypt.c PC1 as bsd_PC1
# Permuted choice table 1 (bsd-crypt.c `PC1`).
const bsd_PC1 = UInt8[
    57, 49, 41, 33, 25, 17, 9, 1, 58, 50, 42, 34, 26, 18, 10, 2, 59, 51, 43, 35, 27, 19,
    11, 3, 60, 52, 44, 36, 63, 55, 47, 39, 31, 23, 15, 7, 62, 54, 46, 38, 30, 22, 14, 6,
    61, 53, 45, 37, 29, 21, 13, 5, 28, 20, 12, 4
]

# PORT: bsd-crypt.c Rotates as bsd_Rotates
# The PC1 rotation schedule (bsd-crypt.c `Rotates`).
const bsd_Rotates = UInt8[
    1, 1, 2, 2, 2, 2, 2, 2, 1, 2, 2, 2, 2, 2, 2, 1
]

# PORT: bsd-crypt.c PC2 as bsd_PC2
# Permuted choice table 2, each row left-padded to be invertible (bsd-crypt.c `PC2`).
const bsd_PC2 = UInt8[
    9, 18, 14, 17, 11, 24, 1, 5, 22, 25, 3, 28, 15, 6, 21, 10, 35, 38, 23, 19, 12, 4, 26,
    8, 43, 54, 16, 7, 27, 20, 13, 2, 0, 0, 41, 52, 31, 37, 47, 55, 0, 0, 30, 40, 51, 45,
    33, 48, 0, 0, 44, 49, 39, 56, 34, 53, 0, 0, 46, 42, 50, 36, 29, 32
]

# PORT: bsd-crypt.c S as bsd_S
# The 48 to 32 bit substitution tables `S[8][64]`, row after row (bsd-crypt.c `S`).
const bsd_S = UInt8[
    14, 4, 13, 1, 2, 15, 11, 8, 3, 10, 6, 12, 5, 9, 0, 7, 0, 15, 7, 4, 14, 2, 13, 1, 10,
    6, 12, 11, 9, 5, 3, 8, 4, 1, 14, 8, 13, 6, 2, 11, 15, 12, 9, 7, 3, 10, 5, 0, 15, 12,
    8, 2, 4, 9, 1, 7, 5, 11, 3, 14, 10, 0, 6, 13, 15, 1, 8, 14, 6, 11, 3, 4, 9, 7, 2, 13,
    12, 0, 5, 10, 3, 13, 4, 7, 15, 2, 8, 14, 12, 0, 1, 10, 6, 9, 11, 5, 0, 14, 7, 11, 10,
    4, 13, 1, 5, 8, 12, 6, 9, 3, 2, 15, 13, 8, 10, 1, 3, 15, 4, 2, 11, 6, 7, 12, 0, 5, 14,
    9, 10, 0, 9, 14, 6, 3, 15, 5, 1, 13, 12, 7, 11, 4, 2, 8, 13, 7, 0, 9, 3, 4, 6, 10, 2,
    8, 5, 14, 12, 11, 15, 1, 13, 6, 4, 9, 8, 15, 3, 0, 11, 1, 2, 12, 5, 10, 14, 7, 1, 10,
    13, 0, 6, 9, 8, 7, 4, 15, 14, 3, 11, 5, 2, 12, 7, 13, 14, 3, 0, 6, 9, 10, 1, 2, 8, 5,
    11, 12, 4, 15, 13, 8, 11, 5, 6, 15, 0, 3, 4, 7, 2, 12, 1, 10, 14, 9, 10, 6, 9, 0, 12,
    11, 7, 13, 15, 1, 3, 14, 5, 2, 8, 4, 3, 15, 0, 6, 10, 1, 13, 8, 9, 4, 5, 11, 12, 7, 2,
    14, 2, 12, 4, 1, 7, 10, 11, 6, 8, 5, 3, 15, 13, 0, 14, 9, 14, 11, 2, 12, 4, 7, 13, 1,
    5, 0, 15, 10, 3, 9, 8, 6, 4, 2, 1, 11, 10, 13, 7, 8, 15, 9, 12, 5, 6, 3, 0, 14, 11, 8,
    12, 7, 1, 14, 2, 13, 6, 15, 0, 9, 10, 4, 5, 3, 12, 1, 10, 15, 9, 2, 6, 8, 0, 13, 3, 4,
    14, 7, 5, 11, 10, 15, 4, 2, 7, 12, 9, 5, 6, 1, 13, 14, 0, 11, 3, 8, 9, 14, 15, 5, 2,
    8, 12, 3, 7, 0, 4, 10, 1, 13, 11, 6, 4, 3, 2, 12, 9, 5, 15, 10, 11, 14, 1, 7, 6, 0, 8,
    13, 4, 11, 2, 14, 15, 0, 8, 13, 3, 12, 9, 7, 5, 10, 6, 1, 13, 0, 11, 7, 4, 9, 1, 10,
    14, 3, 5, 12, 2, 15, 8, 6, 1, 4, 11, 13, 12, 3, 7, 14, 10, 15, 6, 8, 0, 5, 9, 2, 6,
    11, 13, 8, 1, 4, 10, 7, 9, 5, 0, 15, 14, 2, 3, 12, 13, 2, 8, 4, 6, 15, 11, 1, 10, 9,
    3, 14, 5, 0, 12, 7, 1, 15, 13, 8, 10, 3, 7, 4, 12, 5, 6, 11, 0, 14, 9, 2, 7, 11, 4, 1,
    9, 12, 14, 2, 0, 6, 10, 13, 15, 3, 5, 8, 2, 1, 14, 7, 4, 10, 8, 13, 15, 12, 9, 0, 3,
    5, 6, 11
]

# PORT: bsd-crypt.c P32Tr as bsd_P32Tr
# The 32 bit permutation function (bsd-crypt.c `P32Tr`).
const bsd_P32Tr = UInt8[
    16, 7, 20, 21, 29, 12, 28, 17, 1, 15, 23, 26, 5, 18, 31, 10, 2, 8, 24, 14, 32, 27, 3,
    9, 19, 13, 30, 6, 22, 11, 4, 25
]

# PORT: bsd-crypt.c CIFP as bsd_CIFP
# The compressed/interleaved permutation (bsd-crypt.c `CIFP`).
const bsd_CIFP = UInt8[
    1, 2, 3, 4, 17, 18, 19, 20, 5, 6, 7, 8, 21, 22, 23, 24, 9, 10, 11, 12, 25, 26, 27, 28,
    13, 14, 15, 16, 29, 30, 31, 32, 33, 34, 35, 36, 49, 50, 51, 52, 37, 38, 39, 40, 53,
    54, 55, 56, 41, 42, 43, 44, 57, 58, 59, 60, 45, 46, 47, 48, 61, 62, 63, 64
]

# PORT: bsd-crypt.c itoa64 as bsd_itoa64
"0..63 => ascii-64 (bsd-crypt.c `itoa64`)."
const bsd_itoa64 = codeunits(
    "./0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
)

# PORT: bsd-crypt.c init_perm as bsd_init_perm
# `perm[i][j]` is `perm[i*16 + j + 1]` (`CHUNKBITS` = 4, no `LARGEDATA`).
"Fill the permutation table `perm` from the bit sources `p` (bsd-crypt.c `init_perm`)."
function bsd_init_perm(perm::Vector{UInt64}, p::Vector{UInt8}, chars_out::Int)::Nothing
    for k in 0:(chars_out * 8 - 1)                  # each output bit position
        l = Int(p[k + 1]) - 1                       # where this bit comes from
        l < 0 && continue                           # output bit is always 0
        i = l >> 2                                  # which chunk this bit comes from
        mask = 1 << (l & 3)                         # mask for this bit
        for j in 0:15                               # each chunk value
            if (j & mask) != 0
                perm[i * 16 + j + 1] |= UInt64(1) << k
            end
        end
    end
    return nothing
end

# PORT: bsd-crypt.c permute as bsd_permute
# The C reads `chars_in` bytes at `cp`; here they are the low `chars_in` bytes of the block `cp` (1).
"OR the table entries of the two nibbles of each of the `chars_in` low bytes of `cp` (bsd-crypt.c `permute`)."
function bsd_permute(cp::UInt64, p::Vector{UInt64}, chars_in::Int)::UInt64
    D = UInt64(0)
    base = 0
    for n in 0:(chars_in - 1)
        t = Int((cp >> (8 * n)) & 0xff)
        D |= p[base + (t & 0xf) + 1]
        base += 16
        D |= p[base + (t >> 4) + 1]
        base += 16
    end
    return D
end

# PORT: bsd-crypt.c TO_SIX_BIT as bsd_to_six_bit
"A 24 bit number as six bits (and 2 low-order zeroes) per byte (bsd-crypt.c `TO_SIX_BIT`)."
function bsd_to_six_bit(src::UInt32)::UInt32
    cvt = src & 0xff
    cvt |= ((src >> 6) & 0xff) << 8
    cvt |= ((src >> 12) & 0xff) << 16
    cvt |= ((src >> 18) & 0xff) << 24
    return (cvt & 0x3f3f3f3f) << 2
end

# ORIGINAL (S13CLIBC): the static tables that `init_des` fills, as one value (2).
"The run-time tables of bsd-crypt.c: `a64toi`, `PC1ROT`, `PC2ROT`, `IE3264`, `SPE` and `CF6464`."
struct bsd_des_tables
    a64toi::Vector{UInt8}
    PC1ROT::Vector{UInt64}
    PC2ROT::NTuple{2, Vector{UInt64}}
    IE3264::Vector{UInt64}
    SPE::Array{UInt32, 3}                           # SPE[j + 1, tableno + 1, side + 1]
    CF6464::Vector{UInt64}
end

# PORT: bsd-crypt.c init_des as bsd_init_des
"Initialize the permutation and S-box tables (bsd-crypt.c `init_des`)."
function bsd_init_des()::bsd_des_tables
    a64toi = zeros(UInt8, 256)                      # SYNC: 10.1.21 (packages-clib 5ff56f1)
    for i in 0:63
        a64toi[bsd_itoa64[i + 1] + 1] = i % UInt8
    end

    perm = zeros(UInt8, 64)
    tmp32 = zeros(UInt8, 32)
    # PC1ROT - bit reverse, then PC1, then Rotate, then PC2
    for i in 0:63
        k = Int(bsd_PC2[i + 1])
        k == 0 && continue
        k += Int(bsd_Rotates[1]) - 1
        (k % 28) < Int(bsd_Rotates[1]) && (k -= 28)
        k = Int(bsd_PC1[k + 1])
        if k > 0
            k -= 1
            k = (k | 0o7) - (k & 0o7)
            k += 1
        end
        perm[i + 1] = k % UInt8
    end
    PC1ROT = zeros(UInt64, 16 * 16)
    bsd_init_perm(PC1ROT, perm, 8)

    # PC2ROT - PC2 inverse, then Rotate (once or twice), then PC2
    PC2ROT = (zeros(UInt64, 16 * 16), zeros(UInt64, 16 * 16))
    pc2inv = zeros(UInt8, 64)
    for j in 0:1
        fill!(perm, 0x00)
        fill!(pc2inv, 0x00)
        for i in 0:63
            k = Int(bsd_PC2[i + 1])
            k == 0 && continue
            pc2inv[k] = (i + 1) % UInt8
        end
        for i in 0:63
            k = Int(bsd_PC2[i + 1])
            k == 0 && continue
            k += j
            (k % 28) <= j && (k -= 28)
            perm[i + 1] = pc2inv[k + 1]
        end
        bsd_init_perm(PC2ROT[j + 1], perm, 8)
    end

    # Bit reverse, then initial permutation, then expansion
    for i in 0:7
        for j in 0:7
            k = j < 2 ? 0 : Int(bsd_IP[bsd_ExpandTr[i * 6 + j - 2 + 1]])
            if k > 32
                k -= 32
            elseif k > 0
                k -= 1
            end
            if k > 0
                k -= 1
                k = (k | 0o7) - (k & 0o7)
                k += 1
            end
            perm[i * 8 + j + 1] = k % UInt8
        end
    end
    IE3264 = zeros(UInt64, 8 * 16)
    bsd_init_perm(IE3264, perm, 8)

    # Compression, then final permutation, then bit reverse
    for i in 0:63
        k = Int(bsd_IP[bsd_CIFP[i + 1]])
        if k > 0
            k -= 1
            k = (k | 0o7) - (k & 0o7)
            k += 1
            perm[k] = (i + 1) % UInt8
        end
    end
    CF6464 = zeros(UInt64, 16 * 16)
    bsd_init_perm(CF6464, perm, 8)

    # SPE table
    for i in 0:47
        perm[i + 1] = bsd_P32Tr[bsd_ExpandTr[i + 1]]
    end
    SPE = zeros(UInt32, 64, 8, 2)
    for tableno in 0:7
        for j in 0:63
            k =
                (((j >> 0) & 1) << 5) |
                (((j >> 1) & 1) << 3) |
                (((j >> 2) & 1) << 2) |
                (((j >> 3) & 1) << 1) |
                (((j >> 4) & 1) << 0) |
                (((j >> 5) & 1) << 4)
            k = Int(bsd_S[tableno * 64 + k + 1])
            k =
                (((k >> 3) & 1) << 0) |
                (((k >> 2) & 1) << 1) |
                (((k >> 1) & 1) << 2) |
                (((k >> 0) & 1) << 3)
            fill!(tmp32, 0x00)
            for i in 0:3
                tmp32[4 * tableno + i + 1] = ((k >> i) & 1) % UInt8
            end
            for side in 0:1
                v = UInt32(0)
                for i in 23:-1:0
                    v = (v << 1) | tmp32[perm[i + 24 * side + 1]]
                end
                SPE[j + 1, tableno + 1, side + 1] = bsd_to_six_bit(v)
            end
        end
    end
    return bsd_des_tables(a64toi, PC1ROT, PC2ROT, IE3264, SPE, CF6464)
end

# ORIGINAL (S13CLIBC): (2), the tables of this process.
# The tables `bsd_init_des` builds.
const bsd_des = bsd_init_des()

# PORT: bsd-crypt.c des_setkey as bsd_des_setkey
# Only the low half of a key schedule entry is masked (the upper four rows of `PC2` have no padding bits).
"The 16 entry key schedule of the 8 byte `key` (bsd-crypt.c `des_setkey`)."
function bsd_des_setkey(key::UInt64)::NTuple{16, UInt64}
    mask = ~UInt64(0x03030303)
    K = bsd_permute(key, bsd_des.PC1ROT, 8)
    KS = zeros(UInt64, 16)
    KS[1] = K & mask
    for i in 1:15
        K = bsd_permute(K, bsd_des.PC2ROT[bsd_Rotates[i + 1]], 8)
        KS[i + 1] = K & mask
    end
    return ntuple(i -> KS[i], Val(16))
end

# PORT: bsd-crypt.c des_cipher as bsd_des_cipher
# `SPTAB` reads the word at the byte offset `B.b[i]`, a multiple of 4: entry `B.b[i] >> 2`.
"Encrypt (`num_iter` >= 0) or decrypt the block `in_` under `KS`, perturbed by `salt` (bsd-crypt.c `des_cipher`)."
function bsd_des_cipher(
    KS::NTuple{16, UInt64}, in_::UInt64, salt::UInt32, num_iter::Int
)::UInt64
    SPE = bsd_des.SPE
    salt = bsd_to_six_bit(salt)                     # convert to 4*(6+2) format

    L0 = in_ % UInt32
    L1 = (in_ >> 32) % UInt32
    R0 = L0
    R1 = L1
    L0 &= 0x55555555
    L1 &= 0x55555555
    L0 = (L0 << 1) | L1                             # the even-numbered input bits
    R0 &= 0xaaaaaaaa
    R1 = (R1 >> 1) & 0x55555555
    L1 = R0 | R1                                    # the odd-numbered input bits
    B = UInt64(L0) | (UInt64(L1) << 32)
    L = bsd_permute(B, bsd_des.IE3264, 4)           # even bits
    R = bsd_permute(B >> 32, bsd_des.IE3264, 4)     # odd bits
    L0 = L % UInt32
    L1 = (L >> 32) % UInt32
    R0 = R % UInt32
    R1 = (R >> 32) % UInt32

    kp = 0
    ks_inc = 1
    if num_iter < 0                                 # decryption
        num_iter = -num_iter
        kp = 15
        ks_inc = -1
    end

    for _ in 1:num_iter
        for _ in 1:8
            for half in 1:2                         # CRUNCH(L, R) then CRUNCH(R, L)
                p0, p1, q0, q1 = half == 1 ? (L0, L1, R0, R1) : (R0, R1, L0, L1)
                k = (q0 ⊻ q1) & salt
                K = KS[kp + 1]
                b =
                    UInt64(k ⊻ q0 ⊻ (K % UInt32)) |
                    (UInt64(k ⊻ q1 ⊻ ((K >> 32) % UInt32)) << 32)
                kp += ks_inc
                for i in 0:7                        # DOXOR
                    n = Int((b >> (8 * i)) & 0xff) >> 2
                    p0 ⊻= SPE[n + 1, i + 1, 1]
                    p1 ⊻= SPE[n + 1, i + 1, 2]
                end
                if half == 1
                    L0, L1 = p0, p1
                else
                    R0, R1 = p0, p1
                end
            end
        end
        kp -= ks_inc * 16
        L0, L1, R0, R1 = R0, R1, L0, L1             # swap L and R
    end

    # store the encrypted (or decrypted) result
    L0 = ((L0 >> 3) & 0x0f0f0f0f) | ((L1 << 1) & 0xf0f0f0f0)
    L1 = ((R0 >> 3) & 0x0f0f0f0f) | ((R1 << 1) & 0xf0f0f0f0)
    return bsd_permute(UInt64(L0) | (UInt64(L1) << 32), bsd_des.CF6464, 8)
end

# PORT: bsd-crypt.c crypt as bsd_crypt
# DIVERGES: (3), (4). A byte at or past the end of `setting` is its NUL.
"The `setting`'s two salt characters followed by the encryption of zeroes under `key` (bsd-crypt.c `crypt`)."
function bsd_crypt(key::Vector{UInt8}, setting::Vector{UInt8})::Vector{UInt8}
    keyblock = UInt64(0)
    at = 1
    for i in 0:7
        t = at <= length(key) ? (2 * Int(key[at])) : 0
        t != 0 && (at += 1)
        keyblock |= UInt64(t & 0xff) << (8 * i)
    end
    KS = bsd_des_setkey(keyblock)

    encp = zeros(UInt8, 13)
    num_iter = 25
    salt_size = 2
    salt = UInt32(0)
    for i in (salt_size - 1):-1:0
        t = i < length(setting) ? setting[i + 1] : 0x00
        t == 0x00 && (t = UInt8('.'))
        encp[i + 1] = t
        salt = (salt << 6) | bsd_des.a64toi[Int(t) + 1]
    end
    rsltblock = bsd_des_cipher(KS, UInt64(0), salt, num_iter)   # constdatablock

    # encode the 64 bits of cipher result
    b = (n::Int) -> Int((rsltblock >> (8 * n)) & 0xff)
    o = salt_size
    for at0 in (0, 3)
        i = (((b(at0) << 8) | b(at0 + 1)) << 8) | b(at0 + 2)
        for n in 3:-1:0
            encp[o + n + 1] = bsd_itoa64[(i & 0x3f) + 1]
            i >>= 6
        end
        o += 4
    end
    i = ((b(6) << 8) | b(7)) << 2
    for n in 2:-1:0
        encp[o + n + 1] = bsd_itoa64[(i & 0x3f) + 1]
        i >>= 6
    end
    return encp
end
