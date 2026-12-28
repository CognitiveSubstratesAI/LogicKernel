# UPSTREAM: swipl-devel packages/http/multipart.c @ 445e5152c5f7
# CLASS: code
# COPYRIGHT: Copyright (c)  2014-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# Third-party: Based on node-formidable by Felix Geisendörfer, Igor Afonov - afonov@gmail.com - 2012, MIT License (multipart.c)
#
# S13H3B: the multipart/form-data stream of the foreign library `http_stream` (http_stream.c `#include`s it): a stream
# filter that returns the data of one part and stops at the boundary. `install_multipart` registers `multipart_open/3`
# and `multipart_open_next/1`.
#
# DIVERGES (named once here, cited by the functions):
#   (1) the context is the `AbstractSfilter` of the stream (src/os/pl-stream.jl) and `multipart_functions` its methods;
#       it carries the engine that opened the stream, from which `_callback_ld` (src/pl-thread.jl) finds
#       the engine of the calling thread, upstream's `LD`;
#   (2) varargs registration on the static-extension route (see packages/clib/files.jl (2), (5));
#   (3) `multipart_log` and the print of the bytes before each run of the parser are compiled out without
#       `DEBUG_MULTIPART`; the unused `BUFSIZE` has no constant. `DEBUG` is http_stream.c's, which `#include`s this file
#       after it, and tests its `debuglevel` (packages/http/http_stream.jl (3));
#   (4) `boundary` and `lookbehind` are two vectors where upstream has one block of memory; `char *unprocessed` is a
#       vector and an index into it; the out-parameters of the parser are returned.

# PORT: multipart.c LF as MULTIPART_LF
const MULTIPART_LF = UInt8(10)
# PORT: multipart.c CR as MULTIPART_CR
const MULTIPART_CR = UInt8(13)

# PORT: multipart.c mp_state
@enum mp_state::UInt8 begin
    s_start = 0
    s_start_boundary
    s_part_data_start
    s_part_data
    s_part_data_almost_boundary
    s_part_data_boundary
    s_part_data_almost_end
    s_part_data_end
    s_part_data_next
    s_part_data_final_hyphen
    s_end
end

# PORT: multipart.c multipart_context
# DIVERGES: (1), (4).
"The context of a multipart stream (multipart.c)."
mutable struct multipart_context{T} <: AbstractSfilter
    stream::IOSTREAM                                # original stream
    multipart_stream::Union{Nothing, IOSTREAM}      # stream I'm handle of
    close_parent::Bool                              # close parent on close
    parent_encoding::IOENC                          # saved encoding of parent
    boundary::Union{Nothing, Vector{UInt8}}         # our boundary, with the leading "--"
    boundary_length::Int                            # length of the boundary
    lookbehind::Vector{UInt8}                       # collected part of potential boundary
    unprocessed::Vector{UInt8}                      # could not emit this data now
    unprocessed_pos::Int                            # index of the first unprocessed byte
    unprocessed_len::Int                            # length of unprocessed data
    index::Int
    state::mp_state                                 # current state
    ld::PL_local_data{T}
end

# PORT: multipart.c alloc_multipart_context
# DIVERGES: (1); a failing allocation is an exception of the host.
"A new context over the stream `s` (multipart.c)."
function alloc_multipart_context(
    ld::PL_local_data{T}, s::IOSTREAM
)::multipart_context{T} where {T}
    return multipart_context{T}(
        s, nothing, false, s.encoding, nothing, 0, UInt8[], UInt8[], 1, 0, 0, s_start, ld
    )
end

# PORT: multipart.c free_multipart_context
# DIVERGES: (1) takes the engine; the buffers are the garbage collector's.
"Unlink the context from the original stream (multipart.c)."
function free_multipart_context(
    ld::PL_local_data{T}, ctx::multipart_context{T}
)::Nothing where {T}
    if ctx.stream.upstream !== nothing
        Sset_filter(ctx.stream, nothing)
    else
        PL_release_stream(ld, ctx.stream)
    end
    return nothing
end

# PORT: multipart.c multipart_read as Sfilter_read
# DIVERGES: (1), (3), (4).
"Read the data of the current part: the number of bytes, 0 at its end, -1 on a bad message (multipart.c)."
function Sfilter_read(
    ctx::multipart_context{T}, mem::Vector{UInt8}, from::Int, size::Int
)::Int where {T}
    gd = _query_gd(ctx.ld)
    ld = _callback_ld(gd, ctx.ld)
    instream = ctx.stream
    out = from
    left = size

    if ctx.unprocessed_len != 0
        len = ctx.unprocessed_len

        gd.http_debuglevel >= 1 &&
            Sdprintf(Serror(ld)::IOSTREAM, "Unprocessed: %ld\n", Int64(len))

        len > size && (len = size)
        copyto!(mem, from, ctx.unprocessed, ctx.unprocessed_pos, len)
        ctx.unprocessed_len -= len
        ctx.unprocessed_pos += len
        return len
    end

    (ctx.state == s_end || ctx.state == s_part_data_end) && return 0

    while true
        if instream.bufp >= instream.limitp
            if S__fillbuf(instream) == -1
                Sseterr(instream, SIO_FERR, "Incomplete multipart/form-data")
                return -1
            end
            instream.bufp -= 1
        end

        while true
            processed, out, left = multipart_parser_execute(
                ctx, instream.mem, instream.bufp, instream.limitp - instream.bufp, mem,
                out, left
            )
            gd.http_debuglevel >= 1 && Sdprintf(
                Serror(ld)::IOSTREAM, "processed %ld bytes, state=%d, left=%ld\n",
                Int64(processed), Int64(ctx.state), Int64(left)
            )

            if processed == 0 && ctx.unprocessed_len == 0
                Sseterr(instream, SIO_FERR, "Invalid multipart/form-data")
                return -1
            end

            instream.bufp += processed
            pos = instream.position
            if pos !== nothing                  # looses line count/position
                pos.byteno += processed
                pos.charno += processed         # assumes no multibyte encoding
            end
            (
                left > 0 && instream.bufp < instream.limitp && ctx.state != s_end &&
                ctx.state != s_part_data_end
            ) || break
        end

        if out > from || ctx.state == s_end || ctx.state == s_part_data_end
            gd.http_debuglevel >= 1 &&
                Sdprintf(Serror(ld)::IOSTREAM, "Reply %ld bytes\n", Int64(out - from))
            return out - from
        end
    end
end

# PORT: multipart.c multipart_control as Sfilter_control
# DIVERGES: (1).
"Accept a change of encoding; pass every other action to the original stream (multipart.c)."
function Sfilter_control(ctx::multipart_context, op::Int, arg)::Int
    op == SIO_SETENCODING && return 0           # allow switching encoding
    rc = S_control(ctx.stream, op, arg)
    return rc == SCONTROL_NONE ? -1 : rc
end

# PORT: multipart.c multipart_close as Sfilter_close
# DIVERGES: (1).
"Give the original stream its encoding back, unlink, and close it when `close_parent` (multipart.c)."
function Sfilter_close(ctx::multipart_context{T})::Int where {T}
    rc = 0
    gd = _query_gd(ctx.ld)
    ld = _callback_ld(gd, ctx.ld)

    gd.http_debuglevel >= 1 && Sdprintf(Serror(ld)::IOSTREAM, "multipart_close() ...\n")

    ctx.stream.encoding = ctx.parent_encoding
    if ctx.stream.encoding == ENC_OCTET
        ctx.stream.flags &= ~SIO_TEXT
    else
        ctx.stream.flags |= SIO_TEXT
    end

    if ctx.close_parent
        parent = ctx.stream
        free_multipart_context(ld, ctx)
        rc2 = Sclose(parent)
        rc == 0 && (rc = rc2)
    else
        free_multipart_context(ld, ctx)
    end

    return rc
end

# PORT: multipart.c COPY_FLAGS as MULTIPART_COPY_FLAGS
const MULTIPART_COPY_FLAGS =
    SIO_INPUT | SIO_OUTPUT | SIO_TEXT | SIO_REPXML | SIO_REPPL | SIO_RECORDPOS

# PORT: multipart.c multipart_options
"The options of `multipart_open/3` (multipart.c)."
const multipart_options = (
    PL_option_t(:boundary, OPT_TERM),
    PL_option_t(:close_parent, OPT_BOOL)
)

# PORT: multipart.c multipart_open as pl_multipart_open3_va
# (PL_register_foreign("multipart_open", 3, multipart_open, 0))
# DIVERGES: (1), (2), (4); a failing allocation is an exception of the host.
"`multipart_open(+Stream, -MultipartStream, +Options)` (multipart.c)."
function pl_multipart_open3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    org = PL__t0
    new = PL__t0 + 1
    options = PL__t0 + 2

    values = PL_scan_options(ld, options, 0, "multipart_option", multipart_options)
    values === nothing && return FFALSE
    bt = values[1]
    close_parent = values[2] === true
    if bt === nothing
        t = PL_new_term_ref(ld)
        t != 0 && PL_put_atom(ld, t, mk_sym(T, :boundary)) &&
            PL_existence_error(ld, "option", t)
        return FFALSE
    end
    r = PL_get_nchars(ld, bt::Int, CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION)
    r === nothing && return FFALSE
    boundary_len = r[1]
    boundary = r[2][1:boundary_len]
    if boundary_len == 0 || boundary_len > 200
        PL_domain_error(ld, "multipart_boundary", bt::Int)
        return FFALSE
    end

    s = PL_get_stream_handle(ld, org)
    s === nothing && return FFALSE              # Error
    ctx = alloc_multipart_context(ld, s)
    ctx.close_parent = close_parent

    b = vcat(UInt8['-', '-'], boundary)
    ctx.boundary = b
    ctx.boundary_length = length(b)
    ctx.lookbehind = zeros(UInt8, length(b) + 4)        # what upstream's block has left

    s2 = Snew(ctx, (s.flags & MULTIPART_COPY_FLAGS) | SIO_FBUF, Sfilterfunctions)

    s2.encoding = s.encoding
    ctx.parent_encoding = s.encoding
    s.encoding = ENC_OCTET
    s.flags &= ~SIO_TEXT
    ctx.multipart_stream = s2
    if PL_unify_stream(ld, new, s2)
        Sset_filter(s, s2)
        PL_release_stream(ld, s)
        return FTRUE
    end

    ctx.close_parent = false                    # restores and releases s
    Sclose(s2, ld)
    PL_exception(ld, 0) != 0 && return FFALSE
    PL_uninstantiation_error(ld, new)
    return FFALSE
end

# PORT: multipart.c multipart_open_next as pl_multipart_open_next1_va
# (PL_register_foreign("multipart_open_next", 1, multipart_open_next, 0))
# DIVERGES: (1), (2).
"`multipart_open_next(+MultipartStream)`: continue with the next part; fails after the last (multipart.c)."
function pl_multipart_open_next1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    stream = PL__t0
    s = PL_get_stream_handle(ld, stream)
    s === nothing && return FFALSE
    ref = s.filter
    ctx = s.functions == Sfilterfunctions && ref !== nothing ? ref[] : nothing
    if !(ctx isa multipart_context{T})
        PL_release_stream(ld, s)
        PL_type_error(ld, "multipart_stream", stream)
        return FFALSE
    end

    if ctx.state == s_part_data_end
        ctx.state = s_part_data_next
        part = ctx.multipart_stream::IOSTREAM
        Sclearerr(part)
        part.encoding = ENC_OCTET
        part.flags &= ~SIO_TEXT
        return FTRUE
    elseif ctx.state == s_end
        return FFALSE
    end
    PL_permission_error(ld, "open_next", "multi_part_stream", stream)
    return FFALSE
end

# PORT: multipart.c install_multipart as multipart_extension
# DIVERGES: (2).
"multipart.c's registration table."
const multipart_extension = (
    PL_extension("multipart_open", 3, pl_multipart_open3_va, PL_FA_VARARGS),
    PL_extension("multipart_open_next", 1, pl_multipart_open_next1_va, PL_FA_VARARGS)
)

# PORT: multipart.c install_multipart
# DIVERGES: (2) binds each predicate into `m` at `_EXT_MULTIPART_FIRST + k` (src/pl-ext.jl).
"Register the predicates of multipart.c in the module `m`."
function install_multipart(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(multipart_extension)
        bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_MULTIPART_FIRST + k, e.flags
        )
    end
    return nothing
end

# PORT: multipart.c multipart_parser_execute
# DIVERGES: (3), (4); returns (bytes processed, next output index, room left). `case` falls through by rewriting the local
# `state`.
"Run the state machine over `len` bytes of `buf` from `from`, copying part data to `out` (multipart.c)."
function multipart_parser_execute(
    p::multipart_context, buf::Vector{UInt8}, from::Int, len::Int, out::Vector{UInt8},
    outp::Int, out_len::Int
)::Tuple{Int, Int, Int}
    i = 0
    mark = 0

    # EMIT_DATA_CB(part_data, data, len), `data` being `src` from index `at`
    emit = function (src::Vector{UInt8}, at::Int, n::Int, outp::Int, out_len::Int)
        if n > out_len
            p.unprocessed = src
            p.unprocessed_pos = at + out_len
            p.unprocessed_len = n - out_len
            n = out_len
        end
        copyto!(out, outp, src, at, n)
        return (outp + n, out_len - n)
    end

    while i < len && p.unprocessed_len == 0
        c = buf[from + i]
        is_last = i == len - 1
        state = p.state

        if state == s_start
            p.index = 0
            p.state = s_start_boundary
            state = s_start_boundary
        end
        if state == s_part_data_start
            mark = i
            p.state = s_part_data
            state = s_part_data
        end

        if state == s_start_boundary
            if p.index == p.boundary_length
                c != MULTIPART_CR && return (i, outp, out_len)
                p.index += 1
            elseif p.index == p.boundary_length + 1
                c != MULTIPART_LF && return (i, outp, out_len)
                p.index = 0
                p.state = s_part_data_start
            else
                if c != (p.boundary::Vector{UInt8})[p.index + 1]
                    # Skip anything before the first boundary: RFC-1341's preamble
                    p.index = -1
                end
                p.index += 1
            end
        elseif state == s_part_data
            if c == MULTIPART_CR
                outp, out_len = emit(buf, from + mark, i - mark, outp, out_len)
                mark = i
                p.state = s_part_data_almost_boundary
                p.lookbehind[1] = MULTIPART_CR
            elseif is_last
                outp, out_len = emit(buf, from + mark, i - mark + 1, outp, out_len)
            end
        elseif state == s_part_data_almost_boundary
            if c == MULTIPART_LF
                p.state = s_part_data_boundary
                p.lookbehind[2] = MULTIPART_LF
                p.index = 0
            else
                outp, out_len = emit(p.lookbehind, 1, 1, outp, out_len)
                p.state = s_part_data
                mark = i
                i -= 1
            end
        elseif state == s_part_data_boundary
            if (p.boundary::Vector{UInt8})[p.index + 1] != c
                outp, out_len = emit(p.lookbehind, 1, 2 + p.index, outp, out_len)
                p.state = s_part_data
                mark = i
                i -= 1
            else
                p.lookbehind[3 + p.index] = c
                p.index += 1
                p.index == p.boundary_length && (p.state = s_part_data_almost_end)
            end
        elseif state == s_part_data_almost_end
            if c == UInt8('-')
                p.state = s_part_data_final_hyphen
            else
                if c == MULTIPART_CR
                    p.state = s_part_data_end
                    i += 1
                end
                return (i, outp, out_len)
            end
        elseif state == s_part_data_final_hyphen
            c != UInt8('-') && return (i, outp, out_len)
            p.state = s_end
        elseif state == s_part_data_next
            c != MULTIPART_LF && return (i, outp, out_len)
            p.state = s_part_data_start
        elseif state != s_end
            return (0, outp, out_len)           # Multipart parser unrecoverable error
        end
        i += 1
    end

    return (i, outp, out_len)
end
