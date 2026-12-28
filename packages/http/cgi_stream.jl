# UPSTREAM: swipl-devel packages/http/cgi_stream.c @ 445e5152c5f7
# UPSTREAM: swipl-devel packages/http/http_stream.c @ 445e5152c5f7
# CLASS: code
# COPYRIGHT: Copyright (c)  2008-2024, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13H3: the CGI stream of the foreign library `http_stream` (http_stream.c `#include`s it): a stream that collects the
# reply header an HTTP handler writes, calls a Prolog hook, and sends the data as the hook decides (buffered, chunked or
# event stream). `install_cgi_stream` registers `cgi_open/4`, `is_cgi_stream/1`, `cgi_property/2`, `cgi_set/2`,
# `cgi_discard/1` and `cgi_statistics_/2`. The types are declared in http_stream.c upstream and here, where they are used.
# The chunked writers and `free_chunked_metadata` are packages/http/http_chunked.jl.
#
# DIVERGES (named once here, cited by the functions):
#   (1) the context is the `AbstractSfilter` of the stream (src/os/pl-stream.jl) and `cgi_functions` its methods; it
#       carries the database and the engine that opened the stream, from which `_callback_ld` (http_stream.jl) finds
#       the engine of the calling thread, upstream's `LD`; the functions that need it take it as an argument;
#   (2) varargs registration on the static-extension route (see packages/clib/files.jl (2), (5));
#   (3) the atoms and `method/1` are made by name where they are used, not cached by the installer; `call/3` is looked
#       up at each hook call;
#   (4) the counters `current_id` and `bytes_sent` and their mutex are fields of the database, where upstream has
#       statics of the process. `DEBUG` tests `debuglevel` of http_stream.c (packages/http/http_stream.jl (3)).

# PORT: http_stream.c cgi_state
@enum cgi_state::UInt8 begin
    CGI_HDR = 0
    CGI_DATA
    CGI_DISCARDED
end

# PORT: cgi_stream.c CGI_MAGIC
"The magic number of a live `cgi_context` (cgi_stream.c)."
const CGI_MAGIC = 0xa85ce042

# PORT: http_stream.c cgi_context
# DIVERGES: (1); `data` is a vector whose length is `dataallocated`.
"The context of a CGI stream (http_stream.c)."
mutable struct cgi_context{T} <: AbstractSfilter
    stream::IOSTREAM                                # original stream
    cgi_stream::Union{Nothing, IOSTREAM}            # stream I'm handle of
    parent_encoding::IOENC                          # saved encoding of parent
    metadata::Union{Nothing, chunked_metadata{T}}   # chunked extensions support
    module_::Union{Nothing, module_t{T}}            # calling module
    hook::Union{Nothing, record{T}}                 # hook called on action
    request::Union{Nothing, record{T}}              # associated request term
    header::Union{Nothing, record{T}}               # associated reply header term
    transfer_encoding::T                            # current transfer encoding
    connection::Union{Nothing, T}                   # keep alive?
    method::T                                       # method of the request
    state::cgi_state                                # current state
    data_offset::Int                                # start of real data
    data::Vector{UInt8}                             # buffered data
    datasize::Int                                   # number of bytes buffered
    dataallocated::Int                              # number of bytes allocated
    chunked_written::Int                            # number of bytes written in chunked encoding
    id::Int64                                       # identifier
    magic::UInt32                                   # CGI_MAGIC
    gd::PL_global_data{T}
    ld::PL_local_data{T}
end

# PORT: cgi_stream.c alloc_cgi_context
# DIVERGES: (1); what upstream leaves zero is `nothing`, 0 or the atom `none`; `pl_cgi_open` sets the rest.
"A new context over the stream `s` (cgi_stream.c)."
function alloc_cgi_context(
    gd::PL_global_data{T}, ld::PL_local_data{T}, s::IOSTREAM
)::cgi_context{T} where {T}
    none = mk_sym(T, :none)
    return cgi_context{T}(
        s, nothing, s.encoding, nothing, nothing, nothing, nothing, nothing, none, nothing,
        none, CGI_HDR, 0, UInt8[], 0, 0, 0, Int64(0), CGI_MAGIC, gd, ld
    )
end

# PORT: cgi_stream.c free_cgi_context
# DIVERGES: (1); the buffer is the garbage collector's.
"Unlink the context from the original stream and erase its records: 0, or -1 when releasing the stream fails (cgi_stream.c)."
function free_cgi_context(ld::PL_local_data{T}, ctx::cgi_context{T})::Int where {T}
    rc = 0
    if ctx.stream.upstream !== nothing
        Sset_filter(ctx.stream, nothing)
    else
        PL_release_stream(ld, ctx.stream) || (rc = -1)
    end
    ctx.data = UInt8[]
    hook = ctx.hook
    hook === nothing || PL_erase(ld, hook)
    request = ctx.request
    request === nothing || PL_erase(ld, request)
    header = ctx.header
    header === nothing || PL_erase(ld, header)
    conn = ctx.connection
    conn === nothing || PL_unregister_atom(ld, conn)
    free_chunked_metadata(ld, ctx.metadata)
    ctx.magic = UInt32(0)
    return rc
end

# PORT: cgi_stream.c grow_data_buffer
# DIVERGES: a failing allocation is an exception of the host, so the result is always 0.
"Make the buffer hold at least `size` bytes, doubling its size (cgi_stream.c)."
function grow_data_buffer(ctx::cgi_context, size::Int)::Int
    newsize = ctx.dataallocated == 0 ? Int(SIO_BUFSIZE) : ctx.dataallocated
    while newsize < size
        newsize *= 2
    end
    resize!(ctx.data, newsize)
    ctx.dataallocated = newsize
    return 0
end

# PORT: cgi_stream.c silent_release_stream
"Release `s`, dropping the exception of a failing release (cgi_stream.c)."
function silent_release_stream(ld::PL_local_data, s::IOSTREAM)::Nothing
    PL_release_stream(ld, s) || PL_clear_exception(ld)
    return nothing
end

# PORT: cgi_stream.c get_cgi_stream
# DIVERGES: returns the stream and its context, or `nothing` with the error raised.
"The acquired CGI stream `t` denotes and its context (cgi_stream.c)."
function get_cgi_stream(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Tuple{IOSTREAM, cgi_context{T}}} where {T}
    s = PL_get_stream_handle(ld, t)
    s === nothing && return nothing
    ref = s.filter
    if s.functions == Sfilterfunctions && ref !== nothing
        ctx = ref[]
        ctx isa cgi_context{T} && return (s, ctx)
    end
    silent_release_stream(ld, s)
    PL_type_error(ld, "cgi_stream", t)
    return nothing
end

# PORT: cgi_stream.c unify_record
"Unify `t` with the recorded term `r`; false without a record (cgi_stream.c)."
function unify_record(
    ld::PL_local_data{T}, t::term_t, r::Union{Nothing, record{T}}
)::Bool where {T}
    r === nothing && return false
    t2 = PL_new_term_ref(ld)
    PL_recorded(ld, r, t2)
    return PL_unify(ld, t, t2)
end

# PORT: cgi_stream.c is_cgi_stream as pl_is_cgi_stream1_va
# (PL_register_foreign("is_cgi_stream", 1, is_cgi_stream, 0))
# DIVERGES: (1), (2).
"`is_cgi_stream(@Stream)` (cgi_stream.c)."
function pl_is_cgi_stream1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    s = PL_get_stream_handle(ld, PL__t0)
    s === nothing && return FFALSE
    ref = s.filter
    rc = s.functions == Sfilterfunctions && ref !== nothing && ref[] isa cgi_context{T}
    silent_release_stream(ld, s)
    return rc ? FTRUE : FFALSE
end

# PORT: cgi_stream.c cgi_property as pl_cgi_property2_va
# (PL_register_foreign("cgi_property", 2, cgi_property, 0))
# DIVERGES: (2), (3).
"`cgi_property(+Stream, ?Property)` for one property `Name(Value)` (cgi_stream.c)."
function pl_cgi_property2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    prop = PL__t0 + 1
    arg = PL_new_term_ref(ld)
    sc = get_cgi_stream(ld, PL__t0)
    sc === nothing && return FFALSE
    s, ctx = sc
    rc = cgi_property_value(ld, ctx, prop, arg)
    silent_release_stream(ld, s)
    return rc ? FTRUE : FFALSE
end

# ORIGINAL (S13H3): the body of `cgi_property` between `get_cgi_stream` and its `out:` label.
"Unify `arg` with the value of the property `prop` of `ctx`."
function cgi_property_value(
    ld::PL_local_data{T}, ctx::cgi_context{T}, prop::term_t, arg::term_t
)::Bool where {T}
    na = PL_get_name_arity(ld, prop)
    (na === nothing || na[2] != 1) && return PL_type_error(ld, "cgi_property", prop)
    name = na[1]
    _PL_get_arg(ld, 1, prop, arg)
    if _sym_is(name, :request)
        r = ctx.request
        return r === nothing ? PL_unify_nil(ld, arg) : unify_record(ld, arg, r)
    elseif _sym_is(name, :header)
        r = ctx.header
        return r === nothing ? PL_unify_nil(ld, arg) : unify_record(ld, arg, r)
    elseif _sym_is(name, :id)
        return PL_unify_int64(ld, arg, ctx.id)
    elseif _sym_is(name, :client)
        return PL_unify_stream(ld, arg, ctx.stream)
    elseif _sym_is(name, :transfer_encoding)
        return PL_unify_atom(ld, arg, ctx.transfer_encoding)
    elseif _sym_is(name, :connection)
        conn = ctx.connection
        return PL_unify_atom(ld, arg, conn === nothing ? mk_sym(T, :close) : conn)
    elseif _sym_is(name, :content_length)
        if _sym_is(ctx.transfer_encoding, :chunked)
            return PL_unify_int64(ld, arg, Int64(ctx.chunked_written))
        end
        return PL_unify_int64(ld, arg, Int64(ctx.datasize - ctx.data_offset))
    elseif _sym_is(name, :header_codes)
        len = ctx.data_offset > 0 ? ctx.data_offset : ctx.datasize     # else: incomplete header
        return PL_unify_chars(ld, arg, PL_CODE_LIST, len, ctx.data)
    elseif _sym_is(name, :state)
        state = if ctx.state == CGI_HDR
            mk_sym(T, :header)
        elseif ctx.state == CGI_DATA
            mk_sym(T, :data)
        else
            mk_sym(T, :discarded)
        end
        return PL_unify_atom(ld, arg, state)
    end
    return PL_existence_error(ld, "cgi_property", prop)
end

# PORT: cgi_stream.c set_term
# DIVERGES: takes the old record and returns the new one, which the caller stores.
"Erase the record `r` and record the term `t` in its place (cgi_stream.c)."
function set_term(
    ld::PL_local_data{T}, r::Union{Nothing, record{T}}, t::term_t
)::record{T} where {T}
    r === nothing || PL_erase(ld, r)
    return PL_record(ld, t)
end

# PORT: cgi_stream.c set_atom
# DIVERGES: the field is `ctx.connection`, upstream's only use of the pointer.
"Set the connection of `ctx` to the atom `t` (cgi_stream.c)."
function set_atom(ld::PL_local_data{T}, ctx::cgi_context{T}, t::term_t)::Bool where {T}
    new = PL_get_atom(ld, t)
    new === nothing && return PL_type_error(ld, "atom", t)
    old = ctx.connection
    if old === nothing || compareStandard(old, new, true) != CMP_EQUAL
        old === nothing || PL_unregister_atom(ld, old)
        ctx.connection = new
        PL_register_atom(ld, new)
    end
    return true
end

# PORT: cgi_stream.c cgi_set as pl_cgi_set2_va
# (PL_register_foreign("cgi_set", 2, cgi_set, 0))
# DIVERGES: (2), (3).
"`cgi_set(+Stream, +Property)` (cgi_stream.c)."
function pl_cgi_set2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    prop = PL__t0 + 1
    arg = PL_new_term_ref(ld)
    sc = get_cgi_stream(ld, PL__t0)
    sc === nothing && return FFALSE
    s, ctx = sc
    rc = cgi_set_value(ld, ctx, prop, arg)
    silent_release_stream(ld, s)
    return rc ? FTRUE : FFALSE
end

# ORIGINAL (S13H3): the body of `cgi_set` between `get_cgi_stream` and its `out:` label.
"Set the property `prop` of `ctx`; `arg` is a scratch term reference."
function cgi_set_value(
    ld::PL_local_data{T}, ctx::cgi_context{T}, prop::term_t, arg::term_t
)::Bool where {T}
    na = PL_get_name_arity(ld, prop)
    (na === nothing || na[2] != 1) && return PL_type_error(ld, "cgi_property", prop)
    name = na[1]
    _PL_get_arg(ld, 1, prop, arg)
    if _sym_is(name, :request)
        ctx.request = set_term(ld, ctx.request, arg)
    elseif _sym_is(name, :header)
        ctx.header = set_term(ld, ctx.header, arg)
    elseif _sym_is(name, :connection)
        return set_atom(ld, ctx, arg)
    elseif _sym_is(name, :transfer_encoding)
        enc = PL_get_atom_ex(ld, arg)
        enc === nothing && return false
        if compareStandard(ctx.transfer_encoding, enc, true) != CMP_EQUAL
            if _sym_is(enc, :chunked)
                ctx.transfer_encoding = enc
                return start_chunked_encoding(ld, ctx)
            elseif _sym_is(enc, :event_stream)
                ctx.transfer_encoding = enc
                return call_hook(ld, ctx, mk_sym(T, :send_header))
            else
                return PL_domain_error(ld, "transfer_encoding", arg)
            end
        end
    else
        return PL_existence_error(ld, "cgi_property", prop)
    end
    return true
end

# PORT: cgi_stream.c cgi_discard as pl_cgi_discard1_va
# (PL_register_foreign("cgi_discard", 1, cgi_discard, 0))
# DIVERGES: (2).
"`cgi_discard(+Stream)`: drop what was written and refuse further output (cgi_stream.c)."
function pl_cgi_discard1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    sc = get_cgi_stream(ld, PL__t0)
    sc === nothing && return FFALSE
    s, ctx = sc
    ctx.state = CGI_DISCARDED
    out = ctx.cgi_stream::IOSTREAM
    out.bufp = out.buffer                       # empty buffer to avoid write
    silent_release_stream(ld, s)
    return FTRUE
end

# PORT: cgi_stream.c set_stream_error
# DIVERGES: (1).
"Record on the CGI stream why the hook did not succeed (cgi_stream.c)."
function set_stream_error(
    ld::PL_local_data{T}, ctx::cgi_context{T}, event::T, qid::Int
)::Nothing where {T}
    out = ctx.cgi_stream::IOSTREAM
    ex = PL_exception(ld, qid)
    if ex != 0
        Sset_exception(ld, out, ex)
    else
        Sseterr(out, SIO_WARN, string("CGI Hook ", sym_text(event), " failed"))
    end
    return nothing
end

# PORT: cgi_stream.c call_hook
# DIVERGES: (1), (3).
"Call the hook as `call(Hook, Event, Stream)`; false, the error on the stream, when it does not succeed (cgi_stream.c)."
function call_hook(
    ld::PL_local_data{T}, ctx::cgi_context{T}, event::T
)::Bool where {T}
    gd = ctx.gd
    fid = PL_open_foreign_frame(ld)
    if fid != 0
        av = PL_new_term_refs(ld, 3)
        PL_recorded(ld, ctx.hook::record{T}, av + 0)
        PL_put_atom(ld, av + 1, event)
        PL_unify_stream(ld, av + 2, ctx.cgi_stream::IOSTREAM)
        call3 = PL_predicate(ld, "call", 3, "system")
        qid = PL_open_query(gd, ld, ctx.module_, UInt32(PL_Q_CATCH_EXCEPTION), call3, av)
        if PL_next_solution(gd, ld, qid) == 0
            set_stream_error(ld, ctx, event, qid)
            PL_cut_query(ld, qid)
            PL_close_foreign_frame(ld, fid)
            return false
        end
        PL_close_query(ld, qid)
        PL_discard_foreign_frame(ld, fid)
    else
        set_stream_error(ld, ctx, event, 0)
        return false
    end
    return true
end

# PORT: cgi_stream.c cgi_write_chunk
# DIVERGES: (1); `buf` is `mem` from the index `from`.
"Write a chunk, keeping count for `content_length` and the statistics (cgi_stream.c)."
function cgi_write_chunk(
    ld::PL_local_data{T}, ctx::cgi_context{T}, mem::Vector{UInt8}, from::Int, size::Int
)::Int where {T}
    rc = chunked_write_chunk(ld, ctx.stream, ctx.metadata, mem, from, size)

    rc > 0 && (ctx.chunked_written += rc)

    return rc
end

# PORT: cgi_stream.c start_chunked_encoding
# DIVERGES: (1).
"Send the header and then, as a first chunk, the data already buffered (cgi_stream.c)."
function start_chunked_encoding(
    ld::PL_local_data{T}, ctx::cgi_context{T}
)::Bool where {T}
    call_hook(ld, ctx, mk_sym(T, :send_header)) || return false
    if ctx.datasize > ctx.data_offset
        rc = cgi_write_chunk(
            ld, ctx, ctx.data, ctx.data_offset + 1, ctx.datasize - ctx.data_offset
        )
        rc == -1 && return false
    end
    return true
end

# PORT: cgi_stream.c find_data
# DIVERGES: `(size_t)-1` is -1.
"The offset just after the empty line that ends the header, searching from offset `start`; else -1 (cgi_stream.c)."
function find_data(ctx::cgi_context, start::Int)::Int
    data = ctx.data
    e = ctx.datasize - 2                        # offsets count from 0, `data` from 1
    for s in start:e
        if data[s + 1] == UInt8('\r') && data[s + 2] == UInt8('\n') && s <= e - 2 &&
            data[s + 3] == UInt8('\r') && data[s + 4] == UInt8('\n')
            return s + 4
        end
        data[s + 1] == UInt8('\n') && data[s + 2] == UInt8('\n') && return s + 2
    end
    return -1
end

# PORT: cgi_stream.c cgi_write as Sfilter_write
# DIVERGES: (1).
"Buffer the header, call the hook when it is complete, and pass the data on as the transfer encoding says (cgi_stream.c)."
function Sfilter_write(
    ctx::cgi_context{T}, mem::Vector{UInt8}, from::Int, size::Int
)::Int where {T}
    ld = _callback_ld(ctx.gd, ctx.ld)

    ctx.gd.http_debuglevel >= 1 &&
        Sdprintf(Serror(ld)::IOSTREAM, "cgi_write(%ld bytes)\n", Int64(size))

    if ctx.state == CGI_DISCARDED
        Sseterr(ctx.cgi_stream::IOSTREAM, SIO_FERR, "CGI stream was discarded")
        return -1
    end

    if _sym_is(ctx.transfer_encoding, :chunked)
        return cgi_write_chunk(ld, ctx, mem, from, size)
    elseif _sym_is(ctx.transfer_encoding, :event_stream)
        written = Sfwrite(mem, from, 1, size, ctx.stream)
        Sflush(ctx.stream) < 0 && return -1
        return written
    end
    osize = ctx.datasize

    if ctx.state == CGI_HDR || !_sym_is(ctx.method, :head)
        if osize + size > ctx.dataallocated
            grow_data_buffer(ctx, osize + size) < 0 && return -1       # no memory
        end
        copyto!(ctx.data, osize + 1, mem, from, size)
    end

    ctx.datasize = osize + size
    osize = osize > 4 ? osize - 4 : 0           # 4 is max size of the separator

    if ctx.state == CGI_HDR
        dstart = find_data(ctx, osize)
        if dstart != -1
            @assert dstart <= ctx.datasize
            ctx.data_offset = dstart
            ctx.state = CGI_DATA
            if !call_hook(ld, ctx, mk_sym(T, :header))
                ctx.state = CGI_DISCARDED
                return -1                       # TBD: pass error kindly
            end
            out = ctx.cgi_stream::IOSTREAM
            out.flags &= ~(SIO_FBUF | SIO_LBUF | SIO_NBUF)
            out.flags |= SIO_FBUF
        end
    end

    return size
end

# PORT: cgi_stream.c cgi_control as Sfilter_control
# DIVERGES: (1).
"Answer a flush and a change of encoding; pass every other action to the original stream (cgi_stream.c)."
function Sfilter_control(ctx::cgi_context, op::Int, arg)::Int
    orig = ctx.stream
    if ctx.magic != CGI_MAGIC || orig.magic != SIO_MAGIC
        ctx.gd.http_debuglevel >= 1 && Sdprintf(
            Serror(_callback_ld(ctx.gd, ctx.ld))::IOSTREAM,
            "OOPS: cgi_control(%d): invalid handle\n", Int64(op)
        )
        Base.Libc.errno(Base.Libc.EINVAL)
        return -1
    end
    (op == SIO_FLUSHOUTPUT || op == SIO_SETENCODING) && return 0   # allow switching encoding
    rc = S_control(orig, op, arg)
    return rc == SCONTROL_NONE ? -1 : rc
end

# PORT: cgi_stream.c update_sent
# DIVERGES: (4).
"Add what this stream sent to the byte count of the database (cgi_stream.c)."
function update_sent(ctx::cgi_context{T})::Nothing where {T}
    gd = ctx.gd
    lock(gd.http_cgi_mutex)
    try
        if _sym_is(ctx.transfer_encoding, :chunked)
            gd.http_cgi_bytes_sent += ctx.chunked_written
        else
            gd.http_cgi_bytes_sent += ctx.datasize - ctx.data_offset
        end
    finally
        unlock(gd.http_cgi_mutex)
    end
    return nothing
end

# PORT: cgi_stream.c cgi_close as Sfilter_close
# DIVERGES: (1).
"End the reply: the trailer, or the header and the buffered data, then the `close` hook (cgi_stream.c)."
function Sfilter_close(ctx::cgi_context{T})::Int where {T}
    rc = 0
    ld = _callback_ld(ctx.gd, ctx.ld)

    ctx.gd.http_debuglevel >= 1 && Sdprintf(Serror(ld)::IOSTREAM, "cgi_close()\n")

    if ctx.state == CGI_DATA
        if _sym_is(ctx.transfer_encoding, :chunked)
            rc = chunked_write_trailer(ld, ctx.stream, ctx.metadata)
        elseif _sym_is(ctx.transfer_encoding, :event_stream)
            # headers were sent when the encoding was selected, each write was flushed
        else
            rc = cgi_send_buffered(ld, ctx)
        end
    end

    if rc == 0 && ctx.state != CGI_DISCARDED &&
        !call_hook(ld, ctx, mk_sym(T, :close))  # what if we had no header so far?
        rc = -1                                 # TBD: pass error kindly
    end

    update_sent(ctx)
    ctx.stream.encoding = ctx.parent_encoding
    free_cgi_context(ld, ctx) < 0 && (rc = -1)
    return rc
end

# ORIGINAL (S13H3): the last arm of `cgi_close`'s `case CGI_DATA`, each `break` a return.
"Send the header through the hook and then the buffered data: 0 or -1."
function cgi_send_buffered(ld::PL_local_data{T}, ctx::cgi_context{T})::Int where {T}
    clen = ctx.datasize - ctx.data_offset
    call_hook(ld, ctx, mk_sym(T, :send_header)) || return -1
    if !_sym_is(ctx.method, :head)
        Sfwrite(ctx.data, ctx.data_offset + 1, 1, clen, ctx.stream) != clen && return -1
    end
    Sflush(ctx.stream) < 0 && return -1
    return 0
end

# PORT: cgi_stream.c request_method
"The method of the `method(Method)` element of the request list, else `get` (cgi_stream.c)."
function request_method(ld::PL_local_data{T}, request::term_t)::T where {T}
    tail = PL_copy_term_ref(ld, request)
    head = PL_new_term_ref(ld)
    while PL_get_list(ld, tail, head, tail)
        if PL_is_functor(ld, head, mk_sym(T, :method), 1)
            _PL_get_arg(ld, 1, head, head)
            a = PL_get_atom(ld, head)
            a === nothing || return a
        end
    end
    return mk_sym(T, :get)
end

# PORT: cgi_stream.c CGI_COPY_FLAGS
"The flags a CGI stream takes over from the original stream."
const CGI_COPY_FLAGS = SIO_OUTPUT | SIO_TEXT | SIO_REPXML | SIO_REPPL | SIO_RECORDPOS

# PORT: cgi_stream.c cgi_options
"The options of `cgi_open/4` (cgi_stream.c)."
const cgi_options = (PL_option_t(:request, OPT_TERM),)

# PORT: cgi_stream.c pl_cgi_open as pl_cgi_open4_va
# (PL_register_foreign("cgi_open", 4, pl_cgi_open, PL_FA_TRANSPARENT))
# DIVERGES: (1), (2), (4).
"`cgi_open(+OutStream, -CgiStream, :Hook, +Options)` (cgi_stream.c)."
function pl_cgi_open4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    org = PL__t0
    new = PL__t0 + 1
    closure = PL__t0 + 2
    options = PL__t0 + 3
    hook = PL_new_term_ref(ld)
    request = nothing
    method = mk_sym(T, :get)

    ok, m = PL_strip_module(gd, ld, closure, 0, hook)
    ok || return FFALSE
    if !PL_is_callable(ld, hook)
        PL_type_error(ld, "callable", closure)
        return FFALSE
    end
    values = PL_scan_options(
        ld, options, OPT_UNKNOWN_ERROR, "cgi_open_option", cgi_options
    )
    values === nothing && return FFALSE
    req = values[1]
    if req !== nothing
        request = PL_record(ld, req::Int)
        method = request_method(ld, req::Int)
    end
    s = PL_get_stream_handle(ld, org)
    if s === nothing
        request === nothing || PL_erase(ld, request)
        return FFALSE                           # Error
    end
    if (s.flags & SIO_OUTPUT) == 0              # only allow output stream
        silent_release_stream(ld, s)
        request === nothing || PL_erase(ld, request)
        PL_permission_error(ld, "stream", "write", org)
        return FFALSE
    end

    ctx = alloc_cgi_context(gd, ld, s)
    ctx.hook = PL_record(ld, hook)
    ctx.module_ = gd.modules[m]
    ctx.request = request
    ctx.transfer_encoding = mk_sym(T, :none)
    ctx.method = method
    s2 = Snew(ctx, (s.flags & CGI_COPY_FLAGS) | SIO_LBUF, Sfilterfunctions)
    s2.encoding = ENC_ASCII                     # header is ASCII only
    s2.newline = SIO_NL_POSIX
    ctx.parent_encoding = s.encoding
    s.encoding = ENC_OCTET
    ctx.cgi_stream = s2
    if PL_unify_stream(ld, new, s2)
        Sset_filter(s, s2)
        silent_release_stream(ld, s)
        lock(gd.http_cgi_mutex)
        try
            ctx.id = (gd.http_cgi_current_id += 1)
        finally
            unlock(gd.http_cgi_mutex)
        end
        return FTRUE
    end

    ctx.state = CGI_DISCARDED                   # close without output or hooks;
    Sclose(s2, ld)                              # this restores and releases s
    PL_uninstantiation_error(ld, new)
    return FFALSE
end

# PORT: cgi_stream.c cgi_statistics as pl_cgi_statistics2_va
# (PL_register_foreign("cgi_statistics_", 2, cgi_statistics, 0))
# DIVERGES: (2), (4).
"`cgi_statistics_(-Count, -Bytes)`: the streams opened and the bytes sent (cgi_stream.c)."
function pl_cgi_statistics2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    rc =
        PL_unify_int64(ld, PL__t0, Int64(gd.http_cgi_current_id)) &&
        PL_unify_int64(ld, PL__t0 + 1, Int64(gd.http_cgi_bytes_sent))
    return rc ? FTRUE : FFALSE
end

# PORT: cgi_stream.c install_cgi_stream as cgi_stream_extension
# DIVERGES: (2), (3).
"cgi_stream.c's registration table."
const cgi_stream_extension = (
    PL_extension("cgi_open", 4, pl_cgi_open4_va, PL_FA_VARARGS | PL_FA_TRANSPARENT),
    PL_extension("is_cgi_stream", 1, pl_is_cgi_stream1_va, PL_FA_VARARGS),
    PL_extension("cgi_property", 2, pl_cgi_property2_va, PL_FA_VARARGS),
    PL_extension("cgi_set", 2, pl_cgi_set2_va, PL_FA_VARARGS),
    PL_extension("cgi_discard", 1, pl_cgi_discard1_va, PL_FA_VARARGS),
    PL_extension("cgi_statistics_", 2, pl_cgi_statistics2_va, PL_FA_VARARGS)
)

# PORT: cgi_stream.c install_cgi_stream
# DIVERGES: (2) binds each predicate into `m` at `_EXT_CGI_STREAM_FIRST + k` (src/pl-ext.jl).
"Register the predicates of cgi_stream.c in the module `m`."
function install_cgi_stream(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(cgi_stream_extension)
        bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_CGI_STREAM_FIRST + k, e.flags
        )
    end
    return nothing
end
