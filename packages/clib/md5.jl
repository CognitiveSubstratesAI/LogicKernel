# UPSTREAM: swipl-devel packages/clib/md54pl.c @ 1bf95202fc6b
# UPSTREAM: swipl-devel packages/clib/md5.c @ 1bf95202fc6b
# CLASS: code
# COPYRIGHT: Copyright (c)  2015, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# Third-party: Copyright (C) 1999, 2000, 2002 Aladdin Enterprises.  All rights reserved. (md5.c)
#
# S13CHASH: the foreign half of library(md5): `md5_hash/3` (md54pl.c) and the MD5 of md5.c (RFC 1321), registered
# by `install_md54pl` when `use_foreign_library(foreign(md54pl))` runs.
#
# md5.c's licence ("as-is", no warranty; use and redistribution allowed for any purpose, the origin not to be
# misrepresented, altered source versions marked as such, the notice kept): THIS IS AN ALTERED (Julia) VERSION of
# L. Peter Deutsch's (ghost@aladdin.com) independent implementation of MD5.
#
# DIVERGES (named once here, cited by the functions):
#   (0) packages/semweb/md5.c is the same code (`md5_init`, `md5_append`, `md5_finish`, `md5_process`): library
#       `semweb` uses these definitions;
#   (1) Julia's standard libraries carry no MD5: the arithmetic is md5.c's, its sixteen `SET` lines per round
#       written as a loop over the table of `(k, s)` pairs (`T_i` is `md5_T[i]`);
#   (2) the block's words are assembled from bytes (md5.c's `BYTE_ORDER >= 0` branch), on every host;
#   (3) varargs registration on the static-extension route (see files.jl (2), (5));
#   (4) `ATOM_utf8` and `ATOM_octet` are compared by name where they are used, not cached by the installer.

# PORT: md5.c md5_state_t
# DIVERGES: a mutable struct of vectors (C arrays).
"The state of an MD5 computation: the message length in bits (low, high), the digest buffer and the pending bytes."
mutable struct md5_state_t
    count::Vector{UInt32}
    abcd::Vector{UInt32}
    buf::Vector{UInt8}
    md5_state_t() = new(zeros(UInt32, 2), zeros(UInt32, 4), zeros(UInt8, 64))
end

# PORT: md5.c T1 as md5_T
"md5.c's constants `T1`..`T64`."
const md5_T = (
    0xd76aa478, 0xe8c7b756, 0x242070db, 0xc1bdceee, 0xf57c0faf, 0x4787c62a,
    0xa8304613, 0xfd469501, 0x698098d8, 0x8b44f7af, 0xffff5bb1, 0x895cd7be,
    0x6b901122, 0xfd987193, 0xa679438e, 0x49b40821, 0xf61e2562, 0xc040b340,
    0x265e5a51, 0xe9b6c7aa, 0xd62f105d, 0x02441453, 0xd8a1e681, 0xe7d3fbc8,
    0x21e1cde6, 0xc33707d6, 0xf4d50d87, 0x455a14ed, 0xa9e3e905, 0xfcefa3f8,
    0x676f02d9, 0x8d2a4c8a, 0xfffa3942, 0x8771f681, 0x6d9d6122, 0xfde5380c,
    0xa4beea44, 0x4bdecfa9, 0xf6bb4b60, 0xbebfbc70, 0x289b7ec6, 0xeaa127fa,
    0xd4ef3085, 0x04881d05, 0xd9d4d039, 0xe6db99e5, 0x1fa27cf8, 0xc4ac5665,
    0xf4292244, 0x432aff97, 0xab9423a7, 0xfc93a039, 0x655b59c3, 0x8f0ccc92,
    0xffeff47d, 0x85845dd1, 0x6fa87e4f, 0xfe2ce6e0, 0xa3014314, 0x4e0811a1,
    0xf7537e82, 0xbd3af235, 0x2ad7d2bb, 0xeb86d391
)

# PORT: md5.c SET as md5_KS
# DIVERGES: (1) the `(k, s)` of each of the 64 `SET` lines, in md5.c's order.
"The word index `k` and the rotation `s` of each step of the four rounds."
const md5_KS = (
    (0, 7), (1, 12), (2, 17), (3, 22), (4, 7), (5, 12), (6, 17), (7, 22),
    (8, 7), (9, 12), (10, 17), (11, 22), (12, 7), (13, 12), (14, 17), (15, 22),
    (1, 5), (6, 9), (11, 14), (0, 20), (5, 5), (10, 9), (15, 14), (4, 20),
    (9, 5), (14, 9), (3, 14), (8, 20), (13, 5), (2, 9), (7, 14), (12, 20),
    (5, 4), (8, 11), (11, 16), (14, 23), (1, 4), (4, 11), (7, 16), (10, 23),
    (13, 4), (0, 11), (3, 16), (6, 23), (9, 4), (12, 11), (15, 16), (2, 23),
    (0, 6), (7, 10), (14, 15), (5, 21), (12, 6), (3, 10), (10, 15), (1, 21),
    (8, 6), (15, 10), (6, 15), (13, 21), (4, 6), (11, 10), (2, 15), (9, 21)
)

# PORT: md5.c md5_process
# DIVERGES: (1), (2). The block is `data[off+1:off+64]`.
"Digest one 64-byte block (md5.c)."
function md5_process(pms::md5_state_t, data::Vector{UInt8}, off::Int)::Nothing
    X = ntuple(Val(16)) do i
        j = off + 4 * (i - 1)
        UInt32(data[j + 1]) | (UInt32(data[j + 2]) << 8) | (UInt32(data[j + 3]) << 16) |
        (UInt32(data[j + 4]) << 24)
    end
    a, b, c, d = pms.abcd[1], pms.abcd[2], pms.abcd[3], pms.abcd[4]
    for i in 1:64
        k, s = md5_KS[i]
        f = if i <= 16
            (b & c) | (~b & d)                  # F(x, y, z)
        elseif i <= 32
            (b & d) | (c & ~d)                  # G
        elseif i <= 48
            b ⊻ c ⊻ d                           # H
        else
            c ⊻ (b | ~d)                        # I
        end
        t = a + f + X[k + 1] + md5_T[i]
        a, b, c, d = d, b + bitrotate(t, s), b, c
    end
    pms.abcd[1] += a
    pms.abcd[2] += b
    pms.abcd[3] += c
    pms.abcd[4] += d
    return nothing
end

# PORT: md5.c md5_init
"Initialize the state (md5.c)."
function md5_init(pms::md5_state_t)::Nothing
    pms.count[1] = pms.count[2] = 0x00000000
    pms.abcd[1] = 0x67452301
    pms.abcd[2] = 0xefcdab89
    pms.abcd[3] = 0x98badcfe
    pms.abcd[4] = 0x10325476
    return nothing
end

# PORT: md5.c md5_append
# DIVERGES: the message is `data[1:nbytes]`; `p` is an offset into it.
"Append `nbytes` bytes of `data` to the message (md5.c)."
function md5_append(pms::md5_state_t, data::Vector{UInt8}, nbytes::Int)::Nothing
    p = 0
    left = nbytes
    offset = Int((pms.count[1] >> 3) & 63)
    nbits = (nbytes << 3) % UInt32

    nbytes <= 0 && return nothing

    pms.count[2] += (nbytes >> 29) % UInt32
    pms.count[1] += nbits
    if pms.count[1] < nbits
        pms.count[2] += 0x00000001
    end

    if offset != 0
        n = offset + nbytes > 64 ? 64 - offset : nbytes
        copyto!(pms.buf, offset + 1, data, p + 1, n)    # memcpy(pms->buf + offset, p, copy)
        offset + n < 64 && return nothing
        p += n
        left -= n
        md5_process(pms, pms.buf, 0)
    end

    while left >= 64
        md5_process(pms, data, p)
        p += 64
        left -= 64
    end

    if left != 0
        copyto!(pms.buf, 1, data, p + 1, left)          # memcpy(pms->buf, p, left)
    end
    return nothing
end

# PORT: md5.c md5_finish
# DIVERGES: returns the 16 bytes of the digest where md5.c fills the caller's array.
"Finish the message and return its digest (md5.c)."
function md5_finish(pms::md5_state_t)::Vector{UInt8}
    pad = zeros(UInt8, 64)
    pad[1] = 0x80
    data = UInt8[(pms.count[(i >> 2) + 1] >> ((i & 3) << 3)) % UInt8 for i in 0:7]
    md5_append(
        pms, pad, Int(((0x00000037 - (pms.count[1] >> 3)) & 0x0000003f) + 0x00000001)
    )
    md5_append(pms, data, 8)
    return UInt8[(pms.abcd[(i >> 2) + 1] >> ((i & 3) << 3)) % UInt8 for i in 0:15]
end

# PORT: md54pl.c md5_option_specs
"The options of `md5_hash/3` (md54pl.c)."
const md5_option_specs = (PL_option_t(:encoding, OPT_TERM),)

# PORT: md54pl.c md5_options
# DIVERGES: returns the representation flag (`optval.encoding`), or `nothing` with the error raised; (4).
"Scan the options of `md5_hash/3`: `encoding(utf8)` (default) or `encoding(octet)` (md54pl.c)."
function md5_options(
    ld::PL_local_data{T}, options::term_t
)::Union{Nothing, UInt32} where {T}
    vals = PL_scan_options(ld, options, 0, "md5_option", md5_option_specs)
    vals === nothing && return nothing
    v = vals[1]
    v === nothing && return REP_UTF8
    encoding = v::Int
    a = PL_get_atom_ex(ld, encoding)
    a === nothing && return nothing
    name = _atom_name(a)
    name == "utf8" && return REP_UTF8
    name == "octet" && return REP_ISO_LATIN_1
    PL_domain_error(ld, "encoding", encoding)
    return nothing
end

# PORT: md54pl.c md5_unify_digest
"Unify `t` with the atom of the 32 hexadecimal digits of `digest` (md54pl.c)."
function md5_unify_digest(
    ld::PL_local_data{T}, t::term_t, digest::Vector{UInt8}
)::Bool where {T}
    hex_output = Vector{UInt8}(undef, 16 * 2)
    hexd = codeunits("0123456789abcdef")
    for di in 1:16
        hex_output[2 * di - 1] = hexd[((digest[di] >> 4) & 0x0f) + 1]
        hex_output[2 * di] = hexd[(digest[di] & 0x0f) + 1]
    end
    return PL_unify_atom_nchars(ld, t, 16 * 2, hex_output)
end

# PORT: md54pl.c md5_hash as pl_md5_hash3_va
# (PL_register_foreign("md5_hash", 3, md5_hash, 0))
# DIVERGES: (3) varargs.
"`md5_hash(+Data, -Hash, +Options)`: the MD5 digest of the text `Data` (md54pl.c)."
function pl_md5_hash3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    from = PL__t0
    md5 = PL__t0 + 1
    options = PL__t0 + 2

    encoding = md5_options(ld, options)
    encoding === nothing && return FFALSE
    r = PL_get_nchars(ld, from, CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION | encoding)
    r === nothing && return FFALSE
    datalen, data = r

    state = md5_state_t()
    md5_init(state)
    md5_append(state, data, datalen)
    digest = md5_finish(state)

    return md5_unify_digest(ld, md5, digest) ? FTRUE : FFALSE
end

# PORT: md54pl.c install_md54pl as clib_md5_extension
# DIVERGES: (3) the table of the static-extension route (see unix.jl (3)).
"md54pl.c's registration table."
const clib_md5_extension = (PL_extension("md5_hash", 3, pl_md5_hash3_va, PL_FA_VARARGS),)

# PORT: md54pl.c install_md54pl
# DIVERGES: (3) binds each predicate into `m` at `_EXT_MD5_FIRST + k` (src/pl-ext.jl).
"Register the predicates of library(md5) in the module `m` (md54pl.c `install_md54pl`)."
function install_md54pl(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(clib_md5_extension)
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, _EXT_MD5_FIRST + k, e.flags)
    end
    return nothing
end
