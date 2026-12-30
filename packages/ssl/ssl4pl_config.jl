# UPSTREAM: swipl-devel packages/ssl/ssl4pl.c @ ce1078cfc035
# CLASS: code
# COPYRIGHT: Copyright (c)  2004-2025, SWI-Prolog Foundation
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/ssl C port (Phase 1)
#
# S13SSL8: the part of ssl4pl.c that configures a context: the Diffie-Hellman group, protocol negotiation (ALPN),
# the malleable options, and what follows them. It continues ssl4pl.jl, whose differences (1)-(5) apply here too.

# No upstream twin: the C's static `dhp_2048` and `dhg_2048` of `get_dh2048`.
const dhp_2048 = UInt8[
    0xF9, 0xE7, 0xCF, 0x81, 0x2D, 0xA6, 0xA8, 0x54, 0x72, 0xB3, 0x6E, 0x79,
    0x71, 0x10, 0x3C, 0x46, 0x8F, 0xFF, 0x79, 0xDE, 0xEA, 0x2D, 0xFD, 0xD8,
    0x89, 0xEB, 0x17, 0x0A, 0x36, 0x60, 0x36, 0x5C, 0xB8, 0xD7, 0x57, 0xB6,
    0x32, 0x8C, 0x05, 0x35, 0x29, 0x66, 0x11, 0x74, 0x57, 0xFB, 0x94, 0xD9,
    0xF0, 0x5E, 0x7C, 0x52, 0xE5, 0x15, 0x88, 0x41, 0x80, 0x3C, 0x57, 0x54,
    0x62, 0xF3, 0x5B, 0x28, 0x1C, 0x3B, 0x84, 0x24, 0x12, 0xC7, 0x9F, 0x9B,
    0x07, 0xE1, 0xE8, 0x42, 0x00, 0x28, 0xD5, 0x00, 0xD7, 0x59, 0xC2, 0x4B,
    0x4D, 0xE9, 0xAD, 0xB2, 0xBE, 0x58, 0xC2, 0x95, 0xB4, 0xD0, 0x27, 0x80,
    0x9A, 0x45, 0x85, 0xF2, 0x6C, 0xB1, 0x99, 0x40, 0xB1, 0x2E, 0x57, 0xB7,
    0xAF, 0xAB, 0xC2, 0x47, 0xC1, 0xD1, 0xA6, 0x1D, 0x98, 0x0C, 0x99, 0x7C,
    0x13, 0xDD, 0x95, 0xA4, 0x8C, 0xB0, 0xBA, 0x28, 0xF3, 0x2C, 0xA7, 0xAE,
    0x41, 0x58, 0x34, 0x99, 0xD7, 0x2D, 0x4C, 0xB4, 0x0B, 0xC0, 0xDE, 0xAC,
    0x34, 0xDD, 0x63, 0x8A, 0x7E, 0x51, 0x0A, 0x4A, 0xB8, 0x95, 0xF2, 0x0E,
    0xC9, 0xF9, 0xF5, 0x23, 0x99, 0xF7, 0xE0, 0xC1, 0x6B, 0xE6, 0xBD, 0x8A,
    0xD5, 0x3E, 0xF8, 0x87, 0x56, 0x9B, 0xD0, 0x00, 0x5A, 0x9C, 0x60, 0x56,
    0xFE, 0x74, 0x8D, 0x42, 0x4A, 0x9E, 0x6A, 0xAC, 0x74, 0xE6, 0x7D, 0x12,
    0x66, 0xCC, 0x36, 0x30, 0x1B, 0xC4, 0xD7, 0xBC, 0x19, 0xE0, 0xAF, 0x2B,
    0xE3, 0x72, 0x13, 0x18, 0xE7, 0x29, 0x89, 0x82, 0xC9, 0xE4, 0x30, 0x1E,
    0x4F, 0xE8, 0xB0, 0xBE, 0x22, 0x73, 0x69, 0x94, 0x44, 0x86, 0x96, 0xF7,
    0x77, 0xD8, 0xDB, 0x68, 0xB2, 0x4E, 0xFF, 0xBA, 0x35, 0x69, 0xD4, 0x65,
    0xF3, 0xAE, 0xAB, 0x88, 0x2F, 0x7A, 0xD7, 0x5E, 0x98, 0xFC, 0xF5, 0xCA,
    0xD4, 0x43, 0xB4, 0xAB
]
const dhg_2048 = UInt8[0x02]

# PORT: ssl4pl.c get_dh2048
# DIVERGES: (4). `C_NULL` is the C's NULL.
"The 2048 bit Diffie-Hellman group as an `EVP_PKEY`, or `C_NULL`."
function get_dh2048()::Ptr{Cvoid}
    dh = ccall((:EVP_PKEY_new, libcrypto), Ptr{Cvoid}, ())

    dhp_bn = ccall(
        (:BN_bin2bn, libcrypto), Ptr{Cvoid}, (Ptr{UInt8}, Cint, Ptr{Cvoid}), dhp_2048,
        length(dhp_2048), C_NULL
    )
    dhg_bn = ccall(
        (:BN_bin2bn, libcrypto), Ptr{Cvoid}, (Ptr{UInt8}, Cint, Ptr{Cvoid}), dhg_2048,
        length(dhg_2048), C_NULL
    )
    if dhp_bn == C_NULL || dhg_bn == C_NULL ||
        ccall(
            (:EVP_PKEY_set_bn_param, libcrypto), Cint, (Ptr{Cvoid}, Cstring, Ptr{Cvoid}),
            dh, "p",
            dhp_bn
        ) == 0 ||
        ccall(
            (:EVP_PKEY_set_bn_param, libcrypto), Cint, (Ptr{Cvoid}, Cstring, Ptr{Cvoid}),
            dh, "g",
            dhg_bn
        ) == 0
        ccall((:EVP_PKEY_free, libcrypto), Cvoid, (Ptr{Cvoid},), dh)
        ccall((:BN_free, libcrypto), Cvoid, (Ptr{Cvoid},), dhp_bn)
        ccall((:BN_free, libcrypto), Cvoid, (Ptr{Cvoid},), dhg_bn)
        return Ptr{Cvoid}(C_NULL)
    end
    return dh
end


# ORIGINAL: the values of <openssl/tls1.h> and <openssl/ssl.h>.
const SSL_TLSEXT_ERR_ALERT_FATAL = Cint(2)
const OPENSSL_NPN_NEGOTIATED = Cint(1)

# PORT: ssl4pl.c ssl_server_alpn_select_cb
# DIVERGES: (1). libssl calls it without an engine, so it takes `GLOBAL_LD()` and `ssl_alpn_select` is its body; a
# Julia exception is printed, does not cross the C frames and is a fatal alert.
"The ALPN callback of a server context: select a protocol of the client's list."
function ssl_server_alpn_select_cb(
    ssl::Ptr{Cvoid}, out::Ptr{Ptr{UInt8}}, outlen::Ptr{UInt8}, in_::Ptr{UInt8},
    inlen::Cuint,
    arg::Ptr{Cvoid}
)::Cint
    try
        config = unsafe_pointer_to_objref(arg)::PL_SSL
        # A dynamic call: the callback does not know the term type of `config`, and a direct call would make inference go through the kernel without it.
        return Base.invokelatest(
            ssl_alpn_select, GLOBAL_LD(), config, ssl, out, outlen, in_, Int(inlen)
        )::Cint
    catch e
        text = Base.invokelatest(sprint, showerror, e)::String
        ssl_deb(0, "ssl_server_alpn_select_cb: $text\n")
        return SSL_TLSEXT_ERR_ALERT_FATAL
    end
end

# ORIGINAL: the body of `ssl_server_alpn_select_cb`, where the configuration and the engine are known.
function ssl_alpn_select(
    ld::Union{Nothing, AbstractLocalData}, config::PL_SSL{T}, ssl::Ptr{Cvoid},
    out::Ptr{Ptr{UInt8}}, outlen::Ptr{UInt8}, in_::Ptr{UInt8}, inlen::Int
)::Cint where {T}
    if config.cb_alpn_proto.goal !== nothing
        ld === nothing && return SSL_TLSEXT_ERR_ALERT_FATAL
        ld isa PL_local_data{T} || return SSL_TLSEXT_ERR_ALERT_FATAL
        return ssl_alpn_hook(ld, config, ssl, out, outlen, in_, inlen)
    end

    protos = config.alpn_protos
    protos === nothing && (protos = UInt8[])
    ret = GC.@preserve protos ccall(
        (:SSL_select_next_proto, libssl), Cint,
        (Ptr{Ptr{UInt8}}, Ptr{UInt8}, Ptr{UInt8}, Cuint, Ptr{UInt8}, Cuint), out, outlen,
        pointer(protos), length(protos), in_, inlen
    )
    return ret == OPENSSL_NPN_NEGOTIATED ? SSL_TLSEXT_ERR_OK : SSL_TLSEXT_ERR_ALERT_FATAL
end

# ORIGINAL: the branch of `ssl_server_alpn_select_cb` that calls the `alpn_protocol_hook`.
function ssl_alpn_hook(
    ld::PL_local_data{T}, config::PL_SSL{T}, ssl::Ptr{Cvoid}, out::Ptr{Ptr{UInt8}},
    outlen::Ptr{UInt8}, in_::Ptr{UInt8}, inlen::Int
)::Cint where {T}
    lent = ssl_lend_errors!(ld.ssl_errors)
    fid = PL_open_foreign_frame(ld)
    if fid == 0
        ssl_reclaim_errors!(ld.ssl_errors, lent)
        return SSL_TLSEXT_ERR_ALERT_FATAL
    end
    ret = ssl_alpn_call(ld, config, ssl, out, outlen, in_, inlen)
    print_hook_exception(ld)                                # cannot pass to Prolog
    PL_close_foreign_frame(ld, fid)
    ssl_reclaim_errors!(ld.ssl_errors, lent)
    return ret
end

# ORIGINAL: the block of `ssl_server_alpn_select_cb` that ends at its label `out`.
function ssl_alpn_call(
    ld::PL_local_data{T}, config::PL_SSL{T}, ssl::Ptr{Cvoid}, out::Ptr{Ptr{UInt8}},
    outlen::Ptr{UInt8}, in_::Ptr{UInt8}, inlen::Int
)::Cint where {T}
    ret = SSL_TLSEXT_ERR_ALERT_FATAL

    av = PL_new_term_refs(ld, 5)
    av == 0 && return ret
    protos_list = PL_new_term_ref(ld)
    protos_list == 0 && return ret
    protos_list_tail = PL_copy_term_ref(ld, protos_list)
    protos_list_tail == 0 && return ret
    head = PL_new_term_ref(ld)
    head == 0 && return ret
    PL_put_list(ld, protos_list) || return ret

    in_pos = 0
    while in_pos < inlen
        proto_len = Int(unsafe_load(in_ + in_pos))
        proto = unsafe_wrap(Vector{UInt8}, in_ + in_pos + 1, proto_len)

        (
            PL_unify_list_ex(ld, protos_list_tail, head, protos_list_tail) &&
            PL_unify_chars(ld, head, Int(PL_ATOM) | Int(REP_UTF8), proto_len, copy(proto))
        ) ||
            return ret
        in_pos += proto_len + 1
    end
    PL_unify_nil(ld, protos_list_tail) || return ret

    call5 = PL_predicate(ld, "call", 5, "system")

    # call(CB, +SSL0, +ClientProtos, -SSL1, -SelectedProtocol)
    (
        PL_recorded(ld, config.cb_alpn_proto.goal::record{T}, av + 0) &&
        PL_put_atom_api(ld, av + 1, config.atom) &&
        PL_unify(ld, av + 2, protos_list)
    ) || return ret

    PL_call_predicate(
        config.gd, ld, config.cb_alpn_proto.var"module", PL_Q_PASS_EXCEPTION, call5, av
    ) || return ret

    new_config = get_conf(ld, av + 3)
    if new_config === nothing
        PL_warning(config.gd, ld, "alpn_protocol_hook return wrong type")
        return ret
    end
    ssl_switch_config(ssl, new_config)

    str = PL_get_nchars(
        ld, av + 4, UInt32(CVT_ATOM | CVT_STRING | REP_UTF8 | CVT_EXCEPTION)
    )
    if str !== nothing
        olen, bytes = str
        i = 0
        while i < inlen
            plen = Int(unsafe_load(in_ + i))
            pstr = in_ + i + 1
            if plen == olen &&
                GC.@preserve(
                bytes,
                ccall(:strncmp, Cint, (Ptr{UInt8}, Ptr{UInt8}, Csize_t), bytes, pstr, plen)
            ) == 0
                unsafe_store!(out, pstr)
                unsafe_store!(outlen, plen % UInt8)
                return SSL_TLSEXT_ERR_OK
            end
            i += plen + 1
        end
    else
        PL_domain_error(ld, "alpn protocol", av + 4)
    end

    return ret
end

# PORT: ssl4pl.c ssl_init_alpn_protos
"Give the context the protocols of `config`: a client offers them, a server selects."
function ssl_init_alpn_protos(config::PL_SSL{T})::Nothing where {T}
    if config.alpn_protos !== nothing ||
        (config.role == PL_SSL_SERVER && config.cb_alpn_proto.goal !== nothing)
        if config.role == PL_SSL_CLIENT
            protos = config.alpn_protos::Vector{UInt8}
            ccall(
                (:SSL_CTX_set_alpn_protos, libssl), Cint, (Ptr{Cvoid}, Ptr{UInt8}, Cuint),
                config.ctx, protos, length(protos)
            )
        elseif config.role == PL_SSL_SERVER
            ccall(
                (:SSL_CTX_set_alpn_select_cb, libssl), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}), config.ctx,
                @cfunction(
                    ssl_server_alpn_select_cb, Cint,
                    (
                        Ptr{Cvoid},
                        Ptr{Ptr{UInt8}},
                        Ptr{UInt8},
                        Ptr{UInt8},
                        Cuint,
                        Ptr{Cvoid}
                    )
                ),
                pointer_from_objref(config)
            )
        end
    end
    return nothing
end


# ORIGINAL: the values of <openssl/ssl.h> (OpenSSL 3).
const SSL_CTRL_SET_TMP_DH = Cint(3)
const SSL_CTRL_SET_TMP_ECDH = Cint(4)
const SSL_CTRL_SET_GROUPS_LIST = Cint(92)
const SSL_VERIFY_NONE = Cint(0x00)
const SSL_VERIFY_PEER = Cint(0x01)
const SSL_VERIFY_FAIL_IF_NO_PEER_CERT = Cint(0x02)

# ORIGINAL: the C's static `dh_2048` of `ssl_config`.
const dh_2048 = Ref{Ptr{Cvoid}}(Ptr{Cvoid}(C_NULL))

# SYNC 11.0.4: ce1078c (`ssl_set_groups` of ssl4pl.c, new there).
# DIVERGES: (3), (4). `SSL_CTX_set1_groups_list` is a macro of OpenSSL 3: its function is called; the C's `ssl_missing` arm is for a library
# without it.
"""
Set the key exchange groups of the groups/1 option: the only way to ask for groups that are not elliptic curves, such as the post-quantum
hybrid X25519MLKEM768. OpenSSL puts no error on its queue when it rejects the list, so a domain error is raised (ssl4pl.c, 11.0.4).
"""
function ssl_set_groups(ld::PL_local_data{T}, config::PL_SSL{T})::Bool where {T}
    groups = config.groups
    if groups !== nothing
        list = push!(copy(groups), 0x00)
        rc = GC.@preserve list ssl_ctx_ctrl(
            config.ctx, SSL_CTRL_SET_GROUPS_LIST, 0, Ptr{Cvoid}(pointer(list))
        )
        if rc == 0
            ccall((:ERR_clear_error, libcrypto), Cvoid, ())
            t = PL_new_term_ref(ld)
            t != 0 && PL_put_atom_chars(ld, t, groups) &&
                PL_domain_error(ld, "ssl_groups", t)
            return false
        end
    end

    return true
end

# PORT: ssl4pl.c set_malleable_options
# DIVERGES: (1), (3), (4). `SSL_CTX_set_tmp_ecdh` and `EVP_EC_gen` are macros: their functions are called.
"Apply the options of `config` that may also be set on an existing context; false with an exception pending."
function set_malleable_options(ld::PL_local_data{T}, config::PL_SSL{T})::Bool where {T}
    # This sets a single curve; the groups/1 option generalizes it, see ssl_set_groups(). As both set the groups of the context,
    # groups/1 overrules ecdh_curve/1. SYNC 11.0.4: ce1078c
    curve = config.groups === nothing ? config.ecdh_curve : nothing

    if curve !== nothing
        curve_name = String(copy(curve))
        ecdh = @ccall libcrypto.EVP_PKEY_Q_keygen(
            C_NULL::Ptr{Cvoid}, C_NULL::Ptr{Cvoid}, "EC"::Cstring; curve_name::Cstring
        )::Ptr{Cvoid}
        ecdh == C_NULL && return raise_ssl_error(ld, ERR_get_error())
        ssl_ctx_ctrl(config.ctx, SSL_CTRL_SET_TMP_ECDH, 0, ecdh) == 0 &&
            return raise_ssl_error(ld, ERR_get_error())
        ccall((:EVP_PKEY_free, libcrypto), Cvoid, (Ptr{Cvoid},), ecdh)
    end

    ssl_set_groups(ld, config) || return false          # SYNC 11.0.4: ce1078c

    cipher_list = config.cipher_list
    if cipher_list !== nothing &&
        ccall(
        (:SSL_CTX_set_cipher_list, libssl), Cint, (Ptr{Cvoid}, Cstring), config.ctx,
        String(copy(cipher_list))
    ) == 0
        return raise_ssl_error(ld, ERR_get_error())
    end

    ccall(
        (:SSL_CTX_set_verify, libssl), Cvoid, (Ptr{Cvoid}, Cint, Ptr{Cvoid}), config.ctx,
        if config.peer_cert_required
            SSL_VERIFY_PEER | SSL_VERIFY_FAIL_IF_NO_PEER_CERT
        else
            SSL_VERIFY_NONE
        end,
        @cfunction(ssl_cb_cert_verify, Cint, (Cint, Ptr{Cvoid}))
    )
    ssl_deb(1, "installed certificate verification handler\n")

    ssl_init_sni(config)
    ssl_init_min_max_protocol(config)
    ssl_init_alpn_protos(config)

    return true
end

# PORT: ssl4pl.c ssl_config
# DIVERGES: (1).
"Initialize the SSL layer of the context of `config`; false with an exception pending."
function ssl_config(ld::PL_local_data{T}, config::PL_SSL{T})::Bool where {T}
    ssl_init_verify_locations(config)

    ccall(
        (:SSL_CTX_set_default_passwd_cb_userdata, libssl), Cvoid, (Ptr{Cvoid}, Ptr{Cvoid}),
        config.ctx, pointer_from_objref(config)
    )
    ccall(
        (:SSL_CTX_set_default_passwd_cb, libssl), Cvoid, (Ptr{Cvoid}, Ptr{Cvoid}),
        config.ctx,
        @cfunction(ssl_cb_pem_passwd, Cint, (Ptr{UInt8}, Cint, Cint, Ptr{Cvoid}))
    )
    ssl_deb(1, "password handler installed\n")

    if config.certificate_file !== nothing ||
        config.key_file !== nothing ||
        !isempty(config.cert_key_pairs)
        ssl_use_certificates(ld, config) || return false
        ssl_deb(1, "certificates installed successfully\n")
    end

    dh_2048[] == C_NULL && (dh_2048[] = get_dh2048())
    ssl_ctx_ctrl(config.ctx, SSL_CTRL_SET_TMP_DH, 0, dh_2048[])

    return set_malleable_options(ld, config)
end

# PORT: ssl4pl.c ssl_instance_new
"A new connection of `config` over the wire streams `sread` and `swrite`."
function ssl_instance_new(
    config::PL_SSL{T}, sread::Union{Nothing, IOSTREAM}, swrite::Union{Nothing, IOSTREAM}
)::PL_SSL_INSTANCE{T} where {T}
    return PL_SSL_INSTANCE{T}(
        config, Ptr{Cvoid}(C_NULL), sread, swrite, nothing, nothing, 0, false,
        Ptr{Cvoid}(C_NULL), Ptr{Cvoid}(C_NULL)
    )
end


# ORIGINAL: the values of <openssl/prov_ssl.h> and <openssl/ssl.h> (OpenSSL 3).
const SSL3_VERSION = 0x0300
const TLS1_VERSION = 0x0301
const TLS1_1_VERSION = 0x0302
const TLS1_2_VERSION = 0x0303
const TLS1_3_VERSION = 0x0304
const SSL_OP_NO_SSLv2 = UInt64(0)
const SSL_OP_NO_SSLv3 = UInt64(1) << 25
const SSL_OP_NO_TLSv1 = UInt64(1) << 26
const SSL_OP_NO_TLSv1_2 = UInt64(1) << 27
const SSL_OP_NO_TLSv1_1 = UInt64(1) << 28

# PORT: ssl4pl.c protocol_version_to_integer
# DIVERGES: (1), (2), (4). It returns the version, or `nothing` where the C returns false.
"The protocol version named by the atom in `symbol`, or `nothing` with an exception."
function protocol_version_to_integer(
    ld::PL_local_data{T}, symbol::term_t
)::Union{Nothing, Int} where {T}
    arg = PL_get_atom_ex(ld, symbol)
    arg === nothing && return nothing

    name = _term_atom_text(ld, arg)
    name == "sslv3" && return Int(SSL3_VERSION)
    name == "tlsv1" && return Int(TLS1_VERSION)
    name == "tlsv1_1" && return Int(TLS1_1_VERSION)
    name == "tlsv1_2" && return Int(TLS1_2_VERSION)
    name == "tlsv1_3" && return Int(TLS1_3_VERSION)

    PL_domain_error(ld, "ssl_protocol_version", symbol)
    return nothing
end

# PORT: ssl4pl.c parse_malleable_options
# DIVERGES: (1), (2), (3). The branches `disable_ssl_methods` and `alpn_protocols` are functions of their own.
"Set on `conf` the malleable options of the list `options`; false with an exception pending."
function parse_malleable_options(
    ld::PL_local_data{T}, conf::PL_SSL{T}, var"module"::module_t{T}, options::term_t
)::Bool where {T}
    tail = PL_copy_term_ref(ld, options)
    head = PL_new_term_ref(ld)

    while PL_get_list_ex(ld, tail, head, tail)
        na = PL_get_name_arity(ld, head)
        if na === nothing || na[2] != 1
            PL_type_error(ld, "ssl_option", head)
            return false
        end
        name = _term_atom_text(ld, na[1])

        if name == "cipher_list"
            s = get_char_arg(ld, 1, head)
            s === nothing && return false
            conf.cipher_list = attr_set_string(s)
        elseif name == "ecdh_curve"
            s = get_char_arg(ld, 1, head)
            s === nothing && return false
            conf.ecdh_curve = attr_set_string(s)
        elseif name == "groups"                         # SYNC 11.0.4: ce1078c
            s = get_char_arg(ld, 1, head)
            s === nothing && return false
            conf.groups = attr_set_string(s)
        elseif name == "host"
            s = get_char_arg(ld, 1, head)
            s === nothing && return false
            conf.host = attr_set_string(s)
        elseif name == "always_check_subject"           # SYNC 11.0.4: 3d73eb0
            val = get_bool_arg(ld, 1, head)
            val === nothing && return false
            conf.always_check_subject = val
        elseif name == "peer_cert"
            val = get_bool_arg(ld, 1, head)
            val === nothing && return false
            conf.peer_cert_required = val
        elseif name == "cert_verify_hook"
            ssl_set_callback!(ld, conf.cb_cert_verify, var"module", head)
        elseif name == "close_parent"
            val = get_bool_arg(ld, 1, head)
            val === nothing && return false
            conf.close_parent = val
        elseif name == "disable_ssl_methods"
            parse_disable_ssl_methods(ld, conf, head) || return false
        elseif name == "min_protocol_version"
            val_t = PL_new_term_ref(ld)
            _PL_get_arg(ld, 1, head, val_t)
            version = protocol_version_to_integer(ld, val_t)
            version === nothing && return false
            conf.min_protocol = PL_SSL_PROTOCOL(true, version)
        elseif name == "max_protocol_version"
            val_t = PL_new_term_ref(ld)
            _PL_get_arg(ld, 1, head, val_t)
            version = protocol_version_to_integer(ld, val_t)
            version === nothing && return false
            conf.max_protocol = PL_SSL_PROTOCOL(true, version)
        elseif name == "sni_hook" && conf.role == PL_SSL_SERVER
            ssl_set_callback!(ld, conf.cb_sni, var"module", head)
        elseif name == "close_notify"
            val = get_bool_arg(ld, 1, head)
            val === nothing && return false
            conf.close_notify = val
        elseif name == "alpn_protocols"
            parse_alpn_protocols(ld, conf, head) || return false
        elseif name == "alpn_protocol_hook" && conf.role == PL_SSL_SERVER
            ssl_set_callback!(ld, conf.cb_alpn_proto, var"module", head)
        end
    end

    return PL_get_nil_ex(ld, tail)
end

# ORIGINAL: the C repeats these lines in the hook branches of `parse_malleable_options`.
function ssl_set_callback!(
    ld::PL_local_data{T}, callback::PL_SSL_CALLBACK{T}, var"module"::module_t{T},
    head::term_t
)::Nothing where {T}
    cb = PL_new_term_ref(ld)
    _PL_get_arg(ld, 1, head, cb)

    goal = callback.goal
    goal === nothing || PL_erase(ld, goal)

    callback.goal = PL_record(ld, cb)
    callback.var"module" = var"module"
    return nothing
end

# ORIGINAL: the branch `disable_ssl_methods` of `parse_malleable_options`.
function parse_disable_ssl_methods(
    ld::PL_local_data{T}, conf::PL_SSL{T}, head::term_t
)::Bool where {T}
    opt_head = PL_new_term_ref(ld)
    opt_tail = PL_new_term_ref(ld)
    options = UInt64(0)

    _PL_get_arg(ld, 1, head, opt_tail)
    while PL_get_list_ex(ld, opt_tail, opt_head, opt_tail)
        option_name = PL_get_atom_ex(ld, opt_head)
        option_name === nothing && return false
        name = _term_atom_text(ld, option_name)
        if name == "sslv2"
            options |= SSL_OP_NO_SSLv2
        elseif name == "sslv23"
            options |= SSL_OP_NO_SSLv3 | SSL_OP_NO_SSLv2
        elseif name == "sslv3"
            options |= SSL_OP_NO_SSLv3
        elseif name == "tlsv1"
            options |= SSL_OP_NO_TLSv1
        elseif name == "tlsv1_1"
            options |= SSL_OP_NO_TLSv1_1
        elseif name == "tlsv1_2"
            options |= SSL_OP_NO_TLSv1_2
        end
    end
    PL_get_nil_ex(ld, opt_tail) || return false

    isset =
        ccall(
            (:SSL_CTX_set_options, libssl), UInt64, (Ptr{Cvoid}, UInt64), conf.ctx, options
        ) & options
    if isset != options
        wanted = string(options; base=16)
        got = string(isset; base=16)
        ssl_deb(1, "SSL_CTX_set_options 0x$wanted only set 0x$got\n")
    end
    return true
end

# ORIGINAL: the branch `alpn_protocols` of `parse_malleable_options`: each name after a byte with its length.
function parse_alpn_protocols(
    ld::PL_local_data{T}, conf::PL_SSL{T}, head::term_t
)::Bool where {T}
    protos_tail = PL_new_term_ref(ld)
    protos_head = PL_new_term_ref(ld)
    _PL_get_arg(ld, 1, head, protos_tail)
    protos_vec = UInt8[]

    while PL_get_list_ex(ld, protos_tail, protos_head, protos_tail)
        proto = PL_get_nchars(
            ld, protos_head, UInt32(CVT_ATOM | CVT_STRING | CVT_EXCEPTION | REP_UTF8)
        )
        proto === nothing && return false
        proto_len, bytes = proto
        if proto_len == 0 || proto_len > 255
            return PL_domain_error(ld, "alpn_protocol", protos_head)
        end
        push!(protos_vec, proto_len % UInt8)
        append!(protos_vec, view(bytes, 1:proto_len))
    end
    conf.alpn_protos = isempty(protos_vec) ? nothing : protos_vec
    return true
end
