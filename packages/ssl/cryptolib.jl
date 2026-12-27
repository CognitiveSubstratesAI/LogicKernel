# UPSTREAM: swipl-devel packages/ssl/cryptolib.c @ 56a624510a2d
# CLASS: code
# COPYRIGHT: Copyright (c)  2004-2023, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/ssl C port (Phase 1)
#
# S13SSL1: the helpers the two foreign libraries of packages/ssl share. crypto4pl.c includes cryptolib.c with none of
# NEED_BIO, NEED_SSL_ERR and NEED_SSL_STRDUP defined, so this file holds what that compilation holds. The BIO methods
# over Prolog streams (NEED_BIO: bio_read .. bio_write_text_method), ssl_err and ssl_strdup are used by ssl4pl.c only and
# are not in this file: what is ported of them is in ssl4pl.jl.
#
# The differences from upstream, cited by number below:
# (1) the engine is an argument of everything that makes terms or raises errors.
# (2) the C statics FUNCTOR_error2 and FUNCTOR_ssl_error4 do not exist: the functors are made where they are used.

# No upstream twin: the libcrypto that packages/ssl links with (OpenSSL 3).
const libcrypto = "libcrypto.so.3"

# ORIGINAL (S13SUSPP): upstream links foreign(crypto4pl) and foreign(ssl4pl) with OpenSSL: where it is missing, they do
# not load, and open_shared_object/3 raises the loader's message, which names the missing library. Here the two install
# functions ask first and raise the same error.
"Whether the OpenSSL library `soname` can be opened; if not, raise `error(shared_object(open, Msg), _)`."
function ssl_library(ld::PL_local_data{T}, soname::String)::Bool where {T}
    PL_dlopen(soname, RTLD_NOW) == C_NULL || return true
    msg = PL_dlerror()
    osf = isCurrentProcedure(
        sym_key(mk_sym(T, :open_shared_object)), 3, MODULE_system(_query_gd(ld))
    )
    PL_shared_object_op_error(ld, :open, msg, osf === nothing ? nothing : osf.definition)
    return false
end

# PORT: cryptolib.c unify_bytes_hex
# DIVERGES: `data` is a byte vector of which the first `len` bytes count; a `Vector` needs no `tmp`/`malloc` split.
"Unify `t` with the string of the upper case hexadecimal digits of the first `len` bytes of `data` (cryptolib.c)."
function unify_bytes_hex(
    ld::PL_local_data{T}, t::term_t, len::Int, data::AbstractVector{UInt8}
)::Bool where {T}
    tohex = b"0123456789ABCDEF"
    out = Vector{UInt8}(undef, len * 2)
    o = 0
    for i in 1:len
        out[o += 1] = tohex[(data[i] >> 4) + 1]
        out[o += 1] = tohex[(data[i] & 0x0f) + 1]
    end
    return PL_unify_chars(ld, t, Int(PL_STRING) | Int(REP_ISO_LATIN_1), len * 2, out)
end

# ORIGINAL: `ERR_get_error` of libcrypto: the earliest error of the thread's queue, 0 when there is none.
ERR_get_error()::Culong = ccall((:ERR_get_error, libcrypto), Culong, ())

# ORIGINAL: `ERR_error_string_n` of libcrypto into a buffer of 256 bytes: the bytes before the NUL.
function ERR_error_string_n(e::Culong)::Vector{UInt8}
    buffer = zeros(UInt8, 256)
    ccall(
        (:ERR_error_string_n, libcrypto),
        Cvoid,
        (Culong, Ptr{UInt8}, Csize_t),
        e,
        buffer,
        256
    )
    n = findfirst(==(0x00), buffer)
    return resize!(buffer, n === nothing ? length(buffer) : n - 1)
end

# ORIGINAL: the loop of `ssl_error_term` that cuts `error:[code]:[library]:[function]:[reason]` at its colons: at most
# five components, a missing one is `unknown`, the fifth ends at its next colon.
function ssl_error_components(buffer::Vector{UInt8})::Vector{Vector{UInt8}}
    component = [Vector{UInt8}(codeunits("unknown")) for _ in 1:5]
    start = 1
    for n in 1:5
        colon = findnext(==(UInt8(':')), buffer, start)
        component[n] = buffer[start:(colon === nothing ? length(buffer) : colon - 1)]
        colon === nothing && break
        start = colon + 1
    end
    return component
end

# PORT: cryptolib.c ssl_error_term
# DIVERGES: (1), (2).
"""
`ssl_error_term(e)` returns a term `error(ssl_error(Code, Library, Function, Reason), _)` for the OpenSSL error `e`. A
pending exception is returned instead (cryptolib.c).
"""
function ssl_error_term(ld::PL_local_data{T}, e::Culong)::Int where {T}
    ex = PL_exception(ld, 0)
    ex != 0 && return ex                                    # already pending exception
    buffer = ERR_error_string_n(e)
    ex = PL_new_term_ref(ld)
    if ex != 0
        component = ssl_error_components(buffer)
        if PL_unify_term(
            _query_gd(ld), ld, ex,
            PL_FUNCTOR_CHARS, codeunits("error"), 2,
            PL_FUNCTOR_CHARS, codeunits("ssl_error"), 4,
            PL_CHARS, component[2],
            PL_CHARS, component[3],
            PL_CHARS, component[4],
            PL_CHARS, component[5],
            PL_VARIABLE
        )
            return ex
        end
    end
    return PL_exception(ld, 0)
end

# PORT: cryptolib.c raise_ssl_error
"Raise the OpenSSL error `e` (cryptolib.c); false."
function raise_ssl_error(ld::PL_local_data{T}, e::Culong)::Bool where {T}
    ex = ssl_error_term(ld, e)
    ex != 0 && return PL_raise_exception(ld, ex)
    return false
end

# ORIGINAL: the C static `ssl_debug_level`. ssl4pl.c and crypto4pl.c each include cryptolib.c, so each of the two libraries
# has its own: `crypto_debug_level` is the one of crypto4pl.c.
const ssl_debug_level = Ref(0)
const crypto_debug_level = Ref(0)

# PORT: cryptolib.c ssl_set_debug
"Set the debug level; the old one (cryptolib.c)."
function ssl_set_debug(level::Int, debug_level::Base.RefValue{Int}=ssl_debug_level)::Int
    old = debug_level[]
    debug_level[] = level
    return old
end

# PORT: cryptolib.c ssl_deb
# DIVERGES: the message comes formatted (no varargs `Svfprintf`) and goes to Julia's `stderr` (`_std_io`: a stream of a known type).
"Print `msg` when the debug level is at least `level` (cryptolib.c; DEBUG is 1)."
function ssl_deb(
    level::Int, msg::String, debug_level::Base.RefValue{Int}=ssl_debug_level
)::Nothing
    debug_level[] >= level && print(_std_io(Base.stderr, 2), "Debug: ", msg)
    return nothing
end

# PORT: cryptolib.c ssl_missing
"`existence_error(ssl_feature, Feature)` (cryptolib.c); false."
function ssl_missing(ld::PL_local_data{T}, feature::String)::Bool where {T}
    t = PL_new_term_ref(ld)
    return PL_put_atom_chars(ld, t, codeunits(feature)) &&
           PL_existence_error(ld, "ssl_feature", t)
end
