# UPSTREAM: swipl-devel packages/PDT/pdt_console.c @ b85e1811220c
# CLASS: code
# COPYRIGHT: Copyright (c)  2011-2015, VU University Amsterdam
# AUTHOR: Jan Wielemaker
# allow-new-artifact: packages/PDT C port (Phase 1), pdt_console.c
#
# packages/PDT/pdt_console.c (3a22d42614d7), registered by `install_pdt_console`: the console of the PDT IDE, which takes over
# `read` and `close` of user_input and `write` and `close` of user_output.
#
# ORIGINAL (S13PDT): upstream copies `*in->functions` (and `*out->functions`) into the console record, overwrites `read`/`close`
# (`write`/`close`) in the copy and points the stream at it. Here the set of a wrapped stream is `Sfilterfunctions` and its record
# (`pdt_stream`) keeps the stream's own set and filter, which the other functions (control, seek, and the other direction) run.

# PORT: pdt_console.c ESC as PDT_ESC
const PDT_ESC = 0x1b

# PORT: pdt_console.c pdt_console
# DIVERGES: the `handle` of a stream is an object here, so the record keeps its `objectid` (0: NULL), and user_input's handle
# is not NULL (the C's is `(void *)0`): its close finds its record and closes (the test's 0). The list is
# `GD.pdt_consoles`, newest first (no `next`); `input_functions`/`output_functions` are the `pdt_stream` records; `closed` is not
# set or read by the C and is left out; `ld` is the engine that made the record, where the C takes the calling thread's.
"The record of one wrapped console: the two handles and the function sets the streams had."
mutable struct pdt_console{T} <: AbstractSfilter
    input_handle::UInt
    output_handle::UInt
    const org_input_functions::IOFUNCTIONS
    const org_input_filter::Union{Nothing, Base.RefValue{AbstractSfilter}}
    const org_output_functions::IOFUNCTIONS
    const org_output_filter::Union{Nothing, Base.RefValue{AbstractSfilter}}
    const ld::PL_local_data{T}
end

# ORIGINAL (S13PDT): the functions of one wrapped stream; `input` says which copy of the console record it is.
"The functions of a stream `pdt_wrap_console/0` wrapped: the console's read or write and close, the stream's own for the rest."
mutable struct pdt_stream{T} <: AbstractSfilter
    const c::pdt_console{T}
    const s::IOSTREAM
    const input::Bool
    const handle::UInt
end

# ORIGINAL (S13PDT): `s->handle`: what the functions of a set are called with.
"The key of `s`'s handle, 0 for NULL."
function pdt_handle(s::IOSTREAM)::UInt
    f = s.filter
    if s.functions == Sfilterfunctions && f !== nothing
        r = f[]
        r isa pdt_stream && return r.handle
    end
    h = s.handle
    h === nothing || return objectid(h)
    return f === nothing ? UInt(0) : objectid(f[])
end

# ORIGINAL (S13PDT): a call through `c->org_..._functions->...`: `s` has that set for the call.
"Run `f(s)` with the function set `functions`/`filter` on `s`."
function pdt_with_functions(
    f::F, s::IOSTREAM, functions::IOFUNCTIONS,
    filter::Union{Nothing, Base.RefValue{AbstractSfilter}}
) where {F}
    saved_functions = s.functions
    saved_filter = s.filter
    s.functions = functions
    s.filter = filter
    try
        return f(s)
    finally
        s.functions = saved_functions
        s.filter = saved_filter
    end
end

# ORIGINAL (S13PDT): `c->org_input_functions` or `c->org_output_functions`, whichever the stream's copy was taken from.
"Run `f(s)` with the wrapped stream's own function set."
function pdt_with_orig(f::F, ps::pdt_stream) where {F}
    c = ps.c
    ps.input &&
        return pdt_with_functions(f, ps.s, c.org_input_functions, c.org_input_filter)
    return pdt_with_functions(f, ps.s, c.org_output_functions, c.org_output_filter)
end

# ORIGINAL (S13PDT): `(*c->org_output_functions->write)(handle, buf, size)`. The C's write is `write(2)`; a Julia IO holds the
# bytes, so it is flushed where the caller needs them out (`flush`, and always for an unbuffered stream).
"Write through the console's own output functions on `s`: the count, -1 on error."
function pdt_org_write(
    c::pdt_console, s::IOSTREAM, mem::Vector{UInt8}, from::Int, size::Int, flush::Bool
)::Int
    return pdt_with_functions(s, c.org_output_functions, c.org_output_filter) do s
        rc = S_write(s, mem, from, size)
        h = s.handle
        if (flush || (s.flags & SIO_NBUF) != 0) && s.functions == Siofunctions &&
            h isa Sjulia_io
            Sflush_julia_io(h) < 0 && return -1
        end
        return rc
    end
end

# PORT: pdt_console.c find_console
# DIVERGES: no `malloc` failure (the C answers NULL then).
"The record of the console with the input or the output handle given (0: NULL), made where there is none."
function find_console(
    ld::PL_local_data{T}, input_handle::UInt, output_handle::UInt
)::pdt_console{T} where {T}
    consoles = _query_gd(ld).pdt_consoles
    for r in consoles
        c = r::pdt_console{T}
        if c.input_handle == input_handle || c.output_handle == output_handle
            return c
        end
    end

    sin = Suser_input(ld)::IOSTREAM
    sout = Suser_output(ld)::IOSTREAM
    c = pdt_console{T}(
        input_handle, output_handle, sin.functions, sin.filter, sout.functions, sout.filter,
        ld
    )
    pushfirst!(consoles, c)
    return c
end

# PORT: pdt_console.c free_console
# DIVERGES: the answer is the function set to close with (its `close`), `nothing` for a NULL `close` or no record.
"Take the console's functions off a closing handle: the function set whose `close` closes it, or `nothing`."
function free_console(
    ld::PL_local_data{T}, input_handle::UInt, output_handle::UInt
)::Union{
    Nothing, Tuple{IOFUNCTIONS, Union{Nothing, Base.RefValue{AbstractSfilter}}}
} where {T}
    consoles = _query_gd(ld).pdt_consoles
    for r in consoles
        c = r::pdt_console{T}
        cf::Union{
            Nothing, Tuple{IOFUNCTIONS, Union{Nothing, Base.RefValue{AbstractSfilter}}}
        } =
            nothing

        if input_handle != 0 && c.input_handle == input_handle
            pdt_has_close(c.org_input_functions) &&
                (cf = (c.org_input_functions, c.org_input_filter))
            c.input_handle = 0
            s = Suser_input(ld)::IOSTREAM
            s.functions = c.org_input_functions
            s.filter = c.org_input_filter
        elseif output_handle != 0 && c.output_handle == output_handle
            pdt_has_close(c.org_output_functions) &&
                (cf = (c.org_output_functions, c.org_output_filter))
            c.output_handle = 0
            s = Suser_input(ld)::IOSTREAM
            s.functions = c.org_output_functions
            s.filter = c.org_output_filter
        end

        if cf !== nothing
            if c.input_handle == 0 && c.output_handle == 0
                delete!(consoles, c)                        # *pc = c->next
            end

            return cf
        end
    end

    return nothing
end

# ORIGINAL (S13PDT): `functions->close != NULL` for the kernel's sets.
"Whether the function set has a `close`."
pdt_has_close(functions::IOFUNCTIONS)::Bool =
    functions != Sstderrfunctions && functions != Sbufferfunctions

# PORT: pdt_console.c pdt_read
# DIVERGES: the two bytes are read into a buffer of their own and as many as `size` allows are copied, where the C reads them
# into the caller's buffer.
"Read for user_input: with a raw terminal ask the console for one character (ESC s), else read as before."
function pdt_read(
    ps::pdt_stream{T}, mem::Vector{UInt8}, from::Int, size::Int
)::Int where {T}
    ld = ps.c.ld
    c = find_console(ld, ps.handle, UInt(0))
    out = Suser_output(ld)

    if PL_ttymode(ld, Suser_input(ld)::IOSTREAM) == PL_RAWTTY && out !== nothing
        go_single = UInt8[PDT_ESC, UInt8('s')]

        if pdt_org_write(c, out, go_single, 1, 2, true) == 2
            buf = zeros(UInt8, 2)
            rc = pdt_with_functions(
                s -> S_read_wrapped(s, buf, 1, 2), ps.s, c.org_input_functions,
                c.org_input_filter
            )
            rc == 2 && (rc = 1)                 # drop \n
            rc > 0 && copyto!(mem, from, buf, 1, min(rc, size))
            return rc
        end
    end

    return pdt_with_functions(
        s -> S_read_wrapped(s, mem, from, size), ps.s, c.org_input_functions,
        c.org_input_filter
    )
end

# PORT: pdt_console.c pdt_write
# DIVERGES: the scan for ESC stops at the end before it looks at the byte there.
"Write for user_output: each ESC byte goes out as ESC ESC."
function pdt_write(
    ps::pdt_stream{T}, mem::Vector{UInt8}, from::Int, size::Int
)::Int where {T}
    c = find_console(ps.c.ld, UInt(0), ps.handle)
    buf = from
    e = from + size
    written = 0

    while buf < e
        em = buf
        while em < e && mem[em] != PDT_ESC
            em += 1
        end
        rc = pdt_org_write(c, ps.s, mem, buf, em - buf, false)
        rc < 0 && return rc
        written += em - buf
        rc != em - buf && return written
        if em != e
            esc = UInt8[PDT_ESC, PDT_ESC]

            pdt_org_write(c, ps.s, esc, 1, 2, false) != 2 && return -1
            em += 1
        end
        buf = em
    end

    return written
end

# PORT: pdt_console.c pdt_close_in
"Close user_input: give the functions back and close with them; -1 without a record."
function pdt_close_in(ps::pdt_stream)::Int
    cf = free_console(ps.c.ld, ps.handle, UInt(0))

    cf === nothing || return pdt_with_functions(S_close_wrapped, ps.s, cf[1], cf[2])

    return -1
end

# PORT: pdt_console.c pdt_close_out
"Close user_output: give the functions back and close with them; -1 without a record."
function pdt_close_out(ps::pdt_stream)::Int
    cf = free_console(ps.c.ld, UInt(0), ps.handle)

    cf === nothing || return pdt_with_functions(S_close_wrapped, ps.s, cf[1], cf[2])

    return -1
end

# The `Sfilter_*` methods of `pdt_stream`: the console's read (input) or write (output) and close, the stream's own for the rest.
function Sfilter_read(
    ps::pdt_stream{T}, mem::Vector{UInt8}, from::Int, size::Int
)::Int where {T}
    ps.input && return pdt_read(ps, mem, from, size)
    return pdt_with_orig(s -> S_read_wrapped(s, mem, from, size), ps)
end
function Sfilter_write(
    ps::pdt_stream{T}, mem::Vector{UInt8}, from::Int, size::Int
)::Int where {T}
    ps.input || return pdt_write(ps, mem, from, size)
    return pdt_with_orig(s -> S_write(s, mem, from, size), ps)
end
Sfilter_close(ps::pdt_stream)::Int = ps.input ? pdt_close_in(ps) : pdt_close_out(ps)
function Sfilter_control(ps::pdt_stream, op::Int, arg)::Int
    return pdt_with_orig(ps) do s
        h = s.handle
        # `Sflush` flushes a Julia IO itself only for `Siofunctions`
        if op == SIO_FLUSHOUTPUT && s.functions == Siofunctions && h isa Sjulia_io
            return Sflush_julia_io(h) < 0 ? -1 : 0
        end
        return S_control(s, op, arg)
    end
end
function Sfilter_seek_slots(ps::pdt_stream)::Int
    return pdt_with_orig(ps) do s
        s.functions == Sfilterfunctions && return Sseek_slots_filter(s)
        return S_has_seek_builtin(s) ? SSLOT_SEEK | SSLOT_SEEK64 : 0
    end
end
Sfilter_seek64(ps::pdt_stream, pos::Int64, whence::Int)::Tuple{Int64, Int} =
    pdt_with_orig(s -> S_seek64(s, pos, whence), ps)

# PORT: pdt_console.c pdt_wrap_console
# DIVERGES: the C's two `assert`s end the process; here they throw an `AssertionError`.
"`pdt_wrap_console/0`: give user_input the console's read and close, user_output its write and close."
function pdt_wrap_console(ld::PL_local_data{T})::foreign_t where {T}
    sin = Suser_input(ld)
    sout = Suser_output(ld)

    if sin !== nothing && sout !== nothing
        @assert !pdt_is_wrapped(sin, true)
        @assert !pdt_is_wrapped(sout, false)

        c = find_console(ld, pdt_handle(sin), pdt_handle(sout))
        pdt_replace_functions(sin, c, true)
        pdt_replace_functions(sout, c, false)
    end

    return FTRUE
end

# ORIGINAL (S13PDT): `s->functions->read == pdt_read` (`input`) or `s->functions->write == pdt_write`.
"Whether `s` has the console's functions for that direction."
function pdt_is_wrapped(s::IOSTREAM, input::Bool)::Bool
    f = s.filter
    (s.functions == Sfilterfunctions && f !== nothing) || return false
    r = f[]
    return r isa pdt_stream && r.input == input
end

# ORIGINAL (S13PDT): the assignment `s->functions = &c->input_functions` (or output) with its two overwritten members.
"Give `s` the console's functions for that direction."
function pdt_replace_functions(
    s::IOSTREAM, c::pdt_console{T}, input::Bool
)::Nothing where {T}
    ps = pdt_stream{T}(c, s, input, pdt_handle(s))
    s.filter = Ref{AbstractSfilter}(ps)
    s.functions = Sfilterfunctions
    return nothing
end
