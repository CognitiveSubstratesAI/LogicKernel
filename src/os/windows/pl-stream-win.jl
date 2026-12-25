# UPSTREAM: swipl-devel src/os/pl-stream.c @ 18168e629eab
# UPSTREAM: swipl-devel src/os/SWI-Stream.h @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  2011-2026, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# The Windows names of os/pl-stream.c (S13WIN1; `#ifdef __WINDOWS__`: 453-456, 3798-3822, 3903-3965, 4535-4543). The logic takes the
# CRT call `_get_osfhandle` as an argument and runs on any system (test/core_lang/test_s13win_nt.jl); the methods without that argument,
# which make the call, are behind `Sys.iswindows()`.
# DIVERGES (file-wide): a `HANDLE` is a `Ptr{Cvoid}` and a `SOCKET` a `UInt`; `(*s->functions->control)(s->handle, action, &h)` is
# `S_control(s, action, h)` with a `Ref` (src/os/pl-stream.jl), which answers `SCONTROL_NONE` for a stream without a control function.

# PORT: SWI-Stream.h SIO_GETWINSOCK
"Stream control action: get the underlying SOCKET (SWI-Stream.h)."
const SIO_GETWINSOCK = 6
# PORT: SWI-Stream.h SIO_GETWINHANDLE
"Stream control action: get the underlying HANDLE (SWI-Stream.h)."
const SIO_GETWINHANDLE = 9
# PORT: SWI-Stream.h SIO_GETWINPSEUDOCONSOLE
"Stream control action: claim the pseudo console the stream runs on (SWI-Stream.h)."
const SIO_GETWINPSEUDOCONSOLE = 10
# PORT: SWI-Stream.h SIO_RELWINPSEUDOCONSOLE
"Stream control action: hand the pseudo console back (SWI-Stream.h)."
const SIO_RELWINPSEUDOCONSOLE = 11
# ORIGINAL (S13WIN1): `INVALID_SOCKET` of <winsock2.h>, `(SOCKET)(~0)`.
"`INVALID_SOCKET` of a Windows build."
const WIN32_INVALID_SOCKET = typemax(UInt)

# PORT: pl-stream.c Swinhandle
# DIVERGES: `_get_osfhandle(fd)` is `get_osfhandle(fd)`.
"The `HANDLE` below the stream `s`: what its control function says, else the one of its file number; C_NULL for none (pl-stream.c)."
function Swinhandle(get_osfhandle::F, s::IOSTREAM)::Ptr{Cvoid} where {F}
    h = Ref{Ptr{Cvoid}}(C_NULL)

    if S_control(s, SIO_GETWINHANDLE, h) == 0
        return h[]
    end

    fd = Sfileno(s)
    if fd >= 0
        return get_osfhandle(fd)
    end

    return C_NULL
end

# PORT: pl-stream.c Swinpseudoconsole
"Claim the pseudo console (`HPCON`) the stream `s` runs on; C_NULL when it runs on none (pl-stream.c)."
function Swinpseudoconsole(s::Union{Nothing, IOSTREAM})::Ptr{Cvoid}
    h = Ref{Ptr{Cvoid}}(C_NULL)

    if s !== nothing && S_control(s, SIO_GETWINPSEUDOCONSOLE, h) == 0
        return h[]
    end

    return C_NULL
end

# PORT: pl-stream.c Swinrelease_pseudoconsole
"Hand back the pseudo console `Swinpseudoconsole` claimed (pl-stream.c)."
function Swinrelease_pseudoconsole(s::Union{Nothing, IOSTREAM})::Nothing
    if s !== nothing
        S_control(s, SIO_RELWINPSEUDOCONSOLE, nothing)
    end
    return nothing
end

# PORT: pl-stream.c Swinsock
# DIVERGES: the C sets the global `errno` to EINVAL where the answer is `INVALID_SOCKET`; the caller does here.
"The `SOCKET` below the stream `s`, `WIN32_INVALID_SOCKET` when it is no socket (pl-stream.c)."
function Swinsock(s::IOSTREAM)::UInt
    n = Ref{UInt}(WIN32_INVALID_SOCKET)

    if S_control(s, SIO_GETWINSOCK, n) == 0
        return n[]
    end

    return WIN32_INVALID_SOCKET                 # errno = EINVAL
end

# PORT: pl-stream.c win_isatty
# DIVERGES: `_get_osfhandle` and `GetConsoleMode` are arguments; the second answers the mode, or `nothing` where the call fails.
"Whether the file number `fd` is a console (pl-stream.c)."
function win_isatty(get_osfhandle::F, get_console_mode::G, fd::Int)::Bool where {F, G}
    h = get_osfhandle(fd)
    return get_console_mode(h) !== nothing
end

# ORIGINAL (S13WIN1): `struct pollfd` of <winsock2.h> (`WSAPOLLFD`): its `fd` is a `SOCKET`, so it is 16 bytes, not poll(2)'s 8.
"`WSAPOLLFD` of <winsock2.h>."
struct WIN32_WSAPOLLFD
    fd::UInt
    events::Int16
    revents::Int16
end

@static if Sys.iswindows()
    "The `HANDLE` below the stream `s`, C_NULL for none (pl-stream.c)."
    Swinhandle(s::IOSTREAM)::Ptr{Cvoid} = Swinhandle(crt_get_osfhandle, s)

    "Whether the file number `fd` is a console (pl-stream.c)."
    win_isatty(fd::Int)::Bool = win_isatty(crt_get_osfhandle, win32_get_console_mode, fd)

    # PORT: pl-stream.c Swin_open_osfhandle
    "A CRT file number of the runtime the streams use for the handle `h`, -1 when there is none to be had (pl-stream.c)."
    Swin_open_osfhandle(h::Ptr{Cvoid}, flags::Int)::Int = crt_open_osfhandle(h, flags)

    # PORT: pl-stream.c Swin_open_handle
    # DIVERGES: answers the stream and the errno, as `Sfdopen` does (src/os/pl-stream.jl).
    "A stream on the handle `h`: the stream and 0, or `nothing` and the errno (pl-stream.c)."
    function Swin_open_handle(
        h::Ptr{Cvoid}, mode::String
    )::Tuple{Union{Nothing, IOSTREAM}, Int}
        fd = Swin_open_osfhandle(h, 0)

        return Sfdopen(fd, mode)
    end

    # PORT: pl-stream.c poll as win_poll
    # DIVERGES: one descriptor, a `Ref`, as the only caller (`S__wait`) has it.
    "`WSAPoll` on the one descriptor `pfd`, `timeout` in milliseconds (pl-stream.c)."
    function win_poll(pfd::Base.RefValue{WIN32_WSAPOLLFD}, timeout::Int)::Int
        rc = @ccall gc_safe = true "ws2_32".WSAPoll(
            pfd::Ref{WIN32_WSAPOLLFD}, 1::Culong, timeout::Cint
        )::Cint
        return Int(rc)
    end
end
