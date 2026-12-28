# UPSTREAM: swipl-devel packages/http/http_chunked.c @ 445e5152c5f7
# CLASS: code
# COPYRIGHT: Copyright (c)  2007-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13H1: the HTTP chunked transfer encoding as a filter stream: `http_chunked_open/3`, `http_is_chunked/1`,
# `http_chunked_flush/2` and `http_chunked_add_trailer/3`. All of http_chunked.c, in its order. The context type and the
# DIVERGES (1) to (3) it cites are those of packages/http/http_stream.jl.

# PORT: http_chunked.c MAXHDR
const MAXHDR = 1024                                     # max size of chunk header line
# PORT: http_chunked.c MAXTRAILERS
const MAXTRAILERS = 100                                 # max # trailer lines

# PORT: http_chunked.c alloc_chunked_metadata
"A new, empty metadata record (http_chunked.c)."
alloc_chunked_metadata(::Type{T}) where {T} =
    chunked_metadata{T}(term_t(0), nothing, nothing)

# PORT: http_chunked.c free_chunked_metadata
# DIVERGES: `ld` is the local data (C's implicit one); Julia's collector frees the records.
"Drop the trailer fields of `md` and the references on their atoms (http_chunked.c)."
function free_chunked_metadata(
    ld::PL_local_data{T}, md::Union{Nothing, chunked_metadata{T}}
)::Nothing where {T}
    md === nothing && return nothing
    tr = md.trailer
    md.trailer = nothing
    md.trailer_tail = nothing
    while tr !== nothing
        PL_unregister_atom(ld, tr.key)
        PL_unregister_atom(ld, tr.value)
        tr = tr.next
    end
    return nothing
end

# PORT: http_chunked.c alloc_chunked_context
# DIVERGES: (1); `PL_malloc` does not fail.
"A new context over the stream `s` (http_chunked.c)."
function alloc_chunked_context(
    gd::PL_global_data{T}, ld::PL_local_data{T}, s::IOSTREAM
)::chunked_context{T} where {T}
    return chunked_context{T}(s, nothing, false, false, ENC_UNKNOWN, 0, nothing, gd, ld)
end

# PORT: http_chunked.c free_chunked_context
# DIVERGES: (1) takes the engine.
"Unlink the filter from the original stream and drop the metadata (http_chunked.c)."
function free_chunked_context(
    ld::PL_local_data{T}, ctx::chunked_context{T}
)::Nothing where {T}
    ctx.stream.upstream === nothing || Sset_filter(ctx.stream, nothing)
    free_chunked_metadata(ld, ctx.metadata)
    ctx.metadata = nothing
    return nothing
end

#                    ******************************
#                    *         CHUNKED I/O        *
#                    ******************************

# PORT: http_chunked.c read_chunk_line
# DIVERGES: `buf` keeps its size; the length is the answer, without a closing NUL.
"""
Read a line that ends with CRLF into `buf`, without the CRLF: its length, or -1 with an error on the chunked stream
(http_chunked.c).
"""
function read_chunk_line(ctx::chunked_context, buf::Vector{UInt8})::Int
    len = 0
    cs = ctx.chunked_stream::IOSTREAM

    while true
        c = Sgetc(ctx.stream)

        if c == EOF
            Sferror(ctx.stream) == 0 &&
                Sseterr(cs, SIO_FERR, "Unexpected EOF in chunked header")
            return -1
        end
        if c == Int('\r')
            if Sgetc(ctx.stream) != Int('\n')
                Sseterr(cs, SIO_FERR, "Chunk header not terminated by \\r\\n")
                return -1
            end
            return len
        end
        if c == Int('\n') || c == 0 || len + 1 >= length(buf)
            Sseterr(
                cs, SIO_FERR,
                if len + 1 >= length(buf)
                    "Chunk header too long"
                else
                    "Illegal character in chunk header"
                end
            )
            return -1
        end
        len += 1
        buf[len] = c % UInt8
    end
end

# PORT: http_chunked.c parse_chunk_size
# DIVERGES: the text is the first `n` bytes of `s`; `nothing` is the C's false.
"Parse `1*HEXDIG [BWS \";\" ...]`; the number of digits is limited, so the value fits (http_chunked.c)."
function parse_chunk_size(s::Vector{UInt8}, n::Int)::Union{Nothing, Int}
    v = 0
    digits = 0
    i = 1

    while i <= n
        c = s[i]
        if UInt8('0') <= c <= UInt8('9')
            d = Int(c - UInt8('0'))
        elseif UInt8('a') <= c <= UInt8('f')
            d = Int(c - UInt8('a')) + 10
        elseif UInt8('A') <= c <= UInt8('F')
            d = Int(c - UInt8('A')) + 10
        else
            break
        end
        (digits += 1) > 15 && return nothing
        v = v * 16 + d
        i += 1
    end
    digits == 0 && return nothing
    while i <= n && (s[i] == UInt8(' ') || s[i] == UInt8('\t'))
        i += 1
    end
    i <= n && s[i] != UInt8(';') && return nothing

    return v
end

# PORT: http_chunked.c chunked_read as Sfilter_read
"Decode: read the data of the chunks of the original stream (http_chunked.c)."
function Sfilter_read(ctx::chunked_context, mem::Vector{UInt8}, from::Int, size::Int)::Int
    ctx.eof_seen && return 0
    cs = ctx.chunked_stream::IOSTREAM

    while true
        if ctx.avail > 0                                # data waiting
            max_rd = ctx.avail < size ? ctx.avail : size
            buf = Vector{UInt8}(undef, max_rd)
            rc = Sfread(buf, 1, max_rd, ctx.stream)
            if rc > 0
                copyto!(mem, from, buf, 1, rc)
                ctx.avail -= rc
                if ctx.avail == 0
                    if Sgetc(ctx.stream) != Int('\r') || Sgetc(ctx.stream) != Int('\n')
                        Sseterr(cs, SIO_FERR, "Chunk not followed by \\r\\n")
                        return -1
                    end
                end
                return rc
            elseif rc == 0
                Sseterr(cs, SIO_FERR, "Unexpected EOF in chunked data")
                return -1
            else
                return -1
            end
        else
            hdr = Vector{UInt8}(undef, MAXHDR)

            ll = read_chunk_line(ctx, hdr)
            ll < 0 && return -1
            len = parse_chunk_size(hdr, ll)
            if len === nothing
                Sseterr(cs, SIO_FERR, "Bad chunk length")
                return -1
            end
            if len == 0
                trailers = 0

                while (ll = read_chunk_line(ctx, hdr)) > 0
                    if (trailers += 1) > MAXTRAILERS
                        Sseterr(cs, SIO_FERR, "Too many trailers")
                        return -1
                    end
                end
                if ll == 0
                    ctx.eof_seen = true
                    return 0
                end
                return -1
            end
            ctx.avail = len                             # continue
        end
    end
end

# PORT: http_chunked.c chunked_write_chunk
# DIVERGES: (1) takes the engine; `buf` is `mem` from the index `from`.
"Encode: write `size` bytes to `s` as one chunk, with the extensions of `md` (http_chunked.c)."
function chunked_write_chunk(
    ld::PL_local_data{T}, s::IOSTREAM, md::Union{Nothing, chunked_metadata{T}},
    mem::Vector{UInt8}, from::Int, size::Int
)::Int where {T}
    rc = 0

    if md !== nothing && md.chunk_ext != 0
        Sfprintf(s, "%zx", size) < 0 && (rc = -1)

        tail = PL_copy_term_ref(ld, md.chunk_ext)
        head = PL_new_term_ref(ld)
        arg = PL_new_term_ref(ld)

        while rc == 0 && PL_get_list_ex(ld, tail, head, tail)
            flags = CVT_ATOMIC | CVT_EXCEPTION | REP_ISO_LATIN_1
            ok = false
            if PL_get_arg(ld, 1, head, arg)
                k = PL_get_chars(ld, arg, flags)
                if k !== nothing && PL_get_arg(ld, 2, head, arg)
                    v = PL_get_chars(ld, arg, flags)
                    ok = v !== nothing && Sfprintf(s, ";%s=%s", k, v) >= 0
                end
            end
            if !ok
                ex = PL_exception(ld, 0)
                ex != 0 && Sset_exception(ld, s, ex)
                rc = -1
            end
        end
        if !PL_get_nil_ex(ld, tail)
            Sset_exception(ld, s, PL_exception(ld, 0))
            rc = -1
        end

        rc == 0 && Sfprintf(s, "\r\n") < 0 && (rc = -1)
    else
        Sfprintf(s, "%zx\r\n", size) < 0 && (rc = -1)
    end

    if rc == 0 && Sfwrite(mem, from, 1, size, s) == size && Sfprintf(s, "\r\n") >= 0 &&
        Sflush(s) >= 0
        return size
    end

    return -1
end

# PORT: http_chunked.c chunked_write as Sfilter_write
"Write the bytes to the original stream as one chunk (http_chunked.c)."
function Sfilter_write(
    ctx::chunked_context{T}, mem::Vector{UInt8}, from::Int, size::Int
)::Int where {T}
    ld = _callback_ld(ctx.gd, ctx.ld)
    return chunked_write_chunk(ld, ctx.stream, ctx.metadata, mem, from, size)
end

# PORT: http_chunked.c chunked_control as Sfilter_control
"Allow a change of encoding; pass every other action to the original stream (http_chunked.c)."
function Sfilter_control(ctx::chunked_context, op::Int, arg)::Int
    (op == SIO_FLUSHOUTPUT || op == SIO_SETENCODING) && return 0    # allow switching encoding
    ctx.stream.magic == SIO_MAGIC || return -1
    rc = S_control(ctx.stream, op, arg)
    return rc == SCONTROL_NONE ? -1 : rc
end

# PORT: http_chunked.c chunked_write_trailer
# DIVERGES: (1) takes the engine; no `PL_STRINGS_MARK` (Julia's collector owns the texts).
"Write the last chunk and the trailer fields of `md` (http_chunked.c)."
function chunked_write_trailer(
    ld::PL_local_data{T}, s::IOSTREAM, md::Union{Nothing, chunked_metadata{T}}
)::Int where {T}
    rc = 0

    if md === nothing || md.trailer === nothing
        Sfprintf(s, "0\r\n\r\n") < 0 && (rc = -1)
    else
        if Sfprintf(s, "0\r\n") >= 0
            tr = md.trailer
            while tr !== nothing && rc == 0
                k = PL_atom_mbchars(ld, tr.key, REP_UTF8)
                v = k === nothing ? nothing : PL_atom_mbchars(ld, tr.value, REP_UTF8)
                if k === nothing || v === nothing ||
                    SfprintfX(s, "%Us: %Us\r\n", k[2], v[2]) < 0
                    rc = -1
                end
                tr = tr.next
            end

            Sfprintf(s, "\r\n") < 0 && (rc = -1)
        else
            rc = -1
        end
    end

    rc == 0 && (rc = Sflush(s))

    return rc
end

# PORT: http_chunked.c chunked_close as Sfilter_close
"Write the trailer of an output stream, restore the original stream and close it with `close_parent` (http_chunked.c)."
function Sfilter_close(ctx::chunked_context{T})::Int where {T}
    rc = 0
    ld = _callback_ld(ctx.gd, ctx.ld)

    ctx.gd.http_debuglevel >= 1 && Sdprintf(Serror(ld)::IOSTREAM, "chunked_close() ...\n")

    if ((ctx.chunked_stream::IOSTREAM).flags & SIO_OUTPUT) != 0
        rc = chunked_write_trailer(ld, ctx.stream, ctx.metadata)
    end

    ctx.stream.encoding = ctx.parent_encoding

    if ctx.close_parent
        parent = ctx.stream

        free_chunked_context(ld, ctx)
        rc2 = Sclose(parent)
        rc == 0 && (rc = rc2)
    else
        free_chunked_context(ld, ctx)
    end

    return rc
end

#                    ******************************
#                    *      PROLOG CONNECTION     *
#                    ******************************

# PORT: http_chunked.c COPY_FLAGS as CHUNKED_COPY_FLAGS
const CHUNKED_COPY_FLAGS =
    SIO_INPUT | SIO_OUTPUT | SIO_TEXT | SIO_REPXML | SIO_REPPL | SIO_RECORDPOS

# PORT: http_chunked.c http_chunked_options
const http_chunked_options = (
    PL_option_t(:max_chunk_size, OPT_TERM),
    PL_option_t(:close_parent, OPT_BOOL)
)

# PORT: http_chunked.c pl_http_chunked_open as pl_http_chunked_open3_va
# (PL_register_foreign("http_chunked_open", 3, pl_http_chunked_open, 0))
# DIVERGES: (2) varargs; `PL_malloc` and `Snew` do not fail.
"`http_chunked_open(+Stream, -ChunkedStream, +Options)` (http_chunked.c)."
function pl_http_chunked_open3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    org = PL__t0
    new = PL__t0 + 1
    options = PL__t0 + 2
    close_parent = false
    max_chunk_size = 0

    vals = PL_scan_options(ld, options, 0, "chunked_option", http_chunked_options)
    vals === nothing && return FFALSE
    vals[2] === nothing || (close_parent = vals[2]::Bool)
    if vals[1] !== nothing
        mcs = vals[1]::Int
        n = PL_get_integer_ex(ld, mcs)
        n === nothing && return FFALSE
        max_chunk_size = n
        if max_chunk_size <= 0
            PL_domain_error(ld, "positive_integer", mcs)
            return FFALSE
        end
    end

    s = PL_get_stream_handle(ld, org)
    s === nothing && return FFALSE                          # Error
    ctx = alloc_chunked_context(_query_gd(ld), ld, s)
    ctx.close_parent = close_parent

    s2 = Snew(ctx, (s.flags & CHUNKED_COPY_FLAGS) | SIO_FBUF, Sfilterfunctions)

    max_chunk_size > 0 &&                                   # the stream allocates and frees it
        Ssetbuffer(s2, nothing, max_chunk_size)

    s2.encoding = s.encoding
    ctx.parent_encoding = s.encoding
    s.encoding = ENC_OCTET
    ctx.chunked_stream = s2
    if PL_unify_stream(ld, new, s2)
        Sset_filter(s, s2)
        PL_release_stream(ld, s)
        return FTRUE
    end

    PL_release_stream(ld, s)                                # error:
    ctx.close_parent = false
    Sclose(s2, ld)
    return FFALSE
end

# PORT: http_chunked.c get_chunked_metadata
# DIVERGES: (1); returns the record, or `nothing` where upstream returns false.
"The metadata of the chunked or chunked CGI stream `t`, made on first use; `silent`: no error for another stream."
function get_chunked_metadata(
    ld::PL_local_data{T}, t::term_t, silent::Bool
)::Union{Nothing, chunked_metadata{T}} where {T}
    s = PL_get_stream(ld, t, UInt32(0))
    s === nothing && return nothing
    rc::Union{Nothing, chunked_metadata{T}} = nothing

    f = s.functions == Sfilterfunctions ? s.filter : nothing
    c = f === nothing ? nothing : f[]
    if c isa chunked_context{T}
        md = c.metadata
        if md === nothing
            md = alloc_chunked_metadata(T)
            c.metadata = md
        end
        rc = md
    elseif c isa cgi_context{T}                             # &cgi_functions
        if _sym_is(c.transfer_encoding, :chunked)       # ATOM_chunked
            md = c.metadata
            if md === nothing
                md = alloc_chunked_metadata(T)
                c.metadata = md
            end
            rc = md
        end
    elseif !silent
        PL_domain_error(ld, "http_chunked_stream", t)
    end

    PL_release_stream(ld, s)

    return rc
end

# PORT: http_chunked.c http_chunked_flush as pl_http_chunked_flush2_va
# (PL_register_foreign("http_chunked_flush", 2, http_chunked_flush, 0))
# DIVERGES: (2) varargs.
"`http_chunked_flush(+Stream, +Extensions)` (http_chunked.c)."
function pl_http_chunked_flush2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    md = get_chunked_metadata(ld, PL__t0, false)
    md === nothing && return FFALSE

    md.chunk_ext = PL__t0 + 1
    s = PL_get_stream(ld, PL__t0, UInt32(0))
    rc = false
    if s !== nothing
        Sflush(s)
        rc = PL_release_stream(ld, s)
    end
    md.chunk_ext = term_t(0)

    return rc ? FTRUE : FFALSE
end

# PORT: http_chunked.c http_chunked_add_trailer as pl_http_chunked_add_trailer3_va
# (PL_register_foreign("http_chunked_add_trailer", 3, http_chunked_add_trailer, 0))
# DIVERGES: (2) varargs.
"`http_chunked_add_trailer(+Stream, +Key, +Value)` (http_chunked.c)."
function pl_http_chunked_add_trailer3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    md = get_chunked_metadata(ld, PL__t0, false)
    md === nothing && return FFALSE
    key = PL_get_atom(ld, PL__t0 + 1)
    key === nothing && return FFALSE
    value = PL_get_atom(ld, PL__t0 + 2)
    value === nothing && return FFALSE

    tr = chunked_trailer{T}(nothing, key, value)
    PL_register_atom(ld, key)
    PL_register_atom(ld, value)
    tail = md.trailer_tail
    if tail !== nothing
        tail.next = tr
        md.trailer_tail = tr
    else
        md.trailer_tail = tr
        md.trailer = tr
    end

    return FTRUE
end

# PORT: http_chunked.c http_is_chunked as pl_http_is_chunked1_va
# (PL_register_foreign("http_is_chunked", 1, http_is_chunked, 0))
# DIVERGES: (2) varargs.
"`http_is_chunked(@Stream)` (http_chunked.c)."
function pl_http_is_chunked1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return get_chunked_metadata(ld, PL__t0, true) === nothing ? FFALSE : FTRUE
end

#                    ******************************
#                    *           INSTALL          *
#                    ******************************

# PORT: http_chunked.c install_http_chunked as http_chunked_extension
# (PL_register_foreign("http_chunked_open", 3, pl_http_chunked_open, 0))
"http_chunked.c's registration table."
const http_chunked_extension = (
    PL_extension("http_chunked_open", 3, pl_http_chunked_open3_va, PL_FA_VARARGS),
    PL_extension("http_is_chunked", 1, pl_http_is_chunked1_va, PL_FA_VARARGS),
    PL_extension("http_chunked_flush", 2, pl_http_chunked_flush2_va, PL_FA_VARARGS),
    PL_extension(
        "http_chunked_add_trailer", 3, pl_http_chunked_add_trailer3_va, PL_FA_VARARGS
    )
)

# PORT: http_chunked.c install_http_chunked
# DIVERGES: (2) binds each predicate into `m` at `_EXT_HTTP_CHUNKED_FIRST + k` (src/pl-ext.jl).
"Register the predicates of http_chunked.c in the module `m` (http_chunked.c `install_http_chunked`)."
function install_http_chunked(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(http_chunked_extension)
        bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_HTTP_CHUNKED_FIRST + k, e.flags
        )
    end
    return nothing
end
