# UPSTREAM: swipl-devel packages/http/http_stream.c @ 0070431d9b4c
# CLASS: code
# COPYRIGHT: Copyright (c)  2007-2015, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
#
# S13H1: the foreign library `http_stream`: the types the parts share, `http_stream_debug/1` and
# `install_http_stream`, which registers the parts when `use_foreign_library(foreign(http_stream))` runs. The parts
# upstream `#include`s: http_chunked.c (packages/http/http_chunked.jl) and stream_range.c (packages/http/stream_range.jl).
# cgi_stream.c is packages/http/cgi_stream.jl (with `cgi_state`, `cgi_context` and `cgi_functions`).
# multipart.c is packages/http/multipart.jl.
#
# DIVERGES (named once here, cited by the functions):
#   (1) a filter's context is the `AbstractSfilter` of the stream (src/os/pl-stream.jl) and its function table the
#       methods of that type; the context carries the database and the engine that opened the stream, from which
#       `_callback_ld` (src/pl-thread.jl) finds the engine of the calling thread, upstream's `LD`;
#   (2) varargs registration on the static-extension route (see packages/clib/files.jl (2), (5));
#   (3) `debuglevel` is a field of the database, where upstream has one `static int` of the process.

# PORT: http_stream.c chunked_trailer
"A trailer field of a chunked reply (http_stream.c)."
mutable struct chunked_trailer{T}
    next::Union{Nothing, chunked_trailer{T}}
    key::T
    value::T
end

# PORT: http_stream.c chunked_metadata
"The chunk extensions and the trailer fields of a chunked stream (http_stream.c)."
mutable struct chunked_metadata{T}
    chunk_ext::term_t                               # chunk extensions; 0: none
    trailer::Union{Nothing, chunked_trailer{T}}     # reply trailer fields
    trailer_tail::Union{Nothing, chunked_trailer{T}}
end

# PORT: http_stream.c chunked_context
# DIVERGES: (1).
"The context of a chunked stream (http_stream.c)."
mutable struct chunked_context{T} <: AbstractSfilter
    stream::IOSTREAM                                # original stream
    chunked_stream::Union{Nothing, IOSTREAM}        # stream I'm handle of
    close_parent::Bool                              # close parent on close
    eof_seen::Bool                                  # we saw end-of-file
    parent_encoding::IOENC                          # saved encoding of parent
    avail::Int                                      # data available
    metadata::Union{Nothing, chunked_metadata{T}}   # trailer and chunk extensions
    gd::PL_global_data{T}
    ld::PL_local_data{T}
end

# PORT: http_stream.c http_stream_debug as pl_http_stream_debug1_va
# (PL_register_foreign("http_stream_debug", 1, http_stream_debug, 0))
# DIVERGES: (2) varargs; (3).
"`http_stream_debug(+Level)`: set the debug level of the library (http_stream.c)."
function pl_http_stream_debug1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    level = PL_get_integer(ld, PL__t0)
    level === nothing && return FFALSE
    _query_gd(ld).http_debuglevel = level
    return FTRUE
end

# PORT: http_stream.c install_http_stream as http_stream_extension
# (PL_register_foreign("http_stream_debug", 1, http_stream_debug, 0))
"http_stream.c's own registration table."
const http_stream_extension = (
    PL_extension("http_stream_debug", 1, pl_http_stream_debug1_va, PL_FA_VARARGS),
)

# PORT: http_stream.c install_http_stream
# DIVERGES: (2) binds each predicate into `m` at `_EXT_HTTP_STREAM_FIRST + k` (src/pl-ext.jl).
"Register the predicates of the foreign library `http_stream` in the module `m` (http_stream.c `install_http_stream`)."
function install_http_stream(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(http_stream_extension)
        bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_HTTP_STREAM_FIRST + k, e.flags
        )
    end
    install_http_chunked(gd, ld, m)
    install_cgi_stream(gd, ld, m)
    install_stream_range(gd, ld, m)
    install_multipart(gd, ld, m)
    return nothing
end
