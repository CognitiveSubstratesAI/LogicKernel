# ORIGINAL: S13SSL1's mutant list — no swipl-devel counterpart.
# tools/mutants/S13SSL1.py — the mutation battery of S13SSL1 (packages/ssl). Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13ssl1_swipl.jl"]
TARGETS = T
R = "packages/ssl/crypto4pl.jl"

MUTANTS = [
    dict(id="SSL1-1 the digest is SHA-256", file=R, targets=T,
         old="md = ccall((:EVP_sha512, libcrypto)", new="md = ccall((:EVP_sha256, libcrypto)"),
    dict(id="SSL1-2 one iteration", file=R, targets=T,
         old="iter % Cint, md,", new="Cint(1), md,"),
    dict(id="SSL1-3 the password is Latin-1", file=R, targets=T,
         old="ld, tpw, UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION | REP_UTF8)", new="ld, tpw, UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION)"),
    dict(id="SSL1-4 the salt may be a string", file=R, targets=T,
         old="salt = PL_get_nchars(ld, tsalt, UInt32(CVT_LIST))", new="salt = PL_get_nchars(ld, tsalt, UInt32(CVT_LIST | CVT_STRING))"),
    dict(id="SSL1-5 one random byte too few", file=R, targets=T,
         old="Int(REP_ISO_LATIN_1), len, bytes)", new="Int(REP_ISO_LATIN_1), max(len - 1, 0), bytes)"),
    dict(id="SSL1-6 the random bytes are not written", file=R, targets=T,
         old='buffer, len % Cint) == 0', new='buffer, Cint(0)) != 1'),
    dict(id="SSL1-7 a failed size check succeeds", file=R, targets=T,
         old="    len === nothing && return FFALSE\n", new="    len === nothing && return FTRUE\n"),
    dict(id="SSL1-8 half the digest", file="packages/ssl/crypto4pl.jl", targets=T,
         old="const PBKDF2_DIGEST_LEN = 64", new="const PBKDF2_DIGEST_LEN = 32"),
]

# S13SSL2: the hash contexts
MUTANTS += [
    dict(id="SSL2-1 the default algorithm is SHA-512", file=R, targets=T,
         old="result.algorithm = ccall((:EVP_sha256, libcrypto)", new="result.algorithm = ccall((:EVP_sha512, libcrypto)"),
    dict(id="SSL2-2 the HMAC key is dropped", file=R, targets=T,
         old="result.mac_key = key[2][1:key[1]]", new="result.mac_key = nothing"),
    dict(id="SSL2-3 the copy does not copy the digest state", file=R, targets=T,
         old="out.ctx, cin.ctx\n", new="out.ctx, out.ctx\n"),
    dict(id="SSL2-4 the data is Latin-1 by default", file=R, targets=T,
         old="result.encoding = Int(REP_UTF8)                                  # defaults",
         new="result.encoding = Int(REP_ISO_LATIN_1)"),
    dict(id="SSL2-5 no uninstantiation error", file=R, targets=T,
         old="return PL_uninstantiation_error(ld, tcontext)", new="return false"),
    dict(id="SSL2-6 an unknown algorithm is taken", file=R, targets=T,
         old="result.algorithm == C_NULL &&\n", new="result.algorithm != result.algorithm &&\n"),
]

# S13SSL2: the hash streams
MUTANTS += [
    dict(id="SSL2-7 what is read is not hashed", file=R, targets=T,
         old="crypto_hash_append(ctx, buf, rd)", new="nothing"),
    dict(id="SSL2-8 what is written is not hashed", file=R, targets=T,
         old="crypto_hash_append(ctx, mem[from:(from + size - 1)], size)", new="nothing"),
    dict(id="SSL2-9 the parent stream is always closed", file=R, targets=T,
         old="ctx.close_parent && (rc = Sclose(s))", new="rc = Sclose(s)"),
    dict(id="SSL2-10 any stream passes as a hash stream", file=R, targets=T,
         old="if !(ctx isa crypto_hash_context)", new="if ctx === nothing && false"),
]

# S13SSL2: HKDF
MUTANTS += [
    dict(id="SSL2-11 HKDF without the salt", file=R, targets=T,
         old="pctx, salt, saltlen % Cint", new="pctx, salt, Cint(0)"),
    dict(id="SSL2-12 HKDF without the info", file=R, targets=T,
         old="pctx, info, infolen % Cint", new="pctx, info, Cint(0)"),
    dict(id="SSL2-13 the HKDF key ignores the encoding", file=R, targets=T,
         old="ld, tkey, UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION | rep)\n", new="ld, tkey, UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION)\n"),
]
