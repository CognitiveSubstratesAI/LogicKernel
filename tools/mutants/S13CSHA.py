# ORIGINAL: S13CSHA's mutant list — no swipl-devel counterpart.
# tools/mutants/S13CSHA.py — the mutation battery of S13CSHA (library(sha): packages/clib/sha4pl.c, sha1/sha1.c,
# sha2.c, hmac.c, the ERR_DOMAIN part of error.c, its static-extension entry). Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13csha_swipl.jl"]
TARGETS = T
S = "packages/clib/sha.jl"
E = "packages/clib/error.jl"
L = "src/pl-load.jl"

MUTANTS = [
    dict(id="SH-L1 library(sha) is no static extension", file=L, targets=T,
         old=' ("sha4pl", install_sha4pl),', new=''),
    dict(id="SH-1 sha1 takes maj for ch", file=S, targets=T,
         old='(d ⊻ (b & (c ⊻ d))), 0x5a827999', new='((b & c) | (d & (b ⊻ c))), 0x5a827999'),
    dict(id="SH-2 sha1 one block too early for the length", file=S, targets=T,
         old='if i > 64 - 9                                               # no room for the length',
         new='if i > 64 - 8                                               # no room for the length'),
    dict(id="SH-3 sha224 answers 32 bytes' family start", file=S, targets=T,
         old='ctx.hash[i] = sha_i224[i]', new='ctx.hash[i] = sha_i256[i]'),
    dict(id="SH-4 sha384 starts as sha512", file=S, targets=T,
         old='ctx.hash[i] = sha_i384[i]', new='ctx.hash[i] = sha_i512[i]'),
    dict(id="SH-5 sha512 pads as if 8 length bytes", file=S, targets=T,
         old='if i > 128 - 17', new='if i > 128 - 9'),
    dict(id="SH-H1 hmac opad is wrong", file=S, targets=T,
         old='cx.key[i] ⊻= 0x36 ⊻ 0x5c', new='cx.key[i] ⊻= 0x5c'),
    dict(id="SH-H2 hmac does not hash a long key", file=S, targets=T,
         old='if Int(cx.klen) + key_len > 64 ', new='if Int(cx.klen) + key_len > 4096 '),
    dict(id="SH-C1 the context drops its count", file=S, targets=T,
         old='out[11 + i] = (count >> (8 * i)) % UInt8', new='out[11 + i] = 0x00'),
    dict(id="SH-C2 a bad context only fails", file=S, targets=T,
         old='    if c === nothing                                            # bad_context:\n',
         new='    c === nothing && return FFALSE\n    if c === nothing\n'),
    dict(id="SH-O1 octet means utf8", file=S, targets=T,
         old='            encoding_flag = REP_ISO_LATIN_1\n', new='            encoding_flag = REP_UTF8\n'),
    dict(id="SH-E1 the domain error carries no message", file=E, targets=T,
         old='    # the type or the domain, then the shared tail\n    return _clib_raise(ld, fid, except, formal, swi, pred, arity, msg)\n',
         new='    # the type or the domain, then the shared tail\n    return _clib_raise(ld, fid, except, formal, swi, pred, arity, "")\n'),
]
