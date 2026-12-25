# ORIGINAL: (S13DIVSSL) white-box tests of packages/ssl where it had not yet what ssl4pl.c, cryptolib.c or
# crypt_blowfish.c do. No key and no certificate is needed. NOT RUN when written (edit-only).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _DVS = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh database: its global and local data."
function _dvs_db()
    gd = LK.PL_global_data{_DVS}()
    return gd, LK.PL_local_data{_DVS}(gd)
end

"`writeq` of the formal of the pending exception, which is cleared; `nothing` where none is pending."
function _dvs_formal(ld)
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    formal = LK.PL_new_term_ref(ld)
    LK.PL_get_arg(ld, 1, ex, formal)
    s = String(copy(LK.PL_get_chars(ld, formal, UInt32(LK.CVT_WRITEQ))))
    LK.PL_clear_exception(ld)
    return s
end

"An input stream on `text` and a term that names it."
function _dvs_input(ld, text::String)
    bytes = Vector{UInt8}(codeunits(text))
    # as open_string/2 (pl-string.c) opens it: libcrypto seeks back to the start when a decoder fails, and a stream without
    # a seek function (Sopen_text) is in error then. swipl 10.1.20 on open_string("no key\n", S) has the errors below.
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(bytes)
    s = LK.Sopenmem(ld, bufp, Ref(length(bytes)), "rF")
    s.encoding = LK.ENC_ISO_LATIN_1
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_stream(ld, t, s)
    return s, t
end

@testset "ssl4pl.c: the load predicates release their stream ($LK_TERM_IMPL)" begin
    _, ld = _dvs_db()
    out = LK.PL_new_term_ref(ld)
    password = LK.PL_new_term_ref(ld)
    LK.PL_put_atom_chars(ld, password, codeunits("x"))

    s, t = _dvs_input(ld, "no key\n")
    @test LK.pl_load_public_key(ld, t, out) == LK.FFALSE
    @test startswith(something(_dvs_formal(ld), ""), "permission_error(read,key,")
    @test s.locks == 0

    s, t = _dvs_input(ld, "no key\n")
    @test LK.pl_load_private_key(ld, t, password, out) == LK.FFALSE
    @test startswith(something(_dvs_formal(ld), ""), "permission_error(read,key,")
    @test s.locks == 0

    s, t = _dvs_input(ld, "no list\n")
    @test LK.pl_load_crl(ld, t, out) == LK.FFALSE
    @test _dvs_formal(ld) === nothing
    @test s.locks == 0

    s, t = _dvs_input(ld, "no certificate\n")
    @test LK.pl_load_certificate(ld, t, out) == LK.FFALSE
    @test startswith(something(_dvs_formal(ld), ""), "ssl_error(")
    @test s.locks == 0
end

@testset "crypt_blowfish.c: the salt generator" begin
    input = collect(UInt8, 0xf0:0xff)
    salt(prefix, count) = LK._crypt_gensalt_blowfish_rn(Vector{UInt8}(prefix), count, input)
    # what crypt_gensalt_rn() of libcrypt.so.1 (the same generator) gives for these 16 bytes
    @test String(salt("\$2a\$", 0)) == "\$2a\$05\$6NFw69Rz7td28dp59N189u"
    @test String(salt("\$2b\$", 4)) == "\$2b\$04\$6NFw69Rz7td28dp59N189u"
    @test String(salt("\$2y\$", 31)) == "\$2y\$31\$6NFw69Rz7td28dp59N189u"
    @test salt("\$2b\$", 3) === nothing
    @test salt("\$2b\$", 32) === nothing
    @test salt("\$2x\$", 5) === nothing
    @test salt("\$1", 5) === nothing
    @test LK._crypt_gensalt_blowfish_rn(Vector{UInt8}("\$2b\$"), 5, input[1:15]) === nothing
    # the setting is one the hash takes
    setting = salt("\$2b\$", 4)
    hash = LK._crypt_blowfish_rn(Vector{UInt8}("secret"), setting)
    @test hash !== nothing && hash[1:(length(setting) - 1)] == setting[1:(end - 1)]
end

@testset "crypt_blowfish.c: the text of a refused hash" begin
    magic(setting, size) = LK._crypt_output_magic(Vector{UInt8}(setting), size)
    @test String(magic("\$2x\$", 61)) == "*0"
    @test String(magic("*0", 61)) == "*1"
    @test String(magic("*1", 61)) == "*0"
    @test magic("*0", 2) === nothing
end

@testset "cryptolib.c: ssl4pl and crypto4pl have a debug level each ($LK_TERM_IMPL)" begin
    _, ld = _dvs_db()
    t = LK.PL_new_term_ref(ld)
    ssl, crypto = LK.ssl_debug_level[], LK.crypto_debug_level[]
    try
        LK.ssl_debug_level[] = LK.crypto_debug_level[] = 0
        LK.PL_put_integer(ld, t, 3)
        @test LK.crypto_set_debug(ld, t) == LK.FTRUE
        @test (LK.ssl_debug_level[], LK.crypto_debug_level[]) == (0, 3)
        LK.PL_put_integer(ld, t, 2)
        @test LK.pl_ssl_debug(ld, t) == LK.FTRUE
        @test (LK.ssl_debug_level[], LK.crypto_debug_level[]) == (2, 3)
    finally
        LK.ssl_debug_level[] = ssl
        LK.crypto_debug_level[] = crypto
    end
end

@testset "CMakeLists.txt: the certificate file of the system" begin
    default = "/etc/ssl/certs/ca-certificates.crt"
    mktempdir() do dir
        a, b, none = joinpath(dir, "a.pem"),
        joinpath(dir, "b.pem"),
        joinpath(dir, "none.pem")
        write(a, "")
        write(b, "")
        @test LK.configure_system_cacert_filename((none,)) == default
        @test LK.configure_system_cacert_filename((a, none)) == a
        @test LK.configure_system_cacert_filename((a, b, none)) == b       # the last that exists
    end
    @test LK.SYSTEM_CACERT_FILENAME in (default, LK.CERT_CANDIDATES...)
end

@testset "crypto4pl.c: the calls at the end of the library" begin
    @test LK.crypto_lib_init()
    @test LK.crypto_lib_exit() == 0
    @test LK.uninstall_crypto4pl() === nothing
end

"What `f` prints on Julia's `stderr`."
function _dvs_stderr(f)
    return mktemp() do path, io
        redirect_stderr(f, io)
        flush(io)
        read(path, String)
    end
end

# crypto4pl.c 1420-1742: the messages in the C's order. Some of its formats end in a newline and some do not.
@testset "crypto4pl.c: the debug messages of the RSA predicates ($LK_TERM_IMPL)" begin
    _, ld = _dvs_db()
    # two Mersenne primes: a key of 1128 bits, that is 141 bytes, made here
    p, q, e = big(2)^607 - 1, big(2)^521 - 1, big(65537)
    n, d = p * q, invmod(e, lcm(p - 1, q - 1))
    hex(x) = "'" * string(x; base=16) * "'"
    parts = (n, e, d, p, q, mod(d, p - 1), mod(d, q - 1), invmod(q, p))
    function term(text::String)
        t = LK.PL_new_term_ref(ld)
        @test LK.PL_put_term_from_chars(ld, t, UInt32(LK.REP_UTF8), -1, codeunits(text))
        return t
    end
    private = term("private_key(rsa(" * join(map(hex, parts), ",") * "))")
    public = term("public_key(rsa(" * join(map(hex, parts[1:2]), ",") * ",-,-,-,-,-,-))")
    hello, none, long = term("hello"), term("[]"), term("'" * "x"^142 * "'")
    text(t) = String(copy(LK.PL_get_chars(ld, t, UInt32(LK.CVT_STRING))))
    said(msgs...) = join(("Debug: " * m for m in msgs))

    level = LK.crypto_debug_level[]
    try
        LK.crypto_debug_level[] = 1
        c, r = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
        out = _dvs_stderr() do
            @test LK.pl_rsa_public_encrypt(ld, public, hello, c, none) == LK.FTRUE
        end
        @test out == said(
            "Generating terms", "Collecting plaintext", "Output size is going to be 141\n",
            "Allocated 141 bytes for ciphertext\n", "encrypted bytes: 141\n", "Freeing RSA",
            "Assembling plaintext", "Freeing plaintext", "Done"
        )
        out = _dvs_stderr() do
            @test LK.pl_rsa_private_decrypt(ld, private, c, r, none) == LK.FTRUE
        end
        decrypted = said(
            "Output size is going to be 141", "Allocated 141 bytes for plaintext",
            "decrypted bytes: 5", "Freeing RSA", "Assembling plaintext",
            "Freeing plaintext", "Done"
        )
        @test out == decrypted
        @test text(r) == "hello"

        c, r = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
        out = _dvs_stderr() do
            @test LK.pl_rsa_private_encrypt(ld, private, hello, c, none) == LK.FTRUE
        end
        @test out == said(
            "Output size is going to be 141", "Allocated 141 bytes for ciphertext",
            "encrypted bytes: 141", "Freeing RSA", "Assembling plaintext", "Freeing cipher",
            "Done"
        )
        out = _dvs_stderr() do
            @test LK.pl_rsa_public_decrypt(ld, public, c, r, none) == LK.FTRUE
        end
        @test out == decrypted
        @test text(r) == "hello"

        # 142 bytes are more than the key takes
        for (f, key, failure) in (
            (LK.pl_rsa_public_encrypt, public, "Failure to encrypt!"),
            (LK.pl_rsa_private_encrypt, private, "Failure to encrypt!"),
            (LK.pl_rsa_private_decrypt, private, "Failure to decrypt!"),
            (LK.pl_rsa_public_decrypt, public, "Failure to decrypt!")
        )
            out = _dvs_stderr() do
                @test f(ld, key, long, LK.PL_new_term_ref(ld), none) == LK.FFALSE
            end
            @test endswith(out, said(failure))
            @test startswith(something(_dvs_formal(ld), ""), "ssl_error(")
        end

        # nothing is said at level 0
        LK.crypto_debug_level[] = 0
        out = _dvs_stderr() do
            LK.pl_rsa_public_encrypt(ld, public, hello, LK.PL_new_term_ref(ld), none)
        end
        @test out == ""
    finally
        LK.crypto_debug_level[] = level
    end
end

# crypto4pl.c 2436-2437: the types are registered when the library is loaded, the hash contexts first. The rank decides
# the standard order of blobs of two types.
@testset "crypto4pl.c: install_crypto4pl registers the blob types ($LK_TERM_IMPL)" begin
    gd, ld = _dvs_db()
    @test LK._blob_registration(gd.atoms, LK.crypto_hash_context_type) === nothing
    @test LK._blob_registration(gd.atoms, LK.crypto_curve_type) === nothing
    LK.install_crypto4pl(gd, ld, LK.MODULE_user(gd))
    context = LK._blob_registration(gd.atoms, LK.crypto_hash_context_type)
    curve = LK._blob_registration(gd.atoms, LK.crypto_curve_type)
    @test context !== nothing && curve !== nothing
    @test curve.rank == context.rank - 1
end

# crypto4pl.c 1934: after a decryption `ERR_print_errors_fp(stderr)` prints what is queued and empties the queue.
@testset "crypto4pl.c: a decryption prints the queued errors ($LK_TERM_IMPL)" begin
    _, ld = _dvs_db()
    function term(text::String)
        t = LK.PL_new_term_ref(ld)
        @test LK.PL_put_term_from_chars(ld, t, UInt32(LK.REP_UTF8), -1, codeunits(text))
        return t
    end
    algorithm, key, none = term("'aes-128-cbc'"), term("'0123456789abcdef'"), term("[]")
    plain, no_tag = term("hello"), term("-1")
    cipher, tag = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    @test LK.pl_crypto_data_encrypt(
        ld, plain, algorithm, key, key, no_tag, tag, cipher, none
    ) == LK.FTRUE
    function decrypt()
        r = LK.PL_new_term_ref(ld)
        out = _dvs_stderr() do
            @test LK.pl_crypto_data_decrypt(
                ld, cipher, algorithm, key, key, tag, r, none
            ) == LK.FTRUE
        end
        @test String(copy(LK.PL_get_chars(ld, r, UInt32(LK.CVT_STRING)))) == "hello"
        return out
    end
    while LK.ERR_get_error() != 0                   # what an earlier test left
    end
    @test decrypt() == ""
    # a curve that does not exist: libcrypto queues an error
    @test ccall((:EC_GROUP_new_by_curve_name, LK.libcrypto), Ptr{Cvoid}, (Cint,), 0) ==
        C_NULL
    out = decrypt()
    @test contains(out, "unknown group") && endswith(out, "\n")
    @test LK.ERR_get_error() == 0
    @test decrypt() == ""
end

@testset "crypto4pl.c: a blob's number is its own, whichever thread makes it" begin
    table = Union{Nothing, LK.AbstractSfilter}[]
    curve() = LK.PL_CRYPTO_CURVE(C_NULL, C_NULL, LK.word(0))
    made = [curve() for _ in 1:2000]
    numbers = zeros(Int, length(made))
    @sync for part in Iterators.partition(eachindex(made), 250)
        Threads.@spawn for i in part
            numbers[i] = LK.crypto_handle_add!(table, made[i])
        end
    end
    @test sort(numbers) == eachindex(made)
    @test all(i -> LK.crypto_handle(table, numbers[i]) === made[i], eachindex(made))
    @test LK.crypto_handle_release!(table, numbers[7]) === made[7]
    @test LK.crypto_handle(table, numbers[7]) === nothing
    @test LK.crypto_handle_release!(table, numbers[7]) === nothing
end

# ssl4pl.c and crypto4pl.c each have `enum { RSA_MODE, EVP_MODE }`; both files share one module here, so there is one definition
@testset "crypto4pl.c, ssl4pl.c: one pair of mode values" begin
    @test LK.RSA_MODE === 0 && LK.EVP_MODE === 1
    @test LK.RSA_MODE isa LK.crypt_mode_t && LK.EVP_MODE isa LK.crypt_mode_t
end
