# ORIGINAL: S13PLAT — the numbers and the library names a C compiler takes from the system's own headers, for Linux and for macOS;
# no swipl-devel file of its own (upstream includes <errno.h>, <fcntl.h>, <signal.h>, <sys/socket.h>, ... and links the libraries).
#
# The Linux column is the one the kernel had (asm-generic, glibc). The macOS column was read, name by name, from the headers Apple
# publishes: xnu bsd/sys/{errno,fcntl,signal,socket,un,ttycom,filio,ioccom,termios,resource,spawn}.h and bsd/netinet/in.h,
# Libc include/_time.h. A name a system does not have is `nothing`: `os_number_ex` of it is an error that says so, never a guessed
# number. On Windows a name of `OS_NUMBERS_WIN` has the number of <winsock2.h> and <ws2ipdef.h>, read in the mingw-w64 headers; every
# other name takes the Linux column there: the code that uses it is not reached (its calls are src/os/windows/).

"A row of `OS_NUMBERS`: the number of a C name on Linux and on macOS."
struct OsNumber
    name::Symbol
    linux::Union{Nothing, Int}
    macos::Union{Nothing, Int}
end

"A row of `OS_NUMBERS_WIN`: the number of a C name on Windows."
struct OsNumberWin
    name::Symbol
    win::Union{Nothing, Int}
end

"The rows `(name, Linux, macOS)` of `os_number`."
const OS_NUMBERS = Tuple(
    OsNumber(r...) for r in (
        # <errno.h>
        (:EAGAIN, 11, 35), (:ENAMETOOLONG, 36, 63), (:ENOTEMPTY, 39, 66), (:ELOOP, 40, 62),
        (:EILSEQ, 84, 92),
        # <fcntl.h>
        (:O_NONBLOCK, 0x800, 0x4), (:O_NOCTTY, 0x100, 0x20000),
        (:O_CLOEXEC, 0x80000, 0x1000000),
        (:O_DIRECTORY, 0x10000, 0x100000), (:O_PATH, 0x200000, nothing),
        (:O_EXEC, nothing, 0x40000000),                                # macOS: `O_SEARCH` is `O_EXEC | O_DIRECTORY`
        (:F_DUPFD_CLOEXEC, 1030, 67), (:F_RDLCK, 0, 1), (:F_WRLCK, 1, 3), (:F_SETLK, 6, 8),
        (:F_SETLKW, 7, 9),
        # <signal.h>
        (:SIG_BLOCK, 0, 1), (:SIG_UNBLOCK, 1, 2), (:SIG_SETMASK, 2, 3), (:SIGBUS, 7, 10),
        (:SIGCONT, 18, 19), (:SIGSTOP, 19, 17), (:SIGTSTP, 20, 18), (:SIGCHLD, 17, 20),
        (:SIGUSR1, 10, 30), (:SIGUSR2, 12, 31), (:SIGSYS, 31, 12),
        # <time.h>
        (:CLOCK_MONOTONIC, 1, 6), (:CLOCK_PROCESS_CPUTIME_ID, 2, 12),
        (:CLOCK_THREAD_CPUTIME_ID, 3, 16),
        # <locale.h>: Libc include/locale.h:45-51
        (:LC_CTYPE, 0, 2), (:LC_NUMERIC, 1, 4), (:LC_TIME, 2, 5), (:LC_COLLATE, 3, 1),
        (:LC_MONETARY, 4, 3), (:LC_MESSAGES, 5, 6), (:LC_ALL, 6, 0),
        # the bits of `newlocale`: glibc locale/locale.h `1 << category`; macOS Libc include/_locale_posix2008.h:44, :47
        (:LC_CTYPE_MASK, 1 << 0, 1 << 1), (:LC_NUMERIC_MASK, 1 << 1, 1 << 4),
        # <dlfcn.h>: macOS dyld include/dlfcn.h:85-99, which has no RTLD_DEEPBIND (0: pl-load.c)
        (:RTLD_NOLOAD, 0x4, 0x10), (:RTLD_DEEPBIND, 0x8, 0), (:RTLD_GLOBAL, 0x100, 0x8),
        (:RTLD_NODELETE, 0x1000, 0x80), (:RTLD_DEFAULT, 0, -2),
        # <sys/ioctl.h>: the macOS numbers are _IOR('t', 104, 8 bytes), _IO('t', 97), _IOW('f', 126, 4 bytes)
        (:TIOCGWINSZ, 0x5413, 0x40087468), (:TIOCSCTTY, 0x540e, 0x20007461),
        (:FIONBIO, 0x5421, 0x8004667e),
        # <termios.h>
        (:ISIG, 0x1, 0x80), (:VTIME, 5, 17), (:VMIN, 6, 16),
        # <sys/resource.h>
        (:RLIMIT_AS, 9, 5), (:RLIMIT_MEMLOCK, 8, 6), (:RLIMIT_NPROC, 6, 7),
        (:RLIMIT_NOFILE, 7, 8),
        # <sys/socket.h>, <netinet/in.h>, <sys/un.h> (the size of `sun_path`)
        (:SOCK_CLOEXEC, 0x80000, nothing), (:SOL_SOCKET, 1, 0xffff),
        (:SO_REUSEADDR, 2, 0x4),
        (:SO_SNDBUF, 7, 0x1001), (:SO_ERROR, 4, 0x1007), (:SO_BROADCAST, 6, 0x20),
        (:SO_BINDTODEVICE, 25, nothing),
        (:AF_INET6, 10, 30), (:IP_ADD_MEMBERSHIP, 35, 12), (:IP_DROP_MEMBERSHIP, 36, 13),
        (:MSG_NOSIGNAL, 0x4000, 0x80000), (:MSG_DONTWAIT, 0x40, 0x80),
        (:SUN_PATH, 108, 104),
        # <spawn.h>
        (:POSIX_SPAWN_SETSID, 0x80, 0x400)
    )
)

"The names Winsock has numbers of its own for: rows `(name, Windows)` of `os_number`."
const OS_NUMBERS_WIN = Tuple(
    OsNumberWin(r...) for r in (
        (:SOCK_CLOEXEC, nothing), (:SOL_SOCKET, 0xffff), (:SO_REUSEADDR, 0x4),
        (:SO_SNDBUF, 0x1001),
        (:SO_ERROR, 0x1007), (:SO_BROADCAST, 0x20), (:SO_BINDTODEVICE, nothing),
        (:AF_INET6, 23),
        (:IP_ADD_MEMBERSHIP, 12), (:IP_DROP_MEMBERSHIP, 13), (:MSG_NOSIGNAL, nothing),
        (:MSG_DONTWAIT, nothing), (:FIONBIO, 0x8004667e),       # _IOW('f', 126, u_long)
        # <locale.h>: mingw-w64 crt/locale.h:33-38
        (:LC_CTYPE, 2), (:LC_NUMERIC, 4), (:LC_TIME, 5), (:LC_COLLATE, 1),
        (:LC_MONETARY, 3),
        (:LC_MESSAGES, nothing), (:LC_ALL, 0), (:LC_CTYPE_MASK, nothing),
        (:LC_NUMERIC_MASK, nothing)
    )
)

"""
    os_number(name, darwin = Sys.isapple(), win = Sys.iswindows()) -> Union{Nothing, Int}

The number the C name `name` has on macOS (`darwin`), on Windows (`win`) or on Linux; `nothing` for a name that system does not
define.
"""
function os_number(
    name::Symbol, darwin::Bool=Sys.isapple(), win::Bool=Sys.iswindows()
)::Union{Nothing, Int}
    if win
        for row in OS_NUMBERS_WIN
            row.name === name && return row.win
        end
    end
    for row in OS_NUMBERS
        row.name === name || continue
        return darwin ? row.macos : row.linux
    end
    throw(ArgumentError("os_number: no row for $name"))
end

"The number of a C name both systems have; an error that names it where this system does not define it."
function os_number_ex(name::Symbol, darwin::Bool=Sys.isapple())::Int
    n = os_number(name, darwin)
    n === nothing && error("$name is not defined on this system")
    return n
end

"""
    os_library(linux, base, darwin = Sys.isapple(), win = Sys.iswindows()) -> String

The file name of a C library: `linux`, the soname, or on macOS `lib<base>.dylib`, the name `-l<base>` finds there. On Windows
`lib<name>-<major>.dll`, the name libtool gives the library whose soname is `lib<name>.so.<major>` (libtool 2.4.7:
m4/libtool.m4:2576-2578, mingw's `soname_spec`; build-aux/ltmain.in:7111-7116, its `versuffix`, `-<major>`).
"""
function os_library(
    linux::String, base::String, darwin::Bool=Sys.isapple(), win::Bool=Sys.iswindows()
)::String
    win && return replace(linux, r"\.so\.([0-9]+).*$" => s"-\1.dll")
    return darwin ? "lib" * base * ".dylib" : linux
end

"""
    os_ssl_library(linux, base, word_size = Sys.WORD_SIZE, win = Sys.iswindows()) -> String

The file name of an OpenSSL 3 library: on Windows `lib<base>-3-x64`, as OpenSSL 3.0's Configurations/platform/mingw.pm and
Windows/MSVC.pm name it (no `-x64` in 32 bits); elsewhere `os_library(linux, base)`.
"""
os_ssl_library(
    linux::String, base::String, word_size::Int=Sys.WORD_SIZE, win::Bool=Sys.iswindows()
)::String =
    if win
        "lib" * base * (word_size == 64 ? "-3-x64" : "-3")
    else
        os_library(linux, base, Sys.isapple(), false)
    end

# ORIGINAL (S13PLAT7): the errors of the file and pipe calls whose number libuv makes up on Windows (`UV__EOF` and its like, below -4000,
# <uv/errno.h>); elsewhere its number is the negated `errno`. Both sides are Julia's own constants, right on each system.
const _UV_ERRNO = (
    (Base.UV_EACCES, Libc.EACCES), (Base.UV_EAGAIN, Libc.EAGAIN),
    (Base.UV_EBADF, Libc.EBADF),
    (Base.UV_EBUSY, Libc.EBUSY), (Base.UV_EEXIST, Libc.EEXIST), (Base.UV_EINTR, Libc.EINTR),
    (Base.UV_EINVAL, Libc.EINVAL), (Base.UV_EIO, Libc.EIO), (Base.UV_EISDIR, Libc.EISDIR),
    (Base.UV_EMFILE, Libc.EMFILE), (Base.UV_ENAMETOOLONG, Libc.ENAMETOOLONG),
    (Base.UV_ENOENT, Libc.ENOENT), (Base.UV_ENOMEM, Libc.ENOMEM),
    (Base.UV_ENOSPC, Libc.ENOSPC),
    (Base.UV_ENOTDIR, Libc.ENOTDIR), (Base.UV_ENOTEMPTY, Libc.ENOTEMPTY),
    (Base.UV_EPERM, Libc.EPERM), (Base.UV_EPIPE, Libc.EPIPE), (Base.UV_EROFS, Libc.EROFS)
)

"The C library's `errno` for libuv's error `code`: `-code`, on Windows (`win`) by its name; `-code` too for one without a row."
function os_uv_errno(code::Integer, win::Bool=Sys.iswindows())::Int
    if win
        for (uv, e) in _UV_ERRNO
            uv == code && return Int(e)
        end
    end
    return -Int(code)
end

# ORIGINAL (S13PLAT6): the POSIX calls the C library of Windows has under the name with `_` only (mingw-w64
# lib-common/msvcrt.def.in:516-909); upstream's names are made by mingw's import library, which a call by name does not see.
"The call `ex` of `@ccall` with its function `f` taken as `_f` from the library msvcrt."
function _crt_call(ex::Expr)::Expr
    ex.head === :(::) && ex.args[1] isa Expr && ex.args[1].head === :call ||
        throw(ArgumentError("@crt_ccall: a call with its return type is expected"))
    call = ex.args[1]::Expr
    f = Expr(:., "msvcrt", QuoteNode(Symbol("_", call.args[1]::Symbol)))
    return Expr(:(::), Expr(:call, f, call.args[2:end]...), ex.args[2])
end

"`@ccall` of a POSIX function such as `read`: on Windows of the C runtime's `_read`."
macro crt_ccall(ex...)
    call = Sys.iswindows() ? _crt_call(ex[end]::Expr) : ex[end]
    return esc(Expr(:macrocall, Symbol("@ccall"), __source__, ex[1:(end - 1)]..., call))
end

"""
    os_sockaddr_family!(addr, family, len, bsd = Sys.isapple()) -> addr

Write the first two bytes of a `sockaddr`: `sa_family_t` in 16 bits on Linux (<bits/sockaddr.h>), the length and the family in one
byte each on macOS (<sys/socket.h> `sa_len`, `sa_family`).
"""
function os_sockaddr_family!(
    addr::Vector{UInt8}, family::Integer, len::Integer, bsd::Bool=Sys.isapple()
)::Vector{UInt8}
    addr[1] = bsd ? len % UInt8 : family % UInt8
    addr[2] = bsd ? family % UInt8 : (family >> 8) % UInt8
    return addr
end

"The family in the first two bytes of the `sockaddr` `addr` (see `os_sockaddr_family!`)."
os_sockaddr_family(addr::Vector{UInt8}, bsd::Bool=Sys.isapple())::Int =
    bsd ? Int(addr[2]) : Int(addr[1]) | (Int(addr[2]) << 8)

"""
    os_flock(type, bsd = Sys.isapple()) -> Vector{Int64}

A `struct flock` over the whole file (`l_whence`, `l_start`, `l_len` 0) with `l_type` `type`: the type is the first member on Linux,
and follows `off_t l_start, l_len; pid_t l_pid` on macOS (<sys/fcntl.h>).
"""
function os_flock(type::Integer, bsd::Bool=Sys.isapple())::Vector{Int64}
    buf = zeros(Int64, 4)
    bsd ? (buf[3] = Int64(type) << 32) : (buf[1] = Int64(type))
    return buf
end
