# UPSTREAM: swipl-devel packages/http/websocket.c @ 445e5152c5f7
# CLASS: code
# COPYRIGHT: Copyright (c)  2014-2017, VU University Amsterdam
#
# S13H2: the foreign half of library(http/websocket): a filter stream that frames what passes through it
# (RFC 6455), registered by `install_websocket` when `use_foreign_library(foreign(websocket))` runs.
#
# DIVERGES (named once here, cited by the functions):
#   (1) the context is the `AbstractSfilter` of the stream (src/os/pl-stream.jl) and `ws_functions` its methods;
#       it holds the database and the engine of `ws_open`, from which `_callback_ld` (src/pl-thread.jl)
#       finds the engine of the calling thread, upstream's `LD`; the functions that need it take it as an argument;
#   (2) varargs registration on the static-extension route (see files.jl (2), (5));
#   (3) atoms are made where they are used, not cached by the installer; `PL_malloc`/`free` are the garbage
#       collector's.

# PORT: websocket.c ws_mode
@enum ws_mode::UInt8 begin
    WS_CLIENT
    WS_SERVER
end

# PORT: websocket.c ws_state
@enum ws_state::UInt8 begin
    WS_IDLE                                     # initial state
    WS_MSG_STARTED                              # after ws_start_message/3
    WS_MSG_END                                  # At end of message
    WS_CLOSED                                   # close sent/received
end

# The values of the enum `ws_opcode`.
# PORT: websocket.c WS_OP_CONTINUE
"The frame opcode of a continuation frame."
const WS_OP_CONTINUE = 0
# PORT: websocket.c WS_OP_TEXT
"The frame opcode of a text frame."
const WS_OP_TEXT = 1
# PORT: websocket.c WS_OP_BINARY
"The frame opcode of a binary frame."
const WS_OP_BINARY = 2
# PORT: websocket.c WS_OP_CLOSE
"The frame opcode of a close frame."
const WS_OP_CLOSE = 8
# PORT: websocket.c WS_OP_PING
"The frame opcode of a ping frame."
const WS_OP_PING = 9
# PORT: websocket.c WS_OP_PONG
"The frame opcode of a pong frame."
const WS_OP_PONG = 10

# PORT: websocket.c WS_MAGIC
"The mark of a live websocket context."
const WS_MAGIC = Int32(0x2da2f562)
# PORT: websocket.c WS_MAX_HEADER_LEN
"The most bytes a frame header takes."
const WS_MAX_HEADER_LEN = 14
# PORT: websocket.c WS_DEFAULT_MAX_MESSAGE_SIZE
"The most bytes of a message, without the option `max_message_size`."
const WS_DEFAULT_MAX_MESSAGE_SIZE = Int64(16 * 1024 * 1024)

# PORT: websocket.c ws_context
# DIVERGES: (1); `data == NULL` is `dataallocated == 0`.
"The context of a websocket stream: the parent stream, the state of the message and the buffered output."
mutable struct ws_context{T} <: AbstractSfilter
    stream::IOSTREAM                            # original stream
    ws_stream::Union{Nothing, IOSTREAM}         # Stream I'm handle of
    parent_encoding::IOENC                      # Saved encoding of parent
    mode::ws_mode                               # WS_CLIENT or WS_SERVER
    state::ws_state                             # current state
    subprotocol::T                              # subprotocol we use
    close_parent::Bool                          # close parent stream on close
    fragmented::Bool                            # use fragmented output
    fin::Bool                                   # fin seen
    masked::Bool                                # data is masked
    opcode::Int                                 # current opcode
    rsv::Int                                    # current rsv
    mask::Int32                                 # data mask
    payload_written::Int64                      # amount of payload written
    payload_read::Int64                         # amount of payload read
    payload_len::Int64                          # payload length (reading)
    message_len::Int64                          # total length of message
    max_message_size::Int64                     # 0: unlimited
    data::Vector{UInt8}                         # Buffered data
    datasize::Int                               # #bytes buffered
    dataallocated::Int                          # #bytes allocated
    magic::Int32                                # WS_MAGIC
    const gd::PL_global_data{T}
    const ld::PL_local_data{T}
end

# ── ALLOC/FREE ──────────────────────────────────────────────────────────────

# PORT: websocket.c alloc_ws_context
# DIVERGES: (1); the cleared fields are their zeros, the fields `ws_open` assigns next are set there.
"A new context over the stream `s` (websocket.c)."
function alloc_ws_context(
    gd::PL_global_data{T}, ld::PL_local_data{T}, s::IOSTREAM, subprotocol::T
)::ws_context{T} where {T}
    return ws_context{T}(
        s, nothing, s.encoding, WS_CLIENT, WS_IDLE, subprotocol, false, false, false, false,
        0, 0, Int32(0), 0, 0, 0, 0, 0, UInt8[], 0, 0, WS_MAGIC, gd, ld
    )
end

# PORT: websocket.c free_ws_context
# DIVERGES: (1); (3) the buffer is dropped, not freed.
"Unlink the filter from the parent stream, give back the subprotocol's reference and clear the mark (websocket.c)."
function free_ws_context(ld::PL_local_data{T}, ctx::ws_context{T})::Nothing where {T}
    ctx.stream.upstream === nothing || Sset_filter(ctx.stream, nothing)

    ctx.data = UInt8[]
    PL_unregister_atom(ld, ctx.subprotocol)

    ctx.magic = Int32(0)
    return nothing
end

# PORT: websocket.c grow_data_buffer as ws_grow_data_buffer
# DIVERGES: no failure for want of memory, so no result -1.
"Make the data buffer hold at least `size` bytes, doubling from `SIO_BUFSIZE` (websocket.c)."
function ws_grow_data_buffer(ctx::ws_context, size::Int)::Int
    newsize = ctx.dataallocated == 0 ? SIO_BUFSIZE : ctx.dataallocated
    while newsize < size
        newsize *= 2
    end
    resize!(ctx.data, newsize)
    ctx.dataallocated = newsize
    return 0
end

# PORT: websocket.c discard_data_buffer as ws_discard_data_buffer
"Drop the data buffer (websocket.c)."
function ws_discard_data_buffer(ctx::ws_context)::Nothing
    if ctx.dataallocated != 0
        ctx.data = UInt8[]
        ctx.datasize = 0
        ctx.dataallocated = 0
    end
    return nothing
end

# ── PROPERTIES ──────────────────────────────────────────────────────────────

# PORT: websocket.c get_ws_stream
# DIVERGES: returns the stream and its context, or `nothing` with the error raised.
"The websocket stream `t` names, as the `SIO_*` `flags` ask (websocket.c)."
function get_ws_stream(
    ld::PL_local_data{T}, t::term_t, flags::UInt32
)::Union{Nothing, Tuple{IOSTREAM, ws_context{T}}} where {T}
    s = PL_get_stream(ld, t, flags)
    s === nothing && return nothing
    f = s.filter
    ctx = s.functions == Sfilterfunctions && f !== nothing ? f[] : nothing
    if !(ctx isa ws_context{T})                 # s->functions != &ws_functions
        PL_release_stream(ld, s)
        PL_type_error(ld, "ws_stream", t)
        return nothing
    end
    return (s, ctx)
end

# PORT: websocket.c is_ws_stream as pl_is_ws_stream1_va
# (PL_register_foreign("is_ws_stream", 1, is_ws_stream, 0))
# DIVERGES: (2) varargs.
"`is_ws_stream(@Stream)`: whether the stream is a websocket stream (websocket.c)."
function pl_is_ws_stream1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    s = PL_get_stream(ld, PL__t0, UInt32(0))
    s === nothing && return FFALSE
    f = s.filter
    rc = s.functions == Sfilterfunctions && f !== nothing && f[] isa ws_context{T}
    PL_release_stream(ld, s)
    return rc ? FTRUE : FFALSE
end

# PORT: websocket.c init_state_names
# DIVERGES: (3) returns the names, in the order of `ws_state`.
"The atoms that name the states of a websocket stream (websocket.c)."
function init_state_names(::Type{T})::NTuple{4, T} where {T}
    return (
        mk_sym(T, :idle), mk_sym(T, :start), mk_sym(T, Symbol("end")), mk_sym(T, :closed)
    )
end

# PORT: websocket.c ws_property as pl_ws_property3_va
# (PL_register_foreign("ws_property", 3, ws_property, 0))
# DIVERGES: (2) varargs; (3).
"`ws_property(+WsStream, +Property, -Value)`: `status` or `subprotocol` (websocket.c)."
function pl_ws_property3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ws_t = PL__t0
    property = PL__t0 + 1
    value = PL__t0 + 2

    prop = PL_get_atom_ex(ld, property)
    prop === nothing && return FFALSE
    r = get_ws_stream(ld, ws_t, UInt32(0))
    r === nothing && return FFALSE
    ws, ctx = r

    name = _atom_name(prop)
    rc = if name == "status"
        names = init_state_names(T)
        PL_unify_atom(ld, value, names[Int(ctx.state) + 1])
    elseif name == "subprotocol"
        PL_unify_atom(ld, value, ctx.subprotocol)
    else
        PL_domain_error(ld, "websocket_property", property)
        false
    end

    PL_release_stream_noerror(ld, ws)
    return rc ? FTRUE : FFALSE
end

# PORT: websocket.c ws_set as pl_ws_set3_va
# (PL_register_foreign("ws_set", 3, ws_set, 0))
# DIVERGES: (2) varargs; (3).
"`ws_set(+WsStream, +Property, +Value)`: set `subprotocol` (websocket.c)."
function pl_ws_set3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ws_t = PL__t0
    property = PL__t0 + 1
    value = PL__t0 + 2

    prop = PL_get_atom_ex(ld, property)
    prop === nothing && return FFALSE
    r = get_ws_stream(ld, ws_t, UInt32(0))
    r === nothing && return FFALSE
    ws, ctx = r

    rc = false
    if _atom_is(prop, "subprotocol")
        a = PL_get_atom_ex(ld, value)
        if a !== nothing
            PL_register_atom(ld, a)
            PL_unregister_atom(ld, ctx.subprotocol)
            ctx.subprotocol = a
            rc = true
        end
    else
        PL_domain_error(ld, "websocket_property", property)
    end

    PL_release_stream_noerror(ld, ws)
    return rc ? FTRUE : FFALSE
end

# ── MASK ────────────────────────────────────────────────────────────────────

# PORT: websocket.c apply_mask as ws_apply_mask
# DIVERGES: the data are `data[from:from+len-1]`.
"Xor `len` bytes of `data` with the four bytes of `mask`, the first at position `offset` of the mask."
function ws_apply_mask(
    data::Vector{UInt8}, from::Int, len::Int, offset::Int64, mask::Int32
)::Nothing
    m = mask % UInt32
    msk = (
        (m >> 24) % UInt8, (m >> 16) % UInt8, (m >> 8) % UInt8, m % UInt8
    )
    for i in 0:(len - 1)
        data[from + i] ⊻= msk[((i + offset) % 4) + 1]
    end
    return nothing
end

# ── IO FUNCTIONS ────────────────────────────────────────────────────────────

# PORT: websocket.c ws_random
# DIVERGES: (1); `pred` is looked up in each call (no `static`).
"A frame mask: what `websocket:ws_mask/1` answers, else two calls of the C library's `rand` (websocket.c)."
function ws_random(ld::PL_local_data{T}, ctx::ws_context{T})::Int32 where {T}
    gd = ctx.gd
    fid = PL_open_foreign_frame(ld)
    t0 = PL_new_term_ref(ld)
    pred = PL_predicate(ld, "ws_mask", 1, "websocket")
    i64::Union{Nothing, Int} = nothing
    if PL_call_predicate(gd, ld, nothing, UInt32(PL_Q_PASS_EXCEPTION), pred, t0)
        i64 = PL_get_int64(ld, t0)
    end
    i = if i64 === nothing
        r1 = ccall(:rand, Cint, ())
        r2 = ccall(:rand, Cint, ())
        r1 ⊻ (r2 << 15)
    else
        i64 % Int32
    end
    PL_discard_foreign_frame(ld, fid)
    return i
end

# PORT: websocket.c ws_send_partial
# DIVERGES: (1); the data are `buf[from:from+size-1]`, masked in place as upstream does.
"Write one frame of a fragmented message to the parent stream (websocket.c)."
function ws_send_partial(
    ctx::ws_context{T}, buf::Vector{UInt8}, from::Int, size::Int
)::Int where {T}
    hdr = Vector{UInt8}(undef, WS_MAX_HEADER_LEN)
    fin = ctx.state == WS_MSG_END
    rc = size

    mask = ctx.mode == WS_CLIENT ? ws_random(_callback_ld(ctx.gd, ctx.ld), ctx) : Int32(0)

    hdr_len = ws_header(hdr, ctx, fin, mask, size)
    mask != 0 && ws_apply_mask(buf, from, size, Int64(0), mask)

    if Sfwrite(hdr, 1, hdr_len, ctx.stream) != hdr_len ||
        Sfwrite(buf, from, 1, size, ctx.stream) != size ||
        Sflush(ctx.stream) < 0
        rc = -1                                 # get error on our stream?
    end

    ctx.payload_written += size

    return rc
end

# PORT: websocket.c ws_flush
# The `ws_flush()` handler must deal with the fact that `Sflush()` will not flush the output buffer if it is
# empty. It does call the control function with `SIO_FLUSHOUTPUT`, so we can emit the message from here.
"Send the empty last frame of a fragmented message of which nothing was written (websocket.c)."
function ws_flush(ctx::ws_context)::Int
    if ctx.fragmented && ctx.payload_written == 0 && ctx.state == WS_MSG_END
        return ws_send_partial(ctx, UInt8[], 1, 0)
    end
    return 0
end

# PORT: websocket.c ws_write as Sfilter_write
"Send the bytes as a frame (fragmented), or keep them for `ws_send/1` (websocket.c)."
function Sfilter_write(ctx::ws_context, mem::Vector{UInt8}, from::Int, size::Int)::Int
    ctx.fragmented && return ws_send_partial(ctx, mem, from, size)
    osize = ctx.datasize
    if osize + size > ctx.dataallocated
        ws_grow_data_buffer(ctx, osize + size) < 0 && return -1     # no memory
    end
    copyto!(ctx.data, osize + 1, mem, from, size)
    ctx.datasize = osize + size
    return size
end

# PORT: websocket.c read_int as ws_read_int
"The unsigned big-endian integer of `bytes` bytes read from `inp`, as an `int64_t`; -1 at end of file."
function ws_read_int(inp::IOSTREAM, bytes::Int)::Int64
    rc = Int64(0)
    while bytes > 0
        bytes -= 1
        c = Sgetc(inp)
        c == EOF && return Int64(-1)
        rc <<= 8
        rc |= Int64(c) & 0xff
    end
    return rc
end

# PORT: websocket.c ws_header_error
"Put the error `msg` on the websocket stream, unless the parent stream has one; false (websocket.c)."
function ws_header_error(ctx::ws_context, msg::String)::Bool
    Sferror(ctx.stream) == 0 && Sseterr(ctx.ws_stream::IOSTREAM, SIO_FERR, msg)
    return false
end

# PORT: websocket.c ws_next_header
"Read the rest of the frame header whose first byte is `c` into `ctx` (websocket.c)."
function ws_next_header(ctx::ws_context, c::Int)::Bool
    fin = (c & (1 << 7)) != 0
    rsv = (c >> 4) & 0x7
    opcode = c & 0xf

    if (opcode > WS_OP_BINARY && opcode < WS_OP_CLOSE) || opcode > WS_OP_PONG
        return ws_header_error(ctx, "WebSocket: reserved opcode")
    end

    c = Sgetc(ctx.stream)                       # second byte
    c == EOF && return ws_header_error(ctx, "WebSocket: unexpected end of file")
    masked = (c & (1 << 7)) != 0
    payload_len = Int64(c & 0x7f)

    if payload_len == 126
        payload_len = ws_read_int(ctx.stream, 2)
        payload_len < 0 && return ws_header_error(ctx, "WebSocket: unexpected end of file")
    elseif payload_len == 127
        c1 = Speekcode(ctx.stream)

        c1 != EOF && (c1 & 0x80) != 0 &&
            return ws_header_error(ctx, "WebSocket: invalid payload length")
        payload_len = ws_read_int(ctx.stream, 8)
        payload_len < 0 && return ws_header_error(ctx, "WebSocket: unexpected end of file")
    end

    opcode >= WS_OP_CLOSE && (!fin || payload_len > 125) &&
        return ws_header_error(ctx, "WebSocket: invalid control frame")

    if opcode < WS_OP_CLOSE
        if opcode == WS_OP_CONTINUE
            ctx.message_len += payload_len
        else
            ctx.message_len = payload_len
        end
        ctx.max_message_size > 0 && ctx.message_len > ctx.max_message_size &&
            return ws_header_error(ctx, "WebSocket: message too large")
    end

    if masked
        m = ws_read_int(ctx.stream, 4)
        m < 0 && return ws_header_error(ctx, "WebSocket: unexpected end of file")
        mask = m % Int32
    else
        mask = Int32(0)
    end

    ctx.state = WS_MSG_STARTED
    ctx.fin = fin
    ctx.opcode = opcode
    ctx.rsv = rsv
    ctx.mask = mask
    ctx.masked = masked
    ctx.payload_len = payload_len
    ctx.payload_read = 0

    return true
end

# PORT: websocket.c skip_payload as ws_skip_payload
"Read and drop the payload of the current frame: 0, or -1 at end of file (websocket.c)."
function ws_skip_payload(ctx::ws_context)::Int
    payload_len = ctx.payload_len % UInt64
    while payload_len > 0
        payload_len -= 1
        Sgetc(ctx.stream) == EOF && return -1
    end
    return 0
end

# PORT: websocket.c ws_continuation_header
"Read headers up to the next continuation frame, passing over pong and ping frames (websocket.c)."
function ws_continuation_header(ctx::ws_context)::Bool
    ws = ctx.ws_stream::IOSTREAM
    while true
        c = Sgetc(ctx.stream)
        if c == EOF
            Sseterr(ws, SIO_WARN, "Unterminated websocket message")
            return false
        end

        ws_next_header(ctx, c) || return false

        if ctx.opcode == WS_OP_CONTINUE
            return true
        elseif ctx.opcode == WS_OP_PONG
            ws_skip_payload(ctx) < 0 && return false
        elseif ctx.opcode == WS_OP_PING
            # TBD: Reply
            ws_skip_payload(ctx) < 0 && return false
        else
            Sseterr(ws, SIO_FERR, "WebSocket: unexpected package")
            return false
        end
    end
end

# PORT: websocket.c push_timeout
# A timeout set on the websocket stream applies to reading from the parent stream.
"Set the timeout of the parent stream; the old value, to be restored with `pop_timeout` (websocket.c)."
function push_timeout(ctx::ws_context)::Int
    old = ctx.stream.timeout
    ws = ctx.ws_stream::IOSTREAM

    ws.timeout >= 0 && (ctx.stream.timeout = ws.timeout)

    return old
end

# PORT: websocket.c pop_timeout
"Give the parent stream its timeout `old` again (websocket.c)."
function pop_timeout(ctx::ws_context, old::Int)::Nothing
    ctx.stream.timeout = old
    return nothing
end

# PORT: websocket.c ws_read as Sfilter_read
"Read payload bytes under the timeout of the websocket stream (websocket.c)."
function Sfilter_read(ctx::ws_context, mem::Vector{UInt8}, from::Int, bsize::Int)::Int
    tmo = push_timeout(ctx)
    rc = ws_read_(ctx, mem, from, bsize)

    pop_timeout(ctx, tmo)
    return rc
end

# PORT: websocket.c ws_read_
"Read payload bytes of the current message, unmasked; 0 at the end of the message (websocket.c)."
function ws_read_(ctx::ws_context, mem::Vector{UInt8}, from::Int, bsize::Int)::Int
    if ctx.state != WS_MSG_STARTED
        Sseterr(ctx.ws_stream::IOSTREAM, SIO_FERR, "please call ws_read_header/3 first")
        return -1
    end

    size = 0
    while true                                  # continuation:
        left = ctx.payload_len - ctx.payload_read
        size = Int(left < bsize ? left : Int64(bsize))
        size == 0 || break
        if ctx.fin
            ctx.state = ctx.opcode == WS_OP_CLOSE ? WS_CLOSED : WS_MSG_END
            return 0                            # signal EOF
        end
        ws_continuation_header(ctx) || return -1
    end

    buf = Vector{UInt8}(undef, size)
    n = Sread_pending(ctx.stream, buf, size, SIO_RP_BLOCK)
    if n == 0
        Sseterr(ctx.ws_stream::IOSTREAM, SIO_FERR, "WebSocket: unexpected end of file")
        return -1
    end
    if n > 0
        ctx.masked && ws_apply_mask(buf, 1, n, ctx.payload_read, ctx.mask)
        ctx.payload_read += n
        copyto!(mem, from, buf, 1, n)
    end

    return n
end

# PORT: websocket.c ws_control as Sfilter_control
# DIVERGES: (1); `S_control` does not reach the control function of a file, which answers 0 to `SIO_SETENCODING`
# (pl-stream.c Scontrol_file): that answer is given here.
"Flush, report the pending input of the parent, or pass the action to the parent stream (websocket.c)."
function Sfilter_control(ctx::ws_context, op::Int, arg)::Int
    if ctx.magic != WS_MAGIC
        Base.Libc.errno(Base.Libc.EINVAL)
        return -1
    end

    if op == SIO_FLUSHOUTPUT
        return ws_flush(ctx)
    elseif op == SIO_GETPENDING
        sp = arg::Base.RefValue{Int}
        s = ctx.stream
        sp[] = s.bufp < s.limitp ? s.limitp - s.bufp : 0
        return 0
    end
    rc = S_control(ctx.stream, op, arg)
    rc == SCONTROL_NONE || return rc
    return op == SIO_SETENCODING && ctx.stream.functions == Siofunctions ? 0 : -1
end

# PORT: websocket.c ws_close as Sfilter_close
"Restore the parent's encoding, unlink, and close the parent with `close_parent` (websocket.c)."
function Sfilter_close(ctx::ws_context{T})::Int where {T}
    rc = 0
    parent = ctx.close_parent ? ctx.stream : nothing
    # TBD: check sane state?
    ctx.stream.encoding = ctx.parent_encoding

    free_ws_context(_callback_ld(ctx.gd, ctx.ld), ctx)
    parent === nothing || (rc = Sclose(parent))

    return rc
end

# ── OPEN ────────────────────────────────────────────────────────────────────

# PORT: websocket.c WS_COPY_FLAGS
"The flags a websocket stream takes over from its parent stream."
const WS_COPY_FLAGS =
    SIO_INPUT | SIO_OUTPUT | SIO_TEXT | SIO_REPXML | SIO_REPPL | SIO_RECORDPOS

# PORT: websocket.c ws_open_options
"The options of `ws_open/3` (websocket.c)."
const ws_open_options = (
    PL_option_t(:mode, OPT_TERM),
    PL_option_t(:subprotocol, OPT_ATOM),
    PL_option_t(:close_parent, OPT_BOOL),
    PL_option_t(:buffer_size, OPT_TERM),
    PL_option_t(:max_message_size, OPT_TERM)
)

# PORT: websocket.c ws_open as pl_ws_open3_va
# (PL_register_foreign("ws_open", 3, ws_open, 0))
# DIVERGES: (2) varargs; `alloc` and `Snew` do not fail for want of memory.
"`ws_open(+Stream, -WsStream, +Options)`: a websocket stream over `Stream` (websocket.c)."
function pl_ws_open3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    org = PL__t0
    new = PL__t0 + 1
    options = PL__t0 + 2
    gd = _query_gd(ld)

    vals = PL_scan_options(ld, options, 0, "ws_option", ws_open_options)
    vals === nothing && return FFALSE
    mode = WS_CLIENT
    bufsize = 0
    subprotocol::T = vals[2] === nothing ? mk_sym(T, :null) : vals[2]::T
    close_parent = vals[3] === nothing ? true : vals[3]::Bool
    max_message_size = WS_DEFAULT_MAX_MESSAGE_SIZE
    if vals[5] !== nothing
        maxsize_opt = vals[5]::Int
        if !PL_is_atom(ld, maxsize_opt)
            n = PL_get_int64_ex(ld, maxsize_opt)
            n === nothing && return FFALSE
            max_message_size = n
            if max_message_size <= 0
                PL_domain_error(ld, "max_message_size", maxsize_opt)
                return FFALSE
            end
        else
            a = PL_get_atom(ld, maxsize_opt)
            if a === nothing || !_sym_is(a, :infinite)
                PL_domain_error(ld, "max_message_size", maxsize_opt)
                return FFALSE
            end
            max_message_size = Int64(0)         # unlimited
        end
    end
    if vals[1] !== nothing
        mode_opt = vals[1]::Int
        a = PL_get_atom_ex(ld, mode_opt)
        a === nothing && return FFALSE
        name = _atom_name(a)
        if name == "server"
            mode = WS_SERVER
        elseif name == "client"
            mode = WS_CLIENT
        else
            PL_domain_error(ld, "mode", mode_opt)
            return FFALSE
        end
    end
    if vals[4] !== nothing
        bufsize_opt = vals[4]::Int
        n = PL_get_integer_ex(ld, bufsize_opt)
        n === nothing && return FFALSE
        bufsize = n
        if bufsize < 0
            PL_domain_error(ld, "buffer_size", bufsize_opt)
            return FFALSE
        end
    end

    if !PL_is_variable(ld, new)
        PL_uninstantiation_error(ld, new)
        return FFALSE
    end
    s = PL_get_stream_handle(ld, org)
    s === nothing && return FFALSE              # Error

    ctx = alloc_ws_context(gd, ld, s, subprotocol)

    PL_register_atom(ld, subprotocol)

    ctx.mode = mode
    ctx.max_message_size = max_message_size
    ctx.close_parent = close_parent
    ctx.parent_encoding = s.encoding
    Ssetenc(s, ENC_OCTET)
    s2 = Snew(ctx, (s.flags & WS_COPY_FLAGS) | SIO_FBUF, Sfilterfunctions)

    ctx.ws_stream = s2
    s2.encoding_errors = true                   # RFC 6455: invalid UTF-8 in text fails the connection
    if bufsize > 0
        Ssetbuffer(s2, nothing, bufsize)
        ctx.fragmented = true
    end

    if PL_unify_stream(ld, new, s2)
        Sset_filter(s, s2)
        PL_release_stream(ld, s)
        return FTRUE
    end

    PL_release_stream(ld, s)                    # error:
    ctx.close_parent = false
    Sclose(s2, ld)

    return FFALSE
end

# PORT: websocket.c ws_start_message as pl_ws_start_message3_va
# (PL_register_foreign("ws_start_message", 3, ws_start_message, 0))
# DIVERGES: (2) varargs.
"`ws_start_message(+WsStream, +OpCode, +RSV)`: start a message (websocket.c)."
function pl_ws_start_message3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ws_t = PL__t0
    OpCode = PL__t0 + 1
    RSV = PL__t0 + 2

    opcode = PL_get_integer_ex(ld, OpCode)
    opcode === nothing && return FFALSE
    rsv = PL_get_integer_ex(ld, RSV)
    rsv === nothing && return FFALSE
    if opcode < 0 || opcode > 15
        PL_domain_error(ld, "opcode", OpCode)
        return FFALSE
    end
    if rsv < 0 || rsv > 7
        PL_domain_error(ld, "rsv", RSV)
        return FFALSE
    end

    r = get_ws_stream(ld, ws_t, SIO_OUTPUT)
    r === nothing && return FFALSE
    ws, ctx = r

    if ctx.state != WS_IDLE
        PL_release_stream(ld, ws)
        PL_permission_error(ld, "start_message", "ws_stream", ws_t)
        return FFALSE
    end

    ctx.opcode = opcode
    ctx.rsv = rsv
    ctx.state = WS_MSG_STARTED
    ctx.payload_written = 0
    if opcode == WS_OP_BINARY || opcode == WS_OP_PING || opcode == WS_OP_PONG ||
        opcode == WS_OP_CLOSE                    # first two bytes for the code
        Ssetenc(ctx.ws_stream::IOSTREAM, ENC_OCTET)
    else
        Ssetenc(ctx.ws_stream::IOSTREAM, ENC_UTF8)
    end

    # stream not released; this is done in ws_send/1
    return FTRUE
end

# PORT: websocket.c ws_header
"Fill `hdr` with the header of a frame of `payload_len` bytes; the header's length (websocket.c)."
function ws_header(
    hdr::Vector{UInt8}, ctx::ws_context, fin::Bool, mask::Int32, payload_len::Int
)::Int
    hdr_len = 2
    masked = UInt8(mask != 0)
    opcode = ctx.payload_written != 0 ? WS_OP_CONTINUE : ctx.opcode

    hdr[1] = ((Int(fin) << 7) | (ctx.rsv << 4) | opcode) % UInt8

    if payload_len < 126
        hdr[2] = (masked << 7) | (payload_len % UInt8)
    elseif payload_len < 65536
        hdr[2] = (masked << 7) | UInt8(126)
        hdr[3] = (payload_len >> 8) % UInt8
        hdr[4] = payload_len % UInt8
        hdr_len += 2
    else
        plen64 = payload_len % UInt64
        hdr[2] = (masked << 7) | UInt8(127)
        for i in 0:7
            hdr[3 + i] = (plen64 >> ((7 - i) * 8)) % UInt8
        end
        hdr_len += 8
    end
    if masked != 0
        for i in 0:3
            hdr_len += 1
            hdr[hdr_len] = (mask >> ((3 - i) * 8)) % UInt8
        end
    end

    return hdr_len
end

# PORT: websocket.c ws_send as pl_ws_send1_va
# (PL_register_foreign("ws_send", 1, ws_send, 0))
# DIVERGES: (2) varargs; a stream no `ws_start_message/3` holds raises its permission error, where the second release of
# upstream ends the process (`assert(0)` of Sunlock).
"`ws_send(+WsStream)`: send the message started by `ws_start_message/3` (websocket.c)."
function pl_ws_send1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ws_t = PL__t0

    r = get_ws_stream(ld, ws_t, SIO_OUTPUT)
    r === nothing && return FFALSE
    ws, ctx = r
    if !PL_release_stream(ld, ws)               # release from ws_start_message/3
        return PL_release_stream(ld, ws) ? FTRUE : FFALSE
    end

    rc = ws_send_message(ld, ws_t, ctx)

    if rc
        rc = PL_release_stream(ld, ws)
    elseif ws.locks > 0
        PL_release_stream(ld, ws)
    end

    return rc ? FTRUE : FFALSE
end

# ORIGINAL (S13H2): the part of `ws_send` before its label `out`, which its `goto`s reach.
"Send the message of `ctx`, the stream term `ws_t`: false with the error raised."
function ws_send_message(
    ld::PL_local_data{T}, ws_t::term_t, ctx::ws_context{T}
)::Bool where {T}
    if ctx.state != WS_MSG_STARTED
        PL_permission_error(ld, "send", "ws_stream", ws_t)
        return false
    end

    ctx.state = WS_MSG_END
    Sflush(ctx.ws_stream::IOSTREAM) < 0 && return false

    rc = true
    if !ctx.fragmented
        mask = Int32(0)
        hdr = Vector{UInt8}(undef, WS_MAX_HEADER_LEN)

        if ctx.mode == WS_CLIENT
            mask = ws_random(ld, ctx)
            ld.exception_term != 0 && return false          # if ( PL_exception(0) )
        end

        hdr_len = ws_header(hdr, ctx, true, mask, ctx.datasize)
        mask != 0 && ws_apply_mask(ctx.data, 1, ctx.datasize, Int64(0), mask)

        if Sfwrite(hdr, 1, hdr_len, ctx.stream) != hdr_len ||
            Sfwrite(ctx.data, 1, ctx.datasize, ctx.stream) != ctx.datasize ||
            Sflush(ctx.stream) < 0
            rc = false
        end

        ws_discard_data_buffer(ctx)
    end

    ctx.state = ctx.opcode == WS_OP_CONTINUE ? WS_CLOSED : WS_IDLE

    return rc
end

# PORT: websocket.c ws_read_header as pl_ws_read_header3_va
# (PL_register_foreign("ws_read_header", 3, ws_read_header, 0))
# DIVERGES: (2) varargs.
"`ws_read_header(+WsStream, -OpCode, -RSV)`: read the header of the next message (websocket.c)."
function pl_ws_read_header3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ws_t = PL__t0
    OpCode = PL__t0 + 1
    RSV = PL__t0 + 2
    rc = true

    if !PL_is_variable(ld, OpCode)
        PL_uninstantiation_error(ld, OpCode)
        return FFALSE
    end
    if !PL_is_variable(ld, RSV)
        PL_uninstantiation_error(ld, RSV)
        return FFALSE
    end

    r = get_ws_stream(ld, ws_t, SIO_INPUT)
    r === nothing && return FFALSE
    ws, ctx = r

    wss = ctx.ws_stream::IOSTREAM
    tmo = push_timeout(ctx)

    if ctx.state == WS_MSG_STARTED
        while Sgetc(wss) != EOF                 # read remainder of data
        end
        rc = ctx.state == WS_MSG_END            # else: I/O error
    end

    if rc
        if ctx.state == WS_MSG_END              # reset EOF from previous message
            ctx.state = WS_IDLE
            wss.flags &= ~(SIO_FEOF | SIO_FEOF2)
        elseif ctx.state != WS_IDLE
            PL_permission_error(ld, "read_header", "ws_stream", ws_t)
            rc = false
        end
    end

    if rc
        c = Sgetc(ctx.stream)                   # first byte
        if c == EOF
            pop_timeout(ctx, tmo)
            eof =
                PL_unify_atom(ld, OpCode, mk_sym(T, :end_of_file)) &&
                PL_release_stream(ld, ws)
            return eof ? FTRUE : FFALSE
        end

        if !ws_next_header(ctx, c)
            rc = false
        elseif ctx.opcode == WS_OP_BINARY || ctx.opcode == WS_OP_PING ||
            ctx.opcode == WS_OP_PONG || ctx.opcode == WS_OP_CLOSE
            Ssetenc(wss, ENC_OCTET)
        else
            Ssetenc(wss, ENC_UTF8)
        end
    end

    pop_timeout(ctx, tmo)                       # out:
    if rc
        rc = PL_release_stream(ld, ws)
    else
        PL_release_stream(ld, ws)
    end

    rc =
        rc && PL_unify_integer(ld, OpCode, ctx.opcode) &&
        PL_unify_integer(ld, RSV, ctx.rsv)

    return rc ? FTRUE : FFALSE
end

# ── INSTALL ─────────────────────────────────────────────────────────────────

# PORT: websocket.c install_websocket as websocket_extension
# (PL_register_foreign of the seven predicates below)
"websocket.c's registration table (`install_websocket`'s `PL_register_foreign` calls)."
const websocket_extension = (
    PL_extension("is_ws_stream", 1, pl_is_ws_stream1_va, PL_FA_VARARGS),
    PL_extension("ws_property", 3, pl_ws_property3_va, PL_FA_VARARGS),
    PL_extension("ws_set", 3, pl_ws_set3_va, PL_FA_VARARGS),
    PL_extension("ws_open", 3, pl_ws_open3_va, PL_FA_VARARGS),
    PL_extension("ws_start_message", 3, pl_ws_start_message3_va, PL_FA_VARARGS),
    PL_extension("ws_send", 1, pl_ws_send1_va, PL_FA_VARARGS),
    PL_extension("ws_read_header", 3, pl_ws_read_header3_va, PL_FA_VARARGS)
)

# PORT: websocket.c install_websocket
# DIVERGES: (2) binds each predicate into `m` at `_EXT_WEBSOCKET_FIRST + k` (src/pl-ext.jl); (3).
"Register the predicates of library(http/websocket) in the module `m` (websocket.c `install_websocket`)."
function install_websocket(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(websocket_extension)
        bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_WEBSOCKET_FIRST + k, e.flags
        )
    end
    return nothing
end
