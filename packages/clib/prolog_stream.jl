# UPSTREAM: swipl-devel packages/clib/prolog_stream.c @ ed3593ebb246
# CLASS: code
# COPYRIGHT: Copyright (c)  2015-2016, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
#
# S13CPSTR (packages/clib/prolog_stream.c): the foreign half of library(prolog_stream): open_prolog_stream/4, a text
# stream whose read, write and close call Prolog predicates of a module, registered by `install_prolog_stream` when
# `use_foreign_library(foreign(prolog_stream))` runs through `call_shared_object_function/2` (src/pl-load.jl).
#
# DIVERGES (named once here, cited by the functions):
#   (1) the database and the engine that opened the stream are fields of the context; the callbacks run in the engine of
#       the calling thread, which `_callback_ld` (src/pl-thread.jl) finds from them: upstream's `LD`;
#   (2) the predicate uses the `PL_FA_VARARGS` convention (`t0, ac, ctx`) where upstream registers flags 0;
#   (3) the library is reached by the static-extension route, not by a shared object;
#   (4) the callbacks take the array and the index (`mem`, `from`) where C takes a `char *`, and the functions are
#       the `AbstractSfilter` methods of the context (`stream_functions` is the set `Sfilterfunctions`);
#   (5) `stream_seek64` sets no `errno`, so `seek/4` reads what an earlier call left in it; this kernel has no global
#       `errno` and the port returns EINVAL, the value swipl 10.1.20 answers with (`domain_error(position, 0)`, row t23).

# PORT: prolog_stream.c stream_context
# DIVERGES: (1) `gd` and `ld`; `buffered` is a byte vector (`nothing` for NULL) holding the `wchar_t` units; `pred_write`
# and `pred_read` are `nothing` until the first use.
"The handle of a stream of `open_prolog_stream/4` (prolog_stream.c)."
mutable struct stream_context{T} <: AbstractSfilter
    gd::PL_global_data{T}
    ld::PL_local_data{T}
    stream::Union{Nothing, IOSTREAM}                # Stream I'm handle of
    module_::module_t{T}                            # Associated module
    pred_write::Union{Nothing, Procedure{T}}        # write handler
    pred_read::Union{Nothing, Procedure{T}}         # read handler
    buffered::Union{Nothing, Vector{UInt8}}         # buffered read chars
    buflen::Int                                     # length of buffered
    sent::Int                                       # sent buffered chars
end

# PORT: prolog_stream.c alloc_stream_context
# DIVERGES: (1); upstream zeroes the record and `open_prolog_stream` sets `module`; here the constructor takes it.
"A zeroed context for a stream of the module `m` (prolog_stream.c)."
function alloc_stream_context(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::stream_context{T} where {T}
    return stream_context{T}(gd, ld, nothing, m, nothing, nothing, nothing, 0, 0)
end

# PORT: prolog_stream.c free_stream_context
# DIVERGES: the record is the garbage collector's; only the buffered chars are dropped.
"Release the context `ctx` (prolog_stream.c)."
function free_stream_context(ctx::stream_context)::Nothing
    ctx.buffered = nothing
    return nothing
end

# `PL_new_functor(PL_new_atom(name), arity)` of `install_prolog_stream`: the `FUNCTOR_stream_*` constants are
# functor words of the database, looked up where they are used.
# PORT: prolog_stream.c FUNCTOR_stream_write2
"The functor word of `stream_write/2` (prolog_stream.c)."
FUNCTOR_stream_write2(ld::PL_local_data{T}) where {T} =
    PL_new_functor(ld, mk_sym(T, :stream_write), 2)

# PORT: prolog_stream.c FUNCTOR_stream_read2
"The functor word of `stream_read/2` (prolog_stream.c)."
FUNCTOR_stream_read2(ld::PL_local_data{T}) where {T} =
    PL_new_functor(ld, mk_sym(T, :stream_read), 2)

# PORT: prolog_stream.c FUNCTOR_stream_close1
"The functor word of `stream_close/1` (prolog_stream.c)."
FUNCTOR_stream_close1(ld::PL_local_data{T}) where {T} =
    PL_new_functor(ld, mk_sym(T, :stream_close), 1)

# The `if ( (ex = PL_exception(0)) ) ... else Sseterr(...)` arm the three callbacks share in upstream's text.
# ORIGINAL: that arm once, with the message as the argument.
"Record the pending exception on the stream of `ctx`, or else the error `message`."
function stream_handler_failed(
    ld::PL_local_data{T}, ctx::stream_context{T}, message::String
)::Nothing where {T}
    s = ctx.stream::IOSTREAM
    ex = PL_exception(ld, 0)
    if ex != 0
        Sset_exception(ld, s, ex)
    else
        Sseterr(s, SIO_FERR, message)
    end
    return nothing
end

# PORT: prolog_stream.c stream_read as Sfilter_read
# DIVERGES: (4); the wide characters are kept as their bytes (`BUF_MALLOC` is a no-op, `PL_get_wchars` returns a
# vector).
"Fill `mem` from the answer of `Module:stream_read(+Stream, -Text)`: the bytes, 0 at end of file, -1 on error (prolog_stream.c)."
function Sfilter_read(
    ctx::stream_context{T}, mem::Vector{UInt8}, from::Int, size::Int
)::Int where {T}
    gd = ctx.gd
    ld = _callback_ld(gd, ctx.ld)                    # LD
    rc = -1

    if ctx.pred_read === nothing
        ctx.pred_read = PL_pred(ld, FUNCTOR_stream_read2(ld), ctx.module_)
    end

    if ctx.buffered === nothing
        fid = PL_open_foreign_frame(ld)
        ws::Union{Nothing, Vector{UInt32}} = nothing

        if fid != 0
            av = PL_new_term_refs(ld, 2)
            if av != 0 &&
                PL_unify_stream(ld, av + 0, ctx.stream::IOSTREAM) &&
                PL_call_predicate(
                    gd, ld, ctx.module_, PL_Q_PASS_EXCEPTION,
                    ctx.pred_read::Procedure{T}, av
                )
                ws = PL_get_wchars(ld, av + 1, CVT_ALL | CVT_WRITEQ | CVT_EXCEPTION)
            end
        end

        if ws !== nothing
            len = length(ws)
            len == 0 && (rc = 0)                    # EOF
            ctx.buffered = Vector{UInt8}(reinterpret(UInt8, ws))
            ctx.buflen = len * sizeof(UInt32)
            ctx.sent = 0
        else
            stream_handler_failed(ld, ctx, "Prolog read handler failed")
        end

        fid != 0 && PL_close_foreign_frame(ld, fid)
    end

    buffered = ctx.buffered
    if buffered !== nothing
        left = ctx.buflen - ctx.sent

        if left <= size                             # SYNC: 10.1.21 (packages-clib 5ff56f1)
            copyto!(mem, from, buffered, ctx.sent + 1, left)
            ctx.buffered = nothing
            rc = left
        else
            copyto!(mem, from, buffered, ctx.sent + 1, size)
            ctx.sent += size
            rc = size
        end
    end

    return rc
end

# PORT: prolog_stream.c stream_write as Sfilter_write
# DIVERGES: (4); the bytes are read as `wchar_t` units into a vector, the trailing bytes of a partial unit dropped as
# `size/sizeof(wchar_t)` drops them.
"Hand the text in `mem` to `Module:stream_write(+Stream, +String)`: `size`, or -1 on error (prolog_stream.c)."
function Sfilter_write(
    ctx::stream_context{T}, mem::Vector{UInt8}, from::Int, size::Int
)::Int where {T}
    gd = ctx.gd
    ld = _callback_ld(gd, ctx.ld)                    # LD

    if ctx.pred_write === nothing
        ctx.pred_write = PL_pred(ld, FUNCTOR_stream_write2(ld), ctx.module_)
    end

    len = div(size, sizeof(UInt32))
    ws = Vector{UInt32}(undef, len)
    for i in 1:len
        k = from + 4 * (i - 1)
        ws[i] =
            UInt32(mem[k]) | UInt32(mem[k + 1]) << 8 | UInt32(mem[k + 2]) << 16 |
            UInt32(mem[k + 3]) << 24
    end

    rc = -1
    ok = false
    fid = PL_open_foreign_frame(ld)
    if fid != 0
        av = PL_new_term_refs(ld, 2)
        ok =
            av != 0 &&
            PL_unify_stream(ld, av + 0, ctx.stream::IOSTREAM) &&
            PL_unify_wchars(ld, av + 1, PL_STRING, len, ws) &&
            PL_call_predicate(
                gd, ld, ctx.module_, PL_Q_PASS_EXCEPTION,
                ctx.pred_write::Procedure{T}, av
            )
    end
    if ok
        rc = size
    else
        stream_handler_failed(ld, ctx, "Prolog write handler failed")
        rc = -1
    end

    fid != 0 && PL_close_foreign_frame(ld, fid)

    return rc
end

# PORT: prolog_stream.c stream_control as Sfilter_control
"`SIO_FLUSHOUTPUT` is handled (0); every other control action fails (-1) (prolog_stream.c)."
function Sfilter_control(::stream_context, op::Int, _)::Int
    op == SIO_FLUSHOUTPUT && return 0
    return -1
end

# ORIGINAL (S13FSEEK): `stream_functions` has `seek64` and a NULL `seek`: `seek/4` calls it, `set_stream_position/2`
# refuses the stream.
"The stream of `open_prolog_stream/4` has `seek64` alone (prolog_stream.c `stream_functions`)."
Sfilter_seek_slots(::stream_context)::Int = SSLOT_SEEK64

# PORT: prolog_stream.c stream_seek64 as Sfilter_seek64
# DIVERGES: (5).
"Every seek of the stream fails (prolog_stream.c)."
function Sfilter_seek64(::stream_context, ::Int64, ::Int)::Tuple{Int64, Int}
    return (Int64(-1), EINVAL)
end

# PORT: prolog_stream.c stream_close as Sfilter_close
# DIVERGES: (4). The message of the error flag is upstream's ("write handler").
"Call `Module:stream_close(+Stream)` and release the context: 0, or -1 on error (prolog_stream.c)."
function Sfilter_close(ctx::stream_context{T})::Int where {T}
    gd = ctx.gd
    ld = _callback_ld(gd, ctx.ld)                    # LD
    pred_close = PL_pred(ld, FUNCTOR_stream_close1(ld), ctx.module_)

    ok = false
    fid = PL_open_foreign_frame(ld)
    if fid != 0
        av = PL_new_term_refs(ld, 1)
        ok =
            av != 0 &&
            PL_unify_stream(ld, av + 0, ctx.stream::IOSTREAM) &&
            PL_call_predicate(
                gd, ld, ctx.module_, PL_Q_PASS_EXCEPTION, pred_close, av
            )
    end
    rc = 0
    if !ok
        stream_handler_failed(ld, ctx, "Prolog write handler failed")
        rc = -1
    end

    fid != 0 && PL_close_foreign_frame(ld, fid)

    free_stream_context(ctx)
    return rc
end

# PORT: prolog_stream.c open_prolog_stream as pl_open_prolog_stream4_va
# (PL_register_foreign("open_prolog_stream", 4, open_prolog_stream, 0))
# DIVERGES: (2) varargs; `Options` is not read, as upstream; a new stream takes the engine's `unicode_atoms` and
# locale here (`Snew` has no engine).
"`open_prolog_stream(+Module, +Mode, -Stream, +Options)`: a text stream whose I/O calls predicates of `Module` (prolog_stream.c)."
function pl_open_prolog_stream4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    module_ = PL__t0
    mode = PL__t0 + 1
    stream = PL__t0 + 2
    flags = SIO_TEXT | SIO_RECORDPOS | SIO_FBUF

    a = PL_get_atom_ex(ld, mode)
    a === nothing && return FFALSE
    if _sym_is(a, :read)
        flags |= SIO_INPUT
    elseif _sym_is(a, :write)
        flags |= SIO_OUTPUT
    else
        PL_domain_error(ld, "io_mode", mode)
        return FFALSE
    end

    a = PL_get_atom_ex(ld, module_)
    a === nothing && return FFALSE
    m = PL_new_module(ld, a)

    gd = _query_gd(ld)
    ctx = alloc_stream_context(gd, ld, m)
    s = Snew(ctx, flags, Sfilterfunctions)          # &stream_functions
    ctx.stream = s
    s.unicode_atoms = initUnicodeAtoms(ld)          # pl-stream.c Snew
    initStreamLocale(ld, s)                         # pl-stream.c Snew: a new stream gets the current locale
    s.encoding = ENC_WCHAR
    s.newline = SIO_NL_POSIX

    PL_unify_stream(ld, stream, s) && return FTRUE
    Sclose(s, ld)                                    # S__close raises the recorded exception
    PL_uninstantiation_error(ld, stream)
    return FFALSE
end

# PORT: prolog_stream.c install_prolog_stream as clib_prolog_stream_extension
# (the registration table)
# DIVERGES: (2), (3): a table of the static-extension route, bound by `install_prolog_stream`.
"prolog_stream.c's registration table (`install_prolog_stream`'s `PL_register_foreign` call)."
const clib_prolog_stream_extension = (
    PL_extension("open_prolog_stream", 4, pl_open_prolog_stream4_va, PL_FA_VARARGS),
)

# PORT: prolog_stream.c install_prolog_stream
# DIVERGES: (3) the predicate is bound into `m` with the dispatch index its entry has in `_FOREIGN_VA`
# (`_EXT_PROLOG_STREAM_FIRST + k`), by `bindForeign!` (src/pl-fli.jl); the atoms and functors are made where used.
"Register the predicate of library(prolog_stream) in the module `m` (prolog_stream.c `install_prolog_stream`)."
function install_prolog_stream(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(clib_prolog_stream_extension)
        bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_PROLOG_STREAM_FIRST + k, e.flags
        )
    end
    return nothing
end
