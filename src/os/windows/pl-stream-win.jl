# UPSTREAM: swipl-devel src/os/pl-stream.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/os/SWI-Stream.h @ af9e2e7ed0be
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

# ORIGINAL (S13PLAT6): `POLLIN` and `POLLOUT` of <winsock2.h>:1179-1185, not the numbers of <poll.h>.
"`POLLIN` of `WSAPoll`: POLLRDNORM|POLLRDBAND."
const WIN32_POLLIN = Int16(0x0300)
"`POLLOUT` of `WSAPoll`: POLLWRNORM."
const WIN32_POLLOUT = Int16(0x0010)

# ORIGINAL (S13PLAT6): `struct pollfd`, `INVALID_SOCKET` and the events of this system: <poll.h>, on Windows <winsock2.h>:1179-1190.
const WaitPollFd = Sys.iswindows() ? WIN32_WSAPOLLFD : _PollFd
const WAIT_INVALID_SOCKET = Sys.iswindows() ? WIN32_INVALID_SOCKET : -1
const WAIT_POLLIN = Sys.iswindows() ? WIN32_POLLIN : _POLLIN
"`POLLIN|POLLERR|POLLHUP`: a descriptor with one of them in `revents` is available (pl-file.c `IS_SETFD`)."
const WAIT_EVENTS =
    Sys.iswindows() ? WIN32_POLLIN | Cshort(1) | Cshort(2) : _POLLIN | _POLLERR | _POLLHUP

# ORIGINAL (S13PLAT6): <minwinbase.h>:196-197.
"`LOCKFILE_FAIL_IMMEDIATELY`."
const WIN32_LOCKFILE_FAIL_IMMEDIATELY = UInt32(1)
"`LOCKFILE_EXCLUSIVE_LOCK`."
const WIN32_LOCKFILE_EXCLUSIVE_LOCK = UInt32(2)
"The bytes of an `OVERLAPPED`: two `ULONG_PTR`, the two words of the offset and a `HANDLE` (<minwinbase.h>)."
const WIN32_OVERLAPPED_SIZE = 3 * sizeof(Ptr{Cvoid}) + 8

# ORIGINAL (S13PLAT6): the `#if __WINDOWS__` block of `Sopen_file` (pl-stream.c:3762-3780). `lock_file(flags, low, high)` is
# `LockFileEx` on the file's handle.
"Lock the first 0xfffffff bytes, a write lock if `wrlock`, waiting for it if `wait`: 0, or the errno (pl-stream.c)."
function _win_lock_file(lock_file::F, wrlock::Bool, wait::Bool)::Int where {F}
    flags = UInt32(0)
    wrlock && (flags |= WIN32_LOCKFILE_EXCLUSIVE_LOCK)
    wait || (flags |= WIN32_LOCKFILE_FAIL_IMMEDIATELY)
    lock_file(flags, 0x00000000, 0x0fffffff) && return 0
    return wait ? Int(Base.Libc.EACCES) : Int(Base.Libc.EAGAIN)     # TBD: proper error
end

# PORT: pl-stream.c S__wait as S__wait_nt
# DIVERGES: `wait_socket(ld, sock, events, timeout)` is `WSAPoll` on the one socket; it answers `S_SIGNALLED` where a signal ended the
# wait. The C of Windows can wait for a socket only.
"Wait at most `s.timeout` milliseconds until the socket stream `s` can be read (or written): 0, or -1 with `s`'s error set (pl-stream.c)."
function S__wait_nt(wait_socket::F, s::IOSTREAM)::Int where {F}
    fd = Swinsock(s)
    if fd == WIN32_INVALID_SOCKET
        Base.Libc.errno(EPERM)                  # no permission to select
        Sseterr(s, SIO_FERR, "not a socket")
        return -1
    end

    events = (s.flags & SIO_INPUT) != 0 ? WIN32_POLLIN : WIN32_POLLOUT
    ld = S__engine(s)
    rc::Int = wait_socket(ld, fd, events, s.timeout)
    while rc == S_SIGNALLED                     # rc < 0 && errno == EINTR
        S__interrupted(s) < 0 && return -1
        rc = wait_socket(ld, fd, events, s.timeout)
    end

    if rc == 0
        Sseterr(s, SIO_TIMEOUT | SIO_FERR, nothing)
        return -1
    end

    return 0                                    # ok, data available
end

if Sys.iswindows()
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

    # ORIGINAL (S13PLAT6): `fcntl(fd, F_SETFD, FD_CLOEXEC)` and its question, for the handle of a file number.
    "Let child processes inherit the file number `fd`, or not: false where the call fails."
    win_set_cloexec(fd::Int, val::Bool)::Bool = win32_set_handle_information(
        crt_get_osfhandle(fd), WIN32_HANDLE_FLAG_INHERIT,
        val ? UInt32(0) : WIN32_HANDLE_FLAG_INHERIT
    )

    "Whether child processes do not inherit the file number `fd`; `nothing` where the call fails."
    function win_get_cloexec(fd::Int)::Union{Nothing, Bool}
        flags = win32_get_handle_information(crt_get_osfhandle(fd))
        return flags === nothing ? nothing : (flags & WIN32_HANDLE_FLAG_INHERIT) == 0
    end

    "`_win_lock_file` on the file number `fd`."
    function win_lock_fd(fd::Int, wrlock::Bool, wait::Bool)::Int
        h = crt_get_osfhandle(fd)
        return _win_lock_file(wrlock, wait) do flags, low, high
            win32_lock_file(h, flags, low, high)
        end
    end

    "Give up the lock of `win_lock_fd` (pl-stream.c `S__close`)."
    win_unlock_fd(fd::Int)::Bool =
        win32_unlock_file(crt_get_osfhandle(fd), 0x00000000, 0xffffffff)

    "`S__wait_nt` over `S__poll`."
    S__wait_nt(s::IOSTREAM)::Int =
        S__wait_nt(s) do ld, fd, events, timeout
            S__poll(
                ld, Union{Nothing, Sjulia_io}[nothing],
                [WIN32_WSAPOLLFD(fd, events, Int16(0))], timeout
            )
        end

    # PORT: pl-stream.c poll as win_poll
    "`WSAPoll` on the descriptors `fds`, `timeout` in milliseconds (pl-stream.c)."
    function win_poll(fds::Vector{WIN32_WSAPOLLFD}, timeout::Int)::Int
        rc = @ccall gc_safe = true "ws2_32".WSAPoll(
            fds::Ptr{WIN32_WSAPOLLFD}, length(fds)::Culong, timeout::Cint
        )::Cint
        return Int(rc)
    end
end
