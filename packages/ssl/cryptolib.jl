# UPSTREAM: swipl-devel packages/ssl/cryptolib.c @ ce1078cfc035
# CLASS: code
# COPYRIGHT: Copyright (c)  2004-2023, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/ssl C port (Phase 1)
#
# S13SSL1: the helpers the two foreign libraries of packages/ssl share. crypto4pl.c includes cryptolib.c with none of
# NEED_BIO, NEED_SSL_ERR and NEED_SSL_STRDUP defined, so this file holds what that compilation holds. The BIO methods
# over Prolog streams (NEED_BIO: bio_read .. bio_write_text_method), ssl_err and ssl_strdup are used by ssl4pl.c only and
# are not in this file: what is ported of them is in ssl4pl.jl. ssl_strdup, a strdup() of its own, has
# nothing to do: a text is a byte vector that the collector owns.
#
# The differences from upstream, cited by number below:
# (1) the engine is an argument of everything that makes terms or raises errors.
# (2) the C statics FUNCTOR_error2 and FUNCTOR_ssl_error4 do not exist: the functors are made where they are used.

# No upstream twin: the libcrypto that packages/ssl links with (OpenSSL 3).
const libcrypto = os_ssl_library("libcrypto.so.3", "crypto")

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

# ORIGINAL: the C has none of this: its error queue is the pthread's, so the engine's. Two rules keep it so for a task.
# (1) A predicate or stream function that uses libcrypto runs in `ssl_own_errors`: the queue of the OS thread holds the
# engine's errors, and no others, while it runs. (2) Where libcrypto calls back and the callback may let another task run
# (a wire stream, a hook), the errors are taken out for that time (`ssl_lend_errors!`, `ssl_reclaim_errors!`), and
# put in the queue of the OS thread the task then runs on. Only the codes are kept: no message of the package has more.
"Put the errors of `q` in the queue of the OS thread, in place of what is there."
function ssl_errors_in!(q::ssl_error_queue)::Nothing
    ccall((:ERR_clear_error, libcrypto), Cvoid, ())
    for e in q.errors
        ssl_put_error(e)
    end
    empty!(q.errors)
    q.live = true
    return nothing
end

"Take all errors out of the queue of the OS thread, into `q`."
function ssl_errors_out!(q::ssl_error_queue)::Nothing
    while true
        e = ERR_get_error()
        e == 0 && break
        push!(q.errors, e)
    end
    q.live = false
    return nothing
end

# ORIGINAL: `ERR_raise` for a packed code (<openssl/err.h>: `ERR_SYSTEM_FLAG`, `ERR_LIB_SYS`, `ERR_PACK`).
"Add the error with the packed code `e` to the queue of the OS thread."
function ssl_put_error(e::Culong)::Nothing
    if (e & 0x80000000) != 0
        lib, reason = Cint(2), Cint(e & 0x7fffffff)
    else
        lib, reason = Cint((e >> 23) & 0xff), Cint(e & 0x7fffff)
    end
    ccall((:ERR_new, libcrypto), Cvoid, ())
    @ccall libcrypto.ERR_set_error(
        lib::Cint, reason::Cint, C_NULL::Ptr{UInt8}; 0::Cint
    )::Cvoid
    return nothing
end

"Run `f` with the errors of `q` in the queue of the OS thread; inside another such call it only runs `f`."
function ssl_own_errors(f::F, q::ssl_error_queue) where {F}
    q.live && return f()
    ssl_errors_in!(q)
    try
        return f()
    finally
        ssl_errors_out!(q)
    end
end

"The error queue of the calling task's engine, or `nothing` without an engine."
function ssl_error_queue_of()::Union{Nothing, ssl_error_queue}
    ld = GLOBAL_LD()
    return ld === nothing ? nothing : ld.ssl_errors::ssl_error_queue
end

"Before a callback lets other code run: take the errors out. True when they were in the queue."
function ssl_lend_errors!(q::Union{Nothing, ssl_error_queue})::Bool
    (q === nothing || !q.live) && return false
    ssl_errors_out!(q)
    return true
end

"The end of the time `ssl_lend_errors!` began, with its answer."
function ssl_reclaim_errors!(q::Union{Nothing, ssl_error_queue}, lent::Bool)::Nothing
    lent && q !== nothing && ssl_errors_in!(q)
    return nothing
end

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
