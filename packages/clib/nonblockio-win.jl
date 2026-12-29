# UPSTREAM: swipl-devel packages/clib/nonblockio.c @ ed3593ebb246
# UPSTREAM: swipl-devel packages/clib/esymbols.ic @ ed3593ebb246
# CLASS: code
# COPYRIGHT: Copyright (c)  2004-2023, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13PLAT, S13PLAT2: nonblockio.c's `__WINDOWS__` arm. The texts and symbols of the socket errors, the names of the events, and the
# logic of `wait_socket`, `need_retry` and `nbio_fcntl` need no Windows: the calls are callables of a record `w` (as src/pl-nt.jl's), so
# a test on any system runs them. `NBIO_WIN32` and the functions behind `Sys.iswindows()` call ws2_32; nonblockio.jl's functions call
# them there. The numbers are those of <winsock2.h>, <ws2tcpip.h> and <winerror.h>, read in the mingw-w64 headers. NOT RUN on Windows.

# PORT: nonblockio.c edefs as WINSOCK_ERRORS
"The `(number, message)` rows of `WinSockError` (nonblockio.c)."
const WINSOCK_ERRORS = (
    (10013, "Permission denied"),
    (10048, "Address already in use"),
    (10049, "Cannot assign requested address"),
    (10047, "Address family not supported by protocol family"),
    (10037, "Operation already in progress"),
    (10053, "Software caused connection abort"),
    (10061, "Connection refused"),
    (10054, "Connection reset by peer"),
    (10039, "Destination address required"),
    (10014, "Bad address"),
    (10064, "Host is down"),
    (10065, "No route to host"),
    (10036, "Operation now in progress"),
    (10004, "Interrupted function call"),
    (10022, "Invalid argument"),
    (10056, "Socket is already connected"),
    (10024, "Too many open files"),
    (10040, "Message too long"),
    (10050, "Network is down"),
    (10052, "Network dropped connection on reset"),
    (10051, "Network is unreachable"),
    (10055, "No buffer space available"),
    (10042, "Bad protocol option"),
    (10057, "Socket is not connected"),
    (10038, "Socket operation on non-socket"),
    (10045, "Operation not supported"),
    (10046, "Protocol family not supported"),
    (10067, "Too many processes"),
    (10043, "Protocol not supported"),
    (10041, "Protocol wrong type for socket"),
    (10058, "Cannot send after socket shutdown"),
    (10044, "Socket type not supported"),
    (10060, "Connection timed out"),
    (10035, "Resource temporarily unavailable"),
    (10101, "Graceful shutdown in progress"),
    (10093, "Socket layer not initialised"),
    (11001, "Host not found"),
    (11004, "Valid name, no data record of requested type")
)

# PORT: nonblockio.c WinSockError
# DIVERGES: the arm without BILLY_GETS_BETTER, which nothing defines.
"The message for the Windows socket error `error` (nonblockio.c)."
function WinSockError(error::Int)::String
    for (index, string) in WINSOCK_ERRORS
        index == error && return string
    end
    return "Unknown error $error"
end

# PORT: nonblockio.c sepstrcatskip
# DIVERGES: the buffer is a growing `String`; it is its own end.
"Add `src` to `buf`, after a `|` when `buf` holds a name already (nonblockio.c)."
sepstrcatskip(buf::String, src::String)::String = isempty(buf) ? src : buf * "|" * src

# PORT: nonblockio.c event_name
"The names of the `FD_*` bits in `ev`, for the debug messages (nonblockio.c)."
function event_name(ev::Int)::String
    o = ""
    known = 0
    for (bit, name) in (
        (0x01, "FD_READ"), (0x02, "FD_WRITE"), (0x08, "FD_ACCEPT"), (0x10, "FD_CONNECT"),
        (0x20, "FD_CLOSE"), (0x04, "FD_OOB")
    )
        (ev & bit) != 0 && (o = sepstrcatskip(o, name))
        bit == 0x04 || (known |= Int(bit))              # upstream leaves FD_OOB out of the known bits
    end
    (ev & ~known) != 0 && (o = sepstrcatskip(o, "FD_???"))
    return o
end

# PORT: esymbols.ic wsa_errno_symbols as WSA_ERRNO_SYMBOLS
"The `(number, symbol)` rows of `wsa_errno_symbols` (esymbols.ic)."
const WSA_ERRNO_SYMBOLS = (
    (10013, :wsaeacces), (10048, :wsaeaddrinuse), (10049, :wsaeaddrnotavail),
    (10047, :wsaeafnosupport), (10037, :wsaealready), (10053, :wsaeconnaborted),
    (10061, :wsaeconnrefused), (10054, :wsaeconnreset), (10039, :wsaedestaddrreq),
    (10014, :wsaefault), (10064, :wsaehostdown), (10065, :wsaehostunreach),
    (10036, :wsaeinprogress), (10004, :wsaeintr), (10022, :wsaeinval), (10056, :wsaeisconn),
    (10024, :wsaemfile), (10040, :wsaemsgsize), (10050, :wsaenetdown),
    (10052, :wsaenetreset),
    (10051, :wsaenetunreach), (10055, :wsaenobufs), (10042, :wsaenoprotoopt),
    (10057, :wsaenotconn), (10038, :wsaenotsock), (10045, :wsaeopnotsupp),
    (10046, :wsaepfnosupport), (10067, :wsaeproclim), (10043, :wsaeprotonosupport),
    (10041, :wsaeprototype), (10058, :wsaeshutdown), (10044, :wsaesocktnosupport),
    (10060, :wsaetimedout), (10035, :wsaewouldblock), (10101, :wsaediscon),
    (10093, :wsanotinitialised), (11001, :wsahost_not_found), (11004, :wsano_data)
)

# PORT: esymbols.ic error_symbol as wsa_error_symbol
"The symbol of the Windows socket error `code`, `ERROR_<code>` for one without a row (esymbols.ic)."
function wsa_error_symbol(code::Int)::Symbol
    for (n, name) in WSA_ERRNO_SYMBOLS
        n == code && return name
    end
    return Symbol("ERROR_", code)
end

# PORT: nonblockio.c need_retry as need_retry_nt
"True where the call that set `error` is to be made again: WSAEINTR, WSAEWOULDBLOCK (nonblockio.c)."
function need_retry_nt(ld::PL_local_data, error::Int)::Bool
    if error == 10004 || error == 10035
        _nbio_dprintf(ld, 1, "need_retry(%d): %s\n", error, WinSockError(error))
        return true
    end
    return false
end

# PORT: nonblockio.c nbio_fcntl as nbio_fcntl_nt
"`fcntl` of the operation Windows has: `O_NONBLOCK`, by `ioctlsocket(socket)`; 0 or -1 as the C answers (nonblockio.c)."
function nbio_fcntl_nt(ioctlsocket::F, s::plsocket, op::Cint, arg::Cint)::Int where {F}
    (op == F_SETFL && arg == O_NONBLOCK) || return -1
    rval = ioctlsocket(s.socket)
    if rval != 0
        @atomic s.flags |= PLSOCK_NONBLOCK
        return 0
    end
    return -1
end

"The events of `wait_socket` that may carry an error, in its order: `(bit number, bit)`."
const NBIO_ERROR_EVENTS = ((4, 0x10), (3, 0x08), (0, 0x01), (1, 0x02))   # FD_CONNECT, FD_ACCEPT, FD_READ, FD_WRITE

# PORT: nonblockio.c wait_socket as wait_socket_nt
# DIVERGES: `w` has the calls: `msg_wait(event)` is `MsgWaitForMultipleObjects`, `enum_events(socket, event)` the 11 `int`s of the
# `WSANETWORKEVENTS` or `nothing`, `pump_messages(stop)` the message loop, false when `stop()` ended it.
"Wait for an event of the socket `s`, running the Windows messages; false when it left an exception (nonblockio.c)."
function wait_socket_nt(ld::PL_local_data, w::NamedTuple, s::plsocket)::Bool
    while true
        _nbio_dprintf(ld, 2, "waiting on socket: %d\n", Int(s.socket))
        index = w.msg_wait(s.event)
        if index == Int(typemax(UInt32))                        # WAIT_FAILED
            nbio_error(ld, w.last_error())
            return false
        elseif index == WAIT_OBJECT_0                           # socket event
            events = w.enum_events(s.socket, s.event)
            if events === nothing
                nbio_error(ld, w.wsa_last_error())
                return false
            end
            ev = Int(events[1])
            NBIO_DEBUGGING[] >= 2 && _nbio_dprintf(
                ld, 2, "WM_SOCKET on %d: ev=(%s)\n", Int(s.socket), event_name(ev)
            )
            for (nth, bit) in NBIO_ERROR_EVENTS
                (ev & bit) != 0 && events[nth + 2] != 0 || continue
                nbio_error(ld, Int(events[nth + 2]))
                return false
            end
            return true
        elseif index == WAIT_OBJECT_0 + 1                       # message event
            _nbio_dprintf(ld, 2, "interrupted socket: %p\n", Int(s.socket))
            if !w.pump_messages(() -> PL_handle_signals(ld) < 0)
                Libc.errno(EPLEXCEPTION)
                return false
            end
        end
    end
end

if Sys.iswindows()
    "`WSAEnumNetworkEvents(socket, event, &events)`: `lNetworkEvents` and the ten `iErrorCode`, `nothing` when it fails."
    function _nbio_enum_events(
        socket::Cint, event::Ptr{Cvoid}
    )::Union{Nothing, NTuple{11, Cint}}
        events = Ref(ntuple(_ -> Cint(0), 11))
        rc = @nbio_ccall WSAEnumNetworkEvents(
            socket::SOCKET, event::Ptr{Cvoid}, events::Ref{NTuple{11, Cint}}
        )::Cint
        return rc == -1 ? nothing : events[]                    # SOCKET_ERROR
    end

    "`ioctlsocket(socket, FIONBIO, &non_block)` with `non_block` 1."
    function nbio_ioctlsocket(socket::Cint)::Int
        non_block = Ref{UInt32}(1)
        return Int(
            @nbio_ccall ioctlsocket(
                socket::SOCKET, (os_number_ex(:FIONBIO) % Int32)::Int32,
                non_block::Ref{UInt32}
            )::Cint
        )
    end

    "The event of a new socket: `WSACreateEvent()`, and `WSAEventSelect` of every event but FD_OOB (nonblockio.c `allocSocket`)."
    function nbio_create_event(socket::Cint)::Ptr{Cvoid}
        event = @nbio_ccall WSACreateEvent()::Ptr{Cvoid}
        # FD_READ|FD_WRITE|FD_ACCEPT|FD_CONNECT|FD_CLOSE
        @nbio_ccall WSAEventSelect(socket::SOCKET, event::Ptr{Cvoid}, 0x3b::Int32)::Cint
        return event
    end

    "Windows 7 and older send from a buffer of 8K: make it 64K at least (nonblockio.c `nbio_socket`)."
    function nbio_grow_sndbuf(socket::Cint)::Nothing
        val = Ref{Cint}(0)
        len = Ref{Cint}(sizeof(Cint))
        rc = @nbio_ccall getsockopt(
            socket::SOCKET, SOL_SOCKET::Cint, SO_SNDBUF::Cint, val::Ref{Cint},
            len::Ref{Cint}
        )::Cint
        if rc == 0 && val[] < 65535
            val[] = 65535
            @nbio_ccall setsockopt(
                socket::SOCKET, SOL_SOCKET::Cint, SO_SNDBUF::Cint, val::Ref{Cint}, 4::Cint
            )::Cint
        end
        return nothing
    end

    "`WSAStartup(MAKEWORD(2,0), &WSAData)`: 0, or the error. The `WSADATA` of <winsock2.h> has 408 bytes."
    function nbio_wsa_startup()::Int
        data = zeros(UInt64, 51)
        return Int(@nbio_ccall WSAStartup(0x0002::UInt16, data::Ptr{UInt64})::Cint)
    end

    "The calls of Windows `wait_socket_nt` makes."
    const NBIO_WIN32 = (
        msg_wait=win32_msg_wait,
        last_error=win32_get_last_error,
        wsa_last_error=nbio_errno,
        enum_events=_nbio_enum_events,
        pump_messages=win32_pump_messages
    )
end
