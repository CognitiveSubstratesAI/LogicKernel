# UPSTREAM: swipl-devel packages/clib/uuid.c @ ed3593ebb246
# CLASS: code
# COPYRIGHT: Copyright (c)  2012-2021, VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13CSTRI (packages/clib/uuid.c): `ossp_uuid/2` over the OSSP uuid library, registered by `install_uuid` when
# `use_foreign_library(foreign(uuid))` runs (src/pl-load.jl). library(uuid) (uuid.pl, copied as is) asks for it with
# `load_foreign_library/1` and takes its Prolog version 4 alternative where that fails, as on a system without OSSP uuid.
#
# DIVERGES (named once here, cited by the functions):
#   (1) the predicate uses the `PL_FA_VARARGS` convention (`t0, ac, ctx`) where upstream registers flags 0;
#   (2) the library is reached by the static-extension route, not by a shared object;
#   (3) libossp-uuid is not linked: `open_shared_object/2` and `install_uuid` ask for it, and a system without it gets the
#       `shared_object(open, Msg)` upstream's object gives there (`_static_extension_linked`, src/pl-load.jl);
#   (4) the constants of <ossp/uuid.h> are written here.

# ORIGINAL (S13CSTRI): <ossp/uuid.h>'s library name and constants (DIVERGES (4)).
const _OSSP_UUID = os_library("libossp-uuid.so.16", "ossp-uuid")
const UUID_RC_OK = Cint(0)
const UUID_MAKE_V1 = Cuint(1)
const UUID_MAKE_V3 = Cuint(2)
const UUID_MAKE_V4 = Cuint(4)
const UUID_MAKE_V5 = Cuint(8)
const UUID_MAKE_MC = Cuint(16)
const UUID_FMT_STR = Cint(1)
const UUID_FMT_SIV = Cint(2)
const UUID_LEN_STR = 36
const UUID_LEN_SIV = 39

# PORT: uuid.c uuid_options
"The options of `ossp_uuid/2` (uuid.c)."
const uuid_options = (
    PL_option_t(:version, OPT_TERM),
    PL_option_t(:format, OPT_TERM),
    PL_option_t(:dns, OPT_TERM),
    PL_option_t(:url, OPT_TERM),
    PL_option_t(:oid, OPT_TERM),
    PL_option_t(:x500, OPT_TERM)
)

# ORIGINAL (S13CSTRI): `uuid_create()` of <ossp/uuid.h>.
"A new OSSP uuid object."
function _uuid_create()::Ptr{Cvoid}
    u = Ref{Ptr{Cvoid}}(C_NULL)
    # uuid_create(&uuid);
    ccall((:uuid_create, _OSSP_UUID), Cint, (Ref{Ptr{Cvoid}},), u)
    return u[]
end

# ORIGINAL (S13CSTRI): the `PL_warning("UUID: <what>: %s\n", uuid_error(urc))` of uuid.c.
"Warn that the OSSP call `what` returned `urc`; false."
function _uuid_warning(ld::PL_local_data{T}, what::String, urc::Cint)::Bool where {T}
    # uuid_error(urc)
    msg = unsafe_string(ccall((:uuid_error, _OSSP_UUID), Cstring, (Cint,), urc))
    return PL_warning(ld.GD::PL_global_data{T}, ld, "UUID: $what: $msg\n")
end

# ORIGINAL (S13CSTRI): `uuid_export()` of <ossp/uuid.h>, into a buffer of `len + 1` bytes.
"The text of `uuid` in the format `fmt`: the return code and the bytes."
function _uuid_export(uuid::Ptr{Cvoid}, fmt::Cint, len::Int)::Tuple{Cint, Vector{UInt8}}
    buf = zeros(UInt8, len + 1)
    urc = GC.@preserve buf begin
        ptr = Ref{Ptr{Cvoid}}(Ptr{Cvoid}(pointer(buf)))
        datalen = Ref{Csize_t}(length(buf))
        # uuid_export(uuid, fmt, &ptr, &datalen)
        ccall(
            (:uuid_export, _OSSP_UUID), Cint,
            (Ptr{Cvoid}, Cint, Ref{Ptr{Cvoid}}, Ref{Csize_t}), uuid, fmt, ptr, datalen
        )
    end
    return urc, buf[1:(findfirst(==(0x00), buf)::Int - 1)]
end

# PORT: uuid.c pl_uuid as pl_uuid2_va
# (PL_register_foreign("ossp_uuid", 2, pl_uuid, 0))
# DIVERGES: (1) varargs.
"`ossp_uuid(-UUID, +Options)`: a new UUID as `Options` ask (uuid.c)."
function pl_uuid2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    UUID = PL__t0
    options = PL__t0 + 1
    mode = UUID_MAKE_V1
    format = mk_sym(T, :atom)
    ns = ""
    str = UInt8[]
    nsarg = 0

    vals = PL_scan_options(ld, options, 0, "uuid_option", uuid_options)
    vals === nothing && return FFALSE
    version, fmt, dns, url, oid, x500 = ntuple(k -> vals[k] isa Int ? vals[k]::Int : 0, 6)

    if version != 0
        v = PL_get_integer_ex(ld, version)
        v === nothing && return FFALSE
        if v == 1
            mode = UUID_MAKE_V1
        elseif v == 2
            mode = UUID_MAKE_MC
        elseif v == 3
            mode = UUID_MAKE_V3
        elseif v == 4
            mode = UUID_MAKE_V4
        elseif v == 5
            mode = UUID_MAKE_V5
        else
            return PL_domain_error(ld, "uuid_version", version) ? FTRUE : FFALSE
        end
    end
    if fmt != 0
        a = PL_get_atom_ex(ld, fmt)
        a === nothing && return FFALSE
        format = a
        if !_sym_is(format, :atom) && !_sym_is(format, :integer)
            return PL_domain_error(ld, "uuid_format", fmt) ? FTRUE : FFALSE
        end
    end
    if dns != 0
        ns = "ns:DNS"
        nsarg = dns
    elseif url != 0
        ns = "ns:URL"
        nsarg = url
    elseif oid != 0
        ns = "ns:OID"
        nsarg = oid
    elseif x500 != 0
        ns = "ns:X500"
        nsarg = x500
    end
    if nsarg != 0
        s = PL_get_chars(                                   # SYNC: 11.1.3 fc16309 (any text, hashed as UTF-8)
            ld, nsarg, UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | REP_UTF8 | CVT_EXCEPTION)
        )
        s === nothing && return FFALSE
        str = push!(collect(UInt8, s), 0x00)
        if mode == UUID_MAKE_V1
            mode = UUID_MAKE_V3
        end
    end

    uuid = C_NULL
    if mode == UUID_MAKE_V1 || mode == UUID_MAKE_MC || mode == UUID_MAKE_V4
        uuid = _uuid_create()
        # uuid_make(uuid, mode)
        urc = @ccall _OSSP_UUID.uuid_make(uuid::Ptr{Cvoid}; mode::Cuint)::Cint
        urc != UUID_RC_OK && return _uuid_warning(ld, "make", urc) ? FTRUE : FFALSE
    else
        if isempty(ns)
            return PL_existence_error(ld, "uuid_context", options) ? FTRUE : FFALSE
        end

        uuid = _uuid_create()
        uuid_ns = _uuid_create()
        # uuid_load(uuid_ns, ns);
        ccall((:uuid_load, _OSSP_UUID), Cint, (Ptr{Cvoid}, Cstring), uuid_ns, ns)
        # uuid_make(uuid, mode, uuid_ns, str)
        urc = GC.@preserve str begin
            @ccall _OSSP_UUID.uuid_make(
                uuid::Ptr{Cvoid}; mode::Cuint, uuid_ns::Ptr{Cvoid}, pointer(str)::Ptr{UInt8}
            )::Cint
        end
        urc != UUID_RC_OK && return _uuid_warning(ld, "make", urc) ? FTRUE : FFALSE
        # uuid_destroy(uuid_ns);
        ccall((:uuid_destroy, _OSSP_UUID), Cint, (Ptr{Cvoid},), uuid_ns)
    end

    rc = false
    if _sym_is(format, :atom)
        urc, buf = _uuid_export(uuid, UUID_FMT_STR, UUID_LEN_STR)
        urc != UUID_RC_OK && return _uuid_warning(ld, "export", urc) ? FTRUE : FFALSE
        rc = PL_unify_chars(ld, UUID, Int(PL_ATOM | REP_ISO_LATIN_1), -1, buf)
    else
        tmp = PL_new_term_ref(ld)
        urc, buf = _uuid_export(uuid, UUID_FMT_SIV, UUID_LEN_SIV)
        urc != UUID_RC_OK && return _uuid_warning(ld, "export", urc) ? FTRUE : FFALSE
        rc = PL_chars_to_term(ld, buf, tmp) && PL_unify(ld, UUID, tmp)
    end

    # uuid_destroy(uuid);
    ccall((:uuid_destroy, _OSSP_UUID), Cint, (Ptr{Cvoid},), uuid)

    return rc ? FTRUE : FFALSE
end

# PORT: uuid.c install_uuid as clib_uuid_extension
"uuid.c's registration table (`install_uuid`'s `PL_register_foreign` call)."
const clib_uuid_extension = (
    PL_extension("ossp_uuid", 2, pl_uuid2_va, PL_FA_VARARGS),
)

# PORT: uuid.c install_uuid
# DIVERGES: (2) as `install_unix` (packages/clib/unix.jl); the two atoms upstream keeps are made at each call.
"Register the predicate of library(uuid) in the module `m` (uuid.c `install_uuid`)."
function install_uuid(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    if !_static_extension_linked("uuid")                # DIVERGES: (3)
        PL_shared_object_op_error(ld, :open, PL_dlerror())
        return nothing
    end
    for (k, e) in enumerate(clib_uuid_extension)
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, _EXT_UUID_FIRST + k, e.flags)
    end
    return nothing
end
