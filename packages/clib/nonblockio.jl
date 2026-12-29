# UPSTREAM: swipl-devel packages/clib/nonblockio.c @ 451560f033f4
# UPSTREAM: swipl-devel packages/clib/nonblockio.h @ 451560f033f4
# UPSTREAM: swipl-devel packages/clib/esymbols.ic @ 451560f033f4
# UPSTREAM: swipl-devel packages/clib/socket.c @ 451560f033f4
# CLASS: code
# COPYRIGHT: Copyright (c)  2004-2023, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13CSOCK (first half): the TCP/IPv4 calls of nonblockio.c as Linux compiles it; socket.jl includes the
# predicates.
#
# DIVERGES (named once here, cited by the functions):
#   (1) this file is the POSIX half of nonblockio.c, with `poll(2)` (HAVE_POLL);
#   (2) `accept`, `recv`, `recvfrom`, `send` and `sendto` do not wait themselves: `nbio_ready` waits before them. A Prolog thread is
#       a Julia task: a system call that blocks holds the task's Julia thread, of which a process has a few, and no OS signal ends the
#       call for `thread_signal/2` (src/os/pl-stream.jl, S13DIVSTR3). `connect` waits in `_connect_wait` (S13FCLASS);
#   (3) the varargs of `nbio_error`, `nbio_setopt` and `nbio_get_flags` are one method or keyword per case;
#   (4) `ld` is an argument;
#   (5) the constants of <sys/socket.h>, <netinet/in.h>, <netinet/tcp.h>, <netdb.h> and errno.h are glibc's for Linux,
#       and `struct sockaddr_in` is its 16 bytes in a `Vector{UInt8}`;
#   (6) the socket record holds the word of its blob atom and the table that word is of (upstream: `GD->atoms`);
#       "freed" is out of `NBIO_SOCKETS`, and a closed socket (`PLSOCK_CMAGIC`) is one without a descriptor.
# NOT PORTED: `hstrerror` and `gai_strerror`, the C's stand-ins for a system without them (`#ifndef HAVE_HSTRERROR`,
# `#ifndef HAVE_GAI_STRERROR`); `nbio_error` calls the C library's.

const AF_INET = Cint(2)
const SOCK_STREAM = Cint(1)
const SOCK_CLOEXEC = Cint(something(os_number(:SOCK_CLOEXEC), 0))  # not defined: 0, `set_close_on_exec` does it
const SOL_SOCKET = Cint(os_number_ex(:SOL_SOCKET))
const SO_REUSEADDR = Cint(os_number_ex(:SO_REUSEADDR))
const SO_SNDBUF = Cint(os_number_ex(:SO_SNDBUF))
const IPPROTO_TCP = Cint(6)
const TCP_NODELAY = Cint(1)
const SHUT_WR = Cint(1)
const SHUT_RDWR = Cint(2)
const MSG_NOSIGNAL = Cint(something(os_number(:MSG_NOSIGNAL), 0))  # Windows has no SIGPIPE: 0
const INADDR_ANY = UInt32(0)
const INADDR_LOOPBACK = UInt32(0x7f000001)
const INADDR_BROADCAST = UInt32(0xffffffff)

const PLSOCK_INSTREAM = 0x0001
const PLSOCK_OUTSTREAM = 0x0002
const PLSOCK_BIND = 0x0004
const PLSOCK_LISTEN = 0x0008
const PLSOCK_ACCEPT = 0x0010
const PLSOCK_CONNECT = 0x0020
const PLSOCK_VIRGIN = 0x0040
const PLSOCK_NONBLOCK = 0x0080
const PLSOCK_DISPATCH = 0x0100

const AF_UNSPEC = Cint(0)
const AF_UNIX = Cint(1)
const UNIX_PATH_SIZE = os_number_ex(:SUN_PATH)               # sizeof(sockaddr->sun_path)
const AF_INET6 = Cint(os_number_ex(:AF_INET6))
const SOCK_DGRAM = Cint(2)
const SO_BROADCAST = Cint(os_number_ex(:SO_BROADCAST))
const SO_BINDTODEVICE = os_number(:SO_BINDTODEVICE)
const IPPROTO_IP = Cint(0)
const IP_ADD_MEMBERSHIP = Cint(os_number_ex(:IP_ADD_MEMBERSHIP))
const IP_DROP_MEMBERSHIP = Cint(os_number_ex(:IP_DROP_MEMBERSHIP))
const F_SETFL = Cint(4)
const O_NONBLOCK = Cint(os_number_ex(:O_NONBLOCK))
const SO_ERROR = Cint(os_number_ex(:SO_ERROR))
const AI_CANONNAME = Cint(2)
const POLLIN = Cint(1)

# ORIGINAL (S13PLAT2): nonblockio.h's `typedef int SOCKET`, which <winsock2.h> has as `UINT_PTR`.
"The type of a socket argument of a system call (nonblockio.h)."
const SOCKET = Sys.iswindows() ? UInt : Cint

# PORT: nonblockio.c os_bufsize_t
"The size of a buffer handed to the socket calls: `int` on Windows, else `size_t` (nonblockio.c)."
const os_bufsize_t = Sys.iswindows() ? Cint : Csize_t
# ORIGINAL (S13PLAT2): what `recv` and `send` answer: `ssize_t`, on Windows `int`.
const _nbio_ssize_t = Sys.iswindows() ? Cint : Cssize_t

# ORIGINAL (S13PLAT2): upstream links ws2_32 on Windows, where the C library has no socket calls.
"The call `ex` of `@ccall` with its function taken from the library ws2_32."
function _ws2_call(ex::Expr)::Expr
    ex.head === :(::) && ex.args[1] isa Expr && ex.args[1].head === :call ||
        throw(ArgumentError("@nbio_ccall: a call with its return type is expected"))
    call = ex.args[1]::Expr
    f = Expr(:., "ws2_32", QuoteNode(call.args[1]::Symbol))
    return Expr(:(::), Expr(:call, f, call.args[2:end]...), ex.args[2])
end

"`@ccall` of a socket function: of the C library, on Windows of ws2_32."
macro nbio_ccall(ex...)
    call = Sys.iswindows() ? _ws2_call(ex[end]::Expr) : ex[end]
    return esc(Expr(:macrocall, Symbol("@ccall"), __source__, ex[1:(end - 1)]..., call))
end

# PORT: nonblockio.c GET_ERRNO as nbio_errno
"The error of the last socket call: `errno`, or `WSAGetLastError()` (nonblockio.c)."
nbio_errno()::Int =
    @static Sys.iswindows() ? Int(@nbio_ccall WSAGetLastError()::Cint) : Int(Libc.errno())

# PORT: socket.c GET_H_ERRNO as nbio_h_errno
"The error of the last `gethostbyaddr`: `h_errno`, or `WSAGetLastError()` (socket.c)."
nbio_h_errno()::Int = @static if Sys.iswindows()
    nbio_errno()
elseif Sys.isapple()
    Int(unsafe_load(cglobal(:h_errno, Cint)))                   # a variable: <netdb.h>
else
    Int(unsafe_load(@ccall __h_errno_location()::Ptr{Cint}))
end

# PORT: nonblockio.c closesocket
"Close the descriptor `fd` of a socket: `close(fd)` but on Windows (nonblockio.c)."
closesocket(fd::Cint)::Cint =
    @static if Sys.iswindows()
        (@nbio_ccall closesocket(fd::SOCKET)::Cint)
    else
        (@ccall close(fd::Cint)::Cint)
    end

# PORT: nonblockio.c plsocket
# DIVERGES: `magic` is the type, `next` the table `NBIO_SOCKETS`; `event` is NULL but on Windows. A Windows
# `SOCKET` has 32 significant bits, as every handle: a `Cint` holds it, and -1 is `INVALID_SOCKET`.
mutable struct plsocket
    const id::Int64                     # what the blob of the socket holds (upstream: the pointer)
    socket::Cint                        # the OS descriptor, -1 when closed
    @atomic flags::Int                  # PLSOCK_*; atomic: the two streams may be closed by different threads
    const domain::Cint                  # AF_*
    input::Union{Nothing, IOSTREAM}
    output::Union{Nothing, IOSTREAM}
    symbol::word                        # <socket>(%p): the blob's atom; 0: none
    atoms::Union{Nothing, atoms_t}      # the table of `symbol`, (6)
    event::Ptr{Cvoid}                   # Winsock event
end

# ORIGINAL (S13CSOCK): upstream's blob holds a `plsocket *`; a Julia object has no stable address.
const NBIO_SOCKETS = Dict{Int64, plsocket}()
const NBIO_LOCK = ReentrantLock()
const NBIO_NEXT = Ref{Int64}(0)

# ORIGINAL: upstream's blobs hold the pointer of the record, so a lookup shares nothing. The table is one for all threads:
# `Dict` is read under the lock `allocSocket` and `_nbio_forget` change it under; no other lock is taken inside.
"The record with number `id`, or `nothing` when it is freed."
_nbio_find(id::Int64)::Union{Nothing, plsocket} =
    @lock NBIO_LOCK get(NBIO_SOCKETS, id, nothing)

# PORT: nonblockio.c set_close_on_exec
"Set FD_CLOEXEC on the descriptor `fd`; a descriptor `fcntl` refuses is left as it is (nonblockio.c)."
function set_close_on_exec(fd::Cint)::Nothing
    @static if Sys.iswindows()
        win32_set_handle_information(
            Ptr{Cvoid}(Int(fd)), WIN32_HANDLE_FLAG_INHERIT, UInt32(0)
        )
    else
        flags = @ccall fcntl(fd::Cint, F_GETFD::Cint)::Cint
        flags == -1 ||
            @ccall fcntl(fd::Cint, F_SETFD::Cint; (flags | FD_CLOEXEC)::Cint)::Cint
    end
    return nothing
end

# PORT: nonblockio.c debugging as NBIO_DEBUGGING
# DIVERGES: atomic.
# The debug level of the socket calls (nonblockio.c).
const NBIO_DEBUGGING = Threads.Atomic{Int}(0)

# PORT: nonblockio.c PLSOCK_CMAGIC
"The `magic` of a closed socket record: here only the debug line of `closeSocket` shows it (nonblockio.c)."
const PLSOCK_CMAGIC = 0x38da3f2d

# ORIGINAL (S13DIVCLIB4): nonblockio.c's `DEBUG(l, Sdprintf(...))`. The line goes to the `Serror` of the engine `ld`; a caller
# without an engine prints nothing.
"Print a line of the debug level `level` (nonblockio.c `DEBUG`)."
function _nbio_dprintf(
    ld::Union{Nothing, PL_local_data}, level::Int, fm::String, args::SvaArg...
)::Nothing
    (ld === nothing || NBIO_DEBUGGING[] < level) && return nothing
    Sdprintf(Serror(ld)::IOSTREAM, fm, args...)
    return nothing
end

# PORT: nonblockio.c allocSocket
# DIVERGES: `ld` is the engine of the debug lines; `%p` of a record is its id.
"A new socket record for the descriptor `fd` (nonblockio.c)."
function allocSocket(
    fd::Cint, domain::Cint, ld::Union{Nothing, PL_local_data}=nothing
)::plsocket
    set_close_on_exec(fd)
    p = lock(NBIO_LOCK) do
        NBIO_NEXT[] += 1
        s = plsocket(                                         # p->flags = DISPATCH|VIRGIN
            NBIO_NEXT[], fd, PLSOCK_DISPATCH | PLSOCK_VIRGIN, domain, nothing, nothing,
            word(0), nothing, C_NULL
        )
        NBIO_SOCKETS[s.id] = s
        return s
    end
    @static if Sys.iswindows()
        p.event = nbio_create_event(fd)
    end
    if ld !== nothing
        _nbio_dprintf(
            ld, 2, "[%d]: allocSocket(%d) --> %p\n", PL_thread_self(ld), Int(fd), p.id
        )
        NBIO_DEBUGGING[] >= 4 && PL_backtrace(ld, 10, 1)
    end
    return p
end

# PORT: nonblockio.c freeSocket
# DIVERGES: (6).
"Forget the socket record `s` if it is closed; else it has no blob any more, and `closeSocket` forgets it (nonblockio.c)."
function freeSocket(s::plsocket)::Nothing
    if s.socket < 0                                             # s->magic == PLSOCK_CMAGIC
        _nbio_forget(s)                                         # free(s);
    else
        s.symbol = word(0)
    end
    return nothing
end

# ORIGINAL: upstream's `free(s)` of the socket record.
"Take the record `s` out of `NBIO_SOCKETS`."
function _nbio_forget(s::plsocket)::Nothing
    lock(NBIO_LOCK) do
        delete!(NBIO_SOCKETS, s.id)
    end
    return nothing
end

# PORT: nonblockio.c closeSocket
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: a closed record is one without a descriptor (`is_nbio_socket`): upstream's branch for an open one without a
# descriptor, which nothing makes, is that of the closed one. `ld` is the engine of the debug lines.
"Close the OS descriptor of `s`: 0, or -1, also with `errno` EINVAL when it is closed; a record without a blob atom is freed (nonblockio.c)."
function closeSocket(s::plsocket, ld::Union{Nothing, PL_local_data}=nothing)::Int
    _nbio_dprintf(ld, 2, "Closing %p (%zd)\n", s.id, Int(s.socket))
    if !is_nbio_socket(s)                                       # s->magic != PLSOCK_MAGIC
        _nbio_dprintf(
            ld, 1, "OOPS: closeSocket(%p) s->magic = %d\n", s.id, Int(PLSOCK_CMAGIC)
        )
        Libc.errno(EINVAL)
        return -1
    end
    fd = s.socket
    s.socket = Cint(-1)
    @static if Sys.iswindows()
        s.event == C_NULL || @nbio_ccall WSACloseEvent(s.event::Ptr{Cvoid})::Cint
        s.event = C_NULL
    end
    # closesocket(sock); not again on EINTR: the descriptor may be reused
    rval = Int(closesocket(fd))
    _nbio_dprintf(
        ld, 2, "closeSocket(%p=%d): closesocket() returned %d\n", s.id, Int(fd), rval
    )
    s.symbol == 0 && _nbio_forget(s)                            # if ( !s->symbol ) free(s);
    return rval
end

# PORT: nonblockio.c nbio_set_symbol
# DIVERGES: (6): the table of the word too.
"The socket `s` is held by the blob atom `symbol` of `atoms` (nonblockio.c)."
function nbio_set_symbol(s::plsocket, atoms::atoms_t, symbol::word)::Nothing
    s.symbol = symbol
    s.atoms = atoms
    return nothing
end

# ORIGINAL: `if ( socket->symbol ) PL_register_atom(socket->symbol)`, of both stream cases of `nbio_setopt`.
"A stream of `s` takes a reference on the socket's blob, where it has one."
function _nbio_register_symbol(s::plsocket)::Nothing
    atoms = s.atoms
    s.symbol != 0 && atoms !== nothing && PL_register_atom(atoms, s.symbol)
    return nothing
end

# ORIGINAL: `if ( socket->symbol ) PL_unregister_atom(socket->symbol)`, of `nbio_close_input` and `nbio_close_output`.
"The reference of a closed stream of `s` on the socket's blob `symbol` goes, where it has one."
function _nbio_unregister_symbol(s::plsocket, symbol::word)::Nothing
    atoms = s.atoms
    symbol != 0 && atoms !== nothing && PL_unregister_atom(atoms, symbol)
    return nothing
end

# PORT: nonblockio.c need_retry
# DIVERGES: `ld` is the engine of the debug line.
"True where the call that set `error` is to be made again: EINTR, EAGAIN (nonblockio.c)."
function need_retry(ld::PL_local_data, error::Int)::Bool
    @static Sys.iswindows() && return need_retry_nt(ld, error)
    if error == Libc.EINTR || error == Libc.EAGAIN
        _nbio_dprintf(ld, 1, "need_retry(%d): %s\n", error, Libc.strerror(error))
        return true
    end
    return false
end

# PORT: nonblockio.c wait_socket
# DIVERGES: a socket without an input stream (one that listens) is not handed to `PL_dispatch`, which takes a stream: the
# system call that follows waits.
"Wait for input on `s`, running the event dispatcher; false when it left an exception (nonblockio.c)."
function wait_socket(ld::PL_local_data{T}, s::plsocket)::Bool where {T}
    @static Sys.iswindows() && return wait_socket_nt(ld, NBIO_WIN32, s)
    if ((@atomic s.flags) & PLSOCK_DISPATCH) != 0
        gd = _query_gd(ld)
        in = s.input
        if ((@atomic s.flags) & PLSOCK_NONBLOCK) != 0 &&
            gd.foreign_dispatch_events == C_NULL
            # !PL_dispatch(s->input, PL_DISPATCH_INSTALLED)
            S__poll(ld, nothing, s.socket, _POLLIN, 250)        # poll(fds, 1, 250)
            return true
        end
        in === nothing || return PL_dispatch(gd, ld, in, PL_DISPATCH_WAIT)
    end
    return true
end

# ORIGINAL (S13STUCK): the wait inside a system call on a socket, difference (2): `poll(2)` in slices, between which the other tasks of the
# Julia thread run and a pending signal is seen (`S__poll`); that is the call's EINTR. A socket another thread closed is ready: the call says
# EBADF (on Linux upstream's waits on).
"Wait until a call for `events` on the socket `s` does not block; false, `errno` being EINTR, when a signal is pending."
function nbio_ready(ld::PL_local_data, s::plsocket, events::Cshort)::Bool
    @static Sys.iswindows() && return true                      # Winsock: the call answers WSAEWOULDBLOCK, wait_socket() waits then
    fd = s.socket
    fd < 0 && return true                                       # (poll(2) passes over a negative descriptor)
    # a descriptor that is no socket is not waited for: the system call that follows fails at once (ENOTSOCK), where upstream's
    # blocking one does; poll(2) would wait for an empty pipe (S13CIFIX22)
    value, len = Ref{Cint}(0), Ref{Cuint}(sizeof(Cint))
    @ccall(
        getsockopt(
            fd::Cint, 1::Cint, 3::Cint, value::Ref{Cint}, len::Ref{Cuint}      # SOL_SOCKET, SO_TYPE
        )::Cint
    ) == 0 || return true
    S__poll(ld, nothing, fd, events, -1) == S_SIGNALLED || return true
    Libc.errno(Libc.EINTR)
    return false
end

# PORT: nonblockio.c nbio_wait
# (the request is not used, as upstream)
"Wait for input on `s`: 0, or -1 (nonblockio.c)."
function nbio_wait(ld::PL_local_data{T}, s::plsocket)::Int where {T}
    VALID_SOCKET(s) || return -1
    return wait_socket(ld, s) ? 0 : -1
end

# PORT: esymbols.ic errno_symbols as SOCKET_ERRNO_SYMBOLS
# DIVERGES: a `Dict` with the numbers glibc's <errno.h> gives on x86_64 Linux; where two names have one number, the first of upstream's table.
# On macOS the values a TCP call reports, by the numbers `Libc` gives.
# The name `error_symbol` gives an errno value: all of upstream's table that Linux defines (esymbols.ic).
const SOCKET_ERRNO_SYMBOLS = if Sys.isapple()
    Dict{Int, Symbol}(
        Libc.EPERM => :eperm, Libc.EINTR => :eintr, Libc.EBADF => :ebadf,
        Libc.EAGAIN => :eagain,
        Libc.ENOMEM => :enomem, Libc.EACCES => :eacces, Libc.EFAULT => :efault,
        Libc.EINVAL => :einval, Libc.EMFILE => :emfile, Libc.EPIPE => :epipe,
        Libc.ENOTSOCK => :enotsock, Libc.ENOPROTOOPT => :enoprotoopt,
        Libc.EOPNOTSUPP => :eopnotsupp, Libc.EAFNOSUPPORT => :eafnosupport,
        Libc.EADDRINUSE => :eaddrinuse, Libc.EADDRNOTAVAIL => :eaddrnotavail,
        Libc.ENETUNREACH => :enetunreach, Libc.ECONNABORTED => :econnaborted,
        Libc.ECONNRESET => :econnreset, Libc.ENOBUFS => :enobufs,
        Libc.EISCONN => :eisconn,
        Libc.ENOTCONN => :enotconn, Libc.ETIMEDOUT => :etimedout,
        Libc.ECONNREFUSED => :econnrefused, Libc.EHOSTUNREACH => :ehostunreach,
        Libc.EINPROGRESS => :einprogress
    )
else
    Dict{Int, Symbol}(
        1 => :eperm, 2 => :enoent, 3 => :esrch, 4 => :eintr, 5 => :eio, 6 => :enxio,
        7 => :e2big, 8 => :enoexec, 9 => :ebadf, 10 => :echild, 11 => :eagain,
        12 => :enomem,
        13 => :eacces, 14 => :efault, 15 => :enotblk, 16 => :ebusy, 17 => :eexist,
        18 => :exdev,
        19 => :enodev, 20 => :enotdir, 21 => :eisdir, 22 => :einval, 23 => :enfile,
        24 => :emfile, 25 => :enotty, 26 => :etxtbsy, 27 => :efbig, 28 => :enospc,
        29 => :espipe, 30 => :erofs, 31 => :emlink, 32 => :epipe, 33 => :edom,
        34 => :erange,
        35 => :edeadlk, 36 => :enametoolong, 37 => :enolck, 38 => :enosys,
        39 => :enotempty,
        40 => :eloop, 42 => :enomsg, 43 => :eidrm, 44 => :echrng, 45 => :el2nsync,
        46 => :el3hlt, 47 => :el3rst, 48 => :elnrng, 49 => :eunatch, 50 => :enocsi,
        51 => :el2hlt, 52 => :ebade, 53 => :ebadr, 54 => :exfull, 55 => :enoano,
        56 => :ebadrqc,
        57 => :ebadslt, 59 => :ebfont, 60 => :enostr, 61 => :enodata, 62 => :etime,
        63 => :enosr, 64 => :enonet, 65 => :enopkg, 66 => :eremote, 67 => :enolink,
        68 => :eadv,
        69 => :esrmnt, 70 => :ecomm, 71 => :eproto, 72 => :emultihop, 73 => :edotdot,
        74 => :ebadmsg, 75 => :eoverflow, 76 => :enotuniq, 77 => :ebadfd,
        78 => :eremchg,
        79 => :elibacc, 80 => :elibbad, 81 => :elibscn, 82 => :elibmax, 83 => :elibexec,
        84 => :eilseq, 85 => :erestart, 86 => :estrpipe, 87 => :eusers, 88 => :enotsock,
        89 => :edestaddrreq, 90 => :emsgsize, 91 => :eprototype, 92 => :enoprotoopt,
        93 => :eprotonosupport, 94 => :esocktnosupport, 95 => :eopnotsupp,
        96 => :epfnosupport,
        97 => :eafnosupport, 98 => :eaddrinuse, 99 => :eaddrnotavail, 100 => :enetdown,
        101 => :enetunreach, 102 => :enetreset, 103 => :econnaborted,
        104 => :econnreset,
        105 => :enobufs, 106 => :eisconn, 107 => :enotconn, 108 => :eshutdown,
        109 => :etoomanyrefs, 110 => :etimedout, 111 => :econnrefused,
        112 => :ehostdown,
        113 => :ehostunreach, 114 => :ealready, 115 => :einprogress, 116 => :estale,
        117 => :euclean, 118 => :enotnam, 119 => :enavail, 120 => :eisnam,
        121 => :eremoteio,
        122 => :edquot, 123 => :enomedium, 124 => :emediumtype, 125 => :ecanceled,
        126 => :enokey, 127 => :ekeyexpired, 128 => :ekeyrevoked, 129 => :ekeyrejected,
        130 => :eownerdead, 131 => :enotrecoverable, 132 => :erfkill, 133 => :ehwpoison
    )
end

# The gethostbyaddr() codes of <netdb.h> (`h_errno_symbols`), the same on Linux and macOS.
const SOCKET_H_ERRNO_SYMBOLS = Dict{Int, Symbol}(
    1 => :host_not_found, 2 => :try_again, 3 => :no_recovery, 4 => :no_data
)

"The getaddrinfo() codes of <netdb.h> (`gai_errno_symbols`), of macOS (`darwin`) or of glibc, whose -5 and -9 have a name only under
`_GNU_SOURCE`, without which nonblockio.c is compiled (swipl 10.1.20 answers 'ERROR_-9'); upstream's table has no EAI_OVERFLOW."
gai_errno_symbols(darwin::Bool=Sys.isapple())::Dict{Int, Symbol} =
    if darwin
        Dict{Int, Symbol}(
            1 => :eai_addrfamily, 2 => :eai_again, 3 => :eai_badflags, 4 => :eai_fail,
            5 => :eai_family, 6 => :eai_memory, 7 => :eai_nodata, 8 => :eai_noname,
            9 => :eai_service, 10 => :eai_socktype, 11 => :eai_system
        )
    else
        Dict{Int, Symbol}(
            -1 => :eai_badflags, -2 => :eai_noname, -3 => :eai_again, -4 => :eai_fail,
            -6 => :eai_family, -7 => :eai_socktype, -8 => :eai_service, -10 => :eai_memory,
            -11 => :eai_system
        )
    end
const SOCKET_GAI_ERRNO_SYMBOLS = gai_errno_symbols()

# PORT: nonblockio.c nbio_debug
# (upstream defines O_DEBUG in the file itself)
"Set the debug level of the socket calls, unless `level` is negative: the level before (nonblockio.c)."
function nbio_debug(level::Int)::Int
    old = NBIO_DEBUGGING[]
    if level >= 0                                               # -1 --> return current setting
        NBIO_DEBUGGING[] = level
    end
    return old
end

# PORT: nonblockio.c nbio_error
# DIVERGES: `gai` selects `TCP_GAI_ERRNO` and `herrno` `TCP_HERRNO`, else `TCP_ERRNO`.
"Raise `error(socket_error(Code, Message), _)` for `code`; false (nonblockio.c)."
function nbio_error(
    ld::PL_local_data{T}, code::Int; gai::Bool=false, herrno::Bool=false
)::Bool where {T}
    ld.exception_term != 0 && return false                  # if ( PL_exception(0) ) return FALSE;
    @static if Sys.iswindows()
        msg = WinSockError(code)
        symbol = wsa_error_symbol(code)
    else
        msg = if gai
            unsafe_string(@ccall gai_strerror(code::Cint)::Cstring)     # msg = gai_strerror(code);
        elseif herrno
            unsafe_string(@ccall hstrerror(code::Cint)::Cstring)        # msg = hstrerror(code);
        else
            Libc.strerror(code)                                         # msg = strerror(code);
        end
        symbols = if gai
            SOCKET_GAI_ERRNO_SYMBOLS
        elseif herrno
            SOCKET_H_ERRNO_SYMBOLS
        else
            SOCKET_ERRNO_SYMBOLS
        end
        symbol = get(symbols, code) do                              # error_symbol(code, ..)
            Symbol("ERROR_", code)
        end
    end
    a = PL_new_term_ref(ld)
    b = PL_new_term_ref(ld)
    formal = PL_new_term_ref(ld)
    swi = PL_new_term_ref(ld)
    except = PL_new_term_ref(ld)
    PL_put_atom(ld, a, mk_sym(T, symbol))
    PL_put_atom(ld, b, mk_sym(T, Symbol(msg)))
    PL_cons_functor(ld, formal, _err_functor(ld, :socket_error, 2), a, b)
    PL_cons_functor(ld, except, _err_functor(ld, :error, 2), formal, swi)
    return PL_raise_exception(ld, except)
end

# PORT: nonblockio.c nbio_last_error
"The text of the last error of `socket`; NULL (`nothing`) outside Windows (nonblockio.c)."
nbio_last_error(socket::plsocket)::Union{Nothing, String} = nothing

# PORT: nonblockio.c nbio_init
# DIVERGES: the functors and atoms upstream makes here are made where they are used, so there is no `initialised` to test: Windows
# counts the calls of `WSAStartup`, and `nbio_cleanup` ends one. `ld` is the engine of the warning.
"What the install function of a library over the socket calls runs first; `module_` is its name (nonblockio.c)."
function nbio_init(module_::String, ld::Union{Nothing, PL_local_data}=nothing)::Bool
    @static if Sys.iswindows()
        if nbio_wsa_startup() != 0
            ld === nothing ||
                PL_warning(_query_gd(ld), ld, "nbio_init() - WSAStartup failed.")
            return false
        end
    end
    return true
end

# PORT: nonblockio.c nbio_cleanup
"What the uninstall function of such a library runs: 0; only Windows has something to end (nonblockio.c)."
function nbio_cleanup()::Int
    @static if Sys.iswindows()
        @nbio_ccall WSACleanup()::Cint
    end
    return 0
end

# PORT: nonblockio.c nbio_socket
"A new socket of `domain` and `type`, or `nothing` with the error raised (nonblockio.c)."
function nbio_socket(
    ld::PL_local_data, domain::Cint, type::Cint, protocol::Cint
)::Union{Nothing, plsocket}
    sock = @nbio_ccall socket(
        domain::Cint, (type | SOCK_CLOEXEC)::Cint, protocol::Cint
    )::Cint
    if SOCK_CLOEXEC != 0 && sock < 0 && Libc.errno() == EINVAL  # no flag in this kernel
        sock = @nbio_ccall socket(domain::Cint, type::Cint, protocol::Cint)::Cint
    end
    if sock < 0
        nbio_error(ld, nbio_errno())
        return nothing
    end
    s = allocSocket(sock, domain, ld)
    @static Sys.iswindows() && nbio_grow_sndbuf(sock)
    return s
end

# PORT: nonblockio.c nbio_closesocket
"Close `s`: its streams where it has them, else the descriptor; 0 or less (nonblockio.c)."
function nbio_closesocket(ld::PL_local_data, s::plsocket)::Int
    VALID_SOCKET(s) || return -1
    rc = 0
    @atomic s.flags &= ~PLSOCK_VIRGIN
    if ((@atomic s.flags) & (PLSOCK_OUTSTREAM | PLSOCK_INSTREAM)) != 0
        flags = @atomic s.flags                                     # may drop out!
        input, output = s.input, s.output
        if (flags & PLSOCK_INSTREAM) != 0 && input !== nothing
            Slock(input) == 0 ? (rc += Sclose(input, ld)) : (rc -= 1)
        end
        if (flags & PLSOCK_OUTSTREAM) != 0 && output !== nothing
            Slock(output) == 0 ? (rc += Sclose(output, ld)) : (rc -= 1)
        end
    else
        if s.socket >= 0
            @nbio_ccall shutdown(s.socket::SOCKET, SHUT_RDWR::Cint)::Cint  # shutdown(socket->socket, SD_BOTH);
        end
        closeSocket(s, ld)
    end
    return rc
end

# PORT: nonblockio.c nbio_setopt as nbio_setopt_int
# DIVERGES: one function per argument type of the C varargs; the `TCP_REUSEADDR` and `TCP_NO_DELAY` cases.
"`setsockopt` of an int value: 0, or -1 with the error raised (nonblockio.c)."
function nbio_setopt_int(
    ld::PL_local_data, s::plsocket, level::Cint, option::Cint, value::Cint
)::Int
    VALID_SOCKET(s) || return -1
    ref = Ref{Cint}(value)
    rc = @nbio_ccall setsockopt(
        s.socket::SOCKET, level::Cint, option::Cint, ref::Ref{Cint}, 4::Cuint
    )::Cint                                                 # setsockopt(fd, level, option, &val, sizeof(val))
    if rc == -1
        nbio_error(ld, nbio_errno())
        return -1
    end
    return 0
end

# PORT: nonblockio.c nbio_fcntl
"`fcntl(2)` on the descriptor of `s`: 0, or -1 with the error raised (nonblockio.c)."
function nbio_fcntl(ld::PL_local_data, s::plsocket, op::Cint, arg::Cint)::Int
    VALID_SOCKET(s) || return -1
    @static Sys.iswindows() && return nbio_fcntl_nt(nbio_ioctlsocket, s, op, arg)
    fd = s.socket
    rc = @ccall fcntl(fd::Cint, op::Cint; arg::Cint)::Cint      # fcntl(socket->socket, op, arg)
    if rc == 0
        op == F_SETFL && arg == O_NONBLOCK && (@atomic s.flags |= PLSOCK_NONBLOCK)
    else
        nbio_error(ld, nbio_errno())
    end
    return Int(rc)
end

# PORT: nonblockio.c nbio_setopt as nbio_setopt_nonblock
# DIVERGES: the `TCP_NONBLOCK` case.
"Make `s` non-blocking: 0, or -1 with the error raised (nonblockio.c)."
nbio_setopt_nonblock(ld::PL_local_data, s::plsocket)::Int =
    nbio_fcntl(ld, s, F_SETFL, O_NONBLOCK)

# PORT: nonblockio.c nbio_setopt as nbio_setopt_dispatch
# DIVERGES: the `TCP_DISPATCH` case.
"Let `s` dispatch events while it waits, or not (nonblockio.c)."
function nbio_setopt_dispatch(s::plsocket, val::Bool)::Int
    VALID_SOCKET(s) || return -1
    if val
        @atomic s.flags |= PLSOCK_DISPATCH
    else
        @atomic s.flags &= ~PLSOCK_DISPATCH
    end
    return 0
end

# PORT: nonblockio.c nbio_setopt as nbio_setopt_device
# DIVERGES: the `SCK_BINDTODEVICE` case.
"`SO_BINDTODEVICE` of the device `dev`: 0, or -1 with the error raised (nonblockio.c)."
function nbio_setopt_device(ld::PL_local_data, s::plsocket, dev::Vector{UInt8})::Int
    VALID_SOCKET(s) || return -1
    opt = SO_BINDTODEVICE
    opt === nothing && return -2                                # #ifdef SO_BINDTODEVICE: Linux only
    rc = @nbio_ccall setsockopt(
        s.socket::SOCKET, SOL_SOCKET::Cint, opt::Cint, dev::Ptr{UInt8},
        length(dev)::Cuint
    )::Cint
    rc == 0 && return 0
    nbio_error(ld, nbio_errno())
    return -1
end

# ORIGINAL: `MSG_DONTWAIT` of <sys/socket.h> (Linux).
const MSG_DONTWAIT = Cint(something(os_number(:MSG_DONTWAIT), 0))  # not on Windows

# PORT: nonblockio.c nbio_recvfrom
# DIVERGES: `flags` is a keyword (library(tipc/tipc) passes `MSG_DONTWAIT`); library(socket) passes none.
"`recvfrom(2)` into `buf`, the sender into `from`: the number of bytes, or -1 (nonblockio.c)."
function nbio_recvfrom(
    ld::PL_local_data, s::plsocket, buf::Vector{UInt8}, from::Vector{UInt8},
    fromlen::Ref{Cuint}; flags::Cint=Cint(0)
)::Int
    VALID_SOCKET(s) || return -1
    while true
        @static if !Sys.iswindows()
            (flags & MSG_DONTWAIT) == 0 && !wait_socket(ld, s) && return -1
        end
        n = _nbio_ssize_t(-1)
        if (flags & MSG_DONTWAIT) != 0 || nbio_ready(ld, s, _POLLIN)
            fd = s.socket
            n = @nbio_ccall recvfrom(
                fd::SOCKET, buf::Ptr{UInt8}, length(buf)::os_bufsize_t,
                (flags | MSG_DONTWAIT)::Cint, from::Ptr{UInt8}, fromlen::Ref{Cuint}
            )::_nbio_ssize_t
        end
        if n == -1
            err = nbio_errno()
            if need_retry(ld, err)
                PL_handle_signals(ld) < 0 && return -1
                @static if Sys.iswindows()
                    wait_socket(ld, s) || return -1
                end
                if (flags & MSG_DONTWAIT) != 0                  # break: the caller reads errno
                    Libc.errno(err)
                    return -1
                end
                continue
            end
            nbio_error(ld, err)
            return -1
        end
        return Int(n)
    end
end

# PORT: nonblockio.c nbio_sendto
"`sendto(2)` of `data` to the address `to`: the number of bytes, or -1 (nonblockio.c)."
function nbio_sendto(
    ld::PL_local_data, s::plsocket, data::Vector{UInt8}, to::Vector{UInt8}
)::Int
    VALID_SOCKET(s) || return -1
    while true
        n = _nbio_ssize_t(-1)
        if nbio_ready(ld, s, _POLLOUT)
            fd = s.socket
            n = @nbio_ccall sendto(
                fd::SOCKET, data::Ptr{UInt8}, length(data)::os_bufsize_t,
                MSG_DONTWAIT::Cint,
                to::Ptr{UInt8}, length(to)::Cuint
            )::_nbio_ssize_t
        end
        if n < 0
            err = nbio_errno()
            if need_retry(ld, err)
                PL_handle_signals(ld) < 0 && return -1
                @static if Sys.iswindows()
                    wait_socket(ld, s) || return -1
                end
                continue
            end
            nbio_error(ld, err)
            return -1
        end
        return Int(n)
    end
end

# PORT: nonblockio.c nbio_setopt as nbio_setopt_stream
# DIVERGES: the `TCP_INSTREAM` and `TCP_OUTSTREAM` cases; the stream's direction selects the case.
"Record the input or output stream of `s` (nonblockio.c)."
function nbio_setopt_stream(s::plsocket, stream::IOSTREAM, input::Bool)::Int
    VALID_SOCKET(s) || return -1
    if input
        @atomic s.flags |= PLSOCK_INSTREAM
        @atomic s.flags &= ~PLSOCK_VIRGIN
        s.input = stream
    else
        @atomic s.flags |= PLSOCK_OUTSTREAM
        @atomic s.flags &= ~PLSOCK_VIRGIN
        s.output = stream
    end
    _nbio_register_symbol(s)
    return 0
end

# PORT: nonblockio.c nbio_get_flags
"The `PLSOCK_*` flags of `s` (nonblockio.c)."
nbio_get_flags(s::plsocket)::Int = VALID_SOCKET(s) ? (@atomic s.flags) : -1

# PORT: nonblockio.c nbio_bind
"`bind(2)` of the address `addr`: 0, or -1 with the error raised (nonblockio.c)."
function nbio_bind(ld::PL_local_data, s::plsocket, addr::Vector{UInt8})::Int
    VALID_SOCKET(s) || return -1
    fd = s.socket
    if (@nbio_ccall bind(fd::SOCKET, addr::Ptr{UInt8}, length(addr)::Cuint)::Cint) == -1     # bind(fd, addr, len)
        nbio_error(ld, nbio_errno())
        return -1
    end
    @atomic s.flags |= PLSOCK_BIND
    return 0
end

# PORT: nonblockio.c is_self_connected
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# (TCP allows this "simultaneous open" when a client connects to a local port nobody listens on and the system picks that
# same port as the client's local port.)
"Is the local address of the descriptor `sock` its peer's (nonblockio.c)?"
function is_self_connected(sock::Cint)::Bool
    here = zeros(UInt8, 128)                                    # struct sockaddr_storage local, peer
    peer = zeros(UInt8, 128)
    llen = Ref{Cuint}(128)
    plen = Ref{Cuint}(128)
    return @nbio_ccall(
               getsockname(sock::SOCKET, here::Ptr{UInt8}, llen::Ref{Cuint})::Cint
           ) == 0 &&
           @nbio_ccall(
               getpeername(sock::SOCKET, peer::Ptr{UInt8}, plen::Ref{Cuint})::Cint
           ) == 0 &&
           llen[] == plen[] &&
           view(here, 1:Int(llen[])) == view(peer, 1:Int(llen[]))
end

"`EISCONN` and `ECONNREFUSED` as `nbio_errno` gives them: `WSAEISCONN` and `WSAECONNREFUSED` on Windows."
const NBIO_EISCONN = Sys.iswindows() ? 10056 : Int(Libc.EISCONN)
const NBIO_ECONNREFUSED = Sys.iswindows() ? 10061 : Int(Libc.ECONNREFUSED)

@static if !Sys.iswindows()
    # ORIGINAL (S13FCLASS): the wait of `connect(2)`, difference (2): the call is made on a socket that does not block for its time, then the
    # socket is asked until the connection is made or refused, or a signal is pending: the call's EINTR. A second call goes on with the wait of the
    # first, as on Linux a blocking one does (EALREADY). A Unix socket whose server's queue is full says EAGAIN at once where a
    # blocking one waits: it pauses here, and its caller asks again (`need_retry`). A socket that the program made non-blocking is left alone.
    "`connect(2)` of the descriptor `fd` to `addr`: 0, or the errno; EINTR when a signal is pending."
    function _connect_wait(ld::PL_local_data, fd::Cint, addr::Vector{UInt8})::Int
        fl = @ccall fcntl(fd::Cint, F_GETFL::Cint; Cint(0)::Cint)::Cint
        blocks = fl >= 0 && (fl & O_NONBLOCK) == 0
        blocks && @ccall fcntl(fd::Cint, F_SETFL::Cint; (fl | O_NONBLOCK)::Cint)::Cint
        rc = @ccall connect(fd::Cint, addr::Ptr{UInt8}, length(addr)::Cuint)::Cint
        err = rc == 0 ? 0 : Int(Libc.errno())
        blocks || return err
        if err == Libc.EINPROGRESS || err == Libc.EALREADY
            if S__poll(ld, nothing, fd, _POLLOUT, -1) == S_SIGNALLED
                err = Int(Libc.EINTR)
            else
                val, len = Ref{Cint}(0), Ref{Cuint}(sizeof(Cint))
                rc = @ccall getsockopt(
                    fd::Cint, SOL_SOCKET::Cint, SO_ERROR::Cint, val::Ref{Cint},
                    len::Ref{Cuint}
                )::Cint
                err = rc == 0 ? Int(val[]) : Int(Libc.errno())
            end
        elseif err == Libc.EAGAIN
            S__poll(ld, nothing, Cint(-1), Cshort(0), 10)           # (no descriptor: a pause of 10 ms)
        end
        @ccall fcntl(fd::Cint, F_SETFL::Cint; fl::Cint)::Cint
        return err
    end
end

# PORT: nonblockio.c nbio_connect
# SYNC: 10.1.21 (packages-clib 5ff56f1)
"`connect(2)` to `addr`: 0, or -1 with the error raised (nonblockio.c)."
function nbio_connect(ld::PL_local_data, s::plsocket, addr::Vector{UInt8})::Int
    VALID_SOCKET(s) || return -1
    while true
        # connect(socket->socket, serv_addr, addrlen)
        err = @static if Sys.iswindows()
            fd = s.socket
            rc = @nbio_ccall connect(
                fd::SOCKET, addr::Ptr{UInt8}, length(addr)::Cuint
            )::Cint
            rc == 0 ? 0 : nbio_errno()
        else
            _connect_wait(ld, s.socket, addr)
        end
        if err != 0
            if need_retry(ld, err)
                PL_handle_signals(ld) < 0 && return -1
                @static if Sys.iswindows()
                    wait_socket(ld, s) || return -1
                end
                continue
            end
            err == NBIO_EISCONN && break
            nbio_error(ld, err)
            return -1
        end
        break
    end
    if (s.domain == AF_INET || s.domain == AF_INET6) && is_self_connected(s.socket)
        nbio_error(ld, NBIO_ECONNREFUSED)
        return -1
    end
    @atomic s.flags |= PLSOCK_CONNECT
    return 0
end

# PORT: nonblockio.c nbio_accept
# SYNC: 10.1.21 (packages-clib 5ff56f1)
"`accept(2)` on `master`, filling `addr`: the new socket, or `nothing` with the error raised (nonblockio.c)."
function nbio_accept(
    ld::PL_local_data, master::plsocket, addr::Vector{UInt8}
)::Union{Nothing, plsocket}
    VALID_SOCKET(master) || return nothing
    len = Ref{Cuint}(length(addr))
    while true
        @static if !Sys.iswindows()
            wait_socket(ld, master) || return nothing
        end
        PL_handle_signals(ld) < 0 && return nothing
        fd = master.socket
        NBIO_DEBUGGING[] >= 3 && Sdprintf(
            Serror(ld)::IOSTREAM, "[%d] calling accept(%d)\n", PL_thread_self(ld),
            Int(fd)
        )
        # accept(master->socket, addr, addrlen)
        # (`gc_safe`: it waits after all when the connection is gone, or another thread took it, since `nbio_ready`)
        slave = Cint(-1)
        if nbio_ready(ld, master, _POLLIN)
            slave = @nbio_ccall gc_safe = true accept(
                fd::SOCKET, addr::Ptr{UInt8}, len::Ref{Cuint}
            )::Cint
        end
        err = nbio_errno()
        NBIO_DEBUGGING[] >= 3 && Sdprintf(
            Serror(ld)::IOSTREAM, "[%d] accept(%d) --> %d\n", PL_thread_self(ld),
            Int(fd),
            Int(slave)
        )
        if slave == -1
            if need_retry(ld, err)
                @static if Sys.iswindows()
                    wait_socket(ld, master) || return nothing
                end
                continue
            end
            nbio_error(ld, err)
            return nothing
        end
        s = allocSocket(slave, master.domain, ld)
        @atomic s.flags |= PLSOCK_ACCEPT
        @static if !Sys.iswindows()
            ((@atomic master.flags) & PLSOCK_NONBLOCK) != 0 && nbio_setopt_nonblock(ld, s)
        end
        return s
    end
end

# PORT: nonblockio.c nbio_listen
"`listen(2)`: 0, or -1 with the error raised (nonblockio.c)."
function nbio_listen(ld::PL_local_data, s::plsocket, backlog::Int)::Int
    VALID_SOCKET(s) || return -1
    fd = s.socket
    if (@nbio_ccall listen(fd::SOCKET, backlog::Cint)::Cint) == -1     # listen(socket->socket, backlog)
        nbio_error(ld, nbio_errno())
        return -1
    end
    @atomic s.flags |= PLSOCK_LISTEN
    return 0
end

# nbio_read() and nbio_write() are called from the stream functions, perhaps without a foreign frame (flushing user_error
# while a message is printed). They raise nothing: -1 with errno set, and the stream layer reports the error.

# PORT: nonblockio.c nbio_read
# SYNC: 10.1.21 (packages-clib 5ff56f1)
"`recv(2)` of at most `count` bytes into `mem` after `from`: the count, or -1 (nonblockio.c)."
function nbio_read(
    ld::PL_local_data, s::plsocket, mem::Vector{UInt8}, from::Int, count::Int
)::Int
    VALID_SOCKET(s) || return -1
    while true
        @static if !Sys.iswindows()
            if !wait_socket(ld, s)
                Libc.errno(EPLEXCEPTION)
                return -1
            end
        end
        n = _nbio_ssize_t(-1)
        if nbio_ready(ld, s, _POLLIN)
            fd = s.socket
            n = GC.@preserve mem begin
                @nbio_ccall recv(
                    fd::SOCKET, (pointer(mem) + from)::Ptr{UInt8}, count::os_bufsize_t,
                    MSG_DONTWAIT::Cint
                )::_nbio_ssize_t
            end                                                 # recv(socket->socket, buf, bufSize, 0)
        end
        if n == -1
            err = nbio_errno()
            if need_retry(ld, err)
                if PL_handle_signals(ld) < 0
                    Libc.errno(EPLEXCEPTION)
                    return -1
                end
                @static if Sys.iswindows()
                    wait_socket(ld, s) || return -1
                end
                continue
            end
            Libc.errno(err)
            return -1
        end
        return Int(n)
    end
end

# PORT: nonblockio.c nbio_write
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: `MSG_NOSIGNAL` where upstream passes 0 and ignores SIGPIPE: a closed peer is EPIPE, not a signal.
"`send(2)` of all `count` bytes of `mem` after `from`: `count`, or -1 (nonblockio.c)."
function nbio_write(
    ld::PL_local_data, s::plsocket, mem::Vector{UInt8}, from::Int, count::Int
)::Int
    VALID_SOCKET(s) || return -1
    done = 0
    while done < count
        n = _nbio_ssize_t(-1)
        if nbio_ready(ld, s, _POLLOUT)
            fd = s.socket
            n = GC.@preserve mem begin
                @nbio_ccall send(
                    fd::SOCKET, (pointer(mem) + from + done)::Ptr{UInt8},
                    (count - done)::os_bufsize_t, (MSG_NOSIGNAL | MSG_DONTWAIT)::Cint
                )::_nbio_ssize_t
            end                                                 # send(socket->socket, str, len, 0)
        end
        if n < 0
            err = nbio_errno()
            if need_retry(ld, err)
                if PL_handle_signals(ld) < 0
                    Libc.errno(EPLEXCEPTION)
                    return -1
                end
                @static if Sys.iswindows()
                    wait_socket(ld, s) || return -1
                end
                continue
            end
            Libc.errno(err)
            return -1
        elseif n < count - done
            if PL_handle_signals(ld) < 0
                Libc.errno(EPLEXCEPTION)
                return -1
            end
        end
        done += Int(n)
    end
    return count
end

# PORT: nonblockio.c nbio_close_input
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: `ld` is the engine of the debug lines. (The output may be closed concurrently. Once our flag is cleared the other
# side may close and free the socket, so we are done with it before; only the closer that finds the other flag cleared
# closes the socket.)
"The input stream of `s` is closed; the descriptor goes with the last stream (nonblockio.c)."
function nbio_close_input(s::plsocket, ld::Union{Nothing, PL_local_data}=nothing)::Int
    VALID_SOCKET(s) || return -1
    rc = 0
    ld === nothing || _nbio_dprintf(
        ld, 2, "[%d]: nbio_close_input(%p, flags=0x%x)\n", PL_thread_self(ld), s.id,
        nbio_get_flags(s)
    )
    if ((@atomic s.flags) & PLSOCK_INSTREAM) != 0
        symbol = s.symbol                                   # closeSocket() may free socket
        s.input = nothing
        old = first(@atomic s.flags & ~PLSOCK_INSTREAM)
        (old & PLSOCK_OUTSTREAM) == 0 && (rc = closeSocket(s, ld))  # output was closed: we are last
        _nbio_unregister_symbol(s, symbol)
    end
    return rc
end

# PORT: nonblockio.c nbio_close_output
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: `ld` is the engine of the debug lines.
"The output stream of `s` is closed: `shutdown(SHUT_WR)` (nonblockio.c)."
function nbio_close_output(s::plsocket, ld::Union{Nothing, PL_local_data}=nothing)::Int
    VALID_SOCKET(s) || return -1
    rc = 0
    ld === nothing || _nbio_dprintf(
        ld, 2, "[%d]: nbio_close_output(%p, flags=0x%x)\n", PL_thread_self(ld), s.id,
        nbio_get_flags(s)
    )
    if ((@atomic s.flags) & PLSOCK_OUTSTREAM) != 0          # see nbio_close_input()
        symbol = s.symbol                                   # closeSocket() may free socket
        if s.socket >= 0
            @nbio_ccall shutdown(s.socket::SOCKET, SHUT_WR::Cint)::Cint    # shutdown(socket->socket, SHUT_WR);
        end
        s.output = nothing
        old = first(@atomic s.flags & ~PLSOCK_OUTSTREAM)
        if (old & PLSOCK_INSTREAM) == 0                     # input was closed: we are last
            rc = (rc + closeSocket(s, ld)) != 0 ? -1 : 0
        end
        _nbio_unregister_symbol(s, symbol)
    end
    return rc
end

# PORT: nonblockio.c nbio_fd
"The descriptor of `s`, or -1 with `errno` EINVAL when `s` is no socket (nonblockio.c)."
function nbio_fd(s::plsocket)::Cint
    VALID_SOCKET(s) || return Cint(-1)
    return s.socket
end

# PORT: nonblockio.c VALID_SOCKET
# DIVERGES: the answer is a Bool and the caller returns; "closed" as `is_nbio_socket`.
"False with errno EINVAL where `s` is closed (nonblockio.c)."
function VALID_SOCKET(s::plsocket)::Bool
    is_nbio_socket(s) && return true
    Libc.errno(EINVAL)
    return false
end

# PORT: nonblockio.c is_nbio_socket
# DIVERGES: a closed socket is one without a descriptor (upstream: its `magic` is changed by `closeSocket`).
"True while `s` is an open socket (nonblockio.c)."
is_nbio_socket(s::plsocket)::Bool = s.socket >= 0

# PORT: nonblockio.c nbio_domain
"The `AF_*` domain of `s` (nonblockio.c)."
nbio_domain(s::plsocket)::Cint = s.domain

# ── addresses ─────────────────────────────────────────────────────────────────────────────────────

# ORIGINAL (S13CSOCK): the leading fields of glibc's `struct addrinfo` (<netdb.h>), up to `ai_next`.
"`struct addrinfo`."
struct addrinfo
    ai_flags::Cint
    ai_family::Cint
    ai_socktype::Cint
    ai_protocol::Cint
    ai_addrlen::Cuint
    @static if Sys.isapple() || Sys.iswindows()                 # <netdb.h> of macOS, <ws2tcpip.h>: the name comes first
        ai_canonname::Ptr{UInt8}
        ai_addr::Ptr{UInt8}
    else
        ai_addr::Ptr{UInt8}
        ai_canonname::Ptr{UInt8}
    end
    ai_next::Ptr{addrinfo}
end

# PORT: nonblockio.c nbio_get_port
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: the port, or `nothing` where upstream returns false with the error raised.
"The port `Port` names: an integer, or the name of a TCP service (nonblockio.c)."
function nbio_get_port(ld::PL_local_data{T}, Port::term_t)::Union{Nothing, Int} where {T}
    name = PL_get_atom_chars(ld, Port)
    if name !== nothing
        cname = String(name[1:_c_strlen(name)])
        service = @nbio_ccall getservbyname(cname::Cstring, "tcp"::Cstring)::Ptr{UInt8}   # getservbyname(name, "tcp")
        if service == C_NULL
            PL_existence_error(ld, "service", Port)
            return nothing
        end
        # service->s_port, after s_name and s_aliases; a 64-bit <winsock2.h> has s_proto before it
        at = (Sys.iswindows() && Sys.WORD_SIZE == 64 ? 3 : 2) * sizeof(Ptr{UInt8})
        s_port = if Sys.iswindows()
            unsafe_load(Ptr{Int16}(service + at))
        else
            unsafe_load(Ptr{Cint}(service + at))
        end
        port = Int(ntoh(s_port % UInt16))                   # ntohs((uint16_t) service->s_port)
        _nbio_dprintf(ld, 1, "Service %s at port %d\n", cname, port)
        return port
    end
    port = PL_get_integer(ld, Port)
    if port !== nothing
        0 <= port <= 65535 && return port
        PL_domain_error(ld, "port", Port)
        return nothing
    end
    PL_type_error(ld, "port", Port)
    return nothing
end

# PORT: socket.c sizeof_sockaddr as sizeof_sockaddr_domain
# DIVERGES: from the domain, before the address is filled, where upstream reads `ss_family`; `AF_UNIX` addresses are
# sized by `af_unix_address`.
"The bytes of `sockaddr_in` or `sockaddr_in6` (socket.c)."
sizeof_sockaddr_domain(domain::Cint)::Int = domain == AF_INET6 ? 28 : 16

# PORT: nonblockio.c nbio_get_sockaddr
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: `storage` is the bytes of `sockaddr_in` or `sockaddr_in6`; `varport` is a `Ref` that stays 0 where
# upstream leaves `*varport` 0.
"Fill `storage` from `Address`, `Host:Port` or `Port`; `varport` takes an unbound port (nonblockio.c)."
function nbio_get_sockaddr(
    ld::PL_local_data{T}, socket::plsocket, Address::term_t, storage::Vector{UInt8},
    varport::Union{Nothing, Base.RefValue{term_t}}
)::Bool where {T}
    domain = socket.domain
    domain == AF_INET || domain == AF_INET6 ||
        return PL_domain_error(ld, "inet_socket", Address)
    fill!(storage, 0x00)                                        # memset(addr, 0, sizeof(*addr))
    os_sockaddr_family!(storage, domain, length(storage))       # sin_family (host order), sin_addr = INADDR_ANY

    if PL_is_functor(ld, Address, mk_sym(T, :(:)), 2)           # Host:Port
        arg = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, Address, arg)
        hostName = PL_get_chars(ld, arg, CVT_ATOM | CVT_STRING | CVT_LIST)
        if hostName !== nothing
            hints = zeros(UInt8, 48)                        # memset(&hints, 0, sizeof(hints))
            res = Ref{Ptr{addrinfo}}(C_NULL)
            host = String(copy(hostName))
            rc = GC.@preserve hints begin
                unsafe_store!(Ptr{Cint}(pointer(hints) + 4), socket.domain)    # hints.ai_family = socket->domain
                @nbio_ccall gc_safe = true getaddrinfo(
                    host::Cstring, C_NULL::Ptr{UInt8}, pointer(hints)::Ptr{UInt8},
                    res::Ref{Ptr{addrinfo}}
                )::Cint                                         # getaddrinfo(hostName, NULL, &hints, &res)
            end
            rc != 0 && return nbio_error(ld, Int(rc); gai=true)
            ai = unsafe_load(res[])
            if ai.ai_family != domain
                @nbio_ccall freeaddrinfo(res[]::Ptr{addrinfo})::Cvoid
                expected =
                    domain == AF_INET ? "Expected ip4 address" : "Expected ip6 address"
                return PL_warning(_query_gd(ld), ld, expected)
            end
            for i in (domain == AF_INET ? (5:8) : (9:24))       # memcpy(&addr->sin_addr, ..)
                storage[i] = unsafe_load(ai.ai_addr, i)
            end
            @nbio_ccall freeaddrinfo(res[]::Ptr{addrinfo})::Cvoid    # freeaddrinfo(res)
        elseif !nbio_get_ip(ld, domain, arg, storage)
            return PL_type_error(ld, "host_or_address", arg)
        end
        _PL_get_arg(ld, 2, Address, arg)
        Address = arg
    end

    port = 0
    if varport !== nothing && PL_is_variable(ld, Address)
        varport[] = Address
    else
        p = nbio_get_port(ld, Address)
        p === nothing && return false
        port = p
    end
    storage[3] = (port >> 8) % UInt8                            # addr4->sin_port = htons((uint16_t)port)
    storage[4] = port % UInt8
    return true
end

# PORT: nonblockio.c nbio_get_ip4
# DIVERGES: the address is written as the four bytes of `sin_addr` in `storage[5:8]`.
"Read `ip(A,B,C,D)` or `ip(any|broadcast|loopback)` into `storage`; raise on other terms if `error` (nonblockio.c)."
function nbio_get_ip4(
    ld::PL_local_data{T}, ip4::term_t, storage::Vector{UInt8}, error::Bool
)::Bool where {T}
    if PL_is_functor(ld, ip4, mk_sym(T, :ip), 4)
        hip = UInt32(0)
        a = PL_new_term_ref(ld)
        for i in 1:4
            _PL_get_arg(ld, i, ip4, a)
            ua = PL_cvt_i_uchar(ld, a)
            ua === nothing && return false
            hip |= UInt32(ua) << ((4 - i) * 8)
        end
        _store_ip4!(storage, hip)
        return true
    elseif PL_is_functor(ld, ip4, mk_sym(T, :ip), 1)
        a = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, ip4, a)
        id = PL_get_atom(ld, a)
        if id !== nothing
            if _sym_is(id, :any)                        # ip->s_addr = INADDR_ANY, as it is in memory
                _store_ip4!(storage, bswap(INADDR_ANY))
            elseif _sym_is(id, :broadcast)
                _store_ip4!(storage, bswap(INADDR_BROADCAST))
            elseif _sym_is(id, :loopback)               # no htonl here: the bytes are 01 00 00 7f
                _store_ip4!(storage, bswap(INADDR_LOOPBACK))
            else
                return PL_domain_error(ld, "ip4_symbolic_address", a)
            end
            return true
        end
    end
    error && return PL_domain_error(ld, "ip4_address", ip4)
    return false
end

# PORT: nonblockio.c nbio_get_ip6
# DIVERGES: the address is written as the sixteen bytes of `sin6_addr` in `storage[9:24]`.
"Read `ip(A,..,H)` into `storage` (nonblockio.c)."
function nbio_get_ip6(
    ld::PL_local_data{T}, ip8::term_t, storage::Vector{UInt8}
)::Bool where {T}
    PL_is_functor(ld, ip8, mk_sym(T, :ip), 8) || return PL_domain_error(ld, "ip6", ip8)
    a = PL_new_term_ref(ld)
    for i in 1:8
        _PL_get_arg(ld, i, ip8, a)
        ia = PL_cvt_i_ushort(ld, a)
        ia === nothing && return false
        storage[7 + 2 * i] = (ia >> 8) % UInt8                  # htons(ia)
        storage[8 + 2 * i] = ia % UInt8
    end
    return true
end

# PORT: nonblockio.c nbio_get_ip
"Read the address `Ip` of `domain` into `storage`; `AF_UNSPEC` takes either (nonblockio.c)."
function nbio_get_ip(
    ld::PL_local_data, domain::Cint, Ip::term_t, storage::Vector{UInt8}
)::Bool
    domain == AF_INET && return nbio_get_ip4(ld, Ip, storage, true)
    domain == AF_INET6 && return nbio_get_ip6(ld, Ip, storage)
    @assert domain == AF_UNSPEC
    return nbio_get_ip4(ld, Ip, storage, false) || nbio_get_ip6(ld, Ip, storage)
end

# ORIGINAL (S13CSOCK): the `memcpy` of `htonl(hip)` into `sin_addr`.
function _store_ip4!(storage::Vector{UInt8}, hip::UInt32)::Nothing
    for i in 1:4
        storage[4 + i] = (hip >> ((4 - i) * 8)) % UInt8
    end
    return nothing
end

# PORT: nonblockio.c nbio_unify_ip4
# DIVERGES: the term of `PL_unify_term` is built and then unified.
"Unify `Ip` with `ip(A,B,C,D)` of the host-order address `hip` (nonblockio.c)."
function nbio_unify_ip4(ld::PL_local_data{T}, Ip::term_t, hip::UInt32)::Bool where {T}
    a, b, c, d = PL_new_term_ref(ld),
    PL_new_term_ref(ld), PL_new_term_ref(ld),
    PL_new_term_ref(ld)
    PL_put_integer(ld, a, Int((hip >> 24) & 0xff))
    PL_put_integer(ld, b, Int((hip >> 16) & 0xff))
    PL_put_integer(ld, c, Int((hip >> 8) & 0xff))
    PL_put_integer(ld, d, Int(hip & 0xff))
    t = PL_new_term_ref(ld)
    PL_cons_functor(ld, t, _err_functor(ld, :ip, 4), a, b, c, d) || return false
    return PL_unify(ld, Ip, t)
end

# PORT: nonblockio.c nbio_unify_ip6
# DIVERGES: the term of `PL_unify_term` is built and then unified; `addr` is the sixteen bytes of `sin6_addr`.
"Unify `t` with `ip(A,..,H)` of an ip6 address (nonblockio.c)."
function nbio_unify_ip6(
    ld::PL_local_data{T}, t::term_t, addr::AbstractVector{UInt8}
)::Bool where {T}
    args = PL_new_term_refs(ld, 8)
    for i in 1:8
        PL_put_integer(ld, args + i - 1, (Int(addr[2 * i - 1]) << 8) | Int(addr[2 * i]))
    end
    ip = PL_new_term_ref(ld)
    PL_cons_functor_v(ld, ip, _err_functor(ld, :ip, 8), args) || return false
    return PL_unify(ld, t, ip)
end

# PORT: nonblockio.c nbio_unify_addr
# SYNC: 10.1.21 (packages-clib 5ff56f1)
"Unify `t` with the address of the `sockaddr` bytes `addr` (nonblockio.c)."
function nbio_unify_addr(ld::PL_local_data, t::term_t, addr::Vector{UInt8})::Bool
    family = os_sockaddr_family(addr)
    if family == AF_INET
        hip =
            (UInt32(addr[5]) << 24) | (UInt32(addr[6]) << 16) | (UInt32(addr[7]) << 8) |
            UInt32(addr[8])
        return nbio_unify_ip4(ld, t, hip)
    elseif family == AF_INET6
        return nbio_unify_ip6(ld, t, addr[9:24])
    end
    ex = new_term_ref(ld)
    PL_put_integer(ld, ex, Int(family))
    return PL_domain_error(ld, "socket_address_family", ex)
end
