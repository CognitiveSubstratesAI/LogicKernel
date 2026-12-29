# ORIGINAL: S13DIVSSL's mutant list — no swipl-devel counterpart.
# tools/mutants/S13DIVSSL.py — the mutation battery of S13DIVSSL (packages/ssl against its C). Format:
# tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13divssl_wb.jl"]
CCRY = ["test/library/test_s13ccry_swipl.jl"]
SSLT = ["test/library/test_s13sslt_wb.jl"]
TARGETS = T + CCRY + SSLT
CORE = "packages/ssl/ssl4pl.jl"
CRYPTO = "packages/ssl/crypto4pl.jl"
BF = "packages/ssl/crypt_blowfish.jl"
LIB = "packages/ssl/cryptolib.jl"

MUTANTS = [
    dict(id="DIVSSL-1 load_crl/2 keeps its stream locked", file=CORE, targets=T,
         old='    PL_release_stream(ld, stream)\n\n    if crl == C_NULL', new='\n    if crl == C_NULL'),
    dict(id="DIVSSL-2 load_certificate/2 keeps its stream locked", file=CORE, targets=T,
         old='    PL_release_stream(ld, stream)\n\n    if x509 == C_NULL', new='\n    if x509 == C_NULL'),
    dict(id="DIVSSL-3 crypto_set_debug/1 sets the level of ssl4pl", file=CRYPTO, targets=T,
         old='    ssl_set_debug(l, crypto_debug_level)', new='    ssl_set_debug(l)'),
    dict(id="DIVSSL-4 the first certificate file that exists", file=CORE, targets=T,
         old='        ispath(f) && (name = f)', new='        ispath(f) && return f'),
    dict(id="DIVSSL-5 the default cost of a salt is 4", file=BF, targets=T,
         old='    count == 0 && (count = 5)', new='    count == 0 && (count = 4)'),
    dict(id="DIVSSL-6 a refused hash may equal its setting", file=BF, targets=T,
         old="        (output[2] = UInt8('1'))", new="        (output[2] = UInt8('0'))"),
    dict(id="DIVSSL-7 the messages of the RSA predicates go by the level of ssl4pl", file=CRYPTO, targets=T,
         old='    ssl_deb(1, "Generating terms", crypto_debug_level)', new='    ssl_deb(1, "Generating terms")'),
    dict(id="DIVSSL-8 a failed encryption with the public key is not reported", file=CRYPTO, targets=T,
         old='        ctx, cipher, outsize, plain, plain_length\n    ) <= 0\n        ssl_deb(1, "Failure to encrypt!", crypto_debug_level)\n        ok = false\n    end\n    EVP_PKEY_CTX_free(ctx)\n    if !ok\n        EVP_PKEY_free(key)\n        raise_ssl_error(ld, ERR_get_error())\n        return FFALSE\n    end\n    ssl_deb(1, "encrypted bytes: $(outsize[])\\n", crypto_debug_level)',
         new='           ctx, cipher, outsize, plain, plain_length\n       ) <= 0\n'
             '        ssl_deb(1, "Failure to encrypt!", crypto_debug_level)\n    end\n'
             '    EVP_PKEY_CTX_free(ctx)\n    if !ok\n        EVP_PKEY_free(key)\n        raise_ssl_error(ld, ERR_get_error())\n'
             '        return FFALSE\n    end\n    ssl_deb(1, "encrypted bytes: $(outsize[])\\n", crypto_debug_level)'),
    dict(id="DIVSSL-9 the curves are registered before the hash contexts", file=CRYPTO, targets=T,
         old='    PL_register_blob_type(gd.atoms, crypto_hash_context_type)\n    PL_register_blob_type(gd.atoms, crypto_curve_type)\n',
         new='    PL_register_blob_type(gd.atoms, crypto_curve_type)\n    PL_register_blob_type(gd.atoms, crypto_hash_context_type)\n'),
    dict(id="DIVSSL-10 a decryption leaves the error queue as it is", file=CRYPTO, targets=T,
         old='    ccall((:ERR_clear_error, libcrypto), Cvoid, ())\n    ex = PL_new_term_ref(ld)', new='    ex = PL_new_term_ref(ld)'),
    dict(id="DIVSSL-11 a released handle stays in its table", file=CRYPTO, targets=T,
         old='        x = table[n]\n        table[n] = nothing\n', new='        x = table[n]\n'),
    dict(id="DIVSSL-12 a missing OpenSSL library is not reported", file=LIB, targets=CCRY,
         old='    PL_shared_object_op_error(ld, :open, msg, osf === nothing ? nothing : osf.definition)\n', new=''),
    dict(id="DIVSSL-13 the issuer of a CRL under another name", file=CORE, targets=SSLT,
         old='codeunits("issuer_name"), 1,', new='codeunits("issuername"), 1,'),
    dict(id="DIVSSL-14 the mode of the RSA calls is the other one (KILL test_s13divssl_wb: one pair of mode values)", file=CRYPTO, targets=T,
         old='const RSA_MODE = 0\n', new='const RSA_MODE = 1\n'),
]
