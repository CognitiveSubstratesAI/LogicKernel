# ORIGINAL: S13CCRY's mutant list — no swipl-devel counterpart.
# tools/mutants/S13CCRY.py — the mutation battery of S13CCRY (library(crypt): packages/clib/crypt.c, md5passwd.c;
# library(hash_stream): packages/clib/hash_stream.c; their static-extension entries). Format: tools/mutate_drive.py's.
# NOT LISTED: the refusal when libcrypt cannot be opened (every test host has it).
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13ccry_swipl.jl"]
TARGETS = T
C = "packages/clib/crypt.jl"
P = "packages/clib/md5passwd.jl"
H = "packages/clib/hash_stream.jl"
L = "src/pl-load.jl"

MUTANTS = [
    dict(id="CR-L1 library(crypt) is no static extension", file=L, targets=T,
         old='("crypt", install_crypt),', new=''),
    dict(id="CR-L2 library(hash_stream) is no static extension", file=L, targets=T,
         old='("hashstream", install_hashstream)', new='("no_hashstream", install_hashstream)'),
    dict(id="CR-M1 the salt is not cut at 8 characters", file=P, targets=T,
         old='sp + 8\n', new='sp + 7\n'),
    dict(id="CR-M2 one round less", file=P, targets=T,
         old='for i in 0:999\n', new='for i in 0:998\n'),
    dict(id="CR-M3 the hash's last group swaps bytes", file=P, targets=T,
         old='md5_word(final, 4, 10, 5)', new='md5_word(final, 4, 5, 10)'),
    dict(id="CR-M4 the long password is not repeated", file=P, targets=T,
         old='        pl -= 16\n', new='        break\n'),
    dict(id="CR-C1 any $1$ password verifies", file=C, targets=T,
         old='return s2 == e ? FTRUE : FFALSE', new='return FTRUE'),
    dict(id="CR-C2 any crypt(3) password verifies", file=C, targets=T,
         old='return s2 !== nothing && s2 == e ? FTRUE : FFALSE', new='return FTRUE'),
    dict(id="CR-C9 a salt atom whose second byte is NUL is refused", file=C, targets=T,
         old='(length(t) == 1 || t[2] == 0x00)', new='length(crypt_cstring(t)) == 1'),
    dict(id="CR-C3 a character list gives codes", file=C, targets=T,
         old='                flags = PL_CHAR_LIST\n', new=''),
    dict(id="CR-C4 a code above 255 is taken", file=C, targets=T,
         old='0 <= i <= 255', new='0 <= i <= 256'),
    dict(id="CR-C5 the generated $1$ salt is short", file=C, targets=T,
         old='(slen = 3 + 8)', new='(slen = 3 + 7)'),
    dict(id="CR-C6 a passwd that is no text fails silently", file=C, targets=T,
         old='        pl_error(ld, CLIB_ERR_ARGTYPE, 1, passwd, "text"; pred="crypt", arity=2)\n', new=''),
    dict(id="CR-H1 what is read is not hashed", file=H, targets=T,
         old='        hash_append(ctx, buf, rd)\n', new=''),
    dict(id="CR-H2 what is written is not hashed", file=H, targets=T,
         old='    hash_append(ctx, mem[from:(from + size - 1)], size)\n', new=''),
    dict(id="CR-H3 the original stream is never closed", file=H, targets=T,
         old='    ctx.close_parent && (rc = Sclose(ctx.stream))\n', new=''),
    dict(id="CR-H4 close_parent is ignored", file=H, targets=T,
         old='vals[2] === nothing ? true : vals[2]::Bool', new='true'),
    dict(id="CR-H5 an unknown algorithm is md5", file=H, targets=T,
         old='    PL_domain_error(ld, "algorithm", t)\n    return nothing\n', new='    return HASH_ALGORITHM_MD5\n'),
    dict(id="CR-H6 the default algorithm is md5", file=H, targets=T,
         old='    algorithm = HASH_ALGORITHM_SHA1\n    if vals[1]', new='    algorithm = HASH_ALGORITHM_MD5\n    if vals[1]'),
    dict(id="CR-H7 a stream that is no hash stream is not named", file=H, targets=T,
         old='PL_domain_error(ld, "hash_stream", stream)', new='PL_domain_error(ld, "stream", stream)'),
]
