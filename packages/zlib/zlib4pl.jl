# UPSTREAM: swipl-devel packages/zlib/zlib4pl.c @ 9f4be6fe8c63
# CLASS: code
# COPYRIGHT: Copyright (c)  2006-2015, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
#
# S13ZY: the foreign library `zlib4pl` of packages/zlib: the stream filter (`zread`, `zwrite4`, `zclose`, `zcontrol`),
# `zopen/3`, `zdebug/1` and `install_zlib4pl`, loaded by `use_foreign_library(foreign(zlib4pl))` of zlib.pl. The typed
# `ccall` wrappers of libz (Zlib_jll) and the `z_stream`/`gz_header` records are src/zlib4pl.jl, shared with the zip port;
# its DIVERGES 1-4 apply here.
#
# DIVERGES (numbered after the four of src/zlib4pl.jl):
#   5. THE RECORD. upstream's `IOFUNCTIONS zfunctions` table and the C context `z_context` are one Julia type, `ZContext{T}` (an
#      `AbstractSfilter`): the callbacks are the methods `Sfilter_read/write/close/control` on it. `zstate` and `zhead` (embedded structs in C)
#      are the `Ptr{Cvoid}` of the calloc'ed records of src/zlib4pl.jl (DIVERGES 2): allocated by `alloc_zcontext`, freed (and set to NULL) by
#      `free_zcontext`, which is also upstream's `PL_free(ctx)`. `zformat` is four `Int` constants `Z_F_*` (a new `@enum` would need an `_enum_hash`
#      manifest entry), `close_parent`, `initialized` and `z_stream_end` are `Bool` (C `int` used as a flag), `multi_part` an `Int`
#      (0, 1 or -1: it has three values). `ld` is the local data the close hook needs (as `HashContext`, DIVERGES 5 of src/pl-hashstream.jl).
#   6. THE BUFFERS. the C callbacks get `char *buf, size_t size`; the kernel's get the array and the index (`mem`, `from`, `size`). zwrite4's
#      `zwrite4(handle, NULL, 0, flush)` of `zcontrol` and `zclose` is `zwrite4(ctx, UInt8[], 1, 0, flush)`: `next_in` is NULL when `size` is 0.
#      The output scratch `Bytef buffer[SIO_BUFSIZE]` is a local `Vector{UInt8}`; `Sfwrite(buffer, 1, n, ctx->stream)` writes its first `n` bytes.
#   7. THE INPUT POINTER. C keeps `zstate.next_in` pointing INTO the parent's buffer across calls, and `sync_stream` sets
#      `parent->bufp = next_in`. A Julia vector may move: the record holds the vector (`in_mem`, `parent.mem` as it was when the input was
#      fetched) and the index `next_in` in it (0: NULL), and `zread` gives zlib the pointer at every entry, under `GC.@preserve`.
#      Where C's pointer is NULL (a parent at end of file before the first fetch) or points into a buffer the parent has replaced
#      since, C sets `parent->bufp` to that pointer (undefined); here `bufp` stays.
#   8. `Sdprintf` writes to the engine's `Serror` (src/os/pl-stream.jl). A NULL `zstream` (a record not yet attached to its stream, C
#      would dereference it) makes `Sseterr` a no-op.
#   9. THE GOTOS. `again:` and `end_seen:` of `zread` are a `while true` with `continue` and an `end_seen` flag; control flow and the order of
#      the tests are the C's. The two tail calls `return zread(handle, buf, size)` of the C are `continue`.
#  10. THE CONTROL. `zcontrol`'s default arm asks the parent's control function through `S_control`, whose `SCONTROL_NONE` is
#      upstream's NULL `control` (-1).

# PORT: zlib4pl.c debuglevel as zlib_debuglevel
# (upstream line 41)
# DIVERGES: a `Ref`; `DEBUG(n, g)` is `zlib_debuglevel[] >= n && g`.
# The `zdebug/1` level (zlib4pl.c `static int debuglevel`).
const zlib_debuglevel = Ref{Int}(0)

# PORT: zlib4pl.c BUFSIZE as Z_BUFSIZE
# (upstream lines 62)
"The scratch size of `zwrite4` (zlib4pl.c `BUFSIZE` = `SIO_BUFSIZE`)."
const Z_BUFSIZE = SIO_BUFSIZE

# PORT: zlib4pl.c zformat as Z_F_UNKNOWN
# (upstream lines 64-69)
# DIVERGES: 5. constants, not an `enum`.
"zlib4pl.c `F_UNKNOWN`: an input stream's format is detected (gzip or zlib) from the data."
const Z_F_UNKNOWN = 0
"zlib4pl.c `F_GZIP`."
const Z_F_GZIP = 1
"zlib4pl.c `F_DEFLATE`: the zlib wrapper."
const Z_F_DEFLATE = 2
"zlib4pl.c `F_RAW_DEFLATE`."
const Z_F_RAW_DEFLATE = 3

# PORT: zlib4pl.c z_context as ZContext
# (upstream lines 71-81)
# DIVERGES: 5.
"The context of a zlib stream (zlib4pl.c `z_context`): the parent `stream`, the compressed stream `zstream`, the options, the flags, the format, the `z_stream` and `gz_header` records."
mutable struct ZContext{T} <: AbstractSfilter
    stream::IOSTREAM                    # Original stream
    zstream::Union{Nothing, IOSTREAM}   # Compressed stream (I'm handle of)
    close_parent::Bool                  # close parent on close
    initialized::Bool                   # did inflateInit()?
    multi_part::Int                     # Multipart gzip file
    z_stream_end::Bool                  # Seen Z_STREAM_END
    format::Int                         # current format (Z_F_*)
    zstate::Ptr{Cvoid}                  # Zlib state (112 bytes, calloc'ed)
    zhead::Ptr{Cvoid}                   # Header (80 bytes, calloc'ed)
    in_mem::Vector{UInt8}               # the buffer zstate.next_in points into (DIVERGES 7)
    next_in::Int                        # its index in it, 0: NULL
    ld::PL_local_data{T}                # the engine of `PL_release_stream` and `Sdprintf`
end

# ORIGINAL (S13CLIBC3): the calls of `Sdprintf` in this file (DIVERGES 8).
_zdprintf(ctx::ZContext, fm::String, args::SvaArg...)::Int =
    Sdprintf(Serror(ctx.ld)::IOSTREAM, fm, args...)

# ORIGINAL (S13CLIBC3): the body of the two `DEBUG(2, {...})`: `title` and the `n` bytes of `mem` at `from`.
function _zdprintf_bytes(
    ctx::ZContext, title::String, mem::Vector{UInt8}, from::Int, n::Int
)::Nothing
    _zdprintf(ctx, title)
    for i in 0:(n - 1)
        _zdprintf(ctx, " 0x%02x", Int(mem[from + i]))
    end
    _zdprintf(ctx, "\n")
    return nothing
end

# PORT: zlib4pl.c alloc_zcontext
# (upstream lines 84-93)
# DIVERGES: 5. `PL_malloc` + `memset` are the record constructor and Z1's `calloc`ed records.
"A zeroed context over the parent `s`, `close_parent` true (zlib4pl.c)."
function alloc_zcontext(ld::PL_local_data{T}, s::IOSTREAM)::ZContext{T} where {T}
    return ZContext{T}(
        s, nothing, true, false, 0, false, Z_F_UNKNOWN, z_stream_alloc(), gz_header_alloc(),
        UInt8[], 0, ld
    )
end

# PORT: zlib4pl.c free_zcontext
# (upstream lines 96-104)
# DIVERGES: 5. `PL_free(ctx)` frees the two records and leaves NULL in the context (a second call frees nothing).
"Unlink the filter from its parent, or release the parent, and free the records (zlib4pl.c)."
function free_zcontext(ctx::ZContext)::Nothing
    if ctx.stream.upstream !== nothing
        Sset_filter(ctx.stream, nothing)
    else
        # A dynamic call: a stream's close reaches this without the term type of `ctx`, and a direct call would make inference go through the kernel without it.
        Base.invokelatest(PL_release_stream, ctx.ld, ctx.stream)::Bool
    end
    if ctx.zstate != C_NULL
        z_stream_free(ctx.zstate)
        ctx.zstate = C_NULL
    end
    if ctx.zhead != C_NULL
        gz_header_free(ctx.zhead)
        ctx.zhead = C_NULL
    end
    return nothing
end

# zlib4pl.c zread
# (upstream lines 166: memset(&ctx->zhead, 0, sizeof(ctx->zhead)))
"Zero the `gz_header` record `head`."
function gz_header_zero!(head::Ptr{Cvoid})::Nothing
    fill!(unsafe_wrap(Vector{UInt8}, Ptr{UInt8}(head), GZ_HEADER_SIZE), 0x00)
    return nothing
end

# PORT: zlib4pl.c sync_stream
# (upstream lines 111-121)
# DIVERGES: 7. `pm` is `ctx.in_mem`, preserved by the caller.
"Make the parent's `bufp` (and its byte position) follow the `next_in` of the inflater (zlib4pl.c)."
function sync_stream(ctx::ZContext, pm::Vector{UInt8})::Nothing
    ctx.next_in == 0 && return nothing                      # next_in is NULL
    parent = ctx.stream
    ctx.next_in = Int(z_stream_next_in(ctx.zstate)) - Int(pointer(pm)) + 1
    parent.mem === pm || return nothing                     # the parent has another buffer
    pos = parent.position
    if pos !== nothing
        bytes = ctx.next_in - parent.bufp
        pos.byteno += bytes
    end

    parent.bufp = ctx.next_in
    return nothing
end

# the `Sseterr(ctx->zstream, SIO_FERR, msg)` of zread
# DIVERGES: 8 (a NULL `zstream`).
function _zseterr(ctx::ZContext, msg::String)::Nothing
    zs = ctx.zstream
    zs === nothing || Sseterr(zs, SIO_FERR, msg)
    return nothing
end

# zlib4pl.c zread
# (upstream lines 158-176: the `initialized == false` arm)
# SYNC: 10.1.21 8089c9e: the result is that of `inflateInit*`; a failing `inflateGetHeader` does not change it.
"Start the inflater for `ctx.format`: the result of its `inflateInit*` call (zlib4pl.c)."
function _zread_init(ctx::ZContext)::Cint
    zs = ctx.zstate
    fmt = ctx.format
    if fmt == Z_F_GZIP
        return zlib_inflate_init2!(zs, Cint(MAX_WBITS + 16))
    elseif fmt == Z_F_DEFLATE
        return zlib_inflate_init!(zs)
    elseif fmt == Z_F_RAW_DEFLATE
        return zlib_inflate_init2!(zs, Cint(-MAX_WBITS))
    end
    gz_header_zero!(ctx.zhead)
    rc = zlib_inflate_init2!(zs, Cint(MAX_WBITS + 32))
    if rc == Z_OK && zlib_inflate_get_header!(zs, ctx.zhead) != Z_OK
        _zdprintf(ctx, "inflateGetHeader() failed\n")
    end
    return rc
end

# ORIGINAL (S13CLIBC3): the `DEBUG(1, ...)` line of each error case of zread's switch.
function _zread_debug_error(ctx::ZContext, rc::Cint)::Nothing
    if rc == Z_NEED_DICT
        _zdprintf(ctx, "Z_NEED_DICT\n")
    elseif rc == Z_DATA_ERROR
        _zdprintf(ctx, "Z_DATA_ERROR\n")
    elseif rc == Z_STREAM_ERROR
        _zdprintf(ctx, "Z_STREAM_ERROR\n")
    elseif rc == Z_MEM_ERROR
        _zdprintf(ctx, "Z_MEM_ERROR\n")
    elseif rc == Z_BUF_ERROR
        _zdprintf(ctx, "Z_BUF_ERROR\n")
    else
        _zdprintf(ctx, "Inflate error: %d\n", Int(rc))
    end
    return nothing
end

# PORT: zlib4pl.c zread as Sfilter_read
# (upstream lines 124-258)
# SYNC: 10.1.21 8089c9e: `goto again` for the two recursive calls, and an inflater that does not start is a stream error.
# DIVERGES: 5, 6, 7, 8, 9.
"Read up to `size` decompressed bytes into `mem` at `from`: the count, 0 at end of file, -1 on error (zlib4pl.c `zread`)."
function Sfilter_read(ctx::ZContext, mem::Vector{UInt8}, from::Int, size::Int)::Int
    zs = ctx.zstate
    parent = ctx.stream
    while true                                              # again: (135)
        z_stream_set_next_out!(zs, pointer(mem, from))      # 136-137
        z_stream_set_avail_out!(zs, UInt32(size))
        end_seen = false

        if z_stream_avail_in(zs) == 0                       # 139
            if ctx.z_stream_end                             # 140-141
                end_seen = true
            elseif Sfeof(parent) == 0                       # 143
                ctx.in_mem = parent.mem                     # 144: next_in = ctx->stream->bufp (DIVERGES 7)
                ctx.next_in = parent.bufp
                z_stream_set_avail_in!(zs, UInt32(parent.limitp - parent.bufp))   # 145
                zlib_debuglevel[] >= 1 &&
                    _zdprintf(ctx, "Set avail_in to %d\n", Int(z_stream_avail_in(zs)))
                zlib_debuglevel[] >= 2 && _zdprintf_bytes(
                    ctx, "Received:", ctx.in_mem, ctx.next_in,
                    Int(z_stream_avail_in(zs))
                )
            end
        end

        if !end_seen
            zlib_debuglevel[] >= 1 &&
                _zdprintf(ctx, "Processing %d bytes\n", Int(z_stream_avail_in(zs)))

            pm = ctx.in_mem
            rc = GC.@preserve mem pm begin
                z_stream_set_next_in!(                      # DIVERGES 7
                    zs, ctx.next_in == 0 ? Ptr{UInt8}(C_NULL) : pointer(pm, ctx.next_in)
                )
                if !ctx.initialized                         # 158
                    irc = _zread_init(ctx)                  # 159-175
                    if irc != Z_OK
                        imsg = if irc == Z_MEM_ERROR
                            "zlib: not enough memory"
                        else
                            "zlib: initialization failed"
                        end
                        _zseterr(ctx, imsg)
                        return -1
                    end
                    ctx.initialized = true                  # 177
                    sync_stream(ctx, pm)                    # 178
                end
                r = zlib_inflate!(zs, Z_NO_FLUSH)           # 181
                sync_stream(ctx, pm)                        # 182
                r
            end

            if rc == Z_OK                                   # 185
                n = size - Int(z_stream_avail_out(zs))      # 186
                zlib_debuglevel[] >= 1 && _zdprintf(ctx, "inflate(): Z_OK: %zd bytes\n", n)
                n == 0 && zlib_debuglevel[] >= 1 &&
                    _zdprintf(ctx, "Not enough data to decode.  Retrying\n")
                n == 0 && continue                          # 190-198: not enough data to decode: goto again
                return n                                    # 201
            elseif rc == Z_STREAM_END                       # 203
                ctx.z_stream_end = true                     # 206
                end_seen = true                             # falls into end_seen:
            else
                zlib_debuglevel[] >= 1 && _zread_debug_error(ctx, rc)
                msg = if rc == Z_NEED_DICT                  # 230-233
                    "zlib: need dictionary"
                elseif rc == Z_DATA_ERROR                   # 234-237
                    "zlib: corrupt input data"
                elseif rc == Z_STREAM_ERROR                 # 238-241
                    "zlib: inconsistent state"
                elseif rc == Z_MEM_ERROR                    # 242-245
                    "zlib: not enough memory"
                elseif rc == Z_BUF_ERROR                    # 246-249
                    "zlib: unexpected end-of-file"
                else
                    nothing                                 # 250-251 default
                end
                zm = z_stream_msg(zs)                       # 253-254
                zm === nothing || (msg = zm)
                msg === nothing || _zseterr(ctx, msg)       # 255-256
                return -1                                   # 257
            end
        end

        # end_seen: (208)
        n = size - Int(z_stream_avail_out(zs))              # 209
        zlib_debuglevel[] >= 1 && _zdprintf(ctx, "Z_STREAM_END: %zd bytes\n", n)
        if n == 0 && ctx.multi_part != 0                    # 213
            ctx.multi_part == -1 && gz_header_done(ctx.zhead) < 0 && return n   # 214-216: default multi_part and deflate
            Sfeof(parent) != 0 && return n                  # 218-219
            zlib_debuglevel[] >= 1 &&
                _zdprintf(ctx, "Multi-part gzip stream; restarting\n")
            ctx.z_stream_end = false                        # 222
            ctx.initialized = false                         # 223: multiple zips
            zlib_inflate_end!(zs)                           # 224
            continue                                        # 225: goto again
        end
        return n                                            # 228
    end
end

# PORT: zlib4pl.c zwrite4
# (upstream lines 261-314)
# DIVERGES: 6.
"Compress the `size` bytes of `mem` at `from` with `flush` (`Z_NO_FLUSH`, `Z_SYNC_FLUSH`, `Z_FINISH`) and write the output to the parent: `size`, or -1 on error (zlib4pl.c)."
function zwrite4(ctx::ZContext, mem::Vector{UInt8}, from::Int, size::Int, flush::Cint)::Int
    zs = ctx.zstate
    buffer = Vector{UInt8}(undef, Z_BUFSIZE)                # 264
    loops = 0
    GC.@preserve mem buffer begin
        z_stream_set_next_in!(zs, size > 0 ? pointer(mem, from) : Ptr{UInt8}(C_NULL))   # 268
        z_stream_set_avail_in!(zs, UInt32(size))            # 269

        zlib_debuglevel[] >= 1 &&
            _zdprintf(ctx, "Compressing %d bytes\n", Int(z_stream_avail_in(zs)))
        while true                                          # 272
            loops += 1
            z_stream_set_next_out!(zs, pointer(buffer))     # 274
            z_stream_set_avail_out!(zs, UInt32(Z_BUFSIZE))  # 275

            rc = zlib_deflate!(zs, flush)                   # 277
            if rc == Z_OK || rc == Z_STREAM_END             # 278-279
                n = Z_BUFSIZE - Int(z_stream_avail_out(zs)) # 280

                zlib_debuglevel[] >= 1 && _zdprintf(
                    ctx, "[%d] Compressed (%s) to %zd bytes; left %d\n",
                    loops, rc == Z_OK ? "Z_OK" : "Z_STREAM_END",
                    n, Int(z_stream_avail_in(zs))
                )
                if n > 0                                    # 285
                    zlib_debuglevel[] >= 2 && _zdprintf_bytes(ctx, "Sending:", buffer, 1, n)

                    Sfwrite(buffer, 1, n, ctx.stream) != n && return -1   # 293-294
                end
            elseif rc == Z_BUF_ERROR                        # 299-301
                zlib_debuglevel[] >= 1 && _zdprintf(ctx, "zwrite4(): Z_BUF_ERROR\n")
            else                                            # 302-305 Z_STREAM_ERROR and default
                _zdprintf(ctx, "ERROR: zwrite(): %s\n", z_stream_msg(zs))
                return -1
            end
            # 307-308: while ( avail_in > 0 || (flush != Z_NO_FLUSH && rc == Z_OK) )
            (z_stream_avail_in(zs) > 0 || (flush != Z_NO_FLUSH && rc == Z_OK)) || break
        end
    end

    flush != Z_NO_FLUSH && Sflush(ctx.stream) < 0 && return -1   # 310-311
    return size                                             # 313
end

# PORT: zlib4pl.c zwrite as Sfilter_write
# (upstream lines 317-320)
# DIVERGES: 6.
"Compress and write the `size` bytes of `mem` at `from` (`zwrite4` with `Z_NO_FLUSH`): `size`, or -1 on error (zlib4pl.c)."
function Sfilter_write(ctx::ZContext, mem::Vector{UInt8}, from::Int, size::Int)::Int
    return zwrite4(ctx, mem, from, size, Z_NO_FLUSH)
end

# PORT: zlib4pl.c zcontrol as Sfilter_control
# (upstream lines 323-346)
# DIVERGES: 6, 10.
"Control: `SIO_FLUSHOUTPUT` is a sync flush, the encoding may be switched, everything else is the parent's (zlib4pl.c)."
function Sfilter_control(ctx::ZContext, op::Int, arg)::Int
    if op == SIO_FLUSHOUTPUT                                # 328
        zlib_debuglevel[] >= 1 && _zdprintf(ctx, "Flushing output\n")
        return zwrite4(ctx, UInt8[], 1, 0, Z_SYNC_FLUSH)    # 330
    elseif op == SIO_SETENCODING                            # 331
        return 0                                            # 332: allow switching encoding
    end
    parent = ctx.stream                                     # 334
    if parent.magic == SIO_MAGIC                            # 335
        rc = S_control(parent, op, arg)                     # 339-341: funcs->control, if any
        rc != SCONTROL_NONE && return rc
    end
    return -1                                               # 343
end

# PORT: zlib4pl.c zclose as Sfilter_close
# (upstream lines 349-395)
# DIVERGES: 5.
"Close the zlib stream: end the (de)compressor, finish the output, free the context, close the parent if asked to (zlib4pl.c)."
function Sfilter_close(ctx::ZContext)::Int
    parent = ctx.stream
    zlib_debuglevel[] >= 1 && _zdprintf(ctx, "zclose() ...\n")

    local rc::Int
    if (parent.flags & SIO_INPUT) != 0                      # 356
        if ctx.initialized                                  # 357
            rc = zlib_inflate_end!(ctx.zstate)              # 358
        else
            rc = Z_OK                                       # 360
        end
    else
        rc = zwrite4(ctx, UInt8[], 1, 0, Z_FINISH)          # 362: flush
        if rc == 0                                          # 363
            rc = zlib_deflate_end!(ctx.zstate)              # 364
        else
            zlib_deflate_end!(ctx.zstate)                   # 366
        end
    end

    if rc == Z_OK                                           # 370
        zlib_debuglevel[] >= 1 && _zdprintf(
            ctx, "%s(): Z_OK\n",
            (parent.flags & SIO_INPUT) != 0 ? "inflateEnd" : "deflateEnd"
        )
        if ctx.close_parent                                 # 374
            free_zcontext(ctx)                              # 376
            return Sclose(parent)                           # 377
        else
            free_zcontext(ctx)                              # 379
            return 0                                        # 380
        end
    end
    # 382-384: Z_STREAM_ERROR, Z_DATA_ERROR and the default
    if ctx.close_parent                                     # 385
        free_zcontext(ctx)                                  # 387
        Sclose(parent)                                      # 388
        return -1                                           # 389
    end
    free_zcontext(ctx)                                      # 392
    return -1                                               # 393
end

# DIVERGES (the registration and `zopen/3`):
#  11. VARARGS REGISTRATION on the static-extension route (see packages/clib/files.jl (2), (5)); the atoms of
#      `install_zlib4pl` (`gzip`, `deflate`, `raw_deflate`) are `mk_sym(T, :gzip)` and so on where they are compared.
#  12. THE OPTIONS. `PL_scan_options` returns the values (src/os/pl-option.jl DIVERGES): the C's `close_parent = true` and
#      `multi_part = -1` defaults apply to `nothing`; an `OPT_BOOL` given is `1` or `0` for `multi_part`.
#  13. THE NEW STREAM. `Snew` does not call `initStreamLocale` (src/os/pl-stream.jl, it needs the database): `pl_zopen`
#      calls it, as upstream's `Snew` does.

# PORT: zlib4pl.c COPY_FLAGS as ZLIB_COPY_FLAGS
# (upstream lines 412-415)
"The flags of the parent stream the zlib stream copies (zlib4pl.c `COPY_FLAGS`)."
const ZLIB_COPY_FLAGS =
    SIO_INPUT | SIO_OUTPUT | SIO_TEXT | SIO_REPXML | SIO_REPPL | SIO_RECORDPOS

# PORT: zlib4pl.c zopen_options as zopen_option_specs
# (upstream lines 417-423)
# (PL_OPTION("format", OPT_TERM), PL_OPTION("level", OPT_TERM), PL_OPTION("close_parent", OPT_BOOL), PL_OPTION("multi_part", OPT_BOOL))
const zopen_option_specs = (
    PL_option_t(:format, OPT_TERM), PL_option_t(:level, OPT_TERM),
    PL_option_t(:close_parent, OPT_BOOL), PL_option_t(:multi_part, OPT_BOOL)
)

# PORT: zlib4pl.c pl_zopen as pl_zopen3_va
# (upstream lines 425-480)
# DIVERGES: 12, 13.
"`zopen(+OrgStream, -ZStream, +Options)`: a (de)compressing filter stream on OrgStream; options `format`, `level`, `close_parent`, `multi_part` (zlib4pl.c)."
function pl_zopen3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    fmt = Z_F_UNKNOWN                                           # 426
    level = Int(Z_DEFAULT_COMPRESSION)                          # 427

    vals = PL_scan_options(ld, A3, 0, "zoption", zopen_option_specs)   # 436-438
    vals === nothing && return FFALSE
    fmt_opt = vals[1]
    level_opt = vals[2]
    cp = vals[3]
    close_parent = cp isa Bool ? cp : true                      # 429: true
    mp = vals[4]
    multi_part = mp isa Bool ? (mp ? 1 : 0) : -1                # 430: -1 (default)

    if fmt_opt isa Int                                          # 439
        a = PL_get_atom_ex(ld, fmt_opt)                         # 442
        a === nothing && return FFALSE
        k = sym_key(a)
        if k == sym_key(mk_sym(T, :gzip))                       # 444
            fmt = Z_F_GZIP
        elseif k == sym_key(mk_sym(T, :deflate))                # 446
            fmt = Z_F_DEFLATE
        elseif k == sym_key(mk_sym(T, :raw_deflate))            # 448
            fmt = Z_F_RAW_DEFLATE
        else
            PL_domain_error(ld, "compression_format", fmt_opt)  # 451
            return FFALSE
        end
    end
    if level_opt isa Int                                        # 453
        lv = PL_get_integer_ex(ld, level_opt)                   # 455
        lv === nothing && return FFALSE
        level = lv
        if level < 0 || level > 9                               # 457
            PL_domain_error(ld, "compression_level", level_opt) # 458
            return FFALSE
        end
    end

    s = PL_get_stream_handle(ld, A1)                            # 461
    s === nothing && return FFALSE                              # Error
    ctx = alloc_zcontext(ld, s)                                 # 463
    ctx.close_parent = close_parent
    ctx.multi_part = multi_part
    ctx.format = fmt
    if (s.flags & SIO_OUTPUT) != 0                              # 467
        rc = if fmt == Z_F_GZIP                                 # 469
            zlib_deflate_init2!(
                ctx.zstate, Cint(level), Z_DEFLATED, MAX_WBITS + Cint(16),
                MAX_MEM_LEVEL,
                Z_DEFAULT_STRATEGY
            )
        elseif fmt == Z_F_RAW_DEFLATE                           # 471
            zlib_deflate_init2!(
                ctx.zstate, Cint(level), Z_DEFLATED, -MAX_WBITS, MAX_MEM_LEVEL,
                Z_DEFAULT_STRATEGY
            )
        else
            zlib_deflate_init!(ctx.zstate, Cint(level))         # 473
        end

        if rc != Z_OK                                           # 476
            free_zcontext(ctx)
            return FFALSE                                       # TBD: Error
        end
    end

    s2 = Snew(ctx, (s.flags & ZLIB_COPY_FLAGS) | SIO_FBUF, Sfilterfunctions)   # 483-485 (no memory: DIVERGES, as hashstream 6)
    initStreamLocale(ld, s2)                         # Snew's initStreamLocale (DIVERGES 13)
    s2.encoding = s.encoding                                    # 490
    ctx.zstream = s2                                            # 491
    Sset_filter(s, s2)                                          # 492
    PL_release_stream(ld, s)                                    # 493
    if PL_unify_stream(ld, A2, s2)                              # 494
        return FTRUE
    end
    ctx.close_parent = false                                    # 498
    Sclose(s2, ld)                                              # 499
    return PL_instantiation_error(ld, A2) ? FTRUE : FFALSE      # 500: actually, over instantiation
end

# PORT: zlib4pl.c zdebug as pl_zdebug1_va
# (upstream lines 505-510; registered because zlib4pl.c defines O_DEBUG, line 36)
"`zdebug(+Level)`: set the debug level (zlib4pl.c)."
function pl_zdebug1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    v = PL_get_integer(ld, PL__t0)                              # 509
    v === nothing && return FFALSE
    zlib_debuglevel[] = v
    return FTRUE
end

# PORT: zlib4pl.c install_zlib4pl as zlib4pl_extension
# DIVERGES: 11.
"The predicates `install_zlib4pl` registers."
const zlib4pl_extension = (
    PL_extension("zopen", 3, pl_zopen3_va, PL_FA_VARARGS),
    PL_extension("zdebug", 1, pl_zdebug1_va, PL_FA_VARARGS)
)

# PORT: zlib4pl.c install_zlib4pl
# DIVERGES: 11, binds each predicate into `m` at `_EXT_ZLIB4PL_FIRST + k` (src/pl-ext.jl).
"Register the predicates of zlib4pl.c in the module `m`."
function install_zlib4pl(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(zlib4pl_extension)
        bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_ZLIB4PL_FIRST + k, e.flags
        )
    end
    return nothing
end
