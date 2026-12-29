# UPSTREAM: swipl-devel packages/ssl/ssl4pl.c @ ce1078cfc035
# UPSTREAM: swipl-devel packages/ssl/cryptolib.c @ ce1078cfc035
# CLASS: code
# COPYRIGHT: Copyright (c)  2004-2025, SWI-Prolog Foundation
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# Also (cryptolib.c): Copyright (c)  2004-2023, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/ssl C port (Phase 1)
#
# S13SSL10: the library setup, the handshake and the read and write functions of an SSL connection. It continues
# ssl4pl.jl, whose differences (1)-(5) apply here too. The writing BIO (cryptolib.c) is here: ssl4pl.c is its user.

# No upstream twin: the values of <openssl/crypto.h>, <openssl/x509_vfy.h>, <openssl/ssl.h> and <openssl/bio.h> (OpenSSL 3).
const CRYPTO_EX_INDEX_SSL = Cint(0)
const CRYPTO_EX_INDEX_SSL_CTX = Cint(1)
const X509_V_FLAG_CRL_CHECK = Culong(0x4)
const X509_V_FLAG_CRL_CHECK_ALL = Culong(0x8)
const X509_CHECK_FLAG_ALWAYS_CHECK_SUBJECT = Cuint(0x1)     # <openssl/x509v3.h>
const SSL_CTRL_SET_TLSEXT_HOSTNAME = Cint(55)
const BIO_FLAGS_RETRY_WRITE = Cint(0x02 | 0x08)  # BIO_FLAGS_WRITE | BIO_FLAGS_SHOULD_RETRY

#                  ******************************
#                  *       THE WRITING BIO      *
#                  ******************************

# ORIGINAL: C's `BIO_set_retry_write` (a macro).
function BIO_set_retry_write(bio::Ptr{Cvoid})::Nothing
    ccall(
        (:BIO_set_flags, libcrypto), Cvoid, (Ptr{Cvoid}, Cint), bio, BIO_FLAGS_RETRY_WRITE
    )
    return nothing
end

# PORT: cryptolib.c bio_write
# DIVERGES: as `bio_read`: the bytes are copied into an array for `Sfwrite`.
"The `write` function of the writing BIO: the number of bytes written to the Prolog stream."
function bio_write(bio::Ptr{Cvoid}, buf::Ptr{UInt8}, len::Cint)::Cint
    stream = bio_stream(bio)

    BIO_clear_retry_flags(bio)
    data = Vector{UInt8}(undef, Int(len))
    GC.@preserve data unsafe_copyto!(pointer(data), buf, Int(len))
    errors = ssl_error_queue_of()
    lent = ssl_lend_errors!(errors)
    r = Sfwrite(data, 1, 1, Int(len), stream)
    Sflush(stream)
    ssl_reclaim_errors!(errors, lent)
    if r < Int(len) && (stream.flags & SIO_TIMEOUT) != 0
        BIO_set_retry_write(bio)                # recoverable: see bio_control
    end

    return Cint(r)
end

# PORT: cryptolib.c write_method_init
# DIVERGES: returns the method where the C stores it in a static; NULL where libcrypto
# makes none.
"Make the BIO method of `bio_write_method` (cryptolib.c)."
function write_method_init()::Ptr{Cvoid}
    wm = ccall((:BIO_meth_new, libcrypto), Ptr{Cvoid}, (Cint, Cstring), 1025, "write")
    wm == C_NULL && return wm
    write = @cfunction(bio_write, Cint, (Ptr{Cvoid}, Ptr{UInt8}, Cint))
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

# PORT: cryptolib.c bio_write_method
# DIVERGES: as `bio_read_method`.
"A BIO method that writes to a Prolog stream."
bio_write_method()::Ptr{Cvoid} = write_method_init()

# ORIGINAL: the two BIO methods of a connection are its own (the C keeps them in statics): they are freed after its
# `SSL`, which owns the BIOs.
function ssl_free_bio_methods(instance::PL_SSL_INSTANCE)::Nothing
    if instance.rmethod != C_NULL
        ccall((:BIO_meth_free, libcrypto), Cvoid, (Ptr{Cvoid},), instance.rmethod)
        instance.rmethod = Ptr{Cvoid}(C_NULL)
    end
    if instance.wmethod != C_NULL
        ccall((:BIO_meth_free, libcrypto), Cvoid, (Ptr{Cvoid},), instance.wmethod)
        instance.wmethod = Ptr{Cvoid}(C_NULL)
    end
    return nothing
end

#                  ******************************
#                  *        LIBRARY SETUP       *
#                  ******************************

# PORT: ssl4pl.c ssl_lib_init
# DIVERGES: (2), (5). The index has no `new` callback (see `ssl_config_new`); an `SSL`'s configuration is at the fixed
# index `SSL_IDX`, so only `ssl_orig_idx` is taken. The indexes are the database's, not statics. The message of the C's
# `ssl_err` goes to `stderr`.
"Take the index of an `SSL_CTX`'s configuration: 0, or -1 where libcrypto gives none."
function ssl_lib_init(gd::PL_global_data{T})::Int where {T}
    dup = @cfunction(
        ssl_config_dup, Cint, (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Cint, Clong, Ptr{Cvoid})
    )
    free = @cfunction(
        ssl_config_free,
        Cvoid,
        (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Cint, Clong, Ptr{Cvoid})
    )
    gd.ssl_ctx_idx = ccall(
        (:CRYPTO_get_ex_new_index, libcrypto), Cint,
        (Cint, Clong, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
        CRYPTO_EX_INDEX_SSL_CTX, 0, C_NULL, C_NULL, dup, free
    )
    if gd.ssl_ctx_idx < 0
        print(_std_io(Base.stderr, 2), "Cannot register application data\n")
        return -1
    end
    gd.ssl_orig_idx = ccall(
        (:CRYPTO_get_ex_new_index, libcrypto), Cint,
        (Cint, Clong, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
        CRYPTO_EX_INDEX_SSL, 0, C_NULL, C_NULL, C_NULL, C_NULL
    )

    return 0
end

# PORT: ssl4pl.c ssl_lib_exit
"One-time library exit calls: nothing."
function ssl_lib_exit()::Int
    return 0
end

#                  ******************************
#                  *          HANDSHAKE         *
#                  ******************************

# PORT: ssl4pl.c ssl_ssl_bio
# DIVERGES: (1), (3), (4). It returns the connection, or `nothing` where the C returns false; the C's
# `resource_error(memory)` cannot happen. The BIO methods are made here (`ssl_free_bio_methods`).
"""
Establish an SSL session of `config` over the wire streams `sread` and `swrite`, in the role of `config`; `nothing`
with an exception (ssl4pl.c).
"""
function ssl_ssl_bio(
    ld::PL_local_data{T}, config::PL_SSL{T}, sread::IOSTREAM, swrite::IOSTREAM
)::Union{Nothing, PL_SSL_INSTANCE{T}} where {T}
    rmethod = bio_read_method()
    wmethod = bio_write_method()
    rbio = if rmethod == C_NULL
        rmethod
    else
        ccall((:BIO_new, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), rmethod)
    end
    wbio = if wmethod == C_NULL
        wmethod
    else
        ccall((:BIO_new, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), wmethod)
    end

    if rbio == C_NULL || wbio == C_NULL
        raise_ssl_error(ld, ERR_get_error())
        return nothing
    end

    instance = ssl_instance_new(config, sread, swrite)
    instance.rmethod = rmethod
    instance.wmethod = wmethod

    # the BIOs and the `SSL` hold the addresses of the streams and of the configuration, which `instance` keeps
    GC.@preserve instance config sread swrite begin
        ccall(
            (:BIO_set_ex_data, libcrypto), Cint, (Ptr{Cvoid}, Cint, Ptr{Cvoid}), rbio, 0,
            pointer_from_objref(sread)
        )
        ccall(
            (:BIO_set_ex_data, libcrypto), Cint, (Ptr{Cvoid}, Cint, Ptr{Cvoid}), wbio, 0,
            pointer_from_objref(swrite)
        )

        if config.crl_required
            store = ccall(
                (:SSL_CTX_get_cert_store, libssl), Ptr{Cvoid}, (Ptr{Cvoid},), config.ctx
            )
            ccall(
                (:X509_STORE_set_flags, libcrypto), Cint, (Ptr{Cvoid}, Culong), store,
                X509_V_FLAG_CRL_CHECK | X509_V_FLAG_CRL_CHECK_ALL
            )
        end

        instance.ssl = ccall((:SSL_new, libssl), Ptr{Cvoid}, (Ptr{Cvoid},), config.ctx)
        if instance.ssl == C_NULL
            raise_ssl_error(ld, ERR_get_error())
            return nothing
        end

        if config.role == PL_SSL_CLIENT
            host = config.host
            name = host === nothing ? UInt8[] : push!(copy(host), 0x00)
            GC.@preserve name begin
                is_ip = false
                namep = host === nothing ? Ptr{UInt8}(C_NULL) : pointer(name)
                param = ccall(
                    (:SSL_get0_param, libssl), Ptr{Cvoid}, (Ptr{Cvoid},), instance.ssl
                )
                # OpenSSL 4.1 no longer matches the subject CN by default (RFC 9525): always_check_subject(true) restores that.
                # SYNC 11.0.4: 3d73eb0
                ccall(
                    (:X509_VERIFY_PARAM_set_hostflags, libcrypto), Cvoid,
                    (Ptr{Cvoid}, Cuint), param,
                    if config.always_check_subject
                        X509_CHECK_FLAG_ALWAYS_CHECK_SUBJECT
                    else
                        Cuint(0)
                    end
                )
                if host !== nothing &&
                    ccall(
                    (:X509_VERIFY_PARAM_set1_ip_asc, libcrypto), Cint,
                    (Ptr{Cvoid}, Ptr{UInt8}), param, namep
                ) != 0
                    is_ip = true                            # IP address: check IP SAN
                elseif ccall(
                    (:X509_VERIFY_PARAM_set1_host, libcrypto), Cint,
                    (Ptr{Cvoid}, Ptr{UInt8}, Csize_t), param, namep, 0
                ) == 0
                    ccall((:SSL_free, libssl), Cvoid, (Ptr{Cvoid},), instance.ssl)
                    instance.ssl = C_NULL
                    raise_ssl_error(ld, ERR_get_error())
                    return nothing
                end
                if host !== nothing && !is_ip               # RFC 6066: no SNI for IP addresses
                    ccall(
                        (:SSL_ctrl, libssl), Clong, (Ptr{Cvoid}, Cint, Clong, Ptr{UInt8}),
                        instance.ssl, SSL_CTRL_SET_TLSEXT_HOSTNAME,
                        TLSEXT_NAMETYPE_host_name, namep
                    )
                end
            end
        end

        ccall(
            (:SSL_set_session_id_context, libssl), Cint, (Ptr{Cvoid}, Ptr{UInt8}, Cuint),
            instance.ssl, "SWI-Prolog", 10
        )
        ssl_deb(1, "allocated ssl layer\n")

        ccall(
            (:SSL_set_ex_data, libssl), Cint, (Ptr{Cvoid}, Cint, Ptr{Cvoid}), instance.ssl,
            SSL_IDX, pointer_from_objref(config)
        )
        ccall(
            (:SSL_set_ex_data, libssl), Cint, (Ptr{Cvoid}, Cint, Ptr{Cvoid}), instance.ssl,
            config.gd.ssl_orig_idx, pointer_from_objref(config)
        )
        ccall(
            (:SSL_set_bio, libssl), Cvoid, (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
            instance.ssl, rbio, wbio
        )                                       # No return value
        ssl_deb(1, "allocated ssl fd\n")

        while true
            ssl_deb(
                1,
                "Negotiating $(config.role == PL_SSL_SERVER ? "server" : "client") ...\n"
            )
            ssl_ret = if config.role == PL_SSL_SERVER
                Int(ccall((:SSL_accept, libssl), Cint, (Ptr{Cvoid},), instance.ssl))
            else
                Int(ccall((:SSL_connect, libssl), Cint, (Ptr{Cvoid},), instance.ssl))
            end

            status = ssl_inspect_status(ld, instance, ssl_ret, STAT_NEGOTIATE)
            if status == SSL_PL_OK
                ssl_deb(1, "established ssl connection\n")
                if config.role == PL_SSL_SERVER && ssl_is_tlsv13(instance.ssl)
                    code = ccall(
                        (:SSL_get_error, libssl), Cint, (Ptr{Cvoid}, Cint), instance.ssl, 0
                    )
                    if code == SSL_ERROR_SYSCALL && Libc.errno() == EPIPE
                        Sclearerr(swrite)
                        PL_clear_exception(ld)
                    end
                end
                return instance
            elseif status == SSL_PL_RETRY
                ssl_deb(1, "retry ssl connection\n")
                continue
            else
                ssl_deb(1, "failed ssl connection\n")
                ccall((:SSL_free, libssl), Cvoid, (Ptr{Cvoid},), instance.ssl)
                instance.ssl = Ptr{Cvoid}(C_NULL)
                ssl_free_bio_methods(instance)
                return nothing
            end
        end
    end
end

# ORIGINAL: C's `strcmp(SSL_get_version(ssl), "TLSv1.3") == 0`.
function ssl_is_tlsv13(ssl::Ptr{Cvoid})::Bool
    version = ccall((:SSL_get_version, libssl), Cstring, (Ptr{Cvoid},), ssl)
    return unsafe_string(version) == "TLSv1.3"
end

#                  ******************************
#                  *       READ AND WRITE       *
#                  ******************************

# PORT: ssl4pl.c ssl_read as Sfilter_read
# DIVERGES: (1). The stream gives no engine: it is the calling task's (`GLOBAL_LD`); -1 where there is none.
"Perform a read on the SSL session: the count, 0 at end of file, -1 on error (ssl4pl.c)."
function Sfilter_read(
    instance::PL_SSL_INSTANCE{T}, mem::Vector{UInt8}, from::Int, size::Int
)::Int where {T}
    ld = GLOBAL_LD()
    ld === nothing && return -1
    ld isa PL_local_data{T} || return -1
    return ssl_own_errors(ld.ssl_errors) do
        ssl_read_own(ld, instance, mem, from, size)
    end
end

# ORIGINAL: the body of `ssl_read`, where the engine is known and libcrypto's error queue is its own.
function ssl_read_own(
    ld::PL_local_data{T}, instance::PL_SSL_INSTANCE{T}, mem::Vector{UInt8}, from::Int,
    size::Int
)::Int where {T}
    ssl = instance.ssl

    @assert ssl != C_NULL

    while true
        rbytes = GC.@preserve mem Int(
            ccall(
                (:SSL_read, libssl), Cint, (Ptr{Cvoid}, Ptr{UInt8}, Cint), ssl,
                pointer(mem, from), size
            )
        )

        status = ssl_inspect_status(ld, instance, rbytes, STAT_READ)
        if status == SSL_PL_OK
            # SSL_read() returns -1 on EOF in OpenSSL 1.1.0c! We handle EOF in Prolog.
            return rbytes <= 0 ? 0 : rbytes
        elseif status == SSL_PL_ERROR
            return -1
        end
    end
end

# PORT: ssl4pl.c ssl_write as Sfilter_write
# DIVERGES: (1), as `ssl_read`.
"Perform a write on the SSL session: the count, -1 on error (ssl4pl.c)."
function Sfilter_write(
    instance::PL_SSL_INSTANCE{T}, mem::Vector{UInt8}, from::Int, size::Int
)::Int where {T}
    ld = GLOBAL_LD()
    ld === nothing && return -1
    ld isa PL_local_data{T} || return -1
    return ssl_own_errors(ld.ssl_errors) do
        ssl_write_own(ld, instance, mem, from, size)
    end
end

# ORIGINAL: the body of `ssl_write`, where the engine is known and libcrypto's error queue is its own.
function ssl_write_own(
    ld::PL_local_data{T}, instance::PL_SSL_INSTANCE{T}, mem::Vector{UInt8}, from::Int,
    size::Int
)::Int where {T}
    ssl = instance.ssl

    @assert ssl != C_NULL

    while true
        wbytes = GC.@preserve mem Int(
            ccall(
                (:SSL_write, libssl), Cint, (Ptr{Cvoid}, Ptr{UInt8}, Cint), ssl,
                pointer(mem, from), size
            )
        )

        status = ssl_inspect_status(ld, instance, wbytes, STAT_WRITE)
        if status == SSL_PL_OK
            return wbytes
        elseif status == SSL_PL_ERROR
            return -1
        end
    end
end
