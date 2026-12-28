# ORIGINAL: S13SSL4's mutant list — no swipl-devel counterpart.
# tools/mutants/S13SSL4.py — the mutation battery of S13SSL4 (packages/ssl). Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13ssl4_swipl.jl"]
TARGETS = T
R = "packages/ssl/crypto4pl.jl"
B = "packages/ssl/crypt_blowfish.jl"

MUTANTS = [
    dict(id="SSL4-1 the self-test count bound", file=B, targets=T,
         old="retval = BF_crypt(key, setting, UInt32(16))", new="retval = BF_crypt(key, setting, UInt32(64))"),
    dict(id="SSL4-2 the key bug variant is ignored", file=B, targets=T,
         old="expanded[i] = bug == 0 ? tmp0 : tmp1", new="expanded[i] = tmp0"),
    dict(id="SSL4-3 one round key too few", file=B, targets=T,
         old="P[18] ⊻= salt[2]", new="P[18] ⊻= salt[1]"),
    dict(id="SSL4-4 24 bytes encoded", file=B, targets=T,
         old="reinterpret(UInt8, binary)), 23)", new="reinterpret(UInt8, binary)), 24)"),
    dict(id="SSL4-5 the private half of an RSA key without its factors", file=R, targets=T,
         old='OSSL_PARAM_BLD_push_BN(bld, "rsa-factor2", q)', new='OSSL_PARAM_BLD_push_BN(bld, "rsa-factor2", p)'),
    dict(id="SSL4-6 the Ed25519 key is read as X25519", file=R, targets=T,
         old="pkey = raw_key(ld, EVP_PKEY_ED25519, Seed, true)\n    pkey === nothing && return FFALSE\n    pub",
         new="pkey = raw_key(ld, EVP_PKEY_X25519, Seed, true)\n    pkey === nothing && return FFALSE\n    pub"),
    dict(id="SSL4-7 a bad Ed25519 signature is accepted", file=R, targets=T,
         old="rc == 1 && return FTRUE\n    if rc == 0 # invalid signature", new="(rc == 1 || rc == 0) && return FTRUE\n    if rc == 0 # invalid signature"),
    dict(id="SSL4-8 padding is off by default", file=R, targets=T,
         old="opts = parse_options(ld, options_t, EVP_MODE, Int(REP_UTF8), 1)\n    opts === nothing && return FFALSE\n    rep, padding = opts\n    authlen",
         new="opts = parse_options(ld, options_t, EVP_MODE, Int(REP_UTF8), 0)\n    opts === nothing && return FFALSE\n    rep, padding = opts\n    authlen"),
    dict(id="SSL4-9 the tag is not set for decryption", file=R, targets=T,
         old="ctx, EVP_CTRL_AEAD_SET_TAG, authlen, authtag", new="ctx, EVP_CTRL_AEAD_GET_TAG, authlen, authtag"),
    dict(id="SSL4-10 an unknown digest is SHA-1", file=R, targets=T,
         old='PL_domain_error(ld, "digest_type", t)\n    return nothing', new='return NID_sha1'),
    dict(id="SSL4-AEAD no cipher is an AEAD cipher", file=R, targets=T,
         old="const EVP_CIPH_FLAG_AEAD_CIPHER = Int(0x200000)", new="const EVP_CIPH_FLAG_AEAD_CIPHER = Int(0x100000)"),
]
