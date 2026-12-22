# UPSTREAM: swipl-devel packages/clib/nonblockio.c, nonblockio.h @ 1bf95202fc6b
# CLASS: code
# COPYRIGHT: Copyright (c)  1999-2020, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13CSOCK (first half): the TCP/IPv4 calls of nonblockio.c as Linux compiles it; socket.jl includes the
# predicates.
#
# DIVERGES (named once here, cited by the functions):
#   (1) Linux only: the Windows event loop and the non-`poll` branches are not ported;
#   (2) no `PL_dispatch`: no socket has `PLSOCK_DISPATCH`, so a socket is blocking and `wait_socket` is true;
#   (3) AF_INET only: AF_INET6, AF_UNIX, UDP and multicast are the second step, refused by name in socket.jl;
#   (4) non-blocking mode (`TCP_NONBLOCK`) is not offered (it serves `PL_dispatch`);
#   (5) the constants of <sys/socket.h>, <netinet/in.h>, <netinet/tcp.h>, <netdb.h> and errno.h are glibc's for Linux,
#       and `struct sockaddr_in` is its 16 bytes in a `Vector{UInt8}`;
#   (6) the socket record does not hold its blob atom (`nbio_set_symbol`): socket.jl is to set no `release` hook,
#       so a socket that nothing closes stays open (atom GC does not close it)
#       and a closed socket's record stays in `NBIO_SOCKETS` (nothing calls `freeSocket`).

const AF_INET = Cint(2)
const SOCK_STREAM = Cint(1)
const SOL_SOCKET = Cint(1)
const SO_REUSEADDR = Cint(2)
const SO_SNDBUF = Cint(7)
const IPPROTO_TCP = Cint(6)
const TCP_NODELAY = Cint(1)
const SHUT_WR = Cint(1)
const SHUT_RDWR = Cint(2)
const MSG_NOSIGNAL = Cint(0x4000)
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
const AF_INET6 = Cint(10)
const SOCK_DGRAM = Cint(2)
const SO_BROADCAST = Cint(6)
const SO_BINDTODEVICE = Cint(25)
const IPPROTO_IP = Cint(0)
const IP_ADD_MEMBERSHIP = Cint(35)
const IP_DROP_MEMBERSHIP = Cint(36)
const F_SETFL = Cint(4)
const O_NONBLOCK = Cint(0x800)
const AI_CANONNAME = Cint(2)
const POLLIN = Cint(1)

# PORT: nonblockio.c plsocket
# DIVERGES: `magic` is the type, `next` the table `NBIO_SOCKETS`; the fields of (2) and (4) are left out.
mutable struct plsocket
    const id::Int64                     # what the blob of the socket holds (upstream: the pointer)
    socket::Cint                        # the OS descriptor, -1 when closed
    flags::Int                          # PLSOCK_*
    const domain::Cint                  # AF_*
    input::Union{Nothing, IOSTREAM}
    output::Union{Nothing, IOSTREAM}
end

# ORIGINAL (S13CSOCK): upstream's blob holds a `plsocket *`; a Julia object has no stable address.
const NBIO_SOCKETS = Dict{Int64, plsocket}()
const NBIO_LOCK = ReentrantLock()
const NBIO_NEXT = Ref{Int64}(0)

# PORT: nonblockio.c allocSocket
"A new socket record for the descriptor `fd` (nonblockio.c)."
function allocSocket(fd::Cint, domain::Cint)::plsocket
    lock(NBIO_LOCK) do
        NBIO_NEXT[] += 1
        s = plsocket(                                         # p->flags = DISPATCH|VIRGIN
            NBIO_NEXT[], fd, PLSOCK_DISPATCH | PLSOCK_VIRGIN, domain, nothing, nothing
        )
        NBIO_SOCKETS[s.id] = s
        return s
    end
end

# PORT: nonblockio.c freeSocket
"Forget the socket record `s` (nonblockio.c)."
function freeSocket(s::plsocket)::Nothing
    lock(NBIO_LOCK) do
        delete!(NBIO_SOCKETS, s.id)
    end
    return nothing
end

# PORT: nonblockio.c closeSocket
"Close the OS descriptor of `s`: 0, or -1 (nonblockio.c)."
function closeSocket(s::plsocket)::Int
    s.socket < 0 && return 0
    fd = s.socket
    s.socket = Cint(-1)
    return Int(@ccall close(fd::Cint)::Cint)                    # close(sock);
end

# PORT: nonblockio.c need_retry
"True where the call that set `error` is to be made again: EINTR, EAGAIN (nonblockio.c)."
need_retry(error::Int)::Bool = error == 4 || error == 11

# PORT: nonblockio.c wait_socket
# DIVERGES: there is no dispatch hook (`PL_dispatch_hook`), so `PL_dispatch` is its answer without one: nothing to
# run. A blocking socket waits in the call itself; a non-blocking one that dispatches polls for 250 ms, as
# upstream does when `PL_dispatch(PL_DISPATCH_INSTALLED)` answers false.
"Wait for input on `s` (nonblockio.c)."
function wait_socket(s::plsocket)::Bool
    if (s.flags & PLSOCK_DISPATCH) != 0 && (s.flags & PLSOCK_NONBLOCK) != 0
        fds = Cint[s.socket, POLLIN]                            # struct pollfd: fd; events, revents
        @ccall poll(fds::Ptr{Cint}, 1::Culong, 250::Cint)::Cint
    end
    return true
end

# The errno values a TCP call reports: glibc's number, the name `error_symbol` gives.
const SOCKET_ERRNO_SYMBOLS = Dict{Int, Symbol}(
    1 => :eperm, 4 => :eintr, 9 => :ebadf, 11 => :eagain, 12 => :enomem, 13 => :eacces,
    14 => :efault,
    22 => :einval, 24 => :emfile, 32 => :epipe, 88 => :enotsock, 92 => :enoprotoopt,
    95 => :eopnotsupp, 97 => :eafnosupport, 98 => :eaddrinuse, 99 => :eaddrnotavail,
    101 => :enetunreach,
    103 => :econnaborted, 104 => :econnreset, 105 => :enobufs, 106 => :eisconn,
    107 => :enotconn,
    110 => :etimedout, 111 => :econnrefused, 113 => :ehostunreach, 115 => :einprogress
)

# The gethostbyaddr() codes of glibc's <netdb.h> (`h_errno_symbols`).
const SOCKET_H_ERRNO_SYMBOLS = Dict{Int, Symbol}(
    1 => :host_not_found, 2 => :try_again, 3 => :no_recovery, 4 => :no_data
)

# The getaddrinfo() codes of glibc's <netdb.h> (`gai_errno_symbols`).
const SOCKET_GAI_ERRNO_SYMBOLS = Dict{Int, Symbol}(
    -1 => :eai_badflags, -2 => :eai_noname, -3 => :eai_again, -4 => :eai_fail,
    -6 => :eai_family,
    -7 => :eai_socktype, -8 => :eai_service, -10 => :eai_memory, -11 => :eai_system,
    -12 => :eai_overflow
)

# PORT: nonblockio.c nbio_error
# DIVERGES: `gai` selects `TCP_GAI_ERRNO` and `herrno` `TCP_HERRNO`, else `TCP_ERRNO`.
"Raise `error(socket_error(Code, Message), _)` for `code`; false (nonblockio.c)."
function nbio_error(
    ld::PL_local_data{T}, code::Int; gai::Bool=false, herrno::Bool=false
)::Bool where {T}
    ld.exception_term != 0 && return false                  # if ( PL_exception(0) ) return FALSE;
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
    a = new_term_ref(ld)
    b = new_term_ref(ld)
    formal = new_term_ref(ld)
    swi = new_term_ref(ld)
    except = new_term_ref(ld)
    PL_put_atom(ld, a, mk_sym(T, symbol))
    PL_put_atom(ld, b, mk_sym(T, Symbol(msg)))
    PL_cons_functor(ld, formal, _err_functor(ld, :socket_error, 2), a, b)
    PL_cons_functor(ld, except, _err_functor(ld, :error, 2), formal, swi)
    return PL_raise_exception(ld, except)
end

# PORT: nonblockio.c nbio_socket
"A new socket of `domain` and `type`, or `nothing` with the error raised (nonblockio.c)."
function nbio_socket(
    ld::PL_local_data, domain::Cint, type::Cint, protocol::Cint
)::Union{Nothing, plsocket}
    sock = @ccall socket(domain::Cint, type::Cint, protocol::Cint)::Cint    # socket(domain, type, protocol)
    if sock < 0
        nbio_error(ld, Int(Libc.errno()))
        return nothing
    end
    return allocSocket(sock, domain)
end

# PORT: nonblockio.c nbio_closesocket
"Close `s`: its streams where it has them, else the descriptor; 0 or less (nonblockio.c)."
function nbio_closesocket(ld::PL_local_data, s::plsocket)::Int
    rc = 0
    s.flags &= ~PLSOCK_VIRGIN
    if (s.flags & (PLSOCK_OUTSTREAM | PLSOCK_INSTREAM)) != 0
        flags = s.flags                                     # may drop out!
        input, output = s.input, s.output
        if (flags & PLSOCK_INSTREAM) != 0 && input !== nothing
            Slock(input) == 0 ? (rc += Sclose(input)) : (rc -= 1)
        end
        if (flags & PLSOCK_OUTSTREAM) != 0 && output !== nothing
            Slock(output) == 0 ? (rc += Sclose(output)) : (rc -= 1)
        end
    else
        if s.socket >= 0
            @ccall shutdown(s.socket::Cint, SHUT_RDWR::Cint)::Cint  # shutdown(socket->socket, SD_BOTH);
        end
        closeSocket(s)
    end
    return rc
end

# PORT: nonblockio.c nbio_setopt as nbio_setopt_int
# DIVERGES: one function per argument type of the C varargs; the `TCP_REUSEADDR` and `TCP_NO_DELAY` cases.
"`setsockopt` of an int value: 0, or -1 with the error raised (nonblockio.c)."
function nbio_setopt_int(
    ld::PL_local_data, s::plsocket, level::Cint, option::Cint, value::Cint
)::Int
    ref = Ref{Cint}(value)
    rc = @ccall setsockopt(
        s.socket::Cint, level::Cint, option::Cint, ref::Ref{Cint}, 4::Cuint
    )::Cint                                                 # setsockopt(fd, level, option, &val, sizeof(val))
    if rc == -1
        nbio_error(ld, Int(Libc.errno()))
        return -1
    end
    return 0
end

# PORT: nonblockio.c nbio_fcntl
"`fcntl(2)` on the descriptor of `s`: 0, or -1 with the error raised (nonblockio.c)."
function nbio_fcntl(ld::PL_local_data, s::plsocket, op::Cint, arg::Cint)::Int
    fd = s.socket
    rc = @ccall fcntl(fd::Cint, op::Cint; arg::Cint)::Cint      # fcntl(socket->socket, op, arg)
    if rc == 0
        op == F_SETFL && arg == O_NONBLOCK && (s.flags |= PLSOCK_NONBLOCK)
    else
        nbio_error(ld, Int(Libc.errno()))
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
    if val
        s.flags |= PLSOCK_DISPATCH
    else
        s.flags &= ~PLSOCK_DISPATCH
    end
    return 0
end

# PORT: nonblockio.c nbio_setopt as nbio_setopt_device
# DIVERGES: the `SCK_BINDTODEVICE` case.
"`SO_BINDTODEVICE` of the device `dev`: 0, or -1 with the error raised (nonblockio.c)."
function nbio_setopt_device(ld::PL_local_data, s::plsocket, dev::Vector{UInt8})::Int
    rc = @ccall setsockopt(
        s.socket::Cint, SOL_SOCKET::Cint, SO_BINDTODEVICE::Cint, dev::Ptr{UInt8},
        length(dev)::Cuint
    )::Cint
    rc == 0 && return 0
    nbio_error(ld, Int(Libc.errno()))
    return -1
end

# PORT: nonblockio.c nbio_recvfrom
# DIVERGES: the call passes no flags, so `MSG_DONTWAIT` is never set.
"`recvfrom(2)` into `buf`, the sender into `from`: the number of bytes, or -1 (nonblockio.c)."
function nbio_recvfrom(
    ld::PL_local_data, s::plsocket, buf::Vector{UInt8}, from::Vector{UInt8},
    fromlen::Ref{Cuint}
)::Int
    while true
        wait_socket(s) || return -1
        fd = s.socket
        n = @ccall recvfrom(
            fd::Cint, buf::Ptr{UInt8}, length(buf)::Csize_t, 0::Cint, from::Ptr{UInt8},
            fromlen::Ref{Cuint}
        )::Cssize_t
        if n == -1
            err = Int(Libc.errno())
            if need_retry(err)
                PL_handle_signals(ld) < 0 && return -1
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
    while true
        fd = s.socket
        n = @ccall sendto(
            fd::Cint, data::Ptr{UInt8}, length(data)::Csize_t, 0::Cint, to::Ptr{UInt8},
            length(to)::Cuint
        )::Cssize_t
        if n < 0
            err = Int(Libc.errno())
            if need_retry(err)
                PL_handle_signals(ld) < 0 && return -1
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
    if input
        s.flags |= PLSOCK_INSTREAM
        s.input = stream
    else
        s.flags |= PLSOCK_OUTSTREAM
        s.output = stream
    end
    return 0
end

# PORT: nonblockio.c nbio_get_flags
"The `PLSOCK_*` flags of `s` (nonblockio.c)."
nbio_get_flags(s::plsocket)::Int = s.flags

# PORT: nonblockio.c nbio_bind
"`bind(2)` of the address `addr`: 0, or -1 with the error raised (nonblockio.c)."
function nbio_bind(ld::PL_local_data, s::plsocket, addr::Vector{UInt8})::Int
    fd = s.socket
    if (@ccall bind(fd::Cint, addr::Ptr{UInt8}, length(addr)::Cuint)::Cint) == -1     # bind(fd, addr, len)
        nbio_error(ld, Int(Libc.errno()))
        return -1
    end
    s.flags |= PLSOCK_BIND
    return 0
end

# PORT: nonblockio.c nbio_connect
"`connect(2)` to `addr`: 0, or -1 with the error raised (nonblockio.c)."
function nbio_connect(ld::PL_local_data, s::plsocket, addr::Vector{UInt8})::Int
    while true
        fd = s.socket
        if (@ccall connect(fd::Cint, addr::Ptr{UInt8}, length(addr)::Cuint)::Cint) != 0     # connect(fd, addr, len)
            err = Int(Libc.errno())
            if need_retry(err)
                PL_handle_signals(ld) < 0 && return -1
                wait_socket(s) || return -1
                continue
            end
            err == 106 && break                                 # EISCONN
            nbio_error(ld, err)
            return -1
        end
        break
    end
    s.flags |= PLSOCK_CONNECT
    return 0
end

# PORT: nonblockio.c nbio_accept
"`accept(2)` on `master`, filling `addr`: the new socket, or `nothing` with the error raised (nonblockio.c)."
function nbio_accept(
    ld::PL_local_data, master::plsocket, addr::Vector{UInt8}
)::Union{Nothing, plsocket}
    len = Ref{Cuint}(length(addr))
    while true
        wait_socket(master) || return nothing
        PL_handle_signals(ld) < 0 && return nothing
        fd = master.socket
        slave = @ccall accept(fd::Cint, addr::Ptr{UInt8}, len::Ref{Cuint})::Cint    # accept(fd, addr, addrlen)
        if slave == -1
            err = Int(Libc.errno())
            need_retry(err) && continue
            nbio_error(ld, err)
            return nothing
        end
        s = allocSocket(slave, master.domain)
        s.flags |= PLSOCK_ACCEPT
        (s.flags & PLSOCK_NONBLOCK) != 0 && nbio_setopt_nonblock(ld, s)
        return s
    end
end

# PORT: nonblockio.c nbio_listen
"`listen(2)`: 0, or -1 with the error raised (nonblockio.c)."
function nbio_listen(ld::PL_local_data, s::plsocket, backlog::Int)::Int
    fd = s.socket
    if (@ccall listen(fd::Cint, backlog::Cint)::Cint) == -1     # listen(socket->socket, backlog)
        nbio_error(ld, Int(Libc.errno()))
        return -1
    end
    s.flags |= PLSOCK_LISTEN
    return 0
end

# PORT: nonblockio.c nbio_read
"`recv(2)` of at most `count` bytes into `mem` after `from`: the count, or -1 (nonblockio.c)."
function nbio_read(
    ld::PL_local_data, s::plsocket, mem::Vector{UInt8}, from::Int, count::Int
)::Int
    while true
        wait_socket(s) || return -1
        fd = s.socket
        n = GC.@preserve mem begin
            @ccall recv(
                fd::Cint, (pointer(mem) + from)::Ptr{UInt8}, count::Csize_t, 0::Cint
            )::Cssize_t
        end                                                     # recv(socket->socket, buf, bufSize, 0)
        if n == -1
            err = Int(Libc.errno())
            if need_retry(err)
                PL_handle_signals(ld) < 0 && return -1
                continue
            end
            nbio_error(ld, err)
            return -1
        end
        return Int(n)
    end
end

# PORT: nonblockio.c nbio_write
# DIVERGES: `MSG_NOSIGNAL` where upstream passes 0 and ignores SIGPIPE: a closed peer is EPIPE, not a signal.
"`send(2)` of all `count` bytes of `mem` after `from`: `count`, or -1 (nonblockio.c)."
function nbio_write(
    ld::PL_local_data, s::plsocket, mem::Vector{UInt8}, from::Int, count::Int
)::Int
    done = 0
    while done < count
        fd = s.socket
        n = GC.@preserve mem begin
            @ccall send(
                fd::Cint, (pointer(mem) + from + done)::Ptr{UInt8}, (count - done)::Csize_t,
                MSG_NOSIGNAL::Cint
            )::Cssize_t
        end                                                     # send(socket->socket, str, len, 0)
        if n < 0
            err = Int(Libc.errno())
            if need_retry(err)
                PL_handle_signals(ld) < 0 && return -1
                continue
            end
            nbio_error(ld, err)
            return -1
        elseif n < count - done
            PL_handle_signals(ld) < 0 && return -1
        end
        done += Int(n)
    end
    return count
end

# PORT: nonblockio.c nbio_close_input
"The input stream of `s` is closed; the descriptor goes with the last stream (nonblockio.c)."
function nbio_close_input(s::plsocket)::Int
    rc = 0
    if (s.flags & PLSOCK_INSTREAM) != 0
        s.flags &= ~PLSOCK_INSTREAM
        s.input = nothing
        (s.flags & (PLSOCK_INSTREAM | PLSOCK_OUTSTREAM)) == 0 && (rc = closeSocket(s))
    end
    return rc
end

# PORT: nonblockio.c nbio_close_output
"The output stream of `s` is closed: `shutdown(SHUT_WR)` (nonblockio.c)."
function nbio_close_output(s::plsocket)::Int
    rc = 0
    if (s.flags & PLSOCK_OUTSTREAM) != 0
        s.flags &= ~PLSOCK_OUTSTREAM
        if s.socket >= 0
            @ccall shutdown(s.socket::Cint, SHUT_WR::Cint)::Cint    # shutdown(socket->socket, SHUT_WR);
        end
        s.output = nothing
        if (s.flags & (PLSOCK_INSTREAM | PLSOCK_OUTSTREAM)) == 0
            rc = (rc + closeSocket(s)) != 0 ? -1 : 0
        end
    end
    return rc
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
    ai_addr::Ptr{UInt8}
    ai_canonname::Ptr{UInt8}
    ai_next::Ptr{addrinfo}
end

# PORT: nonblockio.c nbio_get_port
# DIVERGES: the port, or `nothing` where upstream returns false with the error raised.
"The port `Port` names: an integer, or the name of a TCP service (nonblockio.c)."
function nbio_get_port(ld::PL_local_data{T}, Port::term_t)::Union{Nothing, Int} where {T}
    name = PL_get_atom_chars(ld, Port)
    if name !== nothing
        cname = String(copy(name))
        service = @ccall getservbyname(cname::Cstring, "tcp"::Cstring)::Ptr{UInt8}   # getservbyname(name, "tcp")
        if service == C_NULL
            PL_existence_error(ld, "service", Port)
            return nothing
        end
        s_port = unsafe_load(Ptr{Cint}(service + 2 * sizeof(Ptr{UInt8})))   # service->s_port
        return Int(ntoh(s_port % UInt16))
    end
    port = PL_get_integer(ld, Port)
    port === nothing || return port
    PL_type_error(ld, "port", Port)
    return nothing
end

# PORT: socket.c sizeof_sockaddr as sizeof_sockaddr_domain
# DIVERGES: from the domain, before the address is filled, where upstream reads `ss_family`; `AF_UNIX` addresses are
# sized by `af_unix_address`.
"The bytes of `sockaddr_in` or `sockaddr_in6` (socket.c)."
sizeof_sockaddr_domain(domain::Cint)::Int = domain == AF_INET6 ? 28 : 16

# PORT: nonblockio.c nbio_get_sockaddr
# DIVERGES: `storage` is the bytes of `sockaddr_in` or `sockaddr_in6`; `varport` is a `Ref` that stays 0 where
# upstream leaves `*varport` 0.
"Fill `storage` from `Address`, `Host:Port` or `Port`; `varport` takes an unbound port (nonblockio.c)."
function nbio_get_sockaddr(
    ld::PL_local_data{T}, socket::plsocket, Address::term_t, storage::Vector{UInt8},
    varport::Union{Nothing, Base.RefValue{term_t}}
)::Bool where {T}
    domain = socket.domain
    @assert domain == AF_INET || domain == AF_INET6             # default: assert(0)
    fill!(storage, 0x00)                                        # memset(addr, 0, sizeof(*addr))
    storage[1] = domain % UInt8                                 # sin_family (host order), sin_addr = INADDR_ANY

    if PL_is_functor(ld, Address, mk_sym(T, :(:)), 2)           # Host:Port
        arg = new_term_ref(ld)
        _PL_get_arg(ld, 1, Address, arg)
        hostName = PL_get_chars(ld, arg, CVT_ATOM | CVT_STRING | CVT_LIST)
        if hostName !== nothing
            hints = zeros(UInt8, 48)                        # memset(&hints, 0, sizeof(hints))
            res = Ref{Ptr{addrinfo}}(C_NULL)
            host = String(copy(hostName))
            rc = GC.@preserve hints begin
                unsafe_store!(Ptr{Cint}(pointer(hints) + 4), socket.domain)    # hints.ai_family = socket->domain
                @ccall getaddrinfo(
                    host::Cstring, C_NULL::Ptr{UInt8}, pointer(hints)::Ptr{UInt8},
                    res::Ref{Ptr{addrinfo}}
                )::Cint                                         # getaddrinfo(hostName, NULL, &hints, &res)
            end
            rc != 0 && return nbio_error(ld, Int(rc); gai=true)
            ai = unsafe_load(res[])
            if ai.ai_family != domain
                @ccall freeaddrinfo(res[]::Ptr{addrinfo})::Cvoid
                expected =
                    domain == AF_INET ? "Expected ip4 address" : "Expected ip6 address"
                return PL_warning(_query_gd(ld), ld, expected)
            end
            for i in (domain == AF_INET ? (5:8) : (9:24))       # memcpy(&addr->sin_addr, ..)
                storage[i] = unsafe_load(ai.ai_addr, i)
            end
            @ccall freeaddrinfo(res[]::Ptr{addrinfo})::Cvoid    # freeaddrinfo(res)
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
    storage[3] = (port >> 8) % UInt8                            # addr4->sin_port = htons((short)port)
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
        a = new_term_ref(ld)
        for i in 1:4
            _PL_get_arg(ld, i, ip4, a)
            ua = PL_cvt_i_uchar(ld, a)
            ua === nothing && return false
            hip |= UInt32(ua) << ((4 - i) * 8)
        end
        _store_ip4!(storage, hip)
        return true
    elseif PL_is_functor(ld, ip4, mk_sym(T, :ip), 1)
        a = new_term_ref(ld)
        _PL_get_arg(ld, 1, ip4, a)
        id = PL_get_atom(ld, a)
        if id !== nothing
            if id == mk_sym(T, :any)                        # ip->s_addr = INADDR_ANY, as it is in memory
                _store_ip4!(storage, bswap(INADDR_ANY))
            elseif id == mk_sym(T, :broadcast)
                _store_ip4!(storage, bswap(INADDR_BROADCAST))
            elseif id == mk_sym(T, :loopback)               # no htonl here: the bytes are 01 00 00 7f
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
    a = new_term_ref(ld)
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
    a, b, c, d = new_term_ref(ld), new_term_ref(ld), new_term_ref(ld), new_term_ref(ld)
    PL_put_integer(ld, a, Int((hip >> 24) & 0xff))
    PL_put_integer(ld, b, Int((hip >> 16) & 0xff))
    PL_put_integer(ld, c, Int((hip >> 8) & 0xff))
    PL_put_integer(ld, d, Int(hip & 0xff))
    t = new_term_ref(ld)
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
    ip = new_term_ref(ld)
    PL_cons_functor_v(ld, ip, _err_functor(ld, :ip, 8), args) || return false
    return PL_unify(ld, t, ip)
end

# PORT: nonblockio.c nbio_unify_addr
"Unify `t` with the address of the `sockaddr` bytes `addr` (nonblockio.c)."
function nbio_unify_addr(ld::PL_local_data, t::term_t, addr::Vector{UInt8})::Bool
    family = reinterpret(UInt16, addr[1:2])[1]
    if family == AF_INET
        hip =
            (UInt32(addr[5]) << 24) | (UInt32(addr[6]) << 16) | (UInt32(addr[7]) << 8) |
            UInt32(addr[8])
        return nbio_unify_ip4(ld, t, hip)
    elseif family == AF_INET6
        return nbio_unify_ip6(ld, t, addr[9:24])
    end
    @assert false "nbio_unify_addr: address family"
    return false
end
