# UPSTREAM: swipl-devel packages/ssl/ssl4pl.c @ ce1078cfc035
# UPSTREAM: swipl-devel packages/ssl/cryptolib.c @ ce1078cfc035
# UPSTREAM: swipl-devel packages/ssl/ssl_applink.h @ ce1078cfc035
# CLASS: code
# COPYRIGHT: Copyright (c)  2004-2025, SWI-Prolog Foundation
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# Also (cryptolib.c): Copyright (c)  2004-2023, SWI-Prolog Solutions b.v.
# Also (ssl_applink.h): Copyright (c)  2023, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/ssl C port (Phase 1)
#
# S13SSL3: the first part of the foreign library ssl4pl (library(ssl)): the types, the term helpers, ASN.1 times,
# hashes, names and revocation lists, keys, certificate blobs, the load predicates and the certificate fields.
# libcrypto (OpenSSL 3) is reached through ccall as in crypto4pl.jl. Nothing in this file registers a predicate: the
# handshake is in ssl4pl_io.jl, the options in ssl4pl_config.jl, the predicates on contexts and streams in
# ssl4pl_preds.jl and the install function (`install_ssl4pl`) in ssl4pl_install.jl.
#
# The differences from upstream, cited by number below:
# (1) the engine is an argument of everything that makes terms or raises errors.
# (2) the C statics (atoms, functors) do not exist: an atom or functor is made where it is used.
# (3) a `char *` of a structure is a byte vector, or `nothing` for NULL; Julia's collector owns it.
# (4) libcrypto is OpenSSL 3, so only the C's `USE_EVP_API` arms exist, and `HAVE_X509_CHECK_HOST` and
#     `HAVE_TIMEGM` hold.
# (5) a configuration is rooted in `PL_global_data.ssl_contexts` once for its `SSL_CTX` and once for its blob (the C's
#     `malloc`); the database is a field of it, for the callbacks libssl makes.
# `HAVE_SECURITY_SECURITY_H` (Apple's Security framework) is `Sys.isapple()`: `load_system_cacerts_keychain`, below.

# ── ssl_applink.h: the C library that a `FILE *` for libcrypto comes from ──
# On Windows a DLL may have a C library of its own, and a `FILE *` of one library is no `FILE *` of another. OpenSSL asks the main program for
# the file functions to use: the table its `OPENSSL_Applink` answers. A file for `PEM_read_X509` or `PEM_read_X509_CRL` is opened and closed with the
# functions of that table when the program has it, else with the C library's `fopen` and `fclose`. The header is compiled under
# `HAVE_OPENSSL_APPLINK_C`; the other systems have no such table, and `app_fopen` and `app_fclose` are `fopen` and `fclose` there.

# No upstream twin: `APPLINK_FCLOSE` and `APPLINK_FOPEN`, the places in the table (OpenSSL 3.0 ms/applink.c:19, :21).
const APPLINK_FCLOSE = 10
const APPLINK_FOPEN = 11

# ORIGINAL: the first half of `applink`, the table of the main program.
# Different from upstream: looked up at each call, where the C keeps `applink_done` and `applink_table`: the main program of a process does not change, and the
# port keeps no module-level state.
"The table of file functions that the main program offers OpenSSL, `C_NULL` when there is none."
function _applink_table()::Ptr{Ptr{Cvoid}}
    @static if Sys.iswindows()
        mod = ccall(
            (:GetModuleHandleW, "kernel32"), stdcall, Ptr{Cvoid}, (Ptr{UInt16},), C_NULL
        )
        f = ccall(
            (:GetProcAddress, "kernel32"), stdcall, Ptr{Cvoid}, (Ptr{Cvoid}, Cstring), mod,
            "OPENSSL_Applink"
        )
        f == C_NULL || return ccall(f, Ptr{Ptr{Cvoid}}, ())
    end
    return Ptr{Ptr{Cvoid}}(C_NULL)
end

# PORT: ssl_applink.h applink
"Entry `n` of the table of file functions, `C_NULL` without a table (ssl_applink.h)."
function applink(n::Int, applink_table::Ptr{Ptr{Cvoid}}=_applink_table())::Ptr{Cvoid}
    return applink_table != C_NULL ? unsafe_load(applink_table, n + 1) : C_NULL
end

# PORT: ssl_applink.h app_fopen
# DIVERGES: `name` is a byte vector with a 0 byte at its end.
"Open a file for libcrypto, `C_NULL` when that fails (ssl_applink.h)."
function app_fopen(
    name::Vector{UInt8}, mode::String, f_fopen::Ptr{Cvoid}=applink(APPLINK_FOPEN)
)::Ptr{Cvoid}
    f_fopen != C_NULL &&
        return ccall(f_fopen, Ptr{Cvoid}, (Ptr{UInt8}, Cstring), name, mode)
    return ccall(:fopen, Ptr{Cvoid}, (Ptr{UInt8}, Cstring), name, mode)
end

# PORT: ssl_applink.h app_fclose
"Close a file that `app_fopen` opened (ssl_applink.h)."
function app_fclose(fp::Ptr{Cvoid}, f_fclose::Ptr{Cvoid}=applink(APPLINK_FCLOSE))::Cint
    f_fclose != C_NULL && return ccall(f_fclose, Cint, (Ptr{Cvoid},), fp)
    return ccall(:fclose, Cint, (Ptr{Cvoid},), fp)
end

# No upstream twin: C's `SSL_CONFIG_MAGIC`, `SSL_MAX_CERT_KEY_PAIRS` and `SSL_CERT_VERIFY_MORE`.
const SSL_CONFIG_MAGIC = 0x539dbe3a
const SSL_MAX_CERT_KEY_PAIRS = 12
const SSL_CERT_VERIFY_MORE = 0

# ORIGINAL: `CERT_CANDIDATES` of CMakeLists.txt.
const CERT_CANDIDATES = (
    "/data/data/com.termux/files/usr/etc/tls/cert.pem",
    "/etc/ssl/certs/ca-certificates.crt",
    "/etc/pki/tls/certs/ca-bundle.crt",
    "/etc/ssl/ca-bundle.pem",
    "/etc/ssl/cert.pem"
)

# ORIGINAL: the loop of CMakeLists.txt that sets `SYSTEM_CACERT_FILENAME` when the package is configured.
"The last of `candidates` that exists, or `/etc/ssl/certs/ca-certificates.crt` where none does."
function configure_system_cacert_filename(candidates::NTuple{N, String})::String where {N}
    name = "/etc/ssl/certs/ca-certificates.crt"
    for f in candidates
        ispath(f) && (name = f)
    end
    return name
end

# No upstream twin: C's `SYSTEM_CACERT_FILENAME` (config.h), chosen when the package is compiled, as upstream's is when it
# is configured.
const SYSTEM_CACERT_FILENAME =
    Sys.isapple() ? "/etc/ssl/cert.pem" : configure_system_cacert_filename(CERT_CANDIDATES)
const CACERT_KEYCHAIN = "keychain"
const libssl = os_ssl_library("libssl.so.3", "ssl")

# PORT: ssl4pl.c PL_SSL_ROLE
@enum PL_SSL_ROLE PL_SSL_NONE PL_SSL_SERVER PL_SSL_CLIENT

# PORT: ssl4pl.c SSL_PL_STATUS
@enum SSL_PL_STATUS SSL_PL_OK SSL_PL_RETRY SSL_PL_ERROR

# PORT: ssl4pl.c crypt_mode_t
# (its values RSA_MODE = 0 and EVP_MODE = 1 are crypto4pl.jl's: the C has the same enum in both files, here both files share one module)
const crypt_mode_t = Int

# PORT: ssl4pl.c PL_CERT_KEY_PAIR
# DIVERGES: (3).
"A certificate and its private key, as given in the options of a context."
mutable struct PL_CERT_KEY_PAIR
    certificate_X509::Ptr{Cvoid}                # X509 *
    key::Union{Nothing, Vector{UInt8}}
    certificate::Union{Nothing, Vector{UInt8}}
end

# PORT: ssl4pl.c PL_SSL_CALLBACK
# DIVERGES: the record and the module are the kernel's; `nothing` is the C's zero.
"A Prolog closure and the module it is called in."
mutable struct PL_SSL_CALLBACK{T}
    goal::Union{Nothing, record{T}}             # record_t
    var"module"::Union{Nothing, module_t{T}}
end

# PORT: ssl4pl.c PL_SSL_PROTOCOL
"A protocol version, and whether it was given."
struct PL_SSL_PROTOCOL
    is_set::Bool
    version::Int
end

# PORT: ssl4pl.c cacert_stack
"A counted reference to a `STACK_OF(X509)` of trusted certificates."
mutable struct cacert_stack
    @atomic references::Int
    cacerts::Ptr{Cvoid}                         # STACK_OF(X509) *
end

# PORT: ssl4pl.c PL_SSL
# DIVERGES: (3), (4). `cert_key_pairs` holds the pairs in use: `num_cert_key_pairs` is its length, at most
# `SSL_MAX_CERT_KEY_PAIRS`.
"The configuration of an SSL context."
mutable struct PL_SSL{T} <: AbstractSfilter
    const gd::PL_global_data{T}                 # ORIGINAL: the database, for the callbacks of libssl
    magic::Int
    role::PL_SSL_ROLE
    close_parent::Bool
    always_check_subject::Bool                  # SYNC 11.0.4: 3d73eb0
    atom::word                                  # atom_t
    close_notify::Bool
    ctx::Ptr{Cvoid}                             # SSL_CTX *
    idx::Int
    host::Union{Nothing, Vector{UInt8}}
    cacerts::Union{Nothing, cacert_stack}
    certificate_file::Union{Nothing, Vector{UInt8}}
    key_file::Union{Nothing, Vector{UInt8}}
    cert_key_pairs::Vector{PL_CERT_KEY_PAIR}
    cipher_list::Union{Nothing, Vector{UInt8}}
    ecdh_curve::Union{Nothing, Vector{UInt8}}
    groups::Union{Nothing, Vector{UInt8}}       # SYNC 11.0.4: ce1078c
    crl_list::Ptr{Cvoid}                        # STACK_OF(X509_CRL) *
    password::Union{Nothing, Vector{UInt8}}
    crl_required::Bool
    peer_cert_required::Bool
    min_protocol::PL_SSL_PROTOCOL
    max_protocol::PL_SSL_PROTOCOL
    cb_cert_verify::PL_SSL_CALLBACK{T}
    cb_pem_passwd::PL_SSL_CALLBACK{T}
    cb_sni::PL_SSL_CALLBACK{T}
    cb_alpn_proto::PL_SSL_CALLBACK{T}
    alpn_protos::Union{Nothing, Vector{UInt8}}
end

# PORT: ssl4pl.c ssl_instance as PL_SSL_INSTANCE
"One connection: its configuration, the `SSL` and the wire and data streams."
mutable struct PL_SSL_INSTANCE{T} <: AbstractSfilter   # the handle of the data streams (`ssl_funcs`)
    config::PL_SSL{T}
    ssl::Ptr{Cvoid}                             # SSL *
    sread::Union{Nothing, IOSTREAM}             # wire streams
    swrite::Union{Nothing, IOSTREAM}
    dread::Union{Nothing, IOSTREAM}             # data streams
    dwrite::Union{Nothing, IOSTREAM}
    close_needed::Int
    fatal_alert::Bool
    rmethod::Ptr{Cvoid}                         # BIO_METHOD * of the wire BIOs
    wmethod::Ptr{Cvoid}                         # (`ssl_free_bio_methods`)
end

# PORT: ssl4pl.c attr_set_string
# DIVERGES: (3). It returns the new value of the field, where the C writes `*where`; with no string the value is
# `nothing`.
"A copy of `str` for a string field, or `nothing`."
function attr_set_string(
    str::Union{Nothing, AbstractVector{UInt8}}
)::Union{Nothing, Vector{UInt8}}
    str === nothing && return nothing
    return Vector{UInt8}(str)
end

# PORT: ssl4pl.c new_cacert_stack
"A new stack of one reference, or `nothing` where libcrypto gives none."
function new_cacert_stack()::Union{Nothing, cacert_stack}
    sk = ccall((:OPENSSL_sk_new_null, libcrypto), Ptr{Cvoid}, ())
    sk == C_NULL && return nothing
    return cacert_stack(1, sk)
end

# PORT: ssl4pl.c dup_cacert_stack
"Another reference to the same stack."
function dup_cacert_stack(s::Union{Nothing, cacert_stack})::Union{Nothing, cacert_stack}
    if s !== nothing
        @atomic s.references += 1
    end
    return s
end

# PORT: ssl4pl.c free_cacert_stack
"Drop a reference; the last one frees the certificates and the stack."
function free_cacert_stack(s::Union{Nothing, cacert_stack})::Nothing
    s === nothing && return nothing
    if (@atomic s.references -= 1) == 0
        ccall(
            (:OPENSSL_sk_pop_free, libcrypto), Cvoid, (Ptr{Cvoid}, Ptr{Cvoid}),
            s.cacerts, cglobal((:X509_free, libcrypto))
        )
        s.cacerts = C_NULL
    end
    return nothing
end

#                  ******************************
#                  *  GET TYPED TERM ARGUMENTS  *
#                  ******************************

# PORT: ssl4pl.c get_char_arg
# DIVERGES: (1). It returns the text, or `nothing` where the C returns false.
"The text of argument `a` of `t` (atom or string), or `nothing` with an exception."
function get_char_arg(
    ld::PL_local_data{T}, a::Int, t::term_t
)::Union{Nothing, Vector{UInt8}} where {T}
    t2 = PL_new_term_ref(ld)
    _PL_get_arg(ld, a, t, t2)
    return PL_get_chars(ld, t2, UInt32(CVT_ATOM | CVT_STRING | CVT_EXCEPTION))
end

# PORT: ssl4pl.c get_bool_arg
# DIVERGES: (1). It returns the truth value, or `nothing` where the C returns false.
"The boolean argument `a` of `t`, or `nothing` with an exception."
function get_bool_arg(
    ld::PL_local_data{T}, a::Int, t::term_t
)::Union{Nothing, Bool} where {T}
    t2 = PL_new_term_ref(ld)
    _PL_get_arg(ld, a, t, t2)
    return PL_get_bool_ex(ld, t2)
end

# ORIGINAL: C's `OPENSSL_free`, a macro over `CRYPTO_free`.
function OPENSSL_free(p::Ptr)::Nothing
    ccall((:CRYPTO_free, libcrypto), Cvoid, (Ptr{Cvoid}, Cstring, Cint), p, "ssl4pl.jl", 0)
    return nothing
end

# PORT: ssl4pl.c unify_bignum
# DIVERGES: (1).
"Unify `t` with the hexadecimal string of the BIGNUM `bn`, or with `-` for NULL."
function unify_bignum(ld::PL_local_data{T}, t::term_t, bn::Ptr{Cvoid})::Bool where {T}
    if bn != C_NULL
        hex = ccall((:BN_bn2hex, libcrypto), Ptr{UInt8}, (Ptr{Cvoid},), bn)
        len = Int(ccall(:strlen, Csize_t, (Ptr{UInt8},), hex))
        bytes = copy(unsafe_wrap(Vector{UInt8}, hex, len))
        OPENSSL_free(hex)
        return PL_unify_chars(ld, t, Int(PL_STRING) | Int(REP_ISO_LATIN_1), len, bytes)
    end
    return PL_unify_atom_chars(ld, t, codeunits("-"))
end

# PORT: ssl4pl.c unify_bignum_arg
# DIVERGES: (1).
"`unify_bignum` of argument `a` of `t`."
function unify_bignum_arg(
    ld::PL_local_data{T}, a::Int, t::term_t, bn::Ptr{Cvoid}
)::Bool where {T}
    arg = PL_new_term_ref(ld)
    if arg != 0 && PL_get_arg(ld, a, t, arg)
        rc = unify_bignum(ld, arg, bn)
        PL_reset_term_refs(ld, Int(arg))
        return rc
    end
    return false
end

#                  ******************************
#                  *        ASN.1 VALUES        *
#                  ******************************

# ORIGINAL: C's three `NID_ecdsa_with_SHA*` and `EVP_MAX_MD_SIZE`.
const NID_ecdsa_with_SHA1 = 416
const NID_ecdsa_with_SHA256 = 794
const NID_ecdsa_with_SHA384 = 795
const EVP_MAX_MD_SIZE = 64

# ORIGINAL: the accessors of an ASN1_STRING, and the copy of its bytes.
function ASN1_STRING_length(s::Ptr{Cvoid})::Int
    return Int(ccall((:ASN1_STRING_length, libcrypto), Cint, (Ptr{Cvoid},), s))
end
function ASN1_STRING_get0_data(s::Ptr{Cvoid})::Ptr{UInt8}
    return ccall((:ASN1_STRING_get0_data, libcrypto), Ptr{UInt8}, (Ptr{Cvoid},), s)
end
function asn1_string_bytes(s::Ptr{Cvoid})::Vector{UInt8}
    return copy(unsafe_wrap(Vector{UInt8}, ASN1_STRING_get0_data(s), ASN1_STRING_length(s)))
end

# ORIGINAL: the bytes of a NUL-terminated C string.
function c_string_bytes(p::Ptr{UInt8})::Vector{UInt8}
    len = Int(ccall(:strlen, Csize_t, (Ptr{UInt8},), p))
    return copy(unsafe_wrap(Vector{UInt8}, p, len))
end

# PORT: ssl4pl.c unify_asn1_time
# DIVERGES: (1), (4).
"Unify `term` with the ASN1_TIME `time` as the seconds since the epoch (ssl4pl.c)."
function unify_asn1_time(
    ld::PL_local_data{T}, term::term_t, time::Ptr{Cvoid}
)::Bool where {T}
    day = Ref{Cint}(0)
    sec = Ref{Cint}(0)

    time == C_NULL && return false
    epoch = ccall((:ASN1_TIME_set, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid}, Clong), C_NULL, 0)
    epoch == C_NULL && return PL_resource_error(ld, "memory")
    rc = ccall(
        (:ASN1_TIME_diff, libcrypto), Cint, (Ref{Cint}, Ref{Cint}, Ptr{Cvoid}, Ptr{Cvoid}),
        day, sec, epoch, time
    )
    ccall((:ASN1_TIME_free, libcrypto), Cvoid, (Ptr{Cvoid},), epoch)
    if rc == 0
        ssl_deb(2, "Unable to parse time")
        return false
    end

    return PL_unify_int64(ld, term, Int64(day[]) * 86400 + sec[])
end

#                  ******************************
#                  *     HASHES, NAMES, CRL     *
#                  ******************************

# PORT: ssl4pl.c algorithm_to_type
# DIVERGES: it returns the digest and the NID, where the C writes `*nid`; libcrypto here is built without MD2, so
# there is no `NID_md2WithRSAEncryption` arm. `EVP_get_digestbynid` is the macro over `EVP_get_digestbyname`.
"The digest of the signature algorithm `algorithm` (NULL where there is none), and its NID."
function algorithm_to_type(algorithm::Ptr{Cvoid})::Tuple{Ptr{Cvoid}, Int}
    nid = Int(ccall((:OBJ_obj2nid, libcrypto), Cint, (Ptr{Cvoid},), algorithm))
    # EVP_get_digestbynid does not work for some of these algorithms
    if nid == NID_ecdsa_with_SHA1
        return (ccall((:EVP_sha1, libcrypto), Ptr{Cvoid}, ()), nid)
    elseif nid == NID_ecdsa_with_SHA256
        return (ccall((:EVP_sha256, libcrypto), Ptr{Cvoid}, ()), nid)
    elseif nid == NID_ecdsa_with_SHA384
        return (ccall((:EVP_sha384, libcrypto), Ptr{Cvoid}, ()), nid)
    end
    name = ccall((:OBJ_nid2sn, libcrypto), Ptr{UInt8}, (Cint,), nid)
    name == C_NULL && return (Ptr{Cvoid}(C_NULL), nid)
    md = ccall((:EVP_get_digestbyname, libcrypto), Ptr{Cvoid}, (Ptr{UInt8},), name)
    return (md, nid)
end

# PORT: ssl4pl.c hash_X509_digest_wrapper
function hash_X509_digest_wrapper(
    data::Ptr{Cvoid}, type::Ptr{Cvoid}, md::Vector{UInt8}, l::Base.RefValue{Cuint}
)::Cint
    return ccall(
        (:X509_digest, libcrypto), Cint,
        (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{UInt8}, Ref{Cuint}), data, type, md, l
    )
end

# PORT: ssl4pl.c hash_X509_crl_digest_wrapper
function hash_X509_crl_digest_wrapper(
    data::Ptr{Cvoid}, type::Ptr{Cvoid}, md::Vector{UInt8}, l::Base.RefValue{Cuint}
)::Cint
    return ccall(
        (:X509_CRL_digest, libcrypto), Cint,
        (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{UInt8}, Ref{Cuint}), data, type, md, l
    )
end

# PORT: ssl4pl.c unify_hash
# DIVERGES: (1), (2).
"Unify `hash` with the hex digest of `data` under the digest of `algorithm`, or with `unsupported_hash_algorithm(Nid)`."
function unify_hash(
    ld::PL_local_data{T}, hash::term_t, algorithm::Ptr{Cvoid}, data_to_digest::F,
    data::Ptr{Cvoid}
)::Bool where {T, F}
    type, nid = algorithm_to_type(algorithm)
    digest = Vector{UInt8}(undef, EVP_MAX_MD_SIZE)
    digest_length = Ref{Cuint}(0)

    if type == C_NULL
        return PL_unify_term(
            _query_gd(ld), ld, hash,
            PL_FUNCTOR_CHARS, codeunits("unsupported_hash_algorithm"), 1,
            PL_INT, nid
        )
    end

    data_to_digest(data, type, digest, digest_length) == 0 && return false

    return unify_bytes_hex(ld, hash, Int(digest_length[]), digest)
end

# PORT: ssl4pl.c unify_name
# DIVERGES: (1), (2).
"Unify `term` with the list of `Name=Value` of the X509_NAME `name`, or with `<null>`."
function unify_name(ld::PL_local_data{T}, term::term_t, name::Ptr{Cvoid})::Bool where {T}
    list = PL_copy_term_ref(ld, term)
    item = PL_new_term_ref(ld)

    if name == C_NULL
        return PL_unify_term(_query_gd(ld), ld, term, PL_CHARS, codeunits("<null>"))
    end

    ni = 0
    while ni < ccall((:X509_NAME_entry_count, libcrypto), Cint, (Ptr{Cvoid},), name)
        e = ccall(
            (:X509_NAME_get_entry, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid}, Cint), name, ni
        )
        entry_data = ccall(
            (:X509_NAME_ENTRY_get_data, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), e
        )
        out = Ref{Ptr{UInt8}}(C_NULL)
        len = ccall(
            (:ASN1_STRING_to_UTF8, libcrypto), Cint, (Ref{Ptr{UInt8}}, Ptr{Cvoid}), out,
            entry_data
        )
        if len < 0
            PL_resource_error(ld, "memory")
            return false
        end
        utf8_data = copy(unsafe_wrap(Vector{UInt8}, out[], Int(len)))
        OPENSSL_free(out[])
        object = ccall(
            (:X509_NAME_ENTRY_get_object, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), e
        )
        nid = ccall((:OBJ_obj2nid, libcrypto), Cint, (Ptr{Cvoid},), object)
        sn = c_string_bytes(ccall((:OBJ_nid2sn, libcrypto), Ptr{UInt8}, (Cint,), nid))
        rc =
            PL_unify_list(ld, list, item, list) &&
            PL_unify_term(
                _query_gd(ld), ld, item,
                PL_FUNCTOR_CHARS, codeunits("="), 2,
                PL_CHARS, sn,
                PL_NUTF8_CHARS, Int(len), utf8_data
            )
        rc || return false
        ni += 1
    end

    return PL_unify_nil(ld, list)
end

# ORIGINAL: C's `BIO_reset` and `BIO_get_mem_data`, macros over `BIO_ctrl`.
function BIO_reset(b::Ptr{Cvoid})::Int
    return Int(
        ccall(
            (:BIO_ctrl, libcrypto),
            Clong,
            (Ptr{Cvoid}, Cint, Clong, Ptr{Cvoid}),
            b,
            1,
            0,
            C_NULL
        )
    )
end
function BIO_get_mem_data(b::Ptr{Cvoid}, p::Base.RefValue{Ptr{UInt8}})::Int
    return Int(
        ccall(
            (:BIO_ctrl, libcrypto),
            Clong,
            (Ptr{Cvoid}, Cint, Clong, Ref{Ptr{UInt8}}),
            b,
            3,
            0,
            p
        )
    )
end
function BIO_free(b::Ptr{Cvoid})::Nothing
    ccall((:BIO_free, libcrypto), Cint, (Ptr{Cvoid},), b)
    return nothing
end

# PORT: ssl4pl.c unify_crl
# DIVERGES: (1), (2).
"Unify `term` with the description of the revocation list `crl`: issuer, signature, hash, next update, revocations."
function unify_crl(ld::PL_local_data{T}, term::term_t, crl::Ptr{Cvoid})::Bool where {T}
    revoked = ccall((:X509_CRL_get_REVOKED, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), crl)
    item = PL_new_term_ref(ld)
    hash = PL_new_term_ref(ld)
    issuer = PL_new_term_ref(ld)
    revocations = PL_new_term_ref(ld)
    list = PL_copy_term_ref(ld, revocations)
    next_update = PL_new_term_ref(ld)
    signature = PL_new_term_ref(ld)

    result = true
    mem_method = ccall((:BIO_s_mem, libcrypto), Ptr{Cvoid}, ())
    mem = ccall((:BIO_new, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), mem_method)
    if mem == C_NULL
        PL_resource_error(ld, "memory")
        return false
    end

    psig_ref = Ref{Ptr{Cvoid}}(C_NULL)
    palg_ref = Ref{Ptr{Cvoid}}(C_NULL)
    ccall(
        (:X509_CRL_get0_signature, libcrypto), Cvoid,
        (Ptr{Cvoid}, Ref{Ptr{Cvoid}}, Ref{Ptr{Cvoid}}), crl, psig_ref, palg_ref
    )
    psig = psig_ref[]
    algorithm = unsafe_load(Ptr{Ptr{Cvoid}}(palg_ref[]))       # palg->algorithm
    ccall((:i2a_ASN1_INTEGER, libcrypto), Cint, (Ptr{Cvoid}, Ptr{Cvoid}), mem, psig)
    crl_issuer = ccall((:X509_CRL_get_issuer, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), crl)
    update = ccall((:X509_CRL_get0_nextUpdate, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), crl)
    described =
        unify_name(ld, issuer, crl_issuer) &&
        unify_hash(ld, hash, algorithm, hash_X509_crl_digest_wrapper, crl) &&
        (update == C_NULL || unify_asn1_time(ld, next_update, update)) &&     # optional
        unify_bytes_hex(ld, signature, ASN1_STRING_length(psig), asn1_string_bytes(psig)) &&
        PL_unify_term(
            _query_gd(ld), ld, term,
            PL_LIST, 5,
            PL_FUNCTOR_CHARS, codeunits("issuer_name"), 1,
            PL_TERM, issuer,
            PL_FUNCTOR_CHARS, codeunits("signature"), 1,
            PL_TERM, signature,
            PL_FUNCTOR_CHARS, codeunits("hash"), 1,
            PL_TERM, hash,
            PL_FUNCTOR_CHARS, codeunits("next_update"), 1,
            PL_TERM, next_update,
            PL_FUNCTOR_CHARS, codeunits("revocations"), 1,
            PL_TERM, revocations
        )
    if !described
        BIO_free(mem)
        return false
    end

    i = 0
    while i < ccall((:OPENSSL_sk_num, libcrypto), Cint, (Ptr{Cvoid},), revoked)
        r = ccall(
            (:OPENSSL_sk_value, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid}, Cint), revoked, i
        )

        BIO_reset(mem)
        serial = ccall(
            (:X509_REVOKED_get0_serialNumber, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), r
        )
        ccall((:i2a_ASN1_INTEGER, libcrypto), Cint, (Ptr{Cvoid}, Ptr{Cvoid}), mem, serial)
        p = Ref{Ptr{UInt8}}(C_NULL)
        n = BIO_get_mem_data(mem, p)
        ok = n > 0 && PL_unify_list(ld, list, item, list)
        if ok
            revocation_date = PL_new_term_ref(ld)
            when = ccall(
                (:X509_REVOKED_get0_revocationDate, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), r
            )
            ok =
                revocation_date != 0 && unify_asn1_time(ld, revocation_date, when) &&
                PL_unify_term(
                    _query_gd(ld), ld, item,
                    PL_FUNCTOR_CHARS, codeunits("revoked"), 2,
                    PL_NCHARS, n, copy(unsafe_wrap(Vector{UInt8}, p[], n)),
                    PL_TERM, revocation_date
                )
        end
        result = result & ok
        if BIO_reset(mem) != 1
            BIO_free(mem)
            # the only reason this would fail is out of memory
            PL_resource_error(ld, "memory")
            return false
        end
        i += 1
    end

    BIO_free(mem)
    return result && PL_unify_nil(ld, list)
end

#                  ******************************
#                  *            KEYS            *
#                  ******************************

# ORIGINAL: C's `EVP_PKEY_*` identifiers; `EVP_PKEY_X25519`, `EVP_PKEY_ED25519` and `CURVE25519_KEY_LEN` are in
# crypto4pl.jl.
const EVP_PKEY_RSA = 6
const EVP_PKEY_DH = 28
const EVP_PKEY_DSA = 116
const EVP_PKEY_EC = 408

# ORIGINAL: `EVP_PKEY_get_bn_param`, giving the BIGNUM or NULL (`BN_free`: crypto4pl.jl).
function EVP_PKEY_get_bn_param(key::Ptr{Cvoid}, name::String)::Ptr{Cvoid}
    bn = Ref{Ptr{Cvoid}}(C_NULL)
    ccall(
        (:EVP_PKEY_get_bn_param, libcrypto), Cint, (Ptr{Cvoid}, Cstring, Ref{Ptr{Cvoid}}),
        key,
        name, bn
    )
    return bn[]
end

# PORT: ssl4pl.c unify_rsa
# DIVERGES: (1), (2), (4). The BIGNUMs are freed.
"Unify `item` with `rsa(N, E, D, P, Q, Dmp1, Dmq1, Iqmp)`, a missing number as `-`."
function unify_rsa(ld::PL_local_data{T}, item::term_t, rsa::Ptr{Cvoid})::Bool where {T}
    names = (
        "n", "e", "d", "rsa-factor1", "rsa-factor2", "rsa-exponent1", "rsa-exponent2",
        "rsa-coefficient1"
    )
    bns = map(name -> EVP_PKEY_get_bn_param(rsa, name), names)
    rc = PL_unify_functor(ld, item, mk_sym(T, :rsa), 8)
    for i in 1:8
        rc = rc && unify_bignum_arg(ld, i, item, bns[i])
    end
    foreach(BN_free, bns)
    return rc
end

# PORT: ssl4pl.c unify_ec
# DIVERGES: (1), (2), (4).
"Unify `item` with `ec(PrivateKey, PublicKey, Group)`; the private key is `-` for a public key."
function unify_ec(ld::PL_local_data{T}, item::term_t, key::Ptr{Cvoid})::Bool where {T}
    publen = Ref{Csize_t}(0)
    if ccall(
        (:EVP_PKEY_get_octet_string_param, libcrypto), Cint,
        (Ptr{Cvoid}, Cstring, Ptr{UInt8}, Csize_t, Ref{Csize_t}), key, "pub", C_NULL, 0,
        publen
    ) == 0
        return raise_ssl_error(ld, ERR_get_error())
    end
    buf = zeros(UInt8, publen[])
    group = zeros(UInt8, 80)
    if ccall(
        (:EVP_PKEY_get_octet_string_param, libcrypto), Cint,
        (Ptr{Cvoid}, Cstring, Ptr{UInt8}, Csize_t, Ptr{Csize_t}), key, "pub", buf,
        publen[], C_NULL
    ) == 0 ||
        ccall(
        (:EVP_PKEY_get_utf8_string_param, libcrypto), Cint,
        (Ptr{Cvoid}, Cstring, Ptr{UInt8}, Csize_t, Ptr{Csize_t}), key, "group", group,
        length(group), C_NULL
    ) == 0
        return raise_ssl_error(ld, ERR_get_error())
    end
    # "priv" is absent for public-only keys; a failure is ignored here
    priv_bn = EVP_PKEY_get_bn_param(key, "priv")
    pubkey = PL_new_term_ref(ld)
    privkey = PL_new_term_ref(ld)
    n = findfirst(==(0x00), group)
    resize!(group, n === nothing ? length(group) : n - 1)
    rc =
        pubkey != 0 && privkey != 0 &&
        unify_bignum(ld, privkey, priv_bn) &&
        unify_bytes_hex(ld, pubkey, Int(publen[]), buf) &&
        PL_unify_term(
            _query_gd(ld), ld, item,
            PL_FUNCTOR_CHARS, codeunits("ec"), 3,
            PL_TERM, privkey,
            PL_TERM, pubkey,
            PL_CHARS, group
        )
    BN_free(priv_bn)
    return rc
end

# PORT: ssl4pl.c unify_hex_key
# DIVERGES: (1), (2). The functor is given by the name of its one-argument term.
"Unify `item` with `Functor(Hex)` of the bytes of a key."
function unify_hex_key(
    ld::PL_local_data{T}, item::term_t, functor::String, len::Int, data::Vector{UInt8}
)::Bool where {T}
    hex = PL_new_term_ref(ld)
    return hex != 0 && unify_bytes_hex(ld, hex, len, data) &&
           PL_unify_term(
               _query_gd(ld), ld, item,
               PL_FUNCTOR_CHARS, codeunits(functor), 1,
               PL_TERM, hex
           )
end

# PORT: ssl4pl.c unify_raw_public_key
# DIVERGES: (1), (2).
"Unify `item` with `Functor(Hex)` of the raw public key of `key`."
function unify_raw_public_key(
    ld::PL_local_data{T}, item::term_t, key::Ptr{Cvoid}, functor::String
)::Bool where {T}
    pubkey = zeros(UInt8, CURVE25519_KEY_LEN)
    public_len = Ref{Csize_t}(CURVE25519_KEY_LEN)
    if ccall(
        (:EVP_PKEY_get_raw_public_key, libcrypto), Cint,
        (Ptr{Cvoid}, Ptr{UInt8}, Ref{Csize_t}),
        key, pubkey, public_len
    ) == 0
        return raise_ssl_error(ld, ERR_get_error())
    end
    return unify_hex_key(ld, item, functor, Int(public_len[]), pubkey)
end

# ORIGINAL: `EVP_PKEY_get_raw_private_key`; the error queue is cleared where there is no private key.
function get_raw_private_key!(
    key::Ptr{Cvoid}, out::Vector{UInt8}, len::Base.RefValue{Csize_t}
)::Bool
    ok =
        ccall(
            (:EVP_PKEY_get_raw_private_key, libcrypto), Cint,
            (Ptr{Cvoid}, Ptr{UInt8}, Ref{Csize_t}), key, out, len
        ) != 0
    ok || ccall((:ERR_clear_error, libcrypto), Cvoid, ())
    return ok
end

# PORT: ssl4pl.c unify_ed25519
# DIVERGES: (1), (2).
"An Ed25519 private key is unified as the PKCS#8 v2 (RFC 5958, RFC 8410) key pair; a public key as its 32 bytes."
function unify_ed25519(ld::PL_local_data{T}, item::term_t, key::Ptr{Cvoid})::Bool where {T}
    header = UInt8[
        0x30, 81,                       # SEQUENCE of 81 bytes
        2, 1, 1,                        # INTEGER 1: version v2, public key included
        0x30, 5,                        # privateKeyAlgorithm: SEQUENCE of 5 bytes
        6, 3, 43, 101, 112,             # OBJECT IDENTIFIER 1.3.101.112 (Ed25519)
        4, 34, 4, 32                    # privateKey: OCTET STRING of OCTET STRING
    ]
    seed = zeros(UInt8, CURVE25519_KEY_LEN)
    pubkey = zeros(UInt8, CURVE25519_KEY_LEN)
    seed_len = Ref{Csize_t}(CURVE25519_KEY_LEN)
    public_len = Ref{Csize_t}(CURVE25519_KEY_LEN)

    if !get_raw_private_key!(key, seed, seed_len)       # we only have the public key
        return unify_raw_public_key(ld, item, key, "ed25519")
    end
    if ccall(
        (:EVP_PKEY_get_raw_public_key, libcrypto), Cint,
        (Ptr{Cvoid}, Ptr{UInt8}, Ref{Csize_t}),
        key, pubkey, public_len
    ) == 0
        return raise_ssl_error(ld, ERR_get_error())
    end
    # [1] IMPLICIT BIT STRING of 33 bytes, 0 unused bits
    pair = vcat(header, seed, UInt8[0x81, 33, 0], pubkey)
    return unify_hex_key(ld, item, "ed25519", length(pair), pair)
end

# PORT: ssl4pl.c unify_x25519
# DIVERGES: (1), (2).
"X25519 keys and points are unified as 32 bytes, as `curve25519_scalar_mult/3` of library(crypto) takes them."
function unify_x25519(ld::PL_local_data{T}, item::term_t, key::Ptr{Cvoid})::Bool where {T}
    privkey = zeros(UInt8, CURVE25519_KEY_LEN)
    private_len = Ref{Csize_t}(CURVE25519_KEY_LEN)

    if !get_raw_private_key!(key, privkey, private_len) # we only have the public key
        return unify_raw_public_key(ld, item, key, "x25519")
    end
    return unify_hex_key(ld, item, "x25519", Int(private_len[]), privkey)
end

# PORT: ssl4pl.c unify_key
# DIVERGES: (1), (2), (4). `type` is the name of the one-argument wrapper, or `nothing` where the C has 0.
"Unify `item` with the key `key`, under `type(...)` where `type` is given."
function unify_key(
    ld::PL_local_data{T}, key::Ptr{Cvoid}, type::Union{Nothing, String}, item::term_t
)::Bool where {T}
    if type !== nothing
        arg = PL_new_term_ref(ld)
        if arg == 0 || !PL_unify_functor(ld, item, mk_sym(T, Symbol(type)), 1) ||
            !PL_get_arg(ld, 1, item, arg)
            return false
        end
        item = arg
    end
    id = ccall((:EVP_PKEY_get_base_id, libcrypto), Cint, (Ptr{Cvoid},), key)
    if id == EVP_PKEY_RSA
        return unify_rsa(ld, item, key)
    elseif id == EVP_PKEY_EC
        return unify_ec(ld, item, key)
    elseif id == EVP_PKEY_ED25519
        return unify_ed25519(ld, item, key)
    elseif id == EVP_PKEY_X25519
        return unify_x25519(ld, item, key)
    elseif id == EVP_PKEY_DH
        return PL_unify_atom_chars(ld, item, codeunits("dh_key"))
    elseif id == EVP_PKEY_DSA
        return PL_unify_atom_chars(ld, item, codeunits("dsa_key"))
    end
    # unknown key type
    PL_representation_error(ld, "ssl_key")
    return false
end

# PORT: ssl4pl.c unify_public_key
# DIVERGES: (1).
"Unify `item` with `public_key(Key)`."
function unify_public_key(
    ld::PL_local_data{T}, key::Ptr{Cvoid}, item::term_t
)::Bool where {T}
    return unify_key(ld, key, "public_key", item)
end

# PORT: ssl4pl.c unify_private_key
# DIVERGES: (1).
"Unify `item` with `private_key(Key)`."
function unify_private_key(
    ld::PL_local_data{T}, key::Ptr{Cvoid}, item::term_t
)::Bool where {T}
    return unify_key(ld, key, "private_key", item)
end

#                  ******************************
#                  *      BIO OVER STREAMS      *
#                  ******************************
# These are cryptolib.c's `NEED_BIO` functions; ssl4pl.c is their only user. The BIO's ex_data is the address of the
# IOSTREAM: the caller keeps the stream alive (`GC.@preserve`) while the BIO is used.

# ORIGINAL: C's `BIO_get_ex_data(bio, 0)`, and `BIO_clear_retry_flags` and `BIO_set_retry_read` (macros).
function bio_stream(bio::Ptr{Cvoid})::IOSTREAM
    p = ccall((:BIO_get_ex_data, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid}, Cint), bio, 0)
    return unsafe_pointer_to_objref(p)::IOSTREAM
end
function BIO_clear_retry_flags(bio::Ptr{Cvoid})::Nothing
    ccall((:BIO_clear_flags, libcrypto), Cvoid, (Ptr{Cvoid}, Cint), bio, 0x0f)
    return nothing
end
function BIO_set_retry_read(bio::Ptr{Cvoid})::Nothing
    ccall((:BIO_set_flags, libcrypto), Cvoid, (Ptr{Cvoid}, Cint), bio, 0x01 | 0x08)
    return nothing
end

# PORT: cryptolib.c bio_read
function bio_read(bio::Ptr{Cvoid}, buf::Ptr{UInt8}, len::Cint)::Cint
    stream = bio_stream(bio)
    BIO_clear_retry_flags(bio)
    data = Vector{UInt8}(undef, Int(len))
    errors = ssl_error_queue_of()
    lent = ssl_lend_errors!(errors)
    rc = Sread_pending(stream, data, Int(len), SIO_RP_BLOCK)
    ssl_reclaim_errors!(errors, lent)
    if rc > 0
        GC.@preserve data unsafe_copyto!(buf, pointer(data), rc)
    end
    if rc < 0 && (stream.flags & SIO_TIMEOUT) != 0
        BIO_set_retry_read(bio)                 # recoverable: see bio_control
    end
    return Cint(rc)
end

# PORT: cryptolib.c bio_gets
function bio_gets(bio::Ptr{Cvoid}, buf::Ptr{UInt8}, len::Cint)::Cint
    stream = bio_stream(bio)
    errors = ssl_error_queue_of()
    lent = ssl_lend_errors!(errors)
    r = 0
    while r < len - 1
        c = Sgetc(stream)
        if c == EOF
            unsafe_store!(buf, 0x00, r + 1)
            break
        end
        unsafe_store!(buf, c % UInt8, r + 1)
        if c % UInt8 == UInt8('\n')
            r += 1
            unsafe_store!(buf, 0x00, r + 1)
            break
        end
        r += 1
    end
    ssl_reclaim_errors!(errors, lent)
    return Cint(r)
end

# PORT: cryptolib.c bio_control
function bio_control(bio::Ptr{Cvoid}, cmd::Cint, num::Clong, ptr::Ptr{Cvoid})::Clong
    errors = ssl_error_queue_of()
    lent = ssl_lend_errors!(errors)
    rc = bio_stream_control(bio_stream(bio), cmd, num)
    ssl_reclaim_errors!(errors, lent)
    return rc
end

# ORIGINAL: the `switch` of `bio_control`.
function bio_stream_control(stream::IOSTREAM, cmd::Cint, num::Clong)::Clong
    if cmd == 11                                # BIO_CTRL_FLUSH
        Sflush(stream)
        return Clong(1)
    elseif cmd == 2                             # BIO_CTRL_EOF
        return Clong((stream.flags & SIO_TIMEOUT) == 0 && Sfeof(stream) != 0)
    elseif cmd == 133                           # BIO_C_FILE_TELL
        return Clong(Stell(stream))
    elseif cmd == 128                           # BIO_C_FILE_SEEK
        return Clong(Sseek(stream, Int(num), SIO_SEEK_SET))
    elseif cmd == 6 || cmd == 7                 # BIO_CTRL_PUSH, BIO_CTRL_POP
        return Clong(0)
    end
    ssl_deb(1, "bio_control(): command $cmd not implemented\n")
    return Clong(0)
end

# PORT: cryptolib.c bio_create
function bio_create(bio::Ptr{Cvoid})::Cint
    ccall((:BIO_set_shutdown, libcrypto), Cvoid, (Ptr{Cvoid}, Cint), bio, 1)
    ccall((:BIO_set_init, libcrypto), Cvoid, (Ptr{Cvoid}, Cint), bio, 1)
    return Cint(1)
end

# PORT: cryptolib.c bio_destroy
function bio_destroy(bio::Ptr{Cvoid})::Cint
    return bio == C_NULL ? Cint(0) : Cint(1)
end

# PORT: cryptolib.c ssl_err
# DIVERGES: the message comes formatted (no varargs `Svfprintf`) and goes to Julia's
# `stderr`, as `ssl_deb`'s does.
"Print `msg`, whatever the debug level (cryptolib.c)."
ssl_err(msg::String)::Nothing = print(_std_io(Base.stderr, 2), msg)

# PORT: cryptolib.c read_method_init
# DIVERGES: returns the method where the C stores it in a static; NULL where libcrypto
# makes none.
"Make the BIO method of `bio_read_method` (cryptolib.c)."
function read_method_init()::Ptr{Cvoid}
    rm = ccall((:BIO_meth_new, libcrypto), Ptr{Cvoid}, (Cint, Cstring), 1025, "read")
    rm == C_NULL && return rm
    read = @cfunction(bio_read, Cint, (Ptr{Cvoid}, Ptr{UInt8}, Cint))
    gets = @cfunction(bio_gets, Cint, (Ptr{Cvoid}, Ptr{UInt8}, Cint))
    ctrl = @cfunction(bio_control, Clong, (Ptr{Cvoid}, Cint, Clong, Ptr{Cvoid}))
    create = @cfunction(bio_create, Cint, (Ptr{Cvoid},))
    destroy = @cfunction(bio_destroy, Cint, (Ptr{Cvoid},))
    set_read = ccall(
        (:BIO_meth_set_read, libcrypto), Cint, (Ptr{Cvoid}, Ptr{Cvoid}), rm, read
    )
    set_gets = ccall(
        (:BIO_meth_set_gets, libcrypto), Cint, (Ptr{Cvoid}, Ptr{Cvoid}), rm, gets
    )
    set_ctrl = ccall(
        (:BIO_meth_set_ctrl, libcrypto), Cint, (Ptr{Cvoid}, Ptr{Cvoid}), rm, ctrl
    )
    set_create = ccall(
        (:BIO_meth_set_create, libcrypto), Cint, (Ptr{Cvoid}, Ptr{Cvoid}), rm, create
    )
    set_destroy = ccall(
        (:BIO_meth_set_destroy, libcrypto), Cint, (Ptr{Cvoid}, Ptr{Cvoid}), rm, destroy
    )
    if set_read <= 0 || set_gets <= 0 || set_ctrl <= 0 || set_create <= 0 ||
        set_destroy <= 0
        ccall((:BIO_meth_free, libcrypto), Cvoid, (Ptr{Cvoid},), rm)
        return Ptr{Cvoid}(C_NULL)
    end
    return rm
end

# PORT: cryptolib.c bio_read_method
# DIVERGES: the C makes the method once and keeps it in a static; the kernel keeps no
# module-level state, so a method is made for each use and freed with the BIO
# (`free_read_bio`). NULL where libcrypto
# makes none.
"A BIO method that reads from a Prolog stream."
bio_read_method()::Ptr{Cvoid} = read_method_init()

# ORIGINAL: C's `BIO_new(bio_read_method()); BIO_set_ex_data(bio, 0, stream)`, `f` on the BIO, `BIO_free(bio)`.
function with_read_bio(f::F, stream::IOSTREAM)::Ptr{Cvoid} where {F}
    method = bio_read_method()
    bio = ccall((:BIO_new, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), method)
    GC.@preserve stream begin
        ccall(
            (:BIO_set_ex_data, libcrypto), Cint, (Ptr{Cvoid}, Cint, Ptr{Cvoid}), bio, 0,
            pointer_from_objref(stream)
        )
        result = f(bio)::Ptr{Cvoid}
        BIO_free(bio)
    end
    ccall((:BIO_meth_free, libcrypto), Cvoid, (Ptr{Cvoid},), method)
    return result
end

#                  ******************************
#                  *     CERTIFICATE BLOBS      *
#                  ******************************

# ORIGINAL: the blob's data are the eight bytes of the `X509 *` (the C's `PL_BLOB_NOCOPY` blob at the pointer).
function certificate_of_atom(ld::PL_local_data{T}, aref::word)::Ptr{Cvoid} where {T}
    data = first(PL_blob_data(ld, aref))::Vector{UInt8}
    return Ptr{Cvoid}(only(reinterpret(UInt, data)))
end

# PORT: ssl4pl.c release_cert
function release_cert(ld::PL_local_data{T}, aref::word)::Bool where {T}
    ccall((:X509_free, libcrypto), Cvoid, (Ptr{Cvoid},), certificate_of_atom(ld, aref))
    return true
end

# PORT: ssl4pl.c write_cert
function write_cert(
    ld::PL_local_data{T}, s::IOSTREAM, aref::word, flags::Int
)::Bool where {T}
    return Sfprintf(s, "<ssl_certificate>(%p)", UInt(certificate_of_atom(ld, aref))) >= 0
end

# PORT: ssl4pl.c certificate_type
# DIVERGES: the data are the bytes of the pointer, so the same pointer is the same atom, as upstream.
"The blob type of a certificate (ssl4pl.c)."
const certificate_type = PL_blob_t(
    PL_BLOB_UNIQUE | PL_BLOB_NOCOPY, "ssl_certificate", release_cert, nothing, write_cert,
    nothing, nothing, nothing
)

# PORT: ssl4pl.c unify_certificate_blob
# DIVERGES: (1).
"Unify `cert_term` with the blob of the certificate `cert`, which the blob then owns."
function unify_certificate_blob(
    ld::PL_local_data{T}, cert_term::term_t, cert::Ptr{Cvoid}
)::Bool where {T}
    blob = PL_new_term_ref(ld)
    bytes = collect(reinterpret(UInt8, UInt[UInt(cert)]))
    PL_put_blob(ld, blob, bytes, length(bytes), certificate_type)
    return PL_unify(ld, cert_term, blob)
end

# PORT: ssl4pl.c unify_certificate_blob_copy
# DIVERGES: (1).
"`unify_certificate_blob` of a copy of `cert`."
function unify_certificate_blob_copy(
    ld::PL_local_data{T}, cert_term::term_t, cert::Ptr{Cvoid}
)::Bool where {T}
    copy_of = ccall((:X509_dup, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), cert)
    return unify_certificate_blob(ld, cert_term, copy_of)
end

# PORT: ssl4pl.c get_certificate_blob
# DIVERGES: (1). It returns the certificate, or `nothing` with the error raised.
"The certificate of the blob `cert_term`, or `nothing` with `type_error(ssl_certificate, T)`."
function get_certificate_blob(
    ld::PL_local_data{T}, cert_term::term_t
)::Union{Nothing, Ptr{Cvoid}} where {T}
    blob = PL_get_blob(ld, cert_term)
    if blob !== nothing && blob[3] === certificate_type
        return Ptr{Cvoid}(only(reinterpret(UInt, blob[1])))
    end
    PL_type_error(ld, "ssl_certificate", cert_term)
    return nothing
end

# ORIGINAL: the `STACK_OF(X509)` operations (`sk_X509_*`, inline functions over `OPENSSL_sk_*`).
sk_new_null()::Ptr{Cvoid} = ccall((:OPENSSL_sk_new_null, libcrypto), Ptr{Cvoid}, ())
function sk_push(sk::Ptr{Cvoid}, x::Ptr{Cvoid})::Bool
    return ccall((:OPENSSL_sk_push, libcrypto), Cint, (Ptr{Cvoid}, Ptr{Cvoid}), sk, x) != 0
end
function sk_pop(sk::Ptr{Cvoid})::Ptr{Cvoid}
    return ccall((:OPENSSL_sk_pop, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), sk)
end
function sk_shift(sk::Ptr{Cvoid})::Ptr{Cvoid}
    return ccall((:OPENSSL_sk_shift, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), sk)
end
function sk_dup(sk::Ptr{Cvoid})::Ptr{Cvoid}
    return ccall((:OPENSSL_sk_dup, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), sk)
end
function sk_free(sk::Ptr{Cvoid})::Nothing
    ccall((:OPENSSL_sk_free, libcrypto), Cvoid, (Ptr{Cvoid},), sk)
    return nothing
end

# PORT: ssl4pl.c unify_certificate_copies
# DIVERGES: (1).
"Unify `certs` with copies of the stack's certificates, last first; `tail` with the last one."
function unify_certificate_copies(
    ld::PL_local_data{T}, certs::term_t, tail::term_t, stack::Ptr{Cvoid}
)::Bool where {T}
    item = PL_new_term_ref(ld)
    list = PL_copy_term_ref(ld, certs)
    copy_of = stack != C_NULL ? sk_dup(stack) : Ptr{Cvoid}(C_NULL)
    cert = sk_pop(copy_of)
    retval = true

    while cert != C_NULL && retval
        retval &= PL_unify_list(ld, list, item, list)
        retval &= unify_certificate_blob_copy(ld, item, cert)
        cert = sk_pop(copy_of)
        if cert == C_NULL
            sk_free(copy_of)
            return PL_unify(ld, tail, item) && PL_unify_nil(ld, list)
        end
    end

    sk_free(copy_of)
    return retval && PL_unify_nil(ld, list)
end

# PORT: ssl4pl.c unify_certificate_copies_inorder
# DIVERGES: (1).
"Unify `certs` with copies of the stack's certificates, in order."
function unify_certificate_copies_inorder(
    ld::PL_local_data{T}, certs::term_t, stack::Ptr{Cvoid}
)::Bool where {T}
    item = PL_new_term_ref(ld)
    list = PL_copy_term_ref(ld, certs)
    copy_of = stack != C_NULL ? sk_dup(stack) : Ptr{Cvoid}(C_NULL)
    cert = sk_shift(copy_of)
    retval = true

    while cert != C_NULL && retval
        retval &= PL_unify_list(ld, list, item, list)
        retval &= unify_certificate_blob_copy(ld, item, cert)
        cert = sk_shift(copy_of)
    end

    sk_free(copy_of)
    return retval && PL_unify_nil(ld, list)
end

# PORT: ssl4pl.c get_certificate_blobs
# DIVERGES: (1). It returns the stack (which refers to the blobs' certificates), or `nothing` where the C returns false.
"The stack of the certificates of the list `certs`."
function get_certificate_blobs(
    ld::PL_local_data{T}, certs::term_t
)::Union{Nothing, Ptr{Cvoid}} where {T}
    tail = PL_copy_term_ref(ld, certs)
    head = PL_new_term_ref(ld)
    stack = sk_new_null()
    rc = true

    while rc && PL_get_list_ex(ld, tail, head, tail)
        cert = get_certificate_blob(ld, head)
        rc = cert !== nothing && sk_push(stack, cert)
    end
    rc = PL_get_nil_ex(ld, tail) && rc
    if !rc
        sk_free(stack)
        return nothing
    end
    return stack
end

#                  ******************************
#                  *           LOADING          *
#                  ******************************

# ORIGINAL: the format test of the load predicates: an ASN.1 sequence is taken as DER, anything else as PEM.
function is_der(stream::IOSTREAM)::Bool
    errors = ssl_error_queue_of()
    lent = ssl_lend_errors!(errors)                 # the stream may wait, or run Prolog
    c = Speekcode(stream)
    ssl_reclaim_errors!(errors, lent)
    return c == 0x30
end

# PORT: ssl4pl.c pl_load_public_key
# DIVERGES: (1).
"`load_public_key(+Stream, -Key)` (ssl4pl.c)."
function pl_load_public_key(
    ld::PL_local_data{T}, source::term_t, key_t::term_t
)::foreign_t where {T}
    stream = PL_get_stream_handle(ld, source)
    stream === nothing && return FFALSE
    key = with_read_bio(stream) do bio
        if is_der(stream)
            ccall(
                (:d2i_PUBKEY_bio, libcrypto),
                Ptr{Cvoid},
                (Ptr{Cvoid}, Ptr{Cvoid}),
                bio,
                C_NULL
            )
        else
            ccall(
                (:PEM_read_bio_PUBKEY, libcrypto), Ptr{Cvoid},
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}), bio, C_NULL, C_NULL,
                C_NULL
            )
        end
    end
    PL_release_stream(ld, stream)

    if key == C_NULL
        PL_permission_error(ld, "read", "key", source)
        return FFALSE
    end
    rc = unify_public_key(ld, key, key_t)
    ccall((:EVP_PKEY_free, libcrypto), Cvoid, (Ptr{Cvoid},), key)
    return rc ? FTRUE : FFALSE
end

# PORT: ssl4pl.c pl_load_private_key
# DIVERGES: (1).
"`load_private_key(+Stream, +Password, -Key)` (ssl4pl.c)."
function pl_load_private_key(
    ld::PL_local_data{T}, source::term_t, password::term_t, key_t::term_t
)::foreign_t where {T}
    chars = PL_get_chars(
        ld, password, UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION)
    )
    chars === nothing && return FFALSE
    password_chars = vcat(chars, 0x00)
    stream = PL_get_stream_handle(ld, source)
    stream === nothing && return FFALSE
    key = with_read_bio(stream) do bio
        if is_der(stream)                       # TBD: password
            ccall(
                (:d2i_PrivateKey_bio, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid}, Ptr{Cvoid}), bio,
                C_NULL
            )
        else
            ccall(
                (:PEM_read_bio_PrivateKey, libcrypto), Ptr{Cvoid},
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{UInt8}), bio, C_NULL, C_NULL,
                password_chars
            )
        end
    end
    PL_release_stream(ld, stream)

    if key == C_NULL
        PL_permission_error(ld, "read", "key", source)
        return FFALSE
    end
    rc = unify_private_key(ld, key, key_t)
    ccall((:EVP_PKEY_free, libcrypto), Cvoid, (Ptr{Cvoid},), key)
    return rc ? FTRUE : FFALSE
end

# PORT: ssl4pl.c pl_load_crl
# DIVERGES: (1).
"`load_crl(+Stream, -CRL)` (ssl4pl.c)."
function pl_load_crl(
    ld::PL_local_data{T}, source::term_t, list::term_t
)::foreign_t where {T}
    stream = PL_get_stream_handle(ld, source)
    stream === nothing && return FFALSE
    crl = with_read_bio(stream) do bio
        if is_der(stream)
            ccall(
                (:d2i_X509_CRL_bio, libcrypto),
                Ptr{Cvoid},
                (Ptr{Cvoid}, Ptr{Cvoid}),
                bio,
                C_NULL
            )
        else
            ccall(
                (:PEM_read_bio_X509_CRL, libcrypto), Ptr{Cvoid},
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}), bio, C_NULL, C_NULL,
                C_NULL
            )
        end
    end
    PL_release_stream(ld, stream)

    if crl == C_NULL
        ssl_deb(2, "Failed to load CRL")
        return FFALSE
    end
    result = unify_crl(ld, list, crl)
    ccall((:X509_CRL_free, libcrypto), Cvoid, (Ptr{Cvoid},), crl)
    return result ? FTRUE : FFALSE
end

# PORT: ssl4pl.c pl_load_certificate
# DIVERGES: (1).
"`load_certificate(+Stream, -Certificate)` (ssl4pl.c)."
function pl_load_certificate(
    ld::PL_local_data{T}, source::term_t, cert::term_t
)::foreign_t where {T}
    stream = PL_get_stream_handle(ld, source)
    stream === nothing && return FFALSE
    x509 = with_read_bio(stream) do bio
        if is_der(stream)
            ccall(
                (:d2i_X509_bio, libcrypto),
                Ptr{Cvoid},
                (Ptr{Cvoid}, Ptr{Cvoid}),
                bio,
                C_NULL
            )
        else
            ccall(
                (:PEM_read_bio_X509, libcrypto), Ptr{Cvoid},
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}), bio, C_NULL, C_NULL,
                C_NULL
            )
        end
    end
    PL_release_stream(ld, stream)

    if x509 == C_NULL
        raise_ssl_error(ld, ERR_get_error())
        return FFALSE
    end
    return unify_certificate_blob(ld, cert, x509) ? FTRUE : FFALSE
end

# PORT: ssl4pl.c load_certificates_from_file
# DIVERGES: (1).
"Push the PEM certificates of the file onto `certs`; false where there is none."
function load_certificates_from_file(
    ld::PL_local_data{T}, filename::String, certs::Ptr{Cvoid}
)::foreign_t where {T}
    count = 0
    fp = app_fopen(push!(Vector{UInt8}(filename), 0x00), "r")

    if fp == C_NULL
        name = PL_new_term_ref(ld)
        PL_put_atom_chars(ld, name, codeunits(filename))
        PL_existence_error(ld, "file", name)
        return FFALSE
    end
    while true
        cert = ccall(
            (:PEM_read_X509, libcrypto), Ptr{Cvoid},
            (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}), fp, C_NULL, C_NULL, C_NULL
        )
        cert == C_NULL && break
        sk_push(certs, cert)
        count += 1
    end
    app_fclose(fp)

    return count > 0 ? FTRUE : FFALSE
end

#                  ******************************
#                  *     CERTIFICATE FIELDS     *
#                  ******************************

# ORIGINAL: C's `NID_*` and `GEN_*` of the two extensions, and `X509_get_ext_d2i` (NULL where there is none).
const NID_subject_alt_name = 85
const NID_crl_distribution_points = 103
const GEN_DNS = 2
const GEN_URI = 6
function X509_ext_d2i(cert::Ptr{Cvoid}, nid::Int)::Ptr{Cvoid}
    return ccall(
        (:X509_get_ext_d2i, libcrypto), Ptr{Cvoid},
        (Ptr{Cvoid}, Cint, Ptr{Cvoid}, Ptr{Cvoid}),
        cert, nid, C_NULL, C_NULL
    )
end
function X509_has_ext(cert::Ptr{Cvoid}, nid::Int)::Bool
    i = ccall(
        (:X509_get_ext_by_NID, libcrypto), Cint, (Ptr{Cvoid}, Cint, Cint), cert, nid, -1
    )
    ext = ccall((:X509_get_ext, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid}, Cint), cert, i)
    return ext != C_NULL
end
sk_num(sk::Ptr{Cvoid})::Int =
    Int(ccall((:OPENSSL_sk_num, libcrypto), Cint, (Ptr{Cvoid},), sk))
function sk_value(sk::Ptr{Cvoid}, i::Int)::Ptr{Cvoid}
    return ccall((:OPENSSL_sk_value, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid}, Cint), sk, i)
end

# ORIGINAL: the members `type` and, at the next word, the union `d` of a `GENERAL_NAME`, as a string.
general_name_type(name::Ptr{Cvoid})::Int = Int(unsafe_load(Ptr{Cint}(name)))
function general_name_text(name::Ptr{Cvoid})::Vector{UInt8}
    return asn1_string_bytes(unsafe_load(Ptr{Ptr{Cvoid}}(name + 8)))
end

# ORIGINAL: the signature of a certificate and the OID of its algorithm (`palg->algorithm`).
function x509_signature(cert::Ptr{Cvoid})::Tuple{Ptr{Cvoid}, Ptr{Cvoid}}
    psig = Ref{Ptr{Cvoid}}(C_NULL)
    palg = Ref{Ptr{Cvoid}}(C_NULL)
    ccall(
        (:X509_get0_signature, libcrypto), Cvoid,
        (Ref{Ptr{Cvoid}}, Ref{Ptr{Cvoid}}, Ptr{Cvoid}), psig, palg, cert
    )
    return (psig[], unsafe_load(Ptr{Ptr{Cvoid}}(palg[])))
end

# PORT: ssl4pl.c fetch_subject
# DIVERGES: (1); the same for the other `fetch_*`.
function fetch_subject(
    ld::PL_local_data{T}, field::term_t, cert::Ptr{Cvoid}
)::Bool where {T}
    name = ccall((:X509_get_subject_name, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), cert)
    return unify_name(ld, field, name)
end

# PORT: ssl4pl.c fetch_issuer
function fetch_issuer(ld::PL_local_data{T}, field::term_t, cert::Ptr{Cvoid})::Bool where {T}
    name = ccall((:X509_get_issuer_name, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), cert)
    return unify_name(ld, field, name)
end

# PORT: ssl4pl.c fetch_version
function fetch_version(
    ld::PL_local_data{T}, field::term_t, cert::Ptr{Cvoid}
)::Bool where {T}
    version = ccall((:X509_get_version, libcrypto), Clong, (Ptr{Cvoid},), cert)
    return PL_unify_integer(ld, field, Int(version))
end

# PORT: ssl4pl.c fetch_serial
function fetch_serial(ld::PL_local_data{T}, field::term_t, cert::Ptr{Cvoid})::Bool where {T}
    method = ccall((:BIO_s_mem, libcrypto), Ptr{Cvoid}, ())
    mem = ccall((:BIO_new, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), method)
    if mem != C_NULL
        serial = ccall((:X509_get_serialNumber, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), cert)
        ccall((:i2a_ASN1_INTEGER, libcrypto), Cint, (Ptr{Cvoid}, Ptr{Cvoid}), mem, serial)
        p = Ref{Ptr{UInt8}}(C_NULL)
        n = BIO_get_mem_data(mem, p)
        rc =
            n > 0 &&
            PL_unify_atom_nchars(ld, field, n, copy(unsafe_wrap(Vector{UInt8}, p[], n)))
        BIO_free(mem)
        return rc
    end
    return false
end

# PORT: ssl4pl.c fetch_not_before
function fetch_not_before(
    ld::PL_local_data{T}, field::term_t, cert::Ptr{Cvoid}
)::Bool where {T}
    time = ccall((:X509_get0_notBefore, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), cert)
    return unify_asn1_time(ld, field, time)
end

# PORT: ssl4pl.c fetch_not_after
function fetch_not_after(
    ld::PL_local_data{T}, field::term_t, cert::Ptr{Cvoid}
)::Bool where {T}
    time = ccall((:X509_get0_notAfter, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), cert)
    return unify_asn1_time(ld, field, time)
end

# PORT: ssl4pl.c fetch_public_key
# DIVERGES: (1).
function fetch_public_key(
    ld::PL_local_data{T}, field::term_t, cert::Ptr{Cvoid}
)::Bool where {T}
    arg = PL_new_term_ref(ld)
    key = ccall((:X509_get_pubkey, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), cert)
    key == C_NULL && return false               # e.g., unsupported algorithm
    rc = unify_key(ld, key, nothing, arg)
    ccall((:EVP_PKEY_free, libcrypto), Cvoid, (Ptr{Cvoid},), key)
    # Code calls memberchk(key(Key), Cert) and passes Key on; certificate_field(Cert, public_key(Key)) then binds
    # public_key(public_key(rsa(...))), with two public_key/1 functors.
    return rc && PL_unify_term(
        _query_gd(ld), ld, field,
        PL_FUNCTOR_CHARS, codeunits("public_key"), 1,
        PL_TERM, arg
    )
end

# PORT: ssl4pl.c fetch_crls
# DIVERGES: (1).
function fetch_crls(ld::PL_local_data{T}, field::term_t, cert::Ptr{Cvoid})::Bool where {T}
    X509_has_ext(cert, NID_crl_distribution_points) || return PL_unify_nil(ld, field) # no CRL
    distpoints = X509_ext_d2i(cert, NID_crl_distribution_points)
    free_points =
        () ->
            ccall((:CRL_DIST_POINTS_free, libcrypto), Cvoid, (Ptr{Cvoid},), distpoints)
    # loop through the CRL points, putting them into a list
    crl = PL_new_term_ref(ld)
    crl_list = PL_copy_term_ref(ld, crl)
    crl_item = PL_new_term_ref(ld)

    for i in 0:(sk_num(distpoints) - 1)
        point = sk_value(distpoints, i)
        distpoint = unsafe_load(Ptr{Ptr{Cvoid}}(point))
        (distpoint == C_NULL || unsafe_load(Ptr{Cint}(distpoint)) != 0) && continue
        fullname = unsafe_load(Ptr{Ptr{Cvoid}}(distpoint + 8))
        # each point may have several names: all are put in
        for j in 0:(sk_num(fullname) - 1)
            name = sk_value(fullname, j)
            if name != C_NULL && general_name_type(name) == GEN_URI
                text = general_name_text(name)
                if !(
                    PL_unify_list(ld, crl_list, crl_item, crl_list) &&
                    PL_unify_chars(ld, crl_item, Int(PL_ATOM), length(text), text)
                )
                    free_points()
                    return false
                end
            end
        end
    end
    free_points()
    return PL_unify_nil(ld, crl_list) && PL_unify(ld, field, crl)
end

# PORT: ssl4pl.c fetch_sans
function fetch_sans(ld::PL_local_data{T}, field::term_t, cert::Ptr{Cvoid})::Bool where {T}
    X509_has_ext(cert, NID_subject_alt_name) || return PL_unify_nil(ld, field) # no SAN
    san_names = X509_ext_d2i(cert, NID_subject_alt_name)
    free_names =
        () -> ccall(
            (:OPENSSL_sk_pop_free, libcrypto), Cvoid, (Ptr{Cvoid}, Ptr{Cvoid}),
            san_names,
            cglobal((:GENERAL_NAME_free, libcrypto))
        )
    # loop through the SANs, putting them into a list
    san = PL_new_term_ref(ld)
    san_list = PL_copy_term_ref(ld, san)
    san_item = PL_new_term_ref(ld)

    for i in 0:(sk_num(san_names) - 1)
        name = sk_value(san_names, i)
        if name != C_NULL && general_name_type(name) == GEN_DNS
            text = general_name_text(name)
            if !(
                PL_unify_list(ld, san_list, san_item, san_list) &&
                PL_unify_chars(ld, san_item, Int(PL_ATOM), length(text), text)
            )
                free_names()
                return false
            end
        end
    end
    free_names()
    return PL_unify_nil(ld, san_list) && PL_unify(ld, field, san)
end

# PORT: ssl4pl.c fetch_signature
function fetch_signature(
    ld::PL_local_data{T}, field::term_t, cert::Ptr{Cvoid}
)::Bool where {T}
    psig, _ = x509_signature(cert)
    return unify_bytes_hex(ld, field, ASN1_STRING_length(psig), asn1_string_bytes(psig))
end

# PORT: ssl4pl.c fetch_signature_algorithm
function fetch_signature_algorithm(
    ld::PL_local_data{T}, field::term_t, cert::Ptr{Cvoid}
)::Bool where {T}
    _, algorithm = x509_signature(cert)
    nid = ccall((:OBJ_obj2nid, libcrypto), Cint, (Ptr{Cvoid},), algorithm)
    salgorithm = ccall((:OBJ_nid2sn, libcrypto), Ptr{UInt8}, (Cint,), nid)
    if salgorithm != C_NULL
        bytes = c_string_bytes(salgorithm)
        return PL_unify_chars(ld, field, Int(PL_ATOM) | Int(REP_UTF8), length(bytes), bytes)
    end
    return false
end

# PORT: ssl4pl.c fetch_hash
function fetch_hash(ld::PL_local_data{T}, field::term_t, cert::Ptr{Cvoid})::Bool where {T}
    _, algorithm = x509_signature(cert)
    return unify_hash(ld, field, algorithm, hash_X509_digest_wrapper, cert)
end

# PORT: ssl4pl.c fetch_to_be_signed
function fetch_to_be_signed(
    ld::PL_local_data{T}, field::term_t, cert::Ptr{Cvoid}
)::Bool where {T}
    tbs = Ref{Ptr{UInt8}}(C_NULL)
    tbs_len = Int(
        ccall((:i2d_re_X509_tbs, libcrypto), Cint, (Ptr{Cvoid}, Ref{Ptr{UInt8}}), cert, tbs)
    )
    rc = false
    if tbs_len >= 0
        rc = unify_bytes_hex(
            ld, field, tbs_len, copy(unsafe_wrap(Vector{UInt8}, tbs[], tbs_len))
        )
    end
    OPENSSL_free(tbs[])
    return rc
end

# PORT: ssl4pl.c certificate_fields
# DIVERGES: the names only; `fetch_certificate_field` is the column of function pointers.
"The fields of a certificate, in the order `certificate_field/2` enumerates them."
const certificate_fields = (
    "subject", "issuer", "not_before", "not_after", "version", "serial", "public_key",
    "crls", "sans", "signature", "signature_algorithm", "hash", "to_be_signed"
)

# ORIGINAL: the call of `certificate_fields[i].fetch`.
function fetch_certificate_field(
    ld::PL_local_data{T}, name::String, field::term_t, cert::Ptr{Cvoid}
)::Bool where {T}
    name == "subject" && return fetch_subject(ld, field, cert)
    name == "issuer" && return fetch_issuer(ld, field, cert)
    name == "not_before" && return fetch_not_before(ld, field, cert)
    name == "not_after" && return fetch_not_after(ld, field, cert)
    name == "version" && return fetch_version(ld, field, cert)
    name == "serial" && return fetch_serial(ld, field, cert)
    name == "public_key" && return fetch_public_key(ld, field, cert)
    name == "crls" && return fetch_crls(ld, field, cert)
    name == "sans" && return fetch_sans(ld, field, cert)
    name == "signature" && return fetch_signature(ld, field, cert)
    name == "signature_algorithm" && return fetch_signature_algorithm(ld, field, cert)
    name == "hash" && return fetch_hash(ld, field, cert)
    return fetch_to_be_signed(ld, field, cert)
end

# PORT: ssl4pl.c fetch_field
# DIVERGES: (1). `index` is the 0-based row; it returns the term reference of `Name(Value)` (`current_field`), or
# `nothing` where the C returns 0.
"`Name(Value)` of the field at `index` of the certificate, or `nothing` past the last field or on a failure."
function fetch_field(
    ld::PL_local_data{T}, index::Int, cert::Ptr{Cvoid}
)::Union{Nothing, term_t} where {T}
    index < length(certificate_fields) || return nothing
    name = certificate_fields[index + 1]
    arg = PL_new_term_ref(ld)
    rc = fetch_certificate_field(ld, name, arg, cert)
    current_field = PL_new_term_ref(ld)
    rc || return nothing
    PL_unify_term(
        _query_gd(ld), ld, current_field,
        PL_FUNCTOR_CHARS, codeunits(name), 1,
        PL_TERM, arg
    ) || return nothing
    return current_field
end

# PORT: ssl4pl.c pl_certificate_field
# DIVERGES: (1). The C's allocated `field_enum` is the retry integer (the row): the certificate is read from its blob
# again on a redo, and a deterministic call leaves no choice point, so nothing is allocated or freed.
"`certificate_field(+Certificate, ?Field)`: nondeterministic where `Field` is unbound (ssl4pl.c)."
function pl_certificate_field(
    ld::PL_local_data{T}, certificate::term_t, field::term_t, handle::control_t{T}
)::foreign_t where {T}
    ctl = PL_foreign_control(handle)
    index = 0
    deterministic = false
    if ctl == FRG_CUTTED
        return FTRUE
    elseif ctl != FRG_FIRST_CALL && ctl != FRG_REDO
        return FFALSE
    end
    cert = get_certificate_blob(ld, certificate)
    cert === nothing && return FFALSE
    if ctl == FRG_REDO
        index = PL_foreign_context(handle)
    elseif !PL_is_variable(ld, field)               # deterministic case
        na = PL_get_name_arity(ld, field)
        if na === nothing || na[2] != 1
            PL_type_error(ld, "field", field)
            return FFALSE
        end
        namec = _term_atom_text(ld, na[1])
        row = findfirst(==(namec), certificate_fields)
        if row === nothing
            PL_existence_error(ld, "field", field)
            return FFALSE
        end
        index = row - 1
        deterministic = true
    end

    current_field = fetch_field(ld, index, cert)
    current_field === nothing && return FFALSE
    PL_unify(ld, field, current_field) || return FFALSE
    deterministic && return FTRUE
    return PL_retry(index + 1)
end

# PORT: ssl4pl.c pl_verify_certificate_issuer
# DIVERGES: (1).
"`verify_certificate_issuer(+Certificate, +IssuerCertificate)` (ssl4pl.c)."
function pl_verify_certificate_issuer(
    ld::PL_local_data{T}, certificate::term_t, issuer_certificate::term_t
)::foreign_t where {T}
    cert = get_certificate_blob(ld, certificate)
    cert === nothing && return FFALSE
    issuer_cert = get_certificate_blob(ld, issuer_certificate)
    issuer_cert === nothing && return FFALSE
    rc = ccall(
        (:X509_check_issued, libcrypto), Cint, (Ptr{Cvoid}, Ptr{Cvoid}), issuer_cert, cert
    )
    return rc == 0 ? FTRUE : FFALSE              # X509_V_OK
end

# PORT: ssl4pl.c pl_same_certificate
# DIVERGES: (1).
"`same_certificate(+CertificateA, +CertificateB)` (ssl4pl.c)."
function pl_same_certificate(
    ld::PL_local_data{T}, A::term_t, B::term_t
)::foreign_t where {T}
    a = get_certificate_blob(ld, A)
    a === nothing && return FFALSE
    b = get_certificate_blob(ld, B)
    b === nothing && return FFALSE
    rc = ccall((:X509_cmp, libcrypto), Cint, (Ptr{Cvoid}, Ptr{Cvoid}), a, b)
    return rc == 0 ? FTRUE : FFALSE
end

#                  ******************************
#                  *          WRITING           *
#                  ******************************

# PORT: cryptolib.c bio_write_text
# The C counts a character while `Sputcode` returns non-zero.
function bio_write_text(bio::Ptr{Cvoid}, buf::Ptr{UInt8}, len::Cint)::Cint
    stream = bio_stream(bio)
    errors = ssl_error_queue_of()
    lent = ssl_lend_errors!(errors)
    r = 0
    for i in 1:Int(len)
        Sputcode(Int(unsafe_load(buf, i)), stream) != 0 || break
        r += 1
    end
    Sflush(stream)
    ssl_reclaim_errors!(errors, lent)
    return Cint(r)
end

# PORT: cryptolib.c write_text_method_init
# DIVERGES: returns the method where the C stores it in a static; NULL where libcrypto
# makes none.
"Make the BIO method of `bio_write_text_method` (cryptolib.c)."
function write_text_method_init()::Ptr{Cvoid}
    wm = ccall((:BIO_meth_new, libcrypto), Ptr{Cvoid}, (Cint, Cstring), 1025, "write")
    wm == C_NULL && return wm
    write = @cfunction(bio_write_text, Cint, (Ptr{Cvoid}, Ptr{UInt8}, Cint))
    ctrl = @cfunction(bio_control, Clong, (Ptr{Cvoid}, Cint, Clong, Ptr{Cvoid}))
    create = @cfunction(bio_create, Cint, (Ptr{Cvoid},))
    destroy = @cfunction(bio_destroy, Cint, (Ptr{Cvoid},))
    set_write = ccall(
        (:BIO_meth_set_write, libcrypto), Cint, (Ptr{Cvoid}, Ptr{Cvoid}), wm, write
    )
    set_ctrl = ccall(
        (:BIO_meth_set_ctrl, libcrypto), Cint, (Ptr{Cvoid}, Ptr{Cvoid}), wm, ctrl
    )
    set_create = ccall(
        (:BIO_meth_set_create, libcrypto), Cint, (Ptr{Cvoid}, Ptr{Cvoid}), wm, create
    )
    set_destroy = ccall(
        (:BIO_meth_set_destroy, libcrypto), Cint, (Ptr{Cvoid}, Ptr{Cvoid}), wm, destroy
    )
    if set_write <= 0 || set_ctrl <= 0 || set_create <= 0 || set_destroy <= 0
        ccall((:BIO_meth_free, libcrypto), Cvoid, (Ptr{Cvoid},), wm)
        return Ptr{Cvoid}(C_NULL)
    end
    return wm
end

# PORT: cryptolib.c bio_write_text_method
# DIVERGES: as `bio_read_method`.
"A BIO method that writes text to a Prolog stream."
bio_write_text_method()::Ptr{Cvoid} = write_text_method_init()

# PORT: ssl4pl.c pl_write_certificate
# DIVERGES: (1). `Options` is not read, as in the C.
"`write_certificate(+Stream, +Certificate, +Options)`: the certificate in PEM (ssl4pl.c)."
function pl_write_certificate(
    ld::PL_local_data{T}, sink::term_t, cert_term::term_t, options::term_t
)::foreign_t where {T}
    x509 = get_certificate_blob(ld, cert_term)
    x509 === nothing && return FFALSE
    stream = PL_get_stream_handle(ld, sink)
    stream === nothing && return FFALSE
    method = bio_write_text_method()
    bio = ccall((:BIO_new, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), method)
    rc = Cint(0)
    GC.@preserve stream begin
        ccall(
            (:BIO_set_ex_data, libcrypto), Cint, (Ptr{Cvoid}, Cint, Ptr{Cvoid}), bio, 0,
            pointer_from_objref(stream)
        )
        rc = ccall(
            (:PEM_write_bio_X509, libcrypto), Cint, (Ptr{Cvoid}, Ptr{Cvoid}), bio, x509
        )
        BIO_free(bio)
    end
    ccall((:BIO_meth_free, libcrypto), Cvoid, (Ptr{Cvoid},), method)
    PL_release_stream(ld, stream)
    return rc != 0 ? FTRUE : FFALSE
end

#                  ******************************
#                  *        CONTEXT BLOBS       *
#                  ******************************

# ORIGINAL: the root set (5) belongs to the database: threads that make or free configurations change it under this lock.
const ssl_contexts_lock = ReentrantLock()

# ORIGINAL: one holder of `config` is added to the root set.
function ssl_root!(config::PL_SSL)::Nothing
    lock(ssl_contexts_lock) do
        push!(config.gd.ssl_contexts, config)
    end
    return nothing
end

# ORIGINAL: one holder of `config` is taken from the root set.
function ssl_unroot!(config::PL_SSL)::Nothing
    lock(ssl_contexts_lock) do
        i = findfirst(c -> c === config, config.gd.ssl_contexts)
        i === nothing || deleteat!(config.gd.ssl_contexts, i)
    end
    return nothing
end

# PORT: ssl4pl.c symbol_ssl
# DIVERGES: it takes the blob's data, the eight bytes of the pointer, where the C takes the atom.
"The configuration the data of an `ssl_context` blob point at."
function symbol_ssl(data::AbstractVector{UInt8})::PL_SSL
    p = Ptr{Cvoid}(only(reinterpret(UInt, data)))
    return unsafe_pointer_to_objref(p)::PL_SSL
end

# PORT: ssl4pl.c acquire_ssl
"The `acquire` hook: the configuration notes its blob."
function acquire_ssl(data::AbstractVector{UInt8}, atom::word)::Nothing
    conf = symbol_ssl(data)
    conf.atom = atom
    return nothing
end

# PORT: ssl4pl.c ssl_exit
"Free the `SSL_CTX` of `config`; libssl then calls `ssl_config_free` when its last connection is gone."
function ssl_exit(config::Union{Nothing, PL_SSL})::Nothing
    if config !== nothing
        if config.ctx != C_NULL
            ssl_deb(1, "Calling SSL_CTX_free()\n")
            ccall((:SSL_CTX_free, libssl), Cvoid, (Ptr{Cvoid},), config.ctx) # doesn't call free hook?
        else
            ssl_deb(1, "config without CTX encountered\n")
        end
    end

    ssl_deb(1, "Controlled exit\n")
    return nothing
end

# PORT: ssl4pl.c release_ssl
# DIVERGES: (5): the blob's hold on the configuration is dropped.
"The `release` hook."
function release_ssl(ld::PL_local_data{T}, aref::word)::Bool where {T}
    conf = symbol_ssl(PL_blob_data(ld, aref)[1]::Vector{UInt8})::PL_SSL{T}
    ssl_exit(conf) # conf is freed by an internal call from OpenSSL via ssl_config_free()
    ssl_unroot!(conf)
    return true
end

# PORT: ssl4pl.c compare_ssl
"The `compare` hook: the order of the addresses."
function compare_ssl(ld::PL_local_data{T}, a::word, b::word)::Int where {T}
    ssla = UInt(pointer_from_objref(symbol_ssl(PL_blob_data(ld, a)[1]::Vector{UInt8})))
    sslb = UInt(pointer_from_objref(symbol_ssl(PL_blob_data(ld, b)[1]::Vector{UInt8})))
    return cmp(ssla, sslb)
end

# PORT: ssl4pl.c write_ssl
"The `write` hook: `<ssl_context>(0x...)`."
function write_ssl(
    ld::PL_local_data{T}, s::IOSTREAM, symbol::word, flags::Int
)::Bool where {T}
    ssl = symbol_ssl(PL_blob_data(ld, symbol)[1]::Vector{UInt8})
    Sfprintf(s, "<ssl_context>(%p)", UInt(pointer_from_objref(ssl)))
    return true
end

# PORT: ssl4pl.c ssl_context_type
"The blob type of an SSL context (ssl4pl.c)."
const ssl_context_type = PL_blob_t(
    PL_BLOB_UNIQUE, "ssl_context", release_ssl, compare_ssl, write_ssl, acquire_ssl,
    nothing, nothing
)

# PORT: ssl4pl.c unify_conf
# DIVERGES: (1), (5). The blob's hold is taken before the atom is made, since the atom exists also where the
# unification fails; the pointer to the freed `SSL_CTX` is then cleared, so that `release_ssl` does not free it again.
"Unify `config` with a blob for `conf`; else `uninstantiation_error`, and the context is freed."
function unify_conf(
    ld::PL_local_data{T}, config::term_t, conf::PL_SSL{T}
)::Bool where {T}
    bytes = collect(reinterpret(UInt8, UInt[UInt(pointer_from_objref(conf))]))
    ssl_root!(conf)
    PL_unify_blob(ld, config, bytes, length(bytes), ssl_context_type) && return true

    ssl_exit(conf)
    conf.ctx = Ptr{Cvoid}(C_NULL)
    if PL_exception(ld, 0) == 0
        return PL_uninstantiation_error(ld, config)
    end

    return false
end

# PORT: ssl4pl.c get_conf
# DIVERGES: (1). It returns the configuration, or `nothing` where the C returns false.
"The configuration of the blob in `config`; else `type_error(ssl_context, _)`."
function get_conf(
    ld::PL_local_data{T}, config::term_t
)::Union{Nothing, PL_SSL{T}} where {T}
    r = PL_get_blob(ld, config)
    if r !== nothing && r[3] === ssl_context_type
        ssl = symbol_ssl(r[1])::PL_SSL{T}

        ssl.magic == SSL_CONFIG_MAGIC ||
            error("assertion failed: ssl->magic == SSL_CONFIG_MAGIC")
        return ssl
    end

    PL_type_error(ld, "ssl_context", config)
    return nothing
end

#                  ******************************
#                  *          CALLBACK          *
#                  ******************************

# PORT: ssl4pl.c pl_pem_passwd_hook
# DIVERGES: (1). It returns the text, or `nothing` for NULL; `ssl_cb_pem_passwd` copies it to the buffer of `size`
# bytes, where the C also copies it here.
"The password the closure of `config` gives by `call(CB, +SSL, -Passwd)`."
function pl_pem_passwd_hook(
    ld::PL_local_data{T}, config::PL_SSL{T}, size::Int
)::Union{Nothing, Vector{UInt8}} where {T}
    lent = ssl_lend_errors!(ld.ssl_errors)
    fid = PL_open_foreign_frame(ld)
    av = PL_new_term_refs(ld, 3)
    call3 = PL_predicate(ld, "call", 3, nothing)
    passwd = nothing

    # call(CB, +SSL, -Passwd)
    PL_recorded(ld, config.cb_pem_passwd.goal::record{T}, av + 0)

    PL_put_atom_api(ld, av + 1, config.atom)
    if PL_call_predicate(
        config.gd, ld, config.cb_pem_passwd.var"module", PL_Q_PASS_EXCEPTION, call3, av
    )
        text = PL_get_nchars(ld, av + 2, UInt32(CVT_ALL))
        if text !== nothing
            if text[1] >= size
                PL_warning(config.gd, ld, "pem_passwd too long")
            end
            passwd = text[2]
        else
            PL_warning(config.gd, ld, "pem_passwd_hook returned wrong type")
        end
    end

    PL_close_foreign_frame(ld, fid)
    ssl_reclaim_errors!(ld.ssl_errors, lent)

    return passwd
end

# PORT: ssl4pl.c print_hook_exception
# DIVERGES: (1).
"""
Print and clear a pending exception raised by a hook that is called from an OpenSSL callback: it cannot be passed to
Prolog from there (ssl4pl.c).
"""
function print_hook_exception(ld::PL_local_data{T})::Nothing where {T}
    ex = PL_exception(ld, 0)
    if ex != 0
        av = PL_new_term_refs(ld, 2)

        if PL_put_atom_chars(ld, av + 0, codeunits("error")) &&
            PL_put_term_api(ld, av + 1, ex)
            PL_clear_exception(ld)
            PL_call_predicate(
                _query_gd(ld), ld, nothing, PL_Q_NODEBUG | PL_Q_CATCH_EXCEPTION,
                PL_predicate(ld, "print_message", 2, "system"), av
            )
        else
            PL_clear_exception(ld)
        end
    end
    return nothing
end

# PORT: ssl4pl.c pl_sni_hook
# DIVERGES: (1). `host` is the name's bytes. The C's `*error` is the second value.
"""
The configuration the closure of `config` gives by `call(CB, +SSL0, +Hostname, -SSL)`, or `nothing`; and whether the
closure raised an exception, which is printed.
"""
function pl_sni_hook(
    ld::PL_local_data{T}, config::PL_SSL{T}, host::Vector{UInt8}
)::Tuple{Union{Nothing, PL_SSL{T}}, Bool} where {T}
    lent = ssl_lend_errors!(ld.ssl_errors)
    fid = PL_open_foreign_frame(ld)
    av = PL_new_term_refs(ld, 4)

    call4 = PL_predicate(ld, "call", 4, nothing)
    new_config = nothing
    error = false

    # call(CB, +SSL0, +Hostname, -SSL)
    PL_recorded(ld, config.cb_sni.goal::record{T}, av + 0)
    PL_put_atom_api(ld, av + 1, config.atom)
    if PL_unify_chars(ld, av + 2, PL_ATOM | REP_UTF8, length(host), host) &&
        PL_call_predicate(
        config.gd, ld, config.cb_sni.var"module", PL_Q_PASS_EXCEPTION, call4, av
    )
        new_config = get_conf(ld, av + 3)
        new_config === nothing && PL_warning(config.gd, ld, "sni_hook returned wrong type")
    elseif PL_exception(ld, 0) != 0
        print_hook_exception(ld)
        error = true
    end

    PL_close_foreign_frame(ld, fid)
    ssl_reclaim_errors!(ld.ssl_errors, lent)
    return (new_config, error)
end

# PORT: ssl4pl.c pl_cert_verify_hook
# DIVERGES: (1), (2). `error` is the text's bytes.
"Call the closure of `config` as `call(CB, +SSL, +ProblemCert, +AllCerts, +FirstCert, +Error)`."
function pl_cert_verify_hook(
    ld::PL_local_data{T}, config::PL_SSL{T}, cert::Ptr{Cvoid}, ctx::Ptr{Cvoid},
    error::AbstractVector{UInt8}, error_unknown::Bool
)::Bool where {T}
    lent = ssl_lend_errors!(ld.ssl_errors)
    fid = PL_open_foreign_frame(ld)
    av = PL_new_term_refs(ld, 6)
    error_term = PL_new_term_ref(ld)
    call6 = PL_predicate(ld, "call", 6, nothing)
    stack = ccall((:X509_STORE_CTX_get0_chain, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), ctx)

    PL_recorded(ld, config.cb_cert_verify.goal::record{T}, av + 0)

    # call(CB, +SSL, +ProblemCert, +AllCerts, +FirstCert, +Error)

    PL_put_atom_api(ld, av + 1, config.atom)
    if error_unknown
        val = PL_unify_term(
            config.gd, ld, error_term,
            PL_FUNCTOR_CHARS, codeunits("unknown"), 1,
            PL_CHARS, error
        )
    else
        val = PL_unify_atom_chars(ld, error_term, error)
    end
    val &= (
        unify_certificate_blob_copy(ld, av + 2, cert) &&
        unify_certificate_copies(ld, av + 3, av + 4, stack) &&
        PL_unify(ld, av + 5, error_term) &&
        PL_call_predicate(
            config.gd, ld, config.cb_cert_verify.var"module", PL_Q_PASS_EXCEPTION,
            call6, av
        )
    )

    PL_close_foreign_frame(ld, fid)
    ssl_reclaim_errors!(ld.ssl_errors, lent)

    return val
end

# PORT: ssl4pl.c syscall_error
# DIVERGES: (1).
"`error(ssl_error(syscall, Op, E, String), _)` as a term reference."
function syscall_error(ld::PL_local_data{T}, op::String, e::Int)::term_t where {T}
    ex = PL_new_term_ref(ld)
    if ex != 0 &&
        PL_unify_term(
        _query_gd(ld), ld, ex,
        PL_FUNCTOR_CHARS, codeunits("error"), 2,
        PL_FUNCTOR_CHARS, codeunits("ssl_error"), 4,
        PL_CHARS, codeunits("syscall"),
        PL_CHARS, codeunits(op),
        PL_INT, e,
        PL_CHARS, codeunits(Libc.strerror(e)),
        PL_VARIABLE
    )
        return ex
    end

    return PL_exception(ld, 0)
end

# PORT: ssl4pl.c unexpected_eof
# DIVERGES: (1). The instance is not read, as in the C.
"`error(ssl_error('SSL_eof', ssl, negotiate, 'Unexpected end-of-file'), _)` as a term reference."
function unexpected_eof(
    ld::PL_local_data{T}, instance::PL_SSL_INSTANCE{T}
)::term_t where {T}
    ex = PL_new_term_ref(ld)
    if ex != 0 &&
        PL_unify_term(
        _query_gd(ld), ld, ex,
        PL_FUNCTOR_CHARS, codeunits("error"), 2,
        PL_FUNCTOR_CHARS, codeunits("ssl_error"), 4,
        PL_CHARS, codeunits("SSL_eof"),
        PL_CHARS, codeunits("ssl"),
        PL_CHARS, codeunits("negotiate"),
        PL_CHARS, codeunits("Unexpected end-of-file"),
        PL_VARIABLE
    )
        return ex
    end

    return PL_exception(ld, 0)
end

# PORT: ssl4pl.c status_role
@enum status_role STAT_NEGOTIATE STAT_READ STAT_WRITE

# ORIGINAL: the values of <openssl/ssl.h> and <openssl/bio.h> (OpenSSL 3).
const SSL_ERROR_SSL = 1
const SSL_ERROR_WANT_READ = 2
const SSL_ERROR_WANT_WRITE = 3
const SSL_ERROR_SYSCALL = 5
const SSL_ERROR_ZERO_RETURN = 6
const SSL_ERROR_WANT_CONNECT = 7
const SSL_ERROR_WANT_ACCEPT = 8
const BIO_CTRL_EOF = 2

# ORIGINAL: C's macro `BIO_eof(SSL_get_rbio(ssl))`, or of the write BIO.
function ssl_bio_eof(ssl::Ptr{Cvoid}, write::Bool)::Bool
    bio = if write
        ccall((:SSL_get_wbio, libssl), Ptr{Cvoid}, (Ptr{Cvoid},), ssl)
    else
        ccall((:SSL_get_rbio, libssl), Ptr{Cvoid}, (Ptr{Cvoid},), ssl)
    end
    return ccall(
        (:BIO_ctrl, libcrypto), Clong, (Ptr{Cvoid}, Cint, Clong, Ptr{Cvoid}), bio,
        BIO_CTRL_EOF, 0, C_NULL
    ) != 0
end

# PORT: ssl4pl.c ssl_inspect_status
# DIVERGES: (1), (4). `errno` is read first, before any call made here can change it.
"The status of the `SSL` call that returned `ssl_ret`; an error is raised or set on the data stream."
function ssl_inspect_status(
    ld::PL_local_data{T}, instance::PL_SSL_INSTANCE{T}, ssl_ret::Int, role::status_role
)::SSL_PL_STATUS where {T}
    ssl_ret > 0 && return SSL_PL_OK

    sys_errno = Int(Libc.errno())
    code = Int(
        ccall((:SSL_get_error, libssl), Cint, (Ptr{Cvoid}, Cint), instance.ssl, ssl_ret)
    )

    # Whether the underlying BIO blocks or not, retry; a wire stream that hit its timeout must not be retried
    # (see the comment in ssl4pl.c).
    if code == SSL_ERROR_WANT_READ
        sread = instance.sread
        sread !== nothing && (sread.flags & SIO_TIMEOUT) != 0 && return SSL_PL_ERROR
        return SSL_PL_RETRY
    elseif code == SSL_ERROR_WANT_WRITE
        swrite = instance.swrite
        swrite !== nothing && (swrite.flags & SIO_TIMEOUT) != 0 && return SSL_PL_ERROR
        return SSL_PL_RETRY
    elseif code == SSL_ERROR_WANT_CONNECT || code == SSL_ERROR_WANT_ACCEPT
        return SSL_PL_RETRY
    elseif code == SSL_ERROR_ZERO_RETURN
        return SSL_PL_OK
    elseif code == SSL_ERROR_SSL
        instance.fatal_alert = true
    end

    # On the handling of end of file across OpenSSL versions see the comment in ssl4pl.c.

    error = ERR_get_error()

    if code == SSL_ERROR_SYSCALL
        instance.fatal_alert = true

        if (role == STAT_READ && Sferror(instance.dread::IOSTREAM) != 0) ||
            (role == STAT_WRITE && Sferror(instance.dwrite::IOSTREAM) != 0)
            return SSL_PL_ERROR
        end

        if role == STAT_READ && ssl_bio_eof(instance.ssl, false)
            instance.config.close_notify || return SSL_PL_OK
            Sseterr(instance.dread::IOSTREAM, SIO_FERR, "SSL: unexpected end-of-file")
        elseif role == STAT_WRITE && ssl_bio_eof(instance.ssl, true)
            Sseterr(instance.dwrite::IOSTREAM, SIO_FERR, "SSL: unexpected end-of-file")
        elseif role == STAT_NEGOTIATE
            PL_raise_exception(
                ld,
                if error == 0
                    unexpected_eof(ld, instance)
                else
                    syscall_error(ld, "ssl_negotiate", sys_errno)
                end
            )
        end

        return SSL_PL_ERROR
    end

    if role == STAT_NEGOTIATE
        raise_ssl_error(ld, error)
    elseif role == STAT_READ
        Sset_exception(ld, instance.dread::IOSTREAM, ssl_error_term(ld, error))
    else
        Sset_exception(ld, instance.dwrite::IOSTREAM, ssl_error_term(ld, error))
    end

    return SSL_PL_ERROR
end

#                  ******************************
#                  *       CONFIGURATIONS       *
#                  ******************************

# PORT: ssl4pl.c ssl_new
# DIVERGES: (3), (5). The database is an argument; the C's `malloc` cannot fail here. The hold taken is the one
# `ssl_free` drops.
"New state and configuration storage for an SSL session."
function ssl_new(gd::PL_global_data{T})::PL_SSL{T} where {T}
    new_config = PL_SSL{T}(
        gd,
        SSL_CONFIG_MAGIC,                               # magic
        PL_SSL_NONE,                                    # role
        false,                                          # close_parent
        false,                                          # always_check_subject
        0,                                              # atom
        false,                                          # close_notify
        C_NULL,                                         # ctx
        -1,                                             # idx
        nothing,                                        # host
        nothing,                                        # cacerts
        nothing,                                        # certificate_file
        nothing,                                        # key_file
        PL_CERT_KEY_PAIR[],                             # cert_key_pairs
        nothing,                                        # cipher_list
        nothing,                                        # ecdh_curve
        nothing,                                        # groups
        C_NULL,                                         # crl_list
        nothing,                                        # password
        false,                                          # crl_required
        false,                                          # peer_cert_required
        PL_SSL_PROTOCOL(false, 0),                      # min_protocol
        PL_SSL_PROTOCOL(false, 0),                      # max_protocol
        PL_SSL_CALLBACK{T}(nothing, nothing),           # cb_cert_verify
        PL_SSL_CALLBACK{T}(nothing, nothing),           # cb_pem_passwd
        PL_SSL_CALLBACK{T}(nothing, nothing),           # cb_sni
        PL_SSL_CALLBACK{T}(nothing, nothing),           # cb_alpn_proto
        nothing                                         # alpn_protos
    )
    ssl_root!(new_config)
    ssl_deb(1, "Allocated config structure\n")

    return new_config
end

# PORT: ssl4pl.c ssl_free
# DIVERGES: (3), (5). Where the C frees a string or the structure, the field or the hold is dropped.
"Free the resources of the state and configuration of `config`."
function ssl_free(config::Union{Nothing, PL_SSL})::Nothing
    if config !== nothing
        config.magic == SSL_CONFIG_MAGIC ||
            error("assertion failed: config->magic == SSL_CONFIG_MAGIC")
        config.magic = 0
        config.host = nothing
        free_cacert_stack(config.cacerts)
        config.certificate_file = nothing
        config.key_file = nothing
        config.cipher_list = nothing
        config.ecdh_curve = nothing
        config.groups = nothing
        if config.crl_list != C_NULL
            ccall(
                (:OPENSSL_sk_pop_free, libcrypto), Cvoid, (Ptr{Cvoid}, Ptr{Cvoid}),
                config.crl_list, cglobal((:X509_CRL_free, libcrypto))
            )
        end
        for pair in config.cert_key_pairs
            ccall((:X509_free, libcrypto), Cvoid, (Ptr{Cvoid},), pair.certificate_X509)
            pair.certificate = nothing
            pair.key = nothing
        end
        config.password = nothing

        config.cb_sni.goal === nothing || PL_erase(config.gd, config.cb_sni.goal)
        config.cb_pem_passwd.goal === nothing ||
            PL_erase(config.gd, config.cb_pem_passwd.goal)
        config.cb_cert_verify.goal === nothing ||
            PL_erase(config.gd, config.cb_cert_verify.goal)
        config.cb_alpn_proto.goal === nothing ||
            PL_erase(config.gd, config.cb_alpn_proto.goal)
        config.alpn_protos = nothing

        ssl_unroot!(config)
        ssl_deb(1, "Released config structure\n")
    else
        ssl_deb(1, "No config structure to release\n")
    end
    return nothing
end

# PORT: ssl4pl.c ssl_config_new
# DIVERGES: (5). It is not the index's `new` callback, which has no database: `ssl_init` calls it on the `SSL_CTX` it
# made. It returns the configuration, or `nothing` where it cannot be saved.
"Make the configuration of the new `SSL_CTX` `ctx` and save it at the index `ssl_ctx_idx`."
function ssl_config_new(
    gd::PL_global_data{T}, ctx::Ptr{Cvoid}
)::Union{Nothing, PL_SSL{T}} where {T}
    config = ssl_new(gd)
    if ccall(
        (:SSL_CTX_set_ex_data, libssl), Cint, (Ptr{Cvoid}, Cint, Ptr{Cvoid}), ctx,
        gd.ssl_ctx_idx, pointer_from_objref(config)
    ) == 0
        ssl_err("Cannot save application data\n")
        ssl_free(config)
        return nothing
    end

    return config
end

# PORT: ssl4pl.c ssl_config_dup
"The `dup` callback of the index: nothing to do."
function ssl_config_dup(
    to::Ptr{Cvoid}, from::Ptr{Cvoid}, pl_ssl::Ptr{Cvoid}, parent_ctx_idx::Cint, argl::Clong,
    argp::Ptr{Cvoid}
)::Cint
    return Cint(1)
end

# PORT: ssl4pl.c ssl_config_free
# DIVERGES: the configuration is the callback's `pl_ssl`, the value of this index, where the C reads it from `ctx`; a
# Julia exception is printed and does not cross the C frames.
"The `free` callback of the index: free the configuration of the `SSL_CTX`."
function ssl_config_free(
    ctx::Ptr{Cvoid}, pl_ssl::Ptr{Cvoid}, parent_ctx::Ptr{Cvoid}, parent_ctx_idx::Cint,
    argl::Clong, argp::Ptr{Cvoid}
)::Cvoid
    try
        ssl_deb(1, "calling ssl_config_free()\n")
        if pl_ssl != C_NULL
            # A dynamic call: the callback does not know the configuration's term type, and a direct call would make inference go through the kernel without it.
            Base.invokelatest(ssl_free, unsafe_pointer_to_objref(pl_ssl)::PL_SSL)::Nothing
        end
    catch e
        text = Base.invokelatest(sprint, showerror, e)::String
        ssl_deb(0, "ssl_config_free: $text\n")
    end
    return nothing
end


# ORIGINAL: the values of <openssl/ssl.h> and <openssl/x509_vfy.h> (OpenSSL 3). `SSL_IDX` stands for the C's static
# `ssl_idx`: index 0 of an `SSL`'s ex data is its application data, which `SSL_get_ex_new_index` never gives out, so the
# callbacks of libssl, which have no database, find the configuration there.
const SSL_IDX = Cint(0)
const TLSEXT_NAMETYPE_host_name = Cint(0)
const SSL_TLSEXT_ERR_OK = Cint(0)
const SSL_TLSEXT_ERR_NOACK = Cint(3)
const SSL_AD_INTERNAL_ERROR = Cint(80)
const X509_V_ERR_UNABLE_TO_GET_ISSUER_CERT = 2
const X509_V_ERR_UNABLE_TO_GET_CRL = 3
const X509_V_ERR_UNABLE_TO_DECRYPT_CERT_SIGNATURE = 4
const X509_V_ERR_UNABLE_TO_DECRYPT_CRL_SIGNATURE = 5
const X509_V_ERR_UNABLE_TO_DECODE_ISSUER_PUBLIC_KEY = 6
const X509_V_ERR_CERT_SIGNATURE_FAILURE = 7
const X509_V_ERR_CRL_SIGNATURE_FAILURE = 8
const X509_V_ERR_CERT_NOT_YET_VALID = 9
const X509_V_ERR_CERT_HAS_EXPIRED = 10
const X509_V_ERR_ERROR_IN_CERT_NOT_BEFORE_FIELD = 13
const X509_V_ERR_ERROR_IN_CERT_NOT_AFTER_FIELD = 14
const X509_V_ERR_ERROR_IN_CRL_LAST_UPDATE_FIELD = 15
const X509_V_ERR_ERROR_IN_CRL_NEXT_UPDATE_FIELD = 16
const X509_V_ERR_DEPTH_ZERO_SELF_SIGNED_CERT = 18
const X509_V_ERR_SELF_SIGNED_CERT_IN_CHAIN = 19
const X509_V_ERR_UNABLE_TO_GET_ISSUER_CERT_LOCALLY = 20
const X509_V_ERR_UNABLE_TO_VERIFY_LEAF_SIGNATURE = 21
const X509_V_ERR_CERT_REVOKED = 23
const X509_V_ERR_INVALID_PURPOSE = 26
const X509_V_ERR_CERT_UNTRUSTED = 27
const X509_V_ERR_KEYUSAGE_NO_CRL_SIGN = 35
const X509_V_ERR_HOSTNAME_MISMATCH = 62
const X509_V_ERR_IP_ADDRESS_MISMATCH = 64       # (SYNC: 11.1.0, ssl 293da8fc7)
const X509_V_ERR_INVALID_CA = 79

# ORIGINAL: the `error` the C's switch of `ssl_cb_cert_verify` gives for `err`, or `nothing` for its default arm.
function cert_verify_error_name(err::Int)::Union{Nothing, String}
    if err == X509_V_ERR_CERT_UNTRUSTED
        return "not_trusted"
    elseif err == X509_V_ERR_UNABLE_TO_GET_ISSUER_CERT ||
        err == X509_V_ERR_UNABLE_TO_GET_ISSUER_CERT_LOCALLY ||
        err == X509_V_ERR_UNABLE_TO_VERIFY_LEAF_SIGNATURE
        return "unknown_issuer"
    elseif err == X509_V_ERR_UNABLE_TO_GET_CRL
        return "unknown_crl"
    elseif err == X509_V_ERR_UNABLE_TO_DECRYPT_CRL_SIGNATURE ||
        err == X509_V_ERR_CRL_SIGNATURE_FAILURE
        return "bad_crl_signature"
    elseif err == X509_V_ERR_UNABLE_TO_DECODE_ISSUER_PUBLIC_KEY
        return "bad_issuer_key"
    elseif err == X509_V_ERR_CERT_SIGNATURE_FAILURE ||
        err == X509_V_ERR_UNABLE_TO_DECRYPT_CERT_SIGNATURE
        return "bad_signature"
    elseif err == X509_V_ERR_CERT_NOT_YET_VALID
        return "not_yet_valid"
    elseif err == X509_V_ERR_CERT_HAS_EXPIRED
        return "expired"
    elseif err == X509_V_ERR_ERROR_IN_CERT_NOT_BEFORE_FIELD ||
        err == X509_V_ERR_ERROR_IN_CERT_NOT_AFTER_FIELD ||
        err == X509_V_ERR_ERROR_IN_CRL_LAST_UPDATE_FIELD ||
        err == X509_V_ERR_ERROR_IN_CRL_NEXT_UPDATE_FIELD
        return "bad_time"
    elseif err == X509_V_ERR_DEPTH_ZERO_SELF_SIGNED_CERT ||
        err == X509_V_ERR_SELF_SIGNED_CERT_IN_CHAIN
        return "self_signed_cert"
    elseif err == X509_V_ERR_CERT_REVOKED
        return "revoked"
    elseif err == X509_V_ERR_INVALID_CA
        return "invalid_ca"
    elseif err == X509_V_ERR_KEYUSAGE_NO_CRL_SIGN || err == X509_V_ERR_INVALID_PURPOSE
        return "bad_certificate_use"
    elseif err == X509_V_ERR_HOSTNAME_MISMATCH || err == X509_V_ERR_IP_ADDRESS_MISMATCH
        return "hostname_mismatch"
    end
    return nothing
end

# ORIGINAL: `X509_NAME_oneline` of libcrypto into a buffer of 256 bytes: the text before the NUL.
function x509_name_oneline(name::Ptr{Cvoid})::String
    buffer = zeros(UInt8, 256)
    ccall(
        (:X509_NAME_oneline, libcrypto), Ptr{UInt8}, (Ptr{Cvoid}, Ptr{UInt8}, Cint),
        name, buffer, 256
    )
    n = findfirst(iszero, buffer)
    return String(buffer[1:(n === nothing ? 256 : n - 1)])
end

# PORT: ssl4pl.c ssl_cb_cert_verify
# DIVERGES: (1), (4). The engine is the calling task's (`GLOBAL_LD`); the chain is rejected where there is none. A Julia
# exception is printed, rejects the certificate and does not cross the C frames.
"The certificate verification callback of an `SSL_CTX`."
function ssl_cb_cert_verify(preverify_ok::Cint, ctx::Ptr{Cvoid})::Cint
    try
        # Get our config data
        idx = ccall((:SSL_get_ex_data_X509_STORE_CTX_idx, libssl), Cint, ())
        ssl = ccall(
            (:X509_STORE_CTX_get_ex_data, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid}, Cint), ctx,
            idx
        )
        p = ccall((:SSL_get_ex_data, libssl), Ptr{Cvoid}, (Ptr{Cvoid}, Cint), ssl, SSL_IDX)
        config = unsafe_pointer_to_objref(p)::PL_SSL

        ssl_deb(1, " ---- INIT Handling certificate verification\n")
        ssl_deb(1, "      Certificate preverified $(preverify_ok != 0 ? "" : "NOT ")ok\n")

        # A dynamic call: the callback does not know the term type of `config`, and a direct call would make inference go through the kernel without it.
        preverify_ok = Base.invokelatest(
            ssl_verify_report, GLOBAL_LD(), config, preverify_ok, ctx
        )::Cint

        ssl_deb(
            1,
            " ---- EXIT Handling certificate verification ($(preverify_ok != 0 ? "" : "NOT ")accepted)\n"
        )
        return preverify_ok
    catch e
        text = Base.invokelatest(sprint, showerror, e)::String
        ssl_deb(0, "ssl_cb_cert_verify: $text\n")
        return Cint(0)
    end
end

# ORIGINAL: the rest of `ssl_cb_cert_verify`, where the engine is known.
function ssl_verify_report(
    ld::Union{Nothing, AbstractLocalData}, config::PL_SSL{T}, preverify_ok::Cint,
    ctx::Ptr{Cvoid}
)::Cint where {T}
    # A client that did not specify host(Host) cannot verify that the certificate belongs to the server it wants to talk
    # to. OpenSSL then skips the hostname check. Fail as for a hostname mismatch, so the connection is rejected unless the
    # cert_verify_hook accepts it. Use peer_cert(false) to disable verification.
    if preverify_ok != 0 && config.role == PL_SSL_CLIENT && config.host === nothing &&
        ccall(
            (:X509_STORE_CTX_get_error_depth, libcrypto), Cint, (Ptr{Cvoid},), ctx
        ) == 0
        preverify_ok = Cint(0)
        ccall(
            (:X509_STORE_CTX_set_error, libcrypto), Cvoid, (Ptr{Cvoid}, Cint), ctx,
            X509_V_ERR_HOSTNAME_MISMATCH
        )
    end

    if preverify_ok == 0 || config.cb_cert_verify.goal !== nothing
        error_unknown = false
        # Get certificate
        cert = ccall(
            (:X509_STORE_CTX_get_current_cert, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), ctx
        )

        # Get error specification
        if preverify_ok != 0
            error = "verified"
        else
            err = ccall((:X509_STORE_CTX_get_error, libcrypto), Cint, (Ptr{Cvoid},), ctx)
            name = cert_verify_error_name(Int(err))
            if name === nothing
                error_unknown = true
                error = unsafe_string(
                    ccall(
                        (:X509_verify_cert_error_string, libcrypto), Ptr{UInt8}, (Clong,),
                        err
                    )
                )
            else
                error = name
            end
        end

        if config.cb_cert_verify.goal !== nothing
            ld === nothing && return Cint(0)
            ld isa PL_local_data{T} || return Cint(0)
            preverify_ok = Cint(
                pl_cert_verify_hook(
                    ld, config, cert, ctx, codeunits(error), error_unknown
                )
            )
        else
            depth = ccall(
                (:X509_STORE_CTX_get_error_depth, libcrypto), Cint, (Ptr{Cvoid},), ctx
            )
            subject = x509_name_oneline(
                ccall((:X509_get_subject_name, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), cert)
            )
            issuer = x509_name_oneline(
                ccall((:X509_get_issuer_name, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), cert)
            )
            ssl_deb(1, "depth:$depth\n")
            ssl_deb(1, "error:$error\n")
            ssl_deb(1, "subject:$subject\n")
            ssl_deb(1, "issuer:$issuer\n")
        end
    end

    return preverify_ok
end

# PORT: ssl4pl.c ssl_cb_pem_passwd
# DIVERGES: (1), (3). The engine is the calling task's (`GLOBAL_LD`); a Julia exception is printed, gives length 0 and
# does not cross the C frames.
"Fill `buf` with the password of the configuration `userdata` and give its length, or 0."
function ssl_cb_pem_passwd(
    buf::Ptr{UInt8}, size::Cint, rwflag::Cint, userdata::Ptr{Cvoid}
)::Cint
    try
        config = unsafe_pointer_to_objref(userdata)::PL_SSL
        # A dynamic call: the callback does not know the term type of `config`, and a direct call would make inference go through the kernel without it.
        return Base.invokelatest(
            ssl_pem_passwd_fill, GLOBAL_LD(), config, buf, Int(size)
        )::Cint
    catch e
        text = Base.invokelatest(sprint, showerror, e)::String
        ssl_deb(0, "ssl_cb_pem_passwd: $text\n")
        return Cint(0)
    end
end

# ORIGINAL: the body of `ssl_cb_pem_passwd`, where the configuration and the engine are known.
function ssl_pem_passwd_fill(
    ld::Union{Nothing, AbstractLocalData}, config::PL_SSL{T}, buf::Ptr{UInt8}, size::Int
)::Cint where {T}
    passwd = nothing
    len = 0

    if config.cb_pem_passwd.goal !== nothing
        if ld !== nothing && ld isa PL_local_data{T}
            passwd = pl_pem_passwd_hook(ld, config, size)
        end
    elseif config.password !== nothing
        passwd = config.password
    end

    if passwd !== nothing
        z = findfirst(iszero, passwd)                       # strlen
        len = z === nothing ? length(passwd) : z - 1
        if len < size
            GC.@preserve passwd unsafe_copyto!(buf, pointer(passwd), len)
            unsafe_store!(buf, 0x00, len + 1)
        else
            len = 0
        end
    end

    return Cint(len)
end

# ORIGINAL: `SSL_get_ex_data(ssl, idx)` of libssl as the address, and as the configuration it is.
ssl_get_ex_data(ssl::Ptr{Cvoid}, idx::Cint)::Ptr{Cvoid} =
    ccall((:SSL_get_ex_data, libssl), Ptr{Cvoid}, (Ptr{Cvoid}, Cint), ssl, idx)
function ssl_ex_config(
    ::Type{PL_SSL{T}}, ssl::Ptr{Cvoid}, idx::Cint
)::Union{Nothing, PL_SSL{T}} where {T}
    p = ssl_get_ex_data(ssl, idx)
    return p == C_NULL ? nothing : unsafe_pointer_to_objref(p)::PL_SSL{T}
end

# PORT: ssl4pl.c ssl_switch_config
"""
Make the connection use the context of `new_config` after selecting it from the sni_hook or alpn_protocol_hook. As
SSL_set_SSL_CTX() does not copy the verification settings, we copy these and make the verification callback use the new
config. The new config is kept alive until the connection is closed, see `ssl_close` (ssl4pl.c).
"""
function ssl_switch_config(s::Ptr{Cvoid}, new_config::PL_SSL{T})::Nothing where {T}
    old = ssl_ex_config(PL_SSL{T}, s, SSL_IDX)

    new_config === old && return nothing

    ccall(
        (:SSL_set_SSL_CTX, libssl), Ptr{Cvoid}, (Ptr{Cvoid}, Ptr{Cvoid}), s, new_config.ctx
    )
    ccall(
        (:SSL_set_verify, libssl), Cvoid, (Ptr{Cvoid}, Cint, Ptr{Cvoid}), s,
        ccall((:SSL_CTX_get_verify_mode, libssl), Cint, (Ptr{Cvoid},), new_config.ctx),
        ccall(
            (:SSL_CTX_get_verify_callback, libssl), Ptr{Cvoid}, (Ptr{Cvoid},),
            new_config.ctx
        )
    )
    atoms = new_config.gd.atoms
    PL_register_atom(atoms, new_config.atom)
    ccall(
        (:SSL_set_ex_data, libssl), Cint, (Ptr{Cvoid}, Cint, Ptr{Cvoid}), s, SSL_IDX,
        pointer_from_objref(new_config)
    )
    if old !== nothing && old !== ssl_ex_config(PL_SSL{T}, s, new_config.gd.ssl_orig_idx)
        PL_unregister_atom(atoms, old.atom)                 # switched twice
    end
    return nothing
end

# PORT: ssl4pl.c ssl_cb_sni
# DIVERGES: (1). The engine is the calling task's (`GLOBAL_LD`); a Julia exception is printed, ends the handshake with
# an alert as an exception of the hook does, and does not cross the C frames.
"The server name indication callback of an `SSL_CTX`; `arg` is the configuration."
function ssl_cb_sni(s::Ptr{Cvoid}, ad::Ptr{Cint}, arg::Ptr{Cvoid})::Cint
    try
        config = unsafe_pointer_to_objref(arg)::PL_SSL
        # A dynamic call: the callback does not know the term type of `config`, and a direct call would make inference go through the kernel without it.
        return Base.invokelatest(ssl_sni_select, GLOBAL_LD(), config, s, ad)::Cint
    catch e
        text = Base.invokelatest(sprint, showerror, e)::String
        ssl_deb(0, "ssl_cb_sni: $text\n")
        unsafe_store!(ad, SSL_AD_INTERNAL_ERROR)
        return SSL_TLSEXT_ERR_ALERT_FATAL
    end
end

# ORIGINAL: the body of `ssl_cb_sni`, where the configuration and the engine are known. A task with no engine cannot ask
# the hook: no name is served then, never the certificate of the first context.
function ssl_sni_select(
    ld::Union{Nothing, AbstractLocalData}, config::PL_SSL{T}, s::Ptr{Cvoid}, ad::Ptr{Cint}
)::Cint where {T}
    new_config = nothing
    error = false

    servername = ccall(
        (:SSL_get_servername, libssl), Ptr{UInt8}, (Ptr{Cvoid}, Cint), s,
        TLSEXT_NAMETYPE_host_name
    )
    if servername != C_NULL
        if ld !== nothing && ld isa PL_local_data{T}
            new_config, error = pl_sni_hook(
                ld, config, Vector{UInt8}(codeunits(unsafe_string(servername)))
            )
        else
            error = true
        end
    end

    if error
        unsafe_store!(ad, SSL_AD_INTERNAL_ERROR)
        return SSL_TLSEXT_ERR_ALERT_FATAL
    end

    if new_config === nothing &&
        config.certificate_file === nothing &&
        isempty(config.cert_key_pairs)
        return SSL_TLSEXT_ERR_NOACK
    end

    new_config === nothing || ssl_switch_config(s, new_config)

    return SSL_TLSEXT_ERR_OK
end

# PORT: ssl4pl.c ssl_close
# DIVERGES: `PL_unregister_atom` takes the database's atom table and no local data (the stream's `close` has none).
# Nothing is freed: the instance is Julia's.
"Shut down and free the connection of `instance`: 0, or -1 on an error."
function ssl_close(instance::Union{Nothing, PL_SSL_INSTANCE})::Int
    ret = 0

    if instance !== nothing
        if instance.config.role != PL_SSL_SERVER || instance.config.close_notify
            # Send SSL/TLS close_notify, if no fatal alert has occurred.
            if !instance.fatal_alert
                if ccall((:SSL_shutdown, libssl), Cint, (Ptr{Cvoid},), instance.ssl) == -1
                    ret = -1                                # I/O error
                end
            end
        end

        if instance.ssl != C_NULL
            used = ssl_ex_config(typeof(instance.config), instance.ssl, SSL_IDX)

            if used !== nothing && used !== instance.config
                PL_unregister_atom(used.gd.atoms, used.atom)    # see ssl_switch_config()
            end
            ccall((:SSL_free, libssl), Cvoid, (Ptr{Cvoid},), instance.ssl)
            instance.ssl = C_NULL
        end
        ssl_free_bio_methods(instance)

        swrite = instance.swrite
        sread = instance.sread
        swrite === nothing || Sset_filter(swrite, nothing)
        sread === nothing || Sset_filter(sread, nothing)

        if instance.config.close_parent
            swrite === nothing || (ret += Sclose(swrite))
            sread === nothing || (ret += Sclose(sread))
        end

        ssl_deb(4, "Decreasing atom count on $(instance.config.atom)\n")
        PL_unregister_atom(instance.config.gd.atoms, instance.config.atom)
    end

    ssl_deb(1, "Controlled close: $ret\n")
    return ret == 0 ? 0 : -1
end

# PORT: ssl4pl.c ssl_peer_certificate
"""
A new reference to the peer certificate of this connection. Must be freed using X509_free(). Note that we cannot cache it
in the config as this is shared by connections (ssl4pl.c).
"""
function ssl_peer_certificate(instance::PL_SSL_INSTANCE{T})::Ptr{Cvoid} where {T}
    return ccall(
        (:SSL_get1_peer_certificate, libssl), Ptr{Cvoid}, (Ptr{Cvoid},), instance.ssl
    )
end

# PORT: ssl4pl.c ERR_print_errors_pl
# DIVERGES: it goes to Julia's `stderr`, as `ssl_deb`: the callers have no engine.
"Print the oldest error of libcrypto."
function ERR_print_errors_pl()::Nothing
    errmsg = zeros(UInt8, 1024)
    e = ccall((:ERR_get_error, libcrypto), Culong, ())
    ccall(
        (:ERR_error_string_n, libcrypto), Cvoid, (Culong, Ptr{UInt8}, Csize_t), e, errmsg,
        1024
    )
    n = findfirst(iszero, errmsg)
    println(_std_io(Base.stderr, 2), String(errmsg[1:(n === nothing ? 1024 : n - 1)]))
    return nothing
end

# ORIGINAL: the values of <openssl/ssl.h> (OpenSSL 3).
const SSL_CTRL_MODE = Cint(33)
const SSL_MODE_AUTO_RETRY = Clong(0x4)

# PORT: ssl4pl.c ssl_init
# DIVERGES: (1), (5). The configuration is made by `ssl_config_new`, which the C's ex-data `new` callback does inside
# `SSL_CTX_new`; `nothing` is the C's NULL.
"A configuration with its new `SSL_CTX` for `role` and the method `ssl_method`."
function ssl_init(
    gd::PL_global_data{T}, role::PL_SSL_ROLE, ssl_method::Ptr{Cvoid}
)::Union{Nothing, PL_SSL{T}} where {T}
    config = nothing
    ssl_ctx = ccall((:SSL_CTX_new, libssl), Ptr{Cvoid}, (Ptr{Cvoid},), ssl_method)

    if ssl_ctx == C_NULL
        ERR_print_errors_pl()
    else
        config = ssl_config_new(gd, ssl_ctx)
        if config === nothing
            ssl_err("Cannot read back application data\n")
            ccall((:SSL_CTX_free, libssl), Cvoid, (Ptr{Cvoid},), ssl_ctx)
            return nothing
        end

        config.ctx = ssl_ctx
        config.role = role
        config.peer_cert_required = (role != PL_SSL_SERVER)

        # Set SSL_{read,write} behaviour when a renegotiation takes place in a blocking transport layer.
        ctx_mode = ccall(
            (:SSL_CTX_ctrl, libssl), Clong, (Ptr{Cvoid}, Cint, Clong, Ptr{Cvoid}), ssl_ctx,
            SSL_CTRL_MODE, 0, C_NULL
        )
        ctx_mode |= SSL_MODE_AUTO_RETRY
        ccall(
            (:SSL_CTX_ctrl, libssl), Clong, (Ptr{Cvoid}, Cint, Clong, Ptr{Cvoid}), ssl_ctx,
            SSL_CTRL_MODE, ctx_mode, C_NULL
        )
    end

    ssl_deb(1, "Initialized\n")

    return config
end

# PORT: ssl4pl.c system_cacert_filename
# DIVERGES: (1), (2). The C caches the name in a static; the flag is read at each call.
"The value of the Prolog flag `system_cacert_filename`, or `nothing`."
function system_cacert_filename(
    gd::PL_global_data{T}, ld::PL_local_data{T}
)::Union{Nothing, Vector{UInt8}} where {T}
    cacert_filename = nothing

    fid = PL_open_foreign_frame(ld)
    if fid != 0
        av = PL_new_term_refs(ld, 2)

        if PL_put_atom_chars(ld, av + 0, codeunits("system_cacert_filename")) &&
            PL_call_predicate(
            gd, ld, nothing, PL_Q_NORMAL,
            PL_predicate(ld, "current_prolog_flag", 2, "system"), av
        )
            s = PL_get_atom_chars(ld, av + 1)
            s === nothing || (cacert_filename = s[1:_c_strlen(s)])  # a C string: up to its first 0
        end

        PL_close_foreign_frame(ld, fid)
    end

    return cacert_filename
end

# PORT: ssl4pl.c ssl_cacerts_warning
# DIVERGES: (1).
"Print the warning `ssl_cacerts(id, culprit)`."
function ssl_cacerts_warning(
    gd::PL_global_data{T}, ld::PL_local_data{T}, id::String, culprit::AbstractVector{UInt8}
)::Bool where {T}
    lent = ssl_lend_errors!(ld.ssl_errors)
    msg = PL_new_term_ref(ld)
    rc =
        PL_unify_term(
            gd, ld, msg,
            PL_FUNCTOR_CHARS, codeunits("ssl_cacerts"), 2,
            PL_CHARS, codeunits(id),
            PL_CHARS, culprit
        ) && PL_print_message(ld, PL_new_atom(ld, codeunits("warning")), msg)
    ssl_reclaim_errors!(ld.ssl_errors, lent)
    return rc
end

# PORT: ssl4pl.c load_system_cacerts_file
# DIVERGES: (1). The C's `bool *ok` is the second of the result `(count, ok)`.
"Add the PEM certificates of `filename` to `system_certs`: their number, or -1 if the file cannot be opened."
function load_system_cacerts_file(
    ld::PL_local_data{T}, filename::Union{Nothing, Vector{UInt8}}, system_certs::Ptr{Cvoid}
)::Tuple{Int, Bool} where {T}
    count = 0
    ok = true

    (filename === nothing || isempty(filename)) && return (-1, ok)
    cafile = app_fopen(push!(copy(filename), 0x00), "rb")
    cafile == C_NULL && return (-1, ok)

    ssl_deb(1, "cacert_filename = $(String(copy(filename)))\n")

    while true
        cert = ccall(
            (:PEM_read_X509, libcrypto), Ptr{Cvoid},
            (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}), cafile, C_NULL, C_NULL, C_NULL
        )
        cert == C_NULL && break
        if sk_push(system_certs, cert)
            count += 1
        else
            ccall((:X509_free, libcrypto), Cvoid, (Ptr{Cvoid},), cert)
            ok = PL_resource_error(ld, "memory")
            break
        end
    end
    ccall((:ERR_clear_error, libcrypto), Cvoid, ())     # the loop ends on PEM_R_NO_START_LINE
    app_fclose(cafile)

    return (count, ok)
end

# PORT: ssl4pl.c load_system_cacerts_keychain
# DIVERGES: (1). `anchors()` gives the DER text of `SecTrustCopyAnchorCertificates`' certificates, or `nothing` when it fails. The C's
# `bool *ok` is the second of the result `(count, ok)`.
"Add the trust anchors of the macOS keychain to `system_certs`: their number, or -1 if there is no access."
function load_system_cacerts_keychain(
    anchors::F, ld::PL_local_data{T}, system_certs::Ptr{Cvoid}
)::Tuple{Int, Bool} where {F, T}
    certs = anchors()
    certs === nothing && return (-1, true)
    ssl_deb(1, "loading trust anchors from the keychain\n")
    count = 0
    for der in certs
        x509 = d2i_x509(der)
        if x509 == C_NULL
            ccall((:ERR_clear_error, libcrypto), Cvoid, ())
        elseif sk_push(system_certs, x509)
            count += 1
        else
            ccall((:X509_free, libcrypto), Cvoid, (Ptr{Cvoid},), x509)
            return (count, PL_resource_error(ld, "memory"))
        end
    end
    return (count, true)
end

# ORIGINAL (S13PLAT2): the loop of `ssl_system_verify_locations` over the certificates of the Windows store "ROOT".
"Add the certificates `ders` (DER) to `system_certs`; false with an exception pending."
function load_system_cacerts_store(
    ld::PL_local_data{T}, ders::Vector{Vector{UInt8}}, system_certs::Ptr{Cvoid}
)::Bool where {T}
    for der in ders
        cert = d2i_x509(der)
        cert == C_NULL || sk_push(system_certs, cert) ||
            return PL_resource_error(ld, "memory")
    end
    return true
end

"`d2i_X509(NULL, &der, len)`: the certificate, or C_NULL."
function d2i_x509(der::Vector{UInt8})::Ptr{Cvoid}
    return GC.@preserve der begin
        p = Ref{Ptr{UInt8}}(pointer(der))
        ccall(
            (:d2i_X509, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid}, Ptr{Ptr{UInt8}}, Clong),
            C_NULL, p,
            length(der)
        )
    end
end

if Sys.isapple()
    const _CF = "/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation"
    const _SECURITY = "/System/Library/Frameworks/Security.framework/Security"

    "The trust anchors of macOS as DER, or `nothing` when `SecTrustCopyAnchorCertificates` fails. (`CFIndex` is a `long`.)"
    function keychain_anchors()::Union{Nothing, Vector{Vector{UInt8}}}
        certs = Ref{Ptr{Cvoid}}(C_NULL)
        rc = @ccall _SECURITY.SecTrustCopyAnchorCertificates(certs::Ref{Ptr{Cvoid}})::Int32
        rc == 0 || return nothing                               # errSecSuccess
        ders = Vector{UInt8}[]
        n = @ccall _CF.CFArrayGetCount(certs[]::Ptr{Cvoid})::Clong
        for i in 0:(n - 1)
            cert = @ccall _CF.CFArrayGetValueAtIndex(
                certs[]::Ptr{Cvoid}, i::Clong
            )::Ptr{Cvoid}
            data = @ccall _SECURITY.SecCertificateCopyData(cert::Ptr{Cvoid})::Ptr{Cvoid}
            data == C_NULL && continue
            p = @ccall _CF.CFDataGetBytePtr(data::Ptr{Cvoid})::Ptr{UInt8}
            len = @ccall _CF.CFDataGetLength(data::Ptr{Cvoid})::Clong
            push!(ders, copy(unsafe_wrap(Vector{UInt8}, p, len)))
            @ccall _CF.CFRelease(data::Ptr{Cvoid})::Cvoid
        end
        @ccall _CF.CFRelease(certs[]::Ptr{Cvoid})::Cvoid
        return ders
    end
elseif Sys.iswindows()
    "`CERT_CONTEXT` of <wincrypt.h>."
    struct CERT_CONTEXT
        dwCertEncodingType::UInt32
        pbCertEncoded::Ptr{UInt8}
        cbCertEncoded::UInt32
        pCertInfo::Ptr{Cvoid}
        hCertStore::Ptr{Cvoid}
    end

    "The certificates of the system store \"ROOT\" of Windows as DER; none when it cannot be opened."
    function windows_root_certificates()::Vector{Vector{UInt8}}
        ders = Vector{UInt8}[]
        store = @ccall "crypt32".CertOpenSystemStoreA(0::UInt, "ROOT"::Cstring)::Ptr{Cvoid}
        store == C_NULL && return ders
        ctx = Ptr{CERT_CONTEXT}(C_NULL)
        while true
            ctx = @ccall "crypt32".CertEnumCertificatesInStore(
                store::Ptr{Cvoid}, ctx::Ptr{CERT_CONTEXT}
            )::Ptr{CERT_CONTEXT}
            ctx == C_NULL && break
            c = unsafe_load(ctx)
            push!(ders, copy(unsafe_wrap(Vector{UInt8}, c.pbCertEncoded, c.cbCertEncoded)))
        end
        @ccall "crypt32".CertCloseStore(store::Ptr{Cvoid}, 0::UInt32)::Cint
        return ders
    end
end

# PORT: ssl4pl.c load_system_cacerts
# DIVERGES: (1). `keychain` is `keychain_anchors` on macOS (`HAVE_SECURITY_SECURITY_H`), `nothing` elsewhere: there is no keychain.
"Add the system's trusted certificates to `system_certs`; false with an exception pending."
function load_system_cacerts(
    gd::PL_global_data{T}, ld::PL_local_data{T}, system_certs::Ptr{Cvoid},
    keychain::F=(@static Sys.isapple() ? keychain_anchors : nothing)
)::Bool where {F, T}
    filename = system_cacert_filename(gd, ld)
    if filename === nothing
        filename = Vector{UInt8}(codeunits(SYSTEM_CACERT_FILENAME))
    end

    if filename == codeunits(CACERT_KEYCHAIN)
        if keychain !== nothing
            count, ok = load_system_cacerts_keychain(keychain, ld, system_certs)
            count < 0 && ok &&
                return ssl_cacerts_warning(gd, ld, "no_anchors", codeunits(CACERT_KEYCHAIN))
            return ok
        end
        return ssl_cacerts_warning(gd, ld, "no_keychain", codeunits(CACERT_KEYCHAIN))
    end

    count, ok = load_system_cacerts_file(ld, filename, system_certs)
    (count > 0 || !ok) && return ok

    if keychain !== nothing
        ssl_cacerts_warning(gd, ld, "keychain_fallback", filename) || return false
        count, ok = load_system_cacerts_keychain(keychain, ld, system_certs)
        count < 0 && ok &&
            return ssl_cacerts_warning(gd, ld, "no_anchors", codeunits(CACERT_KEYCHAIN))
        return ok
    end
    return ssl_cacerts_warning(gd, ld, "no_certificates", filename)
end

# PORT: ssl4pl.c ssl_system_verify_locations
# DIVERGES: (1). `C_NULL` is the C's NULL.
"A new `STACK_OF(X509)` of the system's trusted certificates, or `C_NULL` with an exception pending."
function ssl_system_verify_locations(
    gd::PL_global_data{T}, ld::PL_local_data{T}
)::Ptr{Cvoid} where {T}
    system_certs = sk_new_null()

    system_certs == C_NULL && return C_NULL

    ok = @static if Sys.iswindows()
        load_system_cacerts_store(ld, windows_root_certificates(), system_certs)
    else
        load_system_cacerts(gd, ld, system_certs)
    end
    if ok
        return system_certs
    else
        ccall(
            (:OPENSSL_sk_pop_free, libcrypto), Cvoid, (Ptr{Cvoid}, Ptr{Cvoid}),
            system_certs,
            cglobal((:X509_free, libcrypto))
        )
        return C_NULL                                   # exception pending
    end
end

# PORT: ssl4pl.c system_root_certificates
# DIVERGES: (1). The two statics are one field of the database: `C_NULL` is "not fetched".
"The system's trusted certificates, read once; `C_NULL` with an exception pending."
function system_root_certificates(
    gd::PL_global_data{T}, ld::PL_local_data{T}
)::Ptr{Cvoid} where {T}
    lent = ssl_lend_errors!(ld.ssl_errors)          # the wait lets other tasks run
    lock(gd.ssl_root_store_lock)
    ssl_reclaim_errors!(ld.ssl_errors, lent)
    try
        if gd.ssl_system_root_store == C_NULL
            gd.ssl_system_root_store = ssl_system_verify_locations(gd, ld)  # else retry
        end
    finally
        unlock(gd.ssl_root_store_lock)
    end

    return gd.ssl_system_root_store
end

# PORT: ssl4pl.c ssl_init_verify_locations
"Install the certificate authorities and revocation lists of `config` in its `SSL_CTX`."
function ssl_init_verify_locations(config::PL_SSL{T})::Nothing where {T}
    cacerts_stack = config.cacerts
    if cacerts_stack !== nothing
        store = ccall((:X509_STORE_new, libcrypto), Ptr{Cvoid}, ())

        if store != C_NULL
            cacerts = cacerts_stack.cacerts

            for index in 0:(sk_num(cacerts) - 1)
                ccall(
                    (:X509_STORE_add_cert, libcrypto), Cint, (Ptr{Cvoid}, Ptr{Cvoid}),
                    store,
                    sk_value(cacerts, index)
                )
            end
            ccall(
                (:SSL_CTX_set_cert_store, libssl), Cvoid, (Ptr{Cvoid}, Ptr{Cvoid}),
                config.ctx, store
            )
        end
        ssl_deb(1, "certificate authority(s) installed from certificates\n")
    end

    if config.crl_list != C_NULL
        store = ccall(
            (:SSL_CTX_get_cert_store, libssl), Ptr{Cvoid}, (Ptr{Cvoid},), config.ctx
        )

        for i in 0:(sk_num(config.crl_list) - 1)
            ccall(
                (:X509_STORE_add_crl, libcrypto), Cint, (Ptr{Cvoid}, Ptr{Cvoid}), store,
                sk_value(config.crl_list, i)
            )
        end
    end
    return nothing
end

# ORIGINAL: the values of <openssl/ssl.h> and <openssl/x509.h> (OpenSSL 3).
const SSL_FILETYPE_PEM = Cint(1)
const SSL_CTRL_SET_TLSEXT_SERVERNAME_CB = Cint(53)
const SSL_CTRL_SET_TLSEXT_SERVERNAME_ARG = Cint(54)
const SSL_CTRL_CHAIN = Cint(88)
const SSL_CTRL_CHAIN_CERT = Cint(89)
const SSL_CTRL_SET_MIN_PROTO_VERSION = Cint(123)
const SSL_CTRL_SET_MAX_PROTO_VERSION = Cint(124)

# ORIGINAL: C's `BIO_new_mem_buf(s, -1)`, the bytes of `s` before its first NUL. The BIO reads `s` in place.
function ssl_string_bio(s::Vector{UInt8})::Ptr{Cvoid}
    z = findfirst(iszero, s)
    return ccall(
        (:BIO_new_mem_buf, libcrypto), Ptr{Cvoid}, (Ptr{UInt8}, Cint), s,
        z === nothing ? length(s) : z - 1
    )
end

# ORIGINAL: C's `raise_ssl_error(ERR_get_error())`.
function raise_last_ssl_error(ld::PL_local_data{T})::Bool where {T}
    return raise_ssl_error(ld, ccall((:ERR_get_error, libcrypto), Culong, ()))
end

# ORIGINAL: C's macro `SSL_CTX_ctrl`.
function ssl_ctx_ctrl(ctx::Ptr{Cvoid}, cmd::Cint, larg::Integer, parg::Ptr{Cvoid})::Clong
    return ccall(
        (:SSL_CTX_ctrl, libssl), Clong, (Ptr{Cvoid}, Cint, Clong, Ptr{Cvoid}), ctx, cmd,
        larg,
        parg
    )
end

# PORT: ssl4pl.c ssl_use_certificate
# DIVERGES: (1). The C's `X509 **ret` is the second of the result `(ok, certX509)`, `C_NULL` where none was read.
"Use the PEM chain `certificate` in the context of `config`; `(false, _)` with an exception pending."
function ssl_use_certificate(
    ld::PL_local_data{T}, config::PL_SSL{T}, certificate::Vector{UInt8}
)::Tuple{Bool, Ptr{Cvoid}} where {T}
    GC.@preserve certificate begin
        bio = ssl_string_bio(certificate)

        bio == C_NULL && return (PL_resource_error(ld, "memory"), C_NULL)

        certX509 = ccall(
            (:PEM_read_bio_X509, libcrypto), Ptr{Cvoid},
            (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}), bio, C_NULL, C_NULL, C_NULL
        )
        certX509 == C_NULL && return (raise_last_ssl_error(ld), C_NULL)
        ret = certX509

        if ccall(
            (:SSL_CTX_use_certificate, libssl), Cint, (Ptr{Cvoid}, Ptr{Cvoid}), config.ctx,
            certX509
        ) <= 0
            return (raise_last_ssl_error(ld), ret)
        end

        if ssl_ctx_ctrl(config.ctx, SSL_CTRL_CHAIN, 0, C_NULL) <= 0
            return (raise_last_ssl_error(ld), ret)
        end

        while true
            certX509 = ccall(
                (:PEM_read_bio_X509, libcrypto), Ptr{Cvoid},
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}), bio, C_NULL, C_NULL,
                C_NULL
            )
            certX509 == C_NULL && break
            if ssl_ctx_ctrl(config.ctx, SSL_CTRL_CHAIN_CERT, 0, certX509) <= 0
                return (raise_last_ssl_error(ld), ret)
            end
        end
        ccall((:ERR_clear_error, libcrypto), Cvoid, ()) # clear error from "no further certificate"

        ccall((:BIO_free, libcrypto), Cint, (Ptr{Cvoid},), bio)

        return (true, ret)
    end
end

# PORT: ssl4pl.c ssl_use_key
# DIVERGES: (1).
"Use the PEM private key `key` in the context of `config`; false with an exception pending."
function ssl_use_key(
    ld::PL_local_data{T}, config::PL_SSL{T}, key::Vector{UInt8}
)::Bool where {T}
    pkey = C_NULL
    GC.@preserve key config begin
        bio = ssl_string_bio(key)

        bio == C_NULL && return PL_resource_error(ld, "memory")

        pkey = ccall(
            (:PEM_read_bio_PrivateKey, libcrypto), Ptr{Cvoid},
            (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}), bio, C_NULL,
            @cfunction(ssl_cb_pem_passwd, Cint, (Ptr{UInt8}, Cint, Cint, Ptr{Cvoid})),
            pointer_from_objref(config)
        )
        ccall((:BIO_free, libcrypto), Cint, (Ptr{Cvoid},), bio)
    end

    pkey == C_NULL && return raise_last_ssl_error(ld)

    r = ccall(
        (:SSL_CTX_use_PrivateKey, libssl), Cint, (Ptr{Cvoid}, Ptr{Cvoid}), config.ctx, pkey
    )
    ccall((:EVP_PKEY_free, libcrypto), Cvoid, (Ptr{Cvoid},), pkey)

    r <= 0 && return raise_last_ssl_error(ld)
    return true
end

# PORT: ssl4pl.c ssl_use_certificates
# DIVERGES: (1), (3).
"Load the certificates and keys of `config`, from files and from pairs; false with an exception pending."
function ssl_use_certificates(ld::PL_local_data{T}, config::PL_SSL{T})::Bool where {T}
    certificate_file = config.certificate_file
    key_file = config.key_file

    if certificate_file !== nothing &&
        ccall(
        (:SSL_CTX_use_certificate_chain_file, libssl), Cint, (Ptr{Cvoid}, Cstring),
        config.ctx, String(copy(certificate_file))
    ) <= 0
        return raise_last_ssl_error(ld)
    end

    if key_file !== nothing &&
        ccall(
        (:SSL_CTX_use_PrivateKey_file, libssl), Cint, (Ptr{Cvoid}, Cstring, Cint),
        config.ctx, String(copy(key_file)), SSL_FILETYPE_PEM
    ) <= 0
        return raise_last_ssl_error(ld)
    end

    if (key_file !== nothing || certificate_file !== nothing) &&
        ccall((:SSL_CTX_check_private_key, libssl), Cint, (Ptr{Cvoid},), config.ctx) <= 0
        ssl_deb(1, "Private key does not match certificate public key\n")
        return raise_last_ssl_error(ld)
    end

    for pair in config.cert_key_pairs
        ok, cert_x509 = ssl_use_certificate(ld, config, pair.certificate::Vector{UInt8})
        (ok && ssl_use_key(ld, config, pair.key::Vector{UInt8})) || return false
        pair.certificate_X509 = cert_x509
    end
    return true
end

# PORT: ssl4pl.c ssl_init_sni
"Install the server name callback on a server context that has a `sni_hook`."
function ssl_init_sni(config::PL_SSL{T})::Nothing where {T}
    if config.role == PL_SSL_SERVER && config.cb_sni.goal !== nothing
        ccall(
            (:SSL_CTX_callback_ctrl, libssl), Clong, (Ptr{Cvoid}, Cint, Ptr{Cvoid}),
            config.ctx, SSL_CTRL_SET_TLSEXT_SERVERNAME_CB,
            @cfunction(ssl_cb_sni, Cint, (Ptr{Cvoid}, Ptr{Cint}, Ptr{Cvoid}))
        )
        ssl_ctx_ctrl(
            config.ctx, SSL_CTRL_SET_TLSEXT_SERVERNAME_ARG, 0, pointer_from_objref(config)
        )
        ssl_deb(1, "installed SNI callback\n")
    end
    return nothing
end

# PORT: ssl4pl.c ssl_init_min_max_protocol
"Set the protocol bounds of the context that were given."
function ssl_init_min_max_protocol(config::PL_SSL{T})::Nothing where {T}
    if config.min_protocol.is_set
        ssl_ctx_ctrl(
            config.ctx, SSL_CTRL_SET_MIN_PROTO_VERSION, config.min_protocol.version, C_NULL
        )
    end
    if config.max_protocol.is_set
        ssl_ctx_ctrl(
            config.ctx, SSL_CTRL_SET_MAX_PROTO_VERSION, config.max_protocol.version, C_NULL
        )
    end
    return nothing
end
