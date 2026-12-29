# UPSTREAM: swipl-devel packages/ssl/ssl4pl.c @ 5c57311a9f8c
# CLASS: code
# COPYRIGHT: Copyright (c)  2004-2025, SWI-Prolog Foundation
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# The end of ssl4pl.c (4461-end): the registration table and the install and uninstall functions of the static
# extension `ssl4pl` (library(ssl)). `MKATOM` and the functors of the C are `mk_sym` at each use here.
# The C calls its predicates with one argument for each term (flags 0); a static extension of this kernel is called
# with the first term reference (`PL_FA_VARARGS`), so each predicate has a `_va` wrapper.

# No upstream twin: the call of `pl_ssl_context` with one term reference for each argument (see the file header).
function pl_ssl_context4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_ssl_context(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3)
    end
end

# ORIGINAL: the call of `pl_ssl_copy_context` with one term reference for each argument (see the file header).
function pl_ssl_copy_context2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_ssl_copy_context(ld, PL__t0, PL__t0 + 1)
    end
end

# ORIGINAL: the call of `pl_ssl_negotiate` with one term reference for each argument (see the file header).
function pl_ssl_negotiate5_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_ssl_negotiate(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3, PL__t0 + 4)
    end
end

# ORIGINAL: the call of `pl_ssl_add_certificate_key` with one term reference for each argument (see the file header).
function pl_ssl_add_certificate_key3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_ssl_add_certificate_key(ld, PL__t0, PL__t0 + 1, PL__t0 + 2)
    end
end

# ORIGINAL: the call of `pl_ssl_set_options` with one term reference for each argument (see the file header).
function pl_ssl_set_options2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_ssl_set_options(ld, PL__t0, PL__t0 + 1)
    end
end

# ORIGINAL: the call of `pl_ssl_property` with one term reference for each argument (see the file header).
function pl_ssl_property2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_ssl_property(ld, PL__t0, PL__t0 + 1)
    end
end

# ORIGINAL: the call of `pl_ssl_debug` with one term reference for each argument (see the file header).
function pl_ssl_debug1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_ssl_debug(ld, PL__t0)
    end
end

# ORIGINAL: the call of `pl_ssl_session` with one term reference for each argument (see the file header).
function pl_ssl_session2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_ssl_session(ld, PL__t0, PL__t0 + 1)
    end
end

# ORIGINAL: the call of `pl_ssl_peer_certificate` with one term reference for each argument (see the file header).
function pl_ssl_peer_certificate2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_ssl_peer_certificate(ld, PL__t0, PL__t0 + 1)
    end
end

# ORIGINAL: the call of `pl_ssl_peer_certificate_chain` with one term reference for each argument (see the file header).
function pl_ssl_peer_certificate_chain2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_ssl_peer_certificate_chain(ld, PL__t0, PL__t0 + 1)
    end
end

# ORIGINAL: the call of `pl_load_crl` with one term reference for each argument (see the file header).
function pl_load_crl2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_load_crl(ld, PL__t0, PL__t0 + 1)
    end
end

# ORIGINAL: the call of `pl_load_certificate` with one term reference for each argument (see the file header).
function pl_load_certificate2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_load_certificate(ld, PL__t0, PL__t0 + 1)
    end
end

# ORIGINAL: the call of `pl_write_certificate` with one term reference for each argument (see the file header).
function pl_write_certificate3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_write_certificate(ld, PL__t0, PL__t0 + 1, PL__t0 + 2)
    end
end

# ORIGINAL: the call of `pl_verify_certificate` with one term reference for each argument (see the file header).
function pl_verify_certificate3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_verify_certificate(ld, PL__t0, PL__t0 + 1, PL__t0 + 2)
    end
end

# ORIGINAL: the call of `pl_load_private_key` with one term reference for each argument (see the file header).
function pl_load_private_key3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_load_private_key(ld, PL__t0, PL__t0 + 1, PL__t0 + 2)
    end
end

# ORIGINAL: the call of `pl_load_public_key` with one term reference for each argument (see the file header).
function pl_load_public_key2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_load_public_key(ld, PL__t0, PL__t0 + 1)
    end
end

# ORIGINAL: the call of `pl_system_root_certificates` with one term reference for each argument (see the file header).
function pl_system_root_certificates1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_system_root_certificates(ld, PL__t0)
    end
end

# ORIGINAL: the call of `pl_certificate_field` with one term reference for each argument (see the file header).
function pl_certificate_field2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_certificate_field(ld, PL__t0, PL__t0 + 1, PL__ctx)
    end
end

# ORIGINAL: the call of `pl_verify_certificate_issuer` with one term reference for each argument (see the file header).
function pl_verify_certificate_issuer2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_verify_certificate_issuer(ld, PL__t0, PL__t0 + 1)
    end
end

# ORIGINAL: the call of `pl_same_certificate` with one term reference for each argument (see the file header).
function pl_same_certificate2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_same_certificate(ld, PL__t0, PL__t0 + 1)
    end
end

# PORT: ssl4pl.c install_ssl4pl as ssl4pl_extension
# (the `PL_register_foreign` calls, in the C's order)
"ssl4pl.c's registration table."
const ssl4pl_extension = (
    PL_extension(
        "_ssl_context", 4, pl_ssl_context4_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "ssl_copy_context", 2, pl_ssl_copy_context2_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "ssl_negotiate", 5, pl_ssl_negotiate5_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "_ssl_add_certificate_key", 3, pl_ssl_add_certificate_key3_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "_ssl_set_options", 2, pl_ssl_set_options2_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "ssl_property", 2, pl_ssl_property2_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "ssl_debug", 1, pl_ssl_debug1_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "ssl_session", 2, pl_ssl_session2_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "ssl_peer_certificate", 2, pl_ssl_peer_certificate2_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "ssl_peer_certificate_chain", 2, pl_ssl_peer_certificate_chain2_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "load_crl", 2, pl_load_crl2_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "load_certificate", 2, pl_load_certificate2_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "write_certificate", 3, pl_write_certificate3_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "verify_certificate", 3, pl_verify_certificate3_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "load_private_key", 3, pl_load_private_key3_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "load_public_key", 2, pl_load_public_key2_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "system_root_certificates", 1, pl_system_root_certificates1_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "certificate_field", 2, pl_certificate_field2_va,
        PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension(
        "verify_certificate_issuer", 2, pl_verify_certificate_issuer2_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "same_certificate", 2, pl_same_certificate2_va,
        PL_FA_VARARGS
    )
)

# PORT: ssl4pl.c install_ssl4pl
# DIVERGES: the two flags are of the database. The library is set up before the predicates are bound, so that no
# predicate can make a configuration before the index of `ssl_lib_init` is there.
"Register the blob types, set up the library and register the predicates of ssl4pl.c in the module `m`."
function install_ssl4pl(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    ssl_library(ld, libcrypto) && ssl_library(ld, libssl) || return nothing
    PL_register_blob_type(gd.atoms, certificate_type)
    PL_register_blob_type(gd.atoms, ssl_context_type)
    ssl_lib_init(gd)
    for (k, e) in enumerate(ssl4pl_extension)
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, _EXT_SSL4PL_FIRST + k, e.flags)
    end
    version = ccall((:OpenSSL_version, libcrypto), Cstring, (Cint,), OPENSSL_VERSION)
    setPrologFlag(gd, "ssl_library_version", FT_ATOM, unsafe_string(version))
    setPrologFlag(gd, "system_cacert_filename", FT_ATOM, SYSTEM_CACERT_FILENAME)
    return nothing
end

# ORIGINAL: openssl/crypto.h `OPENSSL_VERSION`.
const OPENSSL_VERSION = Cint(0)

# PORT: ssl4pl.c uninstall_ssl4pl
"One-time exit calls of the library."
function uninstall_ssl4pl()::Nothing
    ssl_lib_exit()
    return nothing
end
