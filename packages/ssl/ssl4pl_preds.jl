# UPSTREAM: swipl-devel packages/ssl/ssl4pl.c @ ce1078cfc035
# CLASS: code
# COPYRIGHT: Copyright (c)  2004-2025, SWI-Prolog Foundation
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/ssl C port (Phase 1)
#
# S13SSL9: the foreign predicates of library(ssl) for contexts, streams and certificates (ssl4pl.c, from
# pl_ssl_set_options to pl_ssl_session). ssl4pl_install.jl registers them.
#
# The differences from upstream, cited by number below (the first three are those of ssl4pl.jl):
# (1) the engine is an argument of everything that makes terms or raises errors.
# (2) the C statics (atoms, functors) do not exist: an atom or functor is made where it is used.
# (3) a `char *` of a structure is a byte vector, or `nothing` for NULL; Julia's collector owns it.
# (6) an output pointer of the C is the return value, `nothing` where the C returns FALSE.

#                  ******************************
#                  *      OPTIONS, PROPERTY     *
#                  ******************************

# PORT: ssl4pl.c pl_ssl_set_options
# DIVERGES: (1).
"`ssl_set_options(+Config, :Options)`: change the malleable options of a context."
function pl_ssl_set_options(
    ld::PL_local_data{T}, config::term_t, options::term_t
)::foreign_t where {T}
    conf = get_conf(ld, config)
    conf === nothing && return FFALSE

    ok, mi = PL_strip_module(conf.gd, ld, options, 0, options)
    ok || return FFALSE

    return if parse_malleable_options(ld, conf, conf.gd.modules[mi], options) &&
        set_malleable_options(ld, conf)
        FTRUE
    else
        FFALSE
    end
end

# PORT: ssl4pl.c pl_ssl_property
# DIVERGES: (1), (2).
"`ssl_property(+Config, ?Property)`: a property of a context; only `close_parent/1` exists."
function pl_ssl_property(
    ld::PL_local_data{T}, config::term_t, prop::term_t
)::foreign_t where {T}
    conf = get_conf(ld, config)
    conf === nothing && return FFALSE

    na = PL_get_name_arity(ld, prop)
    if na !== nothing && na[2] == 1
        arg = PL_new_term_ref(ld)

        _PL_get_arg(ld, 1, prop, arg)
        if sym_key(na[1]) == sym_key(mk_sym(T, :close_parent))
            return PL_unify_bool(ld, arg, conf.close_parent) ? FTRUE : FFALSE
        end

        return FFALSE
    end

    PL_type_error(ld, "ssl_property", prop)
    return FFALSE
end

# PORT: ssl4pl.c get_ssl_method
"The method of every context: `TLS_method()`, whatever `method` holds."
function get_ssl_method(method::term_t)::Ptr{Cvoid}
    return ccall((:TLS_method, libssl), Ptr{Cvoid}, ())
end

#                  ******************************
#                  *   CERTIFICATE AUTHORITIES  *
#                  ******************************

# PORT: ssl4pl.c root_cacert_stack as RootCacertStack
# DIVERGES: the C's static pointer is an atomic field of a constant, swapped as `COMPARE_AND_SWAP_PTR` swaps it.
"The stack of the system's roots that every `cacerts([system(root_certificates)])` context shares."
mutable struct RootCacertStack
    @atomic stack::Union{Nothing, cacert_stack}
end
const root_cacert_stack = RootCacertStack(nothing)

# PORT: ssl4pl.c add_system_root_certificates
# DIVERGES: (1).
"Push copies of the system's trusted certificates to `stack`; false with an exception pending."
function add_system_root_certificates(
    gd::PL_global_data{T}, ld::PL_local_data{T}, stack::cacert_stack
)::Bool where {T}
    system_certs = system_root_certificates(gd, ld)
    index = 0

    system_certs == C_NULL && return false              # exception pending

    while index < sk_num(system_certs)
        cert = ccall(
            (:X509_dup, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), sk_value(system_certs, index)
        )
        index += 1

        if cert == C_NULL || !sk_push(stack.cacerts, cert)
            ccall((:X509_free, libcrypto), Cvoid, (Ptr{Cvoid},), cert)
            return PL_resource_error(ld, "memory")
        end
    end

    return true
end

# PORT: ssl4pl.c get_cacerts_roots_only
# DIVERGES: (1), (2), (6).
"The shared stack of the system's roots when `term` is `[system(root_certificates)]`, else `nothing`."
function get_cacerts_roots_only(
    gd::PL_global_data{T}, ld::PL_local_data{T}, term::term_t
)::Union{Nothing, cacert_stack} where {T}
    tail = PL_copy_term_ref(ld, term)
    head = PL_new_term_ref(ld)

    if PL_get_list(ld, tail, head, tail) && PL_get_nil(ld, tail) &&
        PL_is_functor(ld, head, mk_sym(T, :system), 1)
        _PL_get_arg(ld, 1, head, head)
        a = PL_get_atom(ld, head)
        if a !== nothing && sym_key(a) == sym_key(mk_sym(T, :root_certificates))
            root = @atomic root_cacert_stack.stack
            root !== nothing && return dup_cacert_stack(root)

            stack = new_cacert_stack()
            (stack === nothing || !add_system_root_certificates(gd, ld, stack)) &&
                return nothing
            if (@atomicreplace root_cacert_stack.stack nothing => stack).success
                dup_cacert_stack(@atomic root_cacert_stack.stack)
            else
                free_cacert_stack(stack)
            end

            return dup_cacert_stack(@atomic root_cacert_stack.stack)
        end
    end

    return nothing
end

# PORT: ssl4pl.c get_cacerts
# DIVERGES: (1), (2), (6).
"A stack of copies of the certificates the list `CATail` names; `nothing` when it fails."
function get_cacerts(
    gd::PL_global_data{T}, ld::PL_local_data{T}, CATail::term_t
)::Union{Nothing, cacert_stack} where {T}
    roots = get_cacerts_roots_only(gd, ld, CATail)
    roots !== nothing && return roots

    CAHead = PL_new_term_ref(ld)
    CAHead == 0 && return nothing

    stack = new_cacert_stack()
    if stack === nothing
        PL_resource_error(ld, "memory")
        return nothing
    end

    while PL_get_list_ex(ld, CATail, CAHead, CATail)
        if PL_is_functor(ld, CAHead, mk_sym(T, :certificate), 1)
            _PL_get_arg(ld, 1, CAHead, CAHead)

            cert = get_certificate_blob(ld, CAHead)
            if cert === nothing
                free_cacert_stack(stack)
                return nothing
            end
            sk_push(
                stack.cacerts,
                ccall((:X509_dup, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), cert)
            )
        elseif PL_is_functor(ld, CAHead, mk_sym(T, :file), 1)
            _PL_get_arg(ld, 1, CAHead, CAHead)

            file = PL_get_file_name(ld, CAHead, Int(PL_FILE_EXIST))
            if file === nothing ||
                load_certificates_from_file(ld, file, stack.cacerts) == FFALSE
                free_cacert_stack(stack)
                return nothing
            end
        elseif PL_is_functor(ld, CAHead, mk_sym(T, :system), 1)
            _PL_get_arg(ld, 1, CAHead, CAHead)

            a = PL_get_atom_ex(ld, CAHead)
            if a === nothing
                free_cacert_stack(stack)
                return nothing
            end
            if sym_key(a) == sym_key(mk_sym(T, :root_certificates))
                if !add_system_root_certificates(gd, ld, stack)
                    free_cacert_stack(stack)
                    return nothing
                end
            end
        end
    end

    if !PL_get_nil_ex(ld, CATail)
        free_cacert_stack(stack)
        return nothing
    end

    return stack
end

# ORIGINAL: `sk_X509_CRL_pop_free(crls, X509_CRL_free)`.
sk_X509_CRL_free(crls::Ptr{Cvoid})::Nothing = ccall(
    (:OPENSSL_sk_pop_free, libcrypto), Cvoid, (Ptr{Cvoid}, Ptr{Cvoid}), crls,
    cglobal((:X509_CRL_free, libcrypto))
)

# PORT: ssl4pl.c get_crls
# DIVERGES: (1), (6).
"A stack with the revocation list of each file name (an atom) in `list`; `nothing` with an exception (ssl4pl.c)."
function get_crls(ld::PL_local_data{T}, list::term_t)::Union{Nothing, Ptr{Cvoid}} where {T}
    crls = sk_new_null()
    list_head = PL_new_term_ref(ld)
    list_tail = PL_copy_term_ref(ld, list)

    while PL_get_list(ld, list_tail, list_head, list_tail)
        if PL_is_atom(ld, list_head)
            crl_name = PL_get_atom(ld, list_head)::T
            path = push!(Vector{UInt8}(PL_atom_chars(ld, crl_name)), 0x00)   # to the first NUL, as fopen()
            file = app_fopen(path, "rb")
            if file != C_NULL
                crl = ccall(
                    (:PEM_read_X509_CRL, libcrypto), Ptr{Cvoid},
                    (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}), file, C_NULL, C_NULL,
                    C_NULL
                )
                app_fclose(file)
                if crl == C_NULL
                    sk_X509_CRL_free(crls)
                    PL_syntax_error(ld, "crl", nothing)
                    return nothing
                end
                sk_push(crls, crl)
            else
                sk_X509_CRL_free(crls)
                PL_existence_error(ld, "file", list_head)
                return nothing
            end
        end
    end
    if !PL_get_nil_ex(ld, list_tail)
        sk_X509_CRL_free(crls)
        return nothing
    end

    return crls
end

# PORT: ssl4pl.c get_cert_key_pairs
# DIVERGES: (1), (2), (3). `num_cert_key_pairs` is the length of `cert_key_pairs`.
"Add the `Certificate-Key` pairs of `list` to `conf`; false with an exception pending."
function get_cert_key_pairs(
    ld::PL_local_data{T}, list::term_t, conf::PL_SSL{T}, options::term_t
)::Bool where {T}
    cert_head = PL_new_term_ref(ld)
    cert_tail = PL_copy_term_ref(ld, list)

    while PL_get_list(ld, cert_tail, cert_head, cert_tail)
        idx = length(conf.cert_key_pairs)

        if idx >= SSL_MAX_CERT_KEY_PAIRS
            return PL_domain_error(ld, "fewer_certificates", options)
        end

        ssl_deb(4, "loading certificate/key pair with index $idx\n")

        na = PL_get_name_arity(ld, cert_head)
        if na === nothing || sym_key(na[1]) != sym_key(mk_sym(T, :-)) || na[2] != 2
            return PL_type_error(ld, "pair", cert_head)
        end

        certificate = get_char_arg(ld, 1, cert_head)
        certificate === nothing && return false
        key = get_char_arg(ld, 2, cert_head)
        key === nothing && return false

        push!(conf.cert_key_pairs, PL_CERT_KEY_PAIR(C_NULL, copy(key), copy(certificate)))
    end

    return PL_get_nil_ex(ld, cert_tail)
end

#                  ******************************
#                  *           CONTEXT          *
#                  ******************************

# PORT: ssl4pl.c context_options
"The options `\$ssl_context`/4 reads itself; the others are the malleable ones."
const context_options = (
    PL_option_t(:password, OPT_STRING), PL_option_t(:require_crl, OPT_BOOL),
    PL_option_t(:crl, OPT_TERM), PL_option_t(:certificate_file, OPT_TERM),
    PL_option_t(:cacerts, OPT_TERM), PL_option_t(:certificate_key_pairs, OPT_TERM),
    PL_option_t(:key_file, OPT_TERM), PL_option_t(:pem_password_hook, OPT_TERM)
)

# PORT: ssl4pl.c pl_ssl_context
# DIVERGES: (1), (2), (3).
"`\$ssl_context(+Role, -Config, :Options, +Method)`: a new context."
function pl_ssl_context(
    ld::PL_local_data{T}, role::term_t, config::term_t, options::term_t, method::term_t
)::foreign_t where {T}
    gd = _query_gd(ld)

    ok, mi = PL_strip_module(gd, ld, options, 0, options)
    ok || return FFALSE

    a = PL_get_atom_ex(ld, role)
    a === nothing && return FFALSE
    local r::PL_SSL_ROLE
    if sym_key(a) == sym_key(mk_sym(T, :server))
        r = PL_SSL_SERVER
    elseif sym_key(a) == sym_key(mk_sym(T, :client))
        r = PL_SSL_CLIENT
    else
        PL_domain_error(ld, "ssl_role", role)
        return FFALSE
    end

    ssl_method = get_ssl_method(method)
    ssl_method == C_NULL && return FFALSE

    conf = ssl_init(gd, r, ssl_method)
    if conf === nothing
        PL_resource_error(ld, "memory")
        return FFALSE
    end

    values = PL_scan_options(
        ld, options, OPT_UNKNOWN_IGNORE, "ssl_option", context_options
    )
    values === nothing && return FFALSE
    password, require_crl, crl_t, certfile_t, cacerts_t, ckp_t, keyfile_t, pem_hook_t =
        values

    require_crl === nothing || (conf.crl_required = require_crl::Bool)
    password === nothing ||
        (conf.password = attr_set_string(password::Vector{UInt8}))
    if crl_t !== nothing
        crls = get_crls(ld, crl_t::term_t)
        crls === nothing && return FFALSE
        if conf.crl_list != C_NULL
            ccall(
                (:OPENSSL_sk_pop_free, libcrypto), Cvoid, (Ptr{Cvoid}, Ptr{Cvoid}),
                conf.crl_list, cglobal((:X509_CRL_free, libcrypto))
            )
        end
        conf.crl_list = crls
    end
    if certfile_t !== nothing
        file = PL_get_file_name(ld, certfile_t::term_t, Int(PL_FILE_EXIST))
        file === nothing && return FFALSE
        conf.certificate_file = attr_set_string(codeunits(file))
    end
    if cacerts_t !== nothing
        stack = get_cacerts(gd, ld, cacerts_t::term_t)
        stack === nothing && return FFALSE
        free_cacert_stack(conf.cacerts)
        conf.cacerts = stack
    end
    if ckp_t !== nothing && !get_cert_key_pairs(ld, ckp_t::term_t, conf, options)
        return FFALSE
    end
    if keyfile_t !== nothing
        file = PL_get_file_name(ld, keyfile_t::term_t, Int(PL_FILE_EXIST))
        file === nothing && return FFALSE
        conf.key_file = attr_set_string(codeunits(file))
    end
    if pem_hook_t !== nothing
        conf.cb_pem_passwd.goal = PL_record(ld, pem_hook_t::term_t)
        conf.cb_pem_passwd.var"module" = gd.modules[mi]
    end

    parse_malleable_options(ld, conf, gd.modules[mi], options) || return FFALSE

    return unify_conf(ld, config, conf) && ssl_config(ld, conf) ? FTRUE : FFALSE
end

#                  ******************************
#                  *          STREAMS           *
#                  ******************************

# PORT: ssl4pl.c pl_ssl_close
"Close one data stream of `instance`; the last one closes the connection."
function pl_ssl_close(instance::PL_SSL_INSTANCE)::Int
    instance.close_needed > 0 || error("assertion failed: instance->close_needed > 0")

    instance.close_needed -= 1
    if instance.close_needed == 0
        errors = ssl_error_queue_of()
        errors === nothing && return ssl_close(instance)
        return ssl_own_errors(errors) do
            ssl_close(instance)
        end
    end

    return 0
end

# PORT: ssl4pl.c pl_ssl_control
# DIVERGES: `data` is a `Ref`, never a `void *`.
"The `control` function of the data streams."
function pl_ssl_control(instance::PL_SSL_INSTANCE, action::Int, data)::Int
    if Sys.iswindows() && action == SIO_GETWINSOCK
        s = instance.sread === nothing ? instance.swrite : instance.sread
        s === nothing && return -1
        S_control(s, SIO_GETWINSOCK, data)
        return 0
    elseif action == SIO_GETFILENO
        @static Sys.iswindows() && return -1
        sread = instance.sread
        swrite = instance.swrite
        if sread !== nothing
            data[] = Sfileno(sread)
            return 0
        elseif swrite !== nothing
            data[] = Sfileno(swrite)
            return 0
        end
        return -1
    elseif action == SIO_SETENCODING || action == SIO_FLUSHOUTPUT
        return 0
    end

    return -1
end

# (`ssl_funcs` is the `Sfilter_*` methods on `PL_SSL_INSTANCE`: `ssl_read` and `ssl_write` are the ones of
# ssl4pl_io.jl, and it has no `seek`)
# PORT: ssl4pl.c ssl_funcs as Sfilter_close
Sfilter_close(instance::PL_SSL_INSTANCE)::Int = pl_ssl_close(instance)

# PORT: ssl4pl.c ssl_funcs as Sfilter_control
Sfilter_control(instance::PL_SSL_INSTANCE, op::Int, arg)::Int =
    pl_ssl_control(instance, op, arg)

# PORT: ssl4pl.c pl_ssl_negotiate
# DIVERGES: (1). `Snew` cannot run out of memory, so both streams are there at the C's label `error`, and the stream takes its locale here, as upstream's `Snew` does.
"`ssl_negotiate(+Config, +WireIn, +WireOut, -In, -Out)`: the handshake, and the two data streams over the wire."
function pl_ssl_negotiate(
    ld::PL_local_data{T}, config::term_t, org_in::term_t, org_out::term_t, in_::term_t,
    out::term_t
)::foreign_t where {T}
    sorg_in = nothing
    sorg_out = nothing
    rc = false

    conf = get_conf(ld, config)
    conf === nothing && return FFALSE

    while true                                          # `goto out` is `break`
        sorg_in = PL_get_stream_handle(ld, org_in)
        sorg_in === nothing && break
        sorg_out = PL_get_stream_handle(ld, org_out)
        sorg_out === nothing && break

        instance = ssl_ssl_bio(ld, conf, sorg_in, sorg_out)
        if instance === nothing
            rc = raise_ssl_error(ld, ERR_get_error())
            break
        end
        rc = false

        # Increase atom reference count so that the context is not GCd until this session is complete. Released by
        # ssl_close()
        ssl_deb(4, "Increasing count on $(conf.atom)\n")
        PL_register_atom(ld, _atom_value(ld, conf.atom))

        i = Snew(instance, SIO_INPUT | SIO_RECORDPOS | SIO_FBUF, Sfilterfunctions)
        initStreamLocale(ld, i)
        instance.close_needed += 1
        instance.dread = i
        o = Snew(instance, SIO_OUTPUT | SIO_RECORDPOS | SIO_FBUF, Sfilterfunctions)
        initStreamLocale(ld, o)
        instance.close_needed += 1
        instance.dwrite = o
        if !PL_unify_stream(ld, in_, i) || !PL_unify_stream(ld, out, o)
            PL_release_stream(ld, sorg_in)                  # error: release the wire streams before closing
            PL_release_stream(ld, sorg_out)
            Sclose(i, ld)
            Sclose(o, ld)
            return FFALSE
        end
        Sset_filter(sorg_in, i)
        Sset_filter(sorg_out, o)
        rc = true
        break
    end

    if sorg_in !== nothing                              # out:
        rc || Sset_filter(sorg_in, nothing)
        PL_release_stream(ld, sorg_in)
    end
    if sorg_out !== nothing
        rc || Sset_filter(sorg_out, nothing)
        PL_release_stream(ld, sorg_out)
    end

    return rc ? FTRUE : FFALSE
end

#                  ******************************
#                  *       COPY AND MODIFY      *
#                  ******************************

# PORT: ssl4pl.c ssl_copy_callback
# DIVERGES: the database is an argument (`PL_duplicate_record` takes it).
"Copy a closure and its module to `new`, when `old` has one."
function ssl_copy_callback(
    gd::PL_global_data{T}, old::PL_SSL_CALLBACK{T}, new::PL_SSL_CALLBACK{T}
)::Nothing where {T}
    goal = old.goal
    if goal !== nothing
        new.goal = PL_duplicate_record(gd, goal)
        new.var"module" = old.var"module"
    end
    return nothing
end

# PORT: ssl4pl.c pl_ssl_copy_context
# DIVERGES: (1), (3).
"`ssl_copy_context(+Old, -New)`: a new context with the settings of `Old`."
function pl_ssl_copy_context(
    ld::PL_local_data{T}, term_old::term_t, term_new::term_t
)::foreign_t where {T}
    if !PL_is_variable(ld, term_new)
        PL_uninstantiation_error(ld, term_new)
        return FFALSE
    end

    old = get_conf(ld, term_old)
    old === nothing && return FFALSE

    ssl_method = get_ssl_method(0)
    ssl_method == C_NULL && return FFALSE
    new = ssl_init(old.gd, old.role, ssl_method)
    if new === nothing
        PL_resource_error(ld, "memory")
        return FFALSE
    end
    unify_conf(ld, term_new, new) || return FFALSE      # TBD: cleanup

    new.role = old.role
    new.close_parent = old.close_parent
    new.close_notify = old.close_notify
    new.min_protocol = old.min_protocol
    new.max_protocol = old.max_protocol
    new.peer_cert_required = old.peer_cert_required

    new.password = attr_set_string(old.password)
    new.host = attr_set_string(old.host)
    new.always_check_subject = old.always_check_subject # SYNC 11.0.4: 3d73eb0
    new.certificate_file = attr_set_string(old.certificate_file)
    new.key_file = attr_set_string(old.key_file)
    new.cipher_list = attr_set_string(old.cipher_list)
    new.ecdh_curve = attr_set_string(old.ecdh_curve)
    new.groups = attr_set_string(old.groups)            # SYNC 11.0.4: ce1078c

    new.cacerts = dup_cacert_stack(old.cacerts)

    if old.crl_list != C_NULL
        new.crl_list = ccall(
            (:OPENSSL_sk_deep_copy, libcrypto), Ptr{Cvoid},
            (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
            old.crl_list, cglobal((:X509_CRL_dup, libcrypto)),
            cglobal((:X509_CRL_free, libcrypto))
        )
    end
    new.crl_required = old.crl_required

    ssl_copy_callback(new.gd, old.cb_cert_verify, new.cb_cert_verify)
    ssl_copy_callback(new.gd, old.cb_pem_passwd, new.cb_pem_passwd)
    ssl_copy_callback(new.gd, old.cb_sni, new.cb_sni)
    ssl_copy_callback(new.gd, old.cb_alpn_proto, new.cb_alpn_proto)

    for pair in old.cert_key_pairs
        push!(
            new.cert_key_pairs,
            PL_CERT_KEY_PAIR(
                C_NULL, attr_set_string(pair.key), attr_set_string(pair.certificate)
            )
        )
    end

    new.alpn_protos = attr_set_string(old.alpn_protos)

    return ssl_config(ld, new) ? FTRUE : FFALSE
end

# PORT: ssl4pl.c pl_ssl_add_certificate_key
# DIVERGES: (1), (3).
"`ssl_add_certificate_key(+Config, +Certificate, +Key)`: add a PEM certificate and its key to a context."
function pl_ssl_add_certificate_key(
    ld::PL_local_data{T}, config::term_t, cert_arg::term_t, key_arg::term_t
)::foreign_t where {T}
    conf = get_conf(ld, config)
    conf === nothing && return FFALSE

    length(conf.cert_key_pairs) < SSL_MAX_CERT_KEY_PAIRS || return FFALSE
    cert = PL_get_chars(ld, cert_arg, UInt32(CVT_ATOM | CVT_STRING | CVT_EXCEPTION))
    cert === nothing && return FFALSE
    key = PL_get_chars(ld, key_arg, UInt32(CVT_ATOM | CVT_STRING | CVT_EXCEPTION))
    key === nothing && return FFALSE

    cert_bytes = Vector{UInt8}(cert)
    key_bytes = Vector{UInt8}(key)
    ok, certX509 = ssl_use_certificate(ld, conf, cert_bytes)
    (ok && ssl_use_key(ld, conf, key_bytes)) || return FFALSE

    push!(conf.cert_key_pairs, PL_CERT_KEY_PAIR(certX509, key_bytes, cert_bytes))
    return FTRUE
end

# PORT: ssl4pl.c pl_ssl_debug
# DIVERGES: (1).
"`ssl_debug(+Level)`: the level of the debug messages."
function pl_ssl_debug(ld::PL_local_data{T}, level::term_t)::foreign_t where {T}
    l = PL_get_integer_ex(ld, level)
    l === nothing && return FFALSE

    ssl_set_debug(l)
    return FTRUE
end

#                  ******************************
#                  *        CERTIFICATES        *
#                  ******************************

# PORT: ssl4pl.c add_key_string
# DIVERGES: (1). The functor is its name; its arity is 1.
"Add `name(String)` to the open list `list`."
function add_key_string(
    ld::PL_local_data{T}, list::term_t, name::String, len::Int, s::AbstractVector{UInt8}
)::Bool where {T}
    tmp = PL_new_term_refs(ld, 2)
    rc =
        tmp != 0 &&
        PL_unify_list_ex(ld, list, tmp + 0, list) &&
        PL_put_string_nchars(ld, tmp + 1, len, s) &&
        PL_unify_term(
            _query_gd(ld), ld, tmp + 0, PL_FUNCTOR_CHARS, codeunits(name), 1, PL_TERM,
            tmp + 1
        )
    tmp != 0 && PL_reset_term_refs(ld, tmp)
    return rc
end

# PORT: ssl4pl.c pl_system_root_certificates
# DIVERGES: (1).
"`system_root_certificates(-List)`: the certificates the system trusts."
function pl_system_root_certificates(
    ld::PL_local_data{T}, list::term_t
)::foreign_t where {T}
    head = PL_new_term_ref(ld)
    tail = PL_copy_term_ref(ld, list)
    index = 0

    certs = system_root_certificates(_query_gd(ld), ld)
    certs == C_NULL && return FFALSE                    # exception pending

    while index < sk_num(certs)
        ok =
            PL_unify_list(ld, tail, head, tail) &&
            unify_certificate_blob_copy(ld, head, sk_value(certs, index))
        index += 1
        ok || return FFALSE
    end

    return PL_unify_nil(ld, tail) ? FTRUE : FFALSE
end

# PORT: ssl4pl.c pl_verify_certificate
# DIVERGES: (1), (2).
"`verify_certificate(+Certificate, +Chain, +Roots)`: whether the chain leads from the certificate to a root."
function pl_verify_certificate(
    ld::PL_local_data{T}, Cert::term_t, Chain::term_t, Roots::term_t
)::foreign_t where {T}
    gd = _query_gd(ld)
    ctx = Ptr{Cvoid}(C_NULL)
    store = Ptr{Cvoid}(C_NULL)
    chain = Ptr{Cvoid}(C_NULL)
    roots = Ptr{Cvoid}(C_NULL)
    rc = Cint(1)
    index = 0

    cert = get_certificate_blob(ld, Cert)
    cert === nothing && return FFALSE

    if PL_is_functor(ld, Roots, mk_sym(T, :system), 1)
        _PL_get_arg(ld, 1, Roots, Roots)
        a = PL_get_atom_ex(ld, Roots)
        a === nothing && return FFALSE
        if sym_key(a) == sym_key(mk_sym(T, :root_certificates))
            roots = system_root_certificates(gd, ld)
        else
            PL_domain_error(ld, "certificate_list", Roots)
            return FFALSE
        end
    else
        blobs = get_certificate_blobs(ld, Roots)
        blobs === nothing && return FFALSE
        roots = blobs
    end

    blobs = get_certificate_blobs(ld, Chain)
    if blobs === nothing
        rc = Cint(0)
    else
        chain = blobs
    end

    ctx = ccall((:X509_STORE_CTX_new, libcrypto), Ptr{Cvoid}, ())
    rc &= Cint(ctx != C_NULL)
    store = ccall((:X509_STORE_new, libcrypto), Ptr{Cvoid}, ())
    rc &= Cint(store != C_NULL)

    # Add roots to store
    if rc != 0
        while index < sk_num(roots)
            ccall(
                (:X509_STORE_add_cert, libcrypto), Cint, (Ptr{Cvoid}, Ptr{Cvoid}), store,
                sk_value(roots, index)
            )
            index += 1
        end
        ssl_deb(1, "Added $index certificates to the store\n")

        rc = Cint(
            ccall(
                (:X509_STORE_CTX_init, libcrypto), Cint,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}), ctx, store, cert, chain
            ) == 1 &&
                ccall((:X509_verify_cert, libcrypto), Cint, (Ptr{Cvoid},), ctx) == 1
        )
        if rc == 0
            err = ccall((:X509_STORE_CTX_get_error, libcrypto), Cint, (Ptr{Cvoid},), ctx)
            text = unsafe_string(
                ccall(
                    (:X509_verify_cert_error_string, libcrypto), Ptr{UInt8}, (Clong,), err
                )
            )
            ssl_deb(1, "Failed to verify certificate: $text\n")
        end
    end
    store != C_NULL &&
        ccall((:X509_STORE_free, libcrypto), Cvoid, (Ptr{Cvoid},), store)
    ctx != C_NULL && ccall((:X509_STORE_CTX_free, libcrypto), Cvoid, (Ptr{Cvoid},), ctx)
    chain != C_NULL && sk_free(chain)

    roots != C_NULL && roots != gd.ssl_system_root_store && sk_free(roots)
    return rc != 0 ? FTRUE : FFALSE
end

#                  ******************************
#                  *     THE PEER, SESSION      *
#                  ******************************

const SSL3_RANDOM_SIZE = 32                             # ORIGINAL: ssl3.h
const SSL_MAX_MASTER_KEY_LENGTH = 48                    # ORIGINAL: ssl.h

# PORT: ssl4pl.c get_ssl_stream
# DIVERGES: (1), (6). A stream of `ssl_funcs` is one whose filter is a `PL_SSL_INSTANCE`; the instance is returned
# in place of its stream, as each caller takes `ssl_stream->handle`.
"The locked stream and the SSL connection at or below `stream_t`; else `domain_error(ssl_stream, _)`."
function get_ssl_stream(
    ld::PL_local_data{T}, stream_t::term_t
)::Union{Nothing, Tuple{IOSTREAM, PL_SSL_INSTANCE{T}}} where {T}
    stream = PL_get_stream(ld, stream_t, SIO_INPUT)
    stream === nothing && return nothing

    ssl_stream = stream
    while ssl_stream !== nothing
        filter = ssl_stream.filter
        if ssl_stream.functions == Sfilterfunctions && filter !== nothing
            instance = filter[]
            instance isa PL_SSL_INSTANCE{T} && return (stream, instance)
        end
        ssl_stream = ssl_stream.downstream
    end

    PL_release_stream(ld, stream)
    PL_domain_error(ld, "ssl_stream", stream_t)

    return nothing
end

# PORT: ssl4pl.c pl_ssl_peer_certificate
# DIVERGES: (1).
"`ssl_peer_certificate(+Stream, -Certificate)`: the certificate of the peer."
function pl_ssl_peer_certificate(
    ld::PL_local_data{T}, stream_t::term_t, Cert::term_t
)::foreign_t where {T}
    rc = false

    found = get_ssl_stream(ld, stream_t)
    found === nothing && return FFALSE
    stream, instance = found

    cert = ssl_peer_certificate(instance)
    if cert != C_NULL
        rc = unify_certificate_blob_copy(ld, Cert, cert)
        ccall((:X509_free, libcrypto), Cvoid, (Ptr{Cvoid},), cert)
    end
    PL_release_stream(ld, stream)

    return rc ? FTRUE : FFALSE
end

# PORT: ssl4pl.c pl_ssl_peer_certificate_chain
# DIVERGES: (1).
"`ssl_peer_certificate_chain(+Stream, -Certificates)`: the chain the peer sent."
function pl_ssl_peer_certificate_chain(
    ld::PL_local_data{T}, stream_t::term_t, chain::term_t
)::foreign_t where {T}
    found = get_ssl_stream(ld, stream_t)
    found === nothing && return FFALSE
    stream, instance = found

    rc = unify_certificate_copies_inorder(
        ld, chain,
        ccall((:SSL_get_peer_cert_chain, libssl), Ptr{Cvoid}, (Ptr{Cvoid},), instance.ssl)
    )
    PL_release_stream(ld, stream)

    return rc ? FTRUE : FFALSE
end

# PORT: ssl4pl.c pl_ssl_session
# DIVERGES: (1), (2). The master key is a Julia vector, so there is nothing to free.
"`ssl_session(+Stream, -Session)`: the protocol version, cipher, keys and ALPN protocol of the connection."
function pl_ssl_session(
    ld::PL_local_data{T}, stream_t::term_t, session_t::term_t
)::foreign_t where {T}
    list_t = PL_copy_term_ref(ld, session_t)
    node_t = PL_new_term_ref(ld)

    found = get_ssl_stream(ld, stream_t)
    found === nothing && return FFALSE
    stream, instance = found
    PL_release_stream(ld, stream)

    ssl = instance.ssl
    session = if ssl == C_NULL
        Ptr{Cvoid}(C_NULL)
    else
        ccall((:SSL_get1_session, libssl), Ptr{Cvoid}, (Ptr{Cvoid},), ssl)
    end
    if session == C_NULL
        PL_existence_error(ld, "ssl_session", stream_t)
        return FFALSE
    end

    rc = false
    while true                                          # `goto err` is `break`
        version = ccall(
            (:SSL_SESSION_get_protocol_version, libssl), Cint, (Ptr{Cvoid},), session
        )
        master_key = zeros(UInt8, SSL_MAX_MASTER_KEY_LENGTH)
        master_key_length = ccall(
            (:SSL_SESSION_get_master_key, libssl), Csize_t,
            (Ptr{Cvoid}, Ptr{UInt8}, Csize_t), session, master_key,
            SSL_MAX_MASTER_KEY_LENGTH
        )

        PL_unify_list_ex(ld, list_t, node_t, list_t) || break
        PL_unify_term(
            _query_gd(ld), ld, node_t,
            PL_FUNCTOR_CHARS, codeunits("version"), 1, PL_INT, Int(version)
        ) || break

        current = ccall((:SSL_get_current_cipher, libssl), Ptr{Cvoid}, (Ptr{Cvoid},), ssl)
        cipher = unsafe_string(
            ccall((:SSL_CIPHER_get_name, libssl), Ptr{UInt8}, (Ptr{Cvoid},), current)
        )
        add_key_string(ld, list_t, "cipher", ncodeunits(cipher), Vector{UInt8}(cipher)) ||
            break

        add_key_string(ld, list_t, "master_key", Int(master_key_length), master_key) ||
            break

        random = zeros(UInt8, SSL3_RANDOM_SIZE)
        ccall(
            (:SSL_get_client_random, libssl), Csize_t, (Ptr{Cvoid}, Ptr{UInt8}, Csize_t),
            ssl, random, SSL3_RANDOM_SIZE
        )
        add_key_string(ld, list_t, "client_random", SSL3_RANDOM_SIZE, random) || break

        ccall(
            (:SSL_get_server_random, libssl), Csize_t, (Ptr{Cvoid}, Ptr{UInt8}, Csize_t),
            ssl, random, SSL3_RANDOM_SIZE
        )
        add_key_string(ld, list_t, "server_random", SSL3_RANDOM_SIZE, random) || break

        data = Ref{Ptr{UInt8}}(C_NULL)
        len = Ref{Cuint}(0)
        ccall(
            (:SSL_get0_alpn_selected, libssl), Cvoid,
            (Ptr{Cvoid}, Ref{Ptr{UInt8}}, Ref{Cuint}), ssl, data, len
        )
        alpn = data[] == C_NULL ? UInt8[] : copy(unsafe_wrap(Array, data[], Int(len[])))
        add_key_string(ld, list_t, "alpn_protocol", length(alpn), alpn) || break

        rc = true
        break
    end

    ccall((:SSL_SESSION_free, libssl), Cvoid, (Ptr{Cvoid},), session)
    return rc && PL_unify_nil_ex(ld, list_t) ? FTRUE : FFALSE
end
