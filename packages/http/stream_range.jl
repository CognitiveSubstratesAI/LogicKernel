# UPSTREAM: swipl-devel packages/http/stream_range.c @ 26d3ef27a859
# CLASS: code
# COPYRIGHT: Copyright (c)  2007-2024, University of Amsterdam,
# COPYRIGHT: VU University Amsterdam,
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13H1: a filter stream that reads at most a number of bytes of the original stream: `stream_range_open/3`. All of
# stream_range.c, in its order (its `BUFSIZE` is used nowhere). The DIVERGES (1) and (2) it cites are those of
# packages/http/http_stream.jl.

# PORT: stream_range.c range_context
# DIVERGES: (1).
"The context of a range stream (stream_range.c)."
mutable struct range_context{T} <: AbstractSfilter
    stream::IOSTREAM                                # Original stream
    range_stream::Union{Nothing, IOSTREAM}          # Stream I'm handle of
    parent_encoding::IOENC                          # Saved encoding of parent
    read::Int                                       # data already read
    size::Int                                       # #bytes of data available
    context::Union{Nothing, module_t{T}}            # onclose context module
    onclose::Union{Nothing, record{T}}              # Call-back when closed
    gd::PL_global_data{T}
    ld::PL_local_data{T}
end

# PORT: stream_range.c alloc_range_context
# DIVERGES: (1); `PL_malloc` does not fail.
"A new context over the stream `s` (stream_range.c)."
function alloc_range_context(
    gd::PL_global_data{T}, ld::PL_local_data{T}, s::IOSTREAM
)::range_context{T} where {T}
    return range_context{T}(s, nothing, ENC_UNKNOWN, 0, 0, nothing, nothing, gd, ld)
end

# PORT: stream_range.c free_range_context
# DIVERGES: (1) takes the engine.
"Unlink the filter from the original stream, or release the stream, and drop the hook (stream_range.c)."
function free_range_context(
    ld::PL_local_data{T}, ctx::range_context{T}
)::Nothing where {T}
    if ctx.stream.upstream !== nothing
        Sset_filter(ctx.stream, nothing)
    else
        PL_release_stream(ld, ctx.stream)
    end

    onclose = ctx.onclose
    if onclose !== nothing
        PL_erase(ld, onclose)
        ctx.onclose = nothing
    end
    return nothing
end

#                    ******************************
#                    *     RANGE LIMITED INPUT    *
#                    ******************************

# PORT: stream_range.c range_read as Sfilter_read
"Read from the original stream, not past the end of the range (stream_range.c)."
function Sfilter_read(ctx::range_context, mem::Vector{UInt8}, from::Int, size::Int)::Int
    ctx.read == ctx.size && return 0

    max_rd = ctx.size - ctx.read < size ? ctx.size - ctx.read : size

    buf = Vector{UInt8}(undef, max_rd)
    rd = Sfread(buf, 1, max_rd, ctx.stream)
    if rd > 0
        copyto!(mem, from, buf, 1, rd)
        ctx.read += rd
        return rd
    end
    Sferror(ctx.stream) != 0 && return -1
    Sseterr(ctx.range_stream::IOSTREAM, SIO_FERR, "Unexpected end of file in range")
    return -1
end

# PORT: stream_range.c range_write as Sfilter_write
"No writing (stream_range.c)."
function Sfilter_write(::range_context, ::Vector{UInt8}, ::Int, ::Int)::Int
    return -1
end

# PORT: stream_range.c range_control as Sfilter_control
"Answer the size of the range; pass every other action to the original stream (stream_range.c)."
function Sfilter_control(ctx::range_context, op::Int, arg)::Int
    (op == SIO_FLUSHOUTPUT || op == SIO_SETENCODING) && return 0    # allow switching encoding
    if op == SIO_GETSIZE
        (arg::Base.RefValue{Int64})[] = ctx.size
        return 0
    end
    ctx.stream.magic == SIO_MAGIC || return -1
    rc = S_control(ctx.stream, op, arg)
    return rc == SCONTROL_NONE ? -1 : rc
end

# PORT: stream_range.c range_close as Sfilter_close
# DIVERGES: (1); `call3` is looked up in each call (no `static`).
"Restore the original stream and call the `onclose` hook with it and the number of unread bytes (stream_range.c)."
function Sfilter_close(ctx::range_context{T})::Int where {T}
    rc = 0
    ld = _callback_ld(ctx.gd, ctx.ld)

    ctx.stream.encoding = ctx.parent_encoding
    onclose = ctx.onclose
    if onclose !== nothing
        left = ctx.size - ctx.read
        call3 = PL_predicate(ld, "call", 3, "system")

        fid = PL_open_foreign_frame(ld)
        av = fid != 0 ? PL_new_term_refs(ld, 3) : term_t(0)
        if fid != 0 && av != 0 &&
            PL_recorded(ld, onclose, av + 0) &&
            PL_unify_stream(ld, av + 1, ctx.stream) &&
            PL_put_int64(ld, av + 2, left)
            parent = ctx.stream
            m = ctx.context

            free_range_context(ld, ctx)
            if PL_call_predicate(ctx.gd, ld, m, UInt32(PL_Q_PASS_EXCEPTION), call3, av)
                rc = 0
            else
                ex = PL_exception(ld, 0)
                if ex != 0
                    Sset_exception(ld, parent, ex)
                else
                    Sseterr(parent, SIO_FERR, "onclose hook failed")
                end
                rc = -1
            end
        else
            free_range_context(ld, ctx)
        end
        fid != 0 && PL_close_foreign_frame(ld, fid)
    else
        free_range_context(ld, ctx)
    end

    return rc
end

#                    ******************************
#                    *      PROLOG CONNECTION     *
#                    ******************************

# PORT: stream_range.c COPY_FLAGS as RANGE_COPY_FLAGS
const RANGE_COPY_FLAGS =
    SIO_INPUT | SIO_OUTPUT | SIO_TEXT | SIO_REPXML | SIO_REPPL | SIO_RECORDPOS

# PORT: stream_range.c range_options
const range_options = (PL_option_t(:size, OPT_TERM), PL_option_t(:onclose, OPT_TERM))

# PORT: stream_range.c pl_stream_range_open as pl_stream_range_open3_va
# (PL_register_foreign("stream_range_open", 3, pl_stream_range_open, PL_FA_META, "+-:"))
# DIVERGES: (2) varargs; `Snew` does not fail for want of memory.
"`stream_range_open(+Stream, -RangeStream, :Options)` (stream_range.c)."
function pl_stream_range_open3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    org = PL__t0
    new = PL__t0 + 1
    options = PL__t0 + 2
    gd = _query_gd(ld)
    size = 0
    ocm::Union{Nothing, module_t{T}} = nothing
    onclose::Union{Nothing, record{T}} = nothing

    vals = PL_scan_options(ld, options, 0, "range_option", range_options)
    vals === nothing && return FFALSE
    if vals[1] !== nothing
        size_opt = vals[1]::Int
        n = PL_get_int64_ex(ld, size_opt)
        n === nothing && return FFALSE
        size = n
        if size < 0
            PL_domain_error(ld, "nonneg", size_opt)
            return FFALSE
        end
    end
    if vals[2] !== nothing
        onclose_opt = vals[2]::Int
        ok, m = PL_strip_module(gd, ld, onclose_opt, 0, onclose_opt)
        ok || return FFALSE
        ocm = gd.modules.modules[m]
        onclose = PL_record(ld, onclose_opt)
    end

    s = PL_get_stream(ld, org, SIO_INPUT)
    if s === nothing
        onclose === nothing || PL_erase(ld, onclose)
        return FFALSE                                       # Error
    end
    ctx = alloc_range_context(gd, ld, s)
    ctx.size = size
    ctx.onclose = onclose
    ctx.context = ocm

    s2 = Snew(ctx, (s.flags & RANGE_COPY_FLAGS) | SIO_FBUF, Sfilterfunctions)

    s2.encoding = s.encoding
    ctx.parent_encoding = s.encoding
    s.encoding = ENC_OCTET
    ctx.range_stream = s2
    if PL_unify_stream(ld, new, s2)
        Sset_filter(s, s2)
        PL_release_stream(ld, s)
        return FTRUE
    end

    hook = ctx.onclose
    if hook !== nothing                                     # close without calling it;
        PL_erase(ld, hook)                                  # this restores and releases s
        ctx.onclose = nothing
    end
    Sclose(s2, ld)
    PL_uninstantiation_error(ld, new)
    return FFALSE
end

#                    ******************************
#                    *           INSTALL          *
#                    ******************************

# PORT: stream_range.c install_stream_range as stream_range_extension
# (PL_register_foreign("stream_range_open", 3, pl_stream_range_open, PL_FA_META, "+-:"))
"stream_range.c's registration table."
const stream_range_extension = (
    PL_extension("stream_range_open", 3, pl_stream_range_open3_va, PL_FA_VARARGS),
)

# PORT: stream_range.c install_stream_range
# DIVERGES: (2) binds each predicate into `m` at `_EXT_STREAM_RANGE_FIRST + k` (src/pl-ext.jl) and declares the
# meta-predicate spec after it.
"Register the predicate of stream_range.c in the module `m` (stream_range.c `install_stream_range`)."
function install_stream_range(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(stream_range_extension)
        p = bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_STREAM_RANGE_FIRST + k, e.flags
        )
        p === nothing || PL_meta_predicate(ld, p, "+-:")
    end
    return nothing
end
