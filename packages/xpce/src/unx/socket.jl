# UPSTREAM: swipl-devel packages/xpce/src/unx/socket.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2024, University of Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class socket for the build with HAVE_SOCKET (UNIX_DOMAIN_SOCKETS), and the HAVE_WINSOCK branches of 11.1.0 for Windows: written, not verified
# on the system itself; the numbers are those of the mingw-w64 headers that src/msw/headers.jl names (winsock2.h, _wsa_errnos.h).
# A `struct sockaddr` is its bytes: the family in the first two, the rest as C lays it out.

# ORIGINAL (a definition of this file): <sys/socket.h>, <sys/un.h> and <netinet/in.h>.
const PF_UNIX = 1
const PF_INET = 2
const SOCK_STREAM = 1
const SOL_SOCKET = Sys.islinux() ? 1 : 0xffff
const SO_REUSEADDR = Sys.islinux() ? 2 : 4
const SOCKADDR_IN_SIZE = 16
const SOCKADDR_UN_SIZE = Sys.islinux() ? 110 : 106

# PORT: socket.c MAX_UN_ADDRESS_LEN
const MAX_UN_ADDRESS_LEN = SOCKADDR_UN_SIZE - 2

"The type of a socket: winsock2.h `UINT_PTR`, elsewhere socket.c's `#define SOCKET int`."
const SOCKET = Sys.iswindows() ? UInt : Cint
# PORT: socket.c INVALID_SOCKET
const INVALID_SOCKET = -1 % SOCKET

"`@winsock f(a::T, ...)::R`: the `@ccall` of a function of the C library, which Windows has in ws2_32."
macro winsock(call)
    call isa Expr && call.head === :(::) || error("@winsock f(a::T, ...)::R")
    f = call.args[1]::Expr
    name = Sys.iswindows() ? Expr(:., "ws2_32", QuoteNode(f.args[1])) : f.args[1]
    return esc(:(@ccall $(Expr(:(::), Expr(:call, name, f.args[2:end]...), call.args[2]))))
end

# ORIGINAL: an empty `struct sockaddr` of `size` bytes (the BSDs have its length before the family).
function sockaddr_socket(family::Int, size::Int)::Vector{UInt8}
    a = zeros(UInt8, size)
    @static if Sys.isbsd()
        a[1] = size % UInt8
        a[2] = family % UInt8
    else
        a[1:2] = reinterpret(UInt8, [family % UInt16])
    end
    return a
end

# ORIGINAL: `address.sin_port` as it lies in memory (network order), and `sin_addr` as a number.
sin_port_socket(a::Vector{UInt8})::UInt16 = reinterpret(UInt16, a[3:4])[1]
sin_addr_socket(a::Vector{UInt8})::UInt32 = ntoh(reinterpret(UInt32, a[5:8])[1])
function set_sin_port_socket(a::Vector{UInt8}, port::Int)::Nothing
    a[3:4] = reinterpret(UInt8, [hton(port % UInt16)])
    return nothing
end

@static if Sys.iswindows()
    const WSAEWOULDBLOCK = 10035
    WSAGetLastError()::Int = Int(@ccall "ws2_32".WSAGetLastError()::Cint)

    # PORT: socket.c wsock_err_list
    const wsock_err_list = Tuple{Int, String}[
        (10013, "Permission denied"),          # WSAEACCES
        (10048, "Address already in use"),          # WSAEADDRINUSE
        (10049, "Cannot assign requested address"),          # WSAEADDRNOTAVAIL
        (10047, "Address family not supported by protocol family"),          # WSAEAFNOSUPPORT
        (10037, "Operation already in progress"),          # WSAEALREADY
        (10053, "Software caused connection abort"),          # WSAECONNABORTED
        (10061, "Connection refused"),          # WSAECONNREFUSED
        (10054, "Connection reset by peer"),          # WSAECONNRESET
        (10039, "Destination address required"),          # WSAEDESTADDRREQ
        (10014, "Bad address"),          # WSAEFAULT
        (10064, "Host is down"),          # WSAEHOSTDOWN
        (10065, "No route to host"),          # WSAEHOSTUNREACH
        (10036, "Operation now in progress"),          # WSAEINPROGRESS
        (10004, "Interrupted function call"),          # WSAEINTR
        (10022, "Invalid argument"),          # WSAEINVAL
        (10056, "Socket is already connected"),          # WSAEISCONN
        (10024, "Too many open files"),          # WSAEMFILE
        (10040, "Message too long"),          # WSAEMSGSIZE
        (10050, "Network is down"),          # WSAENETDOWN
        (10052, "Network dropped connection on reset"),          # WSAENETRESET
        (10051, "Network is unreachable"),          # WSAENETUNREACH
        (10055, "No buffer space available"),          # WSAENOBUFS
        (10042, "Bad protocol option"),          # WSAENOPROTOOPT
        (10057, "Socket is not connected"),          # WSAENOTCONN
        (10038, "Socket operation on non-socket"),          # WSAENOTSOCK
        (10045, "Operation not supported"),          # WSAEOPNOTSUPP
        (10046, "Protocol family not supported"),          # WSAEPFNOSUPPORT
        (10067, "Too many processes"),          # WSAEPROCLIM
        (10043, "Protocol not supported"),          # WSAEPROTONOSUPPORT
        (10041, "Protocol wrong type for socket"),          # WSAEPROTOTYPE
        (10058, "Cannot send after socket shutdown"),          # WSAESHUTDOWN
        (10044, "Socket type not supported"),          # WSAESOCKTNOSUPPORT
        (10060, "Connection timed out"),          # WSAETIMEDOUT
        (10035, "Resource temporarily unavailable"),          # WSAEWOULDBLOCK
        (10101, "Graceful shutdown in progress")          # WSAEDISCON
    ]

    # PORT: socket.c SockError
    function SockError()::Name
        err = WSAGetLastError()

        err == 0 && return Name(NIL)
        for (id, description) in wsock_err_list
            id == err && return CtoName(description)
        end

        return WinStrError(err)
    end
else
    # PORT: socket.c SockError
    SockError()::Name = getOsErrorPce(GD.PCE)
end

# PORT: socket.c SocketHandle
# SYNC: 11.1.0 xpce 1f13eef57
@inline SocketHandle(s::Socket)::SOCKET = s.rdfd % SOCKET

"The changing statics of socket.c."
mutable struct socket_state
    SocketChain::Union{Nothing, Chain}      # Available open sockets
    initialised::Int                        # setupSockets()
    socket_state() = new(nothing, 0)
end
const S_socket = socket_state()

# PORT: socket.c closeAllSockets
@pce function closeAllSockets(status_::Int)::Nothing
    @for_chain S_socket.SocketChain s closeSocket(s)
end

# PORT: socket.c setupSockets
function setupSockets()::Nothing
    if S_socket.initialised == 0
        @static if Sys.iswindows()
            data = zeros(UInt64, 64)            # WSADATA, 408 bytes: wVersion, wHighVersion, ...
            wversion = 0x0002                   # MAKEWORD(2, 0)

            if (@ccall "ws2_32".WSAStartup(wversion::UInt16, data::Ptr{UInt64})::Cint) != 0
                errorPce(NIL, NAME_socket, NAME_initialise, SockError())
            end
        end
        at_pce_exit(closeAllSockets, ATEXIT_FIFO)
        S_socket.initialised += 1
    end
    return nothing
end

# PORT: socket.c initialiseSocket
@pce function initialiseSocket(s::Socket, address::PceAny, domain::Name)::status
    setupSockets()

    initialiseStream(s, NIL, NIL, NIL, DEFAULT)

    if isDefault(domain)
        if instanceOfObject(address, GD.ClassFile)
            domain = NAME_unix
        elseif instanceOfObject(address, GD.ClassTuple) || isInteger(address)
            domain = NAME_inet
        else
            return errorPce(s, NAME_noDomain)
        end
    end

    @assign s domain domain
    @assign s address address
    @assign s status NAME_idle

    return SUCCEED
end

# PORT: socket.c registerSocket
"Does not influence GC."
@pce function registerSocket(s::Socket)::Nothing
    flags = s.flags
    refs = s.references
    appendChain(S_socket.SocketChain, s)
    s.flags = flags
    s.references = refs
end

# PORT: socket.c unregisterSocket
@pce function unregisterSocket(s::Socket)::Nothing
    flags = s.flags
    refs = s.references
    addCodeReference(s)                         # avoid drop-out
    deleteChain(S_socket.SocketChain, s)
    s.flags = flags
    s.references = refs
end

# PORT: socket.c registerClientSocket
@pce function registerClientSocket(s::Socket, client::Socket)::status
    flags = s.flags
    refs = s.references

    appendChain(s.clients, client)
    @assign client master s

    s.flags = flags
    s.references = refs

    return SUCCEED
end

# PORT: socket.c unregisterClientSocket
@pce function unregisterClientSocket(s::Socket, client::Socket)::status
    flags = s.flags
    refs = s.references

    addCodeReference(s)                         # avoid drop-out
    notNil(s.clients) && deleteChain(s.clients, client)
    @assign client master NIL
    s.flags = flags
    s.references = refs

    return SUCCEED
end

# PORT: socket.c unlinkSocket
@pce function unlinkSocket(s::Socket)::status
    return closeSocket(s)
end

# PORT: socket.c cloneSocket
@pce function cloneSocket(s::Socket, clone::Socket)::status
    clonePceSlots(s, clone)

    clone.rdfd = clone.wrfd = -1
    clone.ws_ref = nothing
    clone.input_buffer = nothing
    clone.input_allocated = clone.input_p = 0
    clone.input_pending = nothing
    clone.input_pending_len = 0

    return SUCCEED
end

# ── print name ──────────────────────────────────────────────────────────────────────────────────────────

# PORT: socket.c getPrintNameSocket
@pce function getPrintNameSocket(s::Socket)::Union{Nothing, StringObj}
    tmp = PceString()
    av = PceAny[nothing, nothing, nothing]

    av[1] = getClassNameObject(s)

    if instanceOfObject(s.address, GD.ClassTuple)
        t = PceTuple(s.address)
        av[2] = t.first
        av[3] = t.second
        an = 3
        fmt = CtoName("%s(%s:%d)")
    else
        av[2] = getPCE(s.address, NAME_printName)
        an = 2
        fmt = CtoName("%s(%s)")
    end

    str_writefv(tmp, fmt, an, av)
    sobj = StringToString(tmp)
    str_unalloc(tmp)

    return sobj
end

# ── create/connect/etc ──────────────────────────────────────────────────────────────────────────────────

# PORT: socket.c createSocket
# SYNC: 11.1.0 xpce 1f13eef57
@pce function createSocket(s::Socket)::status
    if SocketHandle(s) == INVALID_SOCKET
        closeSocket(s)

        if s.domain == NAME_unix
            Sys.iswindows() && return errorPce(s, NAME_noSocketDomain, NAME_unix)
            domain = PF_UNIX
        else # if s.domain == NAME_inet
            domain = PF_INET
        end

        mss = @winsock socket(domain::Cint, SOCK_STREAM::Cint, 0::Cint)::SOCKET
        mss == INVALID_SOCKET && return errorPce(s, NAME_socket, NAME_create, SockError())

        s.rdfd = s.wrfd = mss % Int
    end

    return SUCCEED
end

# PORT: socket.c unix_address_socket
"The address of `s` in `address` (C: a `struct sockaddr_un *`, its length in `len`)."
@pce function unix_address_socket(
    s::Socket, address::Ref{Vector{UInt8}}, len::Ref{Int}
)::status
    name = getOsNameFile(s.address)

    name === nothing && return FAIL
    path = strName(name)
    len[] = sizeof(path) + 1
    if len[] > MAX_UN_ADDRESS_LEN
        return errorPce(s, NAME_socket, NAME_address, CtoName("Name too long"))
    end
    address[] = sockaddr_socket(PF_UNIX, SOCKADDR_UN_SIZE)
    copyto!(address[], 3, codeunits(path), 1, sizeof(path))
    len[] += 2

    return SUCCEED
end

# ORIGINAL: getaddrinfo() for an AF_INET address: the four bytes of the first one, or `nothing`.
function inet_host_socket(hostname::String)::Union{Nothing, Vector{UInt8}}
    hints = zeros(Cint, 12)                     # struct addrinfo
    hints[2] = PF_INET                          # ai_family
    res = Ref{Ptr{UInt8}}(C_NULL)
    rc = @winsock getaddrinfo(
        hostname::Cstring, C_NULL::Ptr{Cvoid}, hints::Ptr{Cint}, res::Ptr{Ptr{UInt8}}
    )::Cint
    rc == 0 || return nothing
    ai_addr = unsafe_load(Ptr{Ptr{UInt8}}(res[] + (Sys.islinux() ? 24 : 32)))
    addr = UInt8[unsafe_load(ai_addr, i) for i in 5:8]
    @winsock freeaddrinfo(res[]::Ptr{UInt8})::Cvoid
    return addr
end

# PORT: socket.c inet_address_socket
"The address of `s` in `address` (C: a `struct sockaddr_in *`, its length in `len`)."
@pce function inet_address_socket(
    s::Socket, address::Ref{Vector{UInt8}}, len::Ref{Int}
)::status
    address[] = sockaddr_socket(PF_INET, SOCKADDR_IN_SIZE)
    len[] = SOCKADDR_IN_SIZE

    if instanceOfObject(s.address, GD.ClassTuple)       # client
        t = PceTuple(s.address)

        hostname = checkType(t.first, GD.TypeName, NIL)
        if hostname === nothing
            return errorPce(t.first, NAME_unexpectedType, GD.TypeName)
        end
        port = checkType(t.second, GD.TypeInt, NIL)
        if port === nothing
            return errorPce(t.second, NAME_unexpectedType, GD.TypeInt)
        end

        addr = inet_host_socket(strName(hostname))
        addr === nothing && return errorPce(s, NAME_noHost, hostname)
        copyto!(address[], 5, addr, 1, 4)
        set_sin_port_socket(address[], valInt(port))
    elseif isInteger(s.address)                         # server
        set_sin_port_socket(address[], valInt(s.address))
        # htonl(INADDR_ANY) is 0
    else
        return errorPce(s.address, NAME_unexpectedType, CtoType("tuple"))
    end

    return SUCCEED
end

# PORT: socket.c bindSocket
@pce function bindSocket(s::Socket, reuse::BoolObj)::status
    address = Ref(UInt8[])
    len = Ref(0)

    @TRY createSocket(s)

    if s.domain == NAME_unix
        @TRY unix_address_socket(s, address, len)
        rval = @winsock bind(
            SocketHandle(s)::SOCKET, address[]::Ptr{UInt8}, len[]::Cuint
        )::Cint
        # SYNC: 11.1.0 xpce 7111d37c2
        # Only the owner may connect: whoever connects to a server socket talks to this process.  The mode does not depend on the
        # umask and the directory.  As nobody can connect before listen(), the mode is set in time.
        @static if !Sys.iswindows()
            if rval == 0
                path = strName(getOsNameFile(s.address))
                if (@ccall chmod(path::Cstring, 0o600::Base.Cmode_t)::Cint) != 0
                    return errorPce(s, NAME_socket, NAME_bind, SockError())
                end
            end
        end
    else # if s.domain == NAME_inet
        @TRY inet_address_socket(s, address, len)

        if reuse == ON
            value = Ref{Cint}(1)

            @DEBUG NAME_socket Cprintf("Setting SO_REUSEADDR\n")
            rc = @winsock setsockopt(
                SocketHandle(s)::SOCKET, SOL_SOCKET::Cint, SO_REUSEADDR::Cint,
                value::Ptr{Cint}, sizeof(Cint)::Cuint
            )::Cint
            if rc < 0
                return errorPce(s, NAME_socket, NAME_setsockopt, SockError())
            end
        end

        rval = @winsock bind(
            SocketHandle(s)::SOCKET, address[]::Ptr{UInt8}, len[]::Cuint
        )::Cint
        if rval == 0
            if s.address == ZERO || (
                instanceOfObject(s.address, GD.ClassTuple) &&
                PceTuple(s.address).second == ZERO
            )
                addr = zeros(UInt8, SOCKADDR_IN_SIZE)
                alen = Ref{Cuint}(SOCKADDR_IN_SIZE)
                rc = @winsock getsockname(
                    SocketHandle(s)::SOCKET, addr::Ptr{UInt8}, alen::Ptr{Cuint}
                )::Cint
                if rc != 0
                    return errorPce(s, NAME_socket, NAME_getsockname, SockError())
                elseif s.address == ZERO
                    @assign s address toInt(ntoh(sin_port_socket(addr)))
                else
                    t = PceTuple(s.address)
                    @assign t second toInt(ntoh(sin_port_socket(addr)))
                end
            end
        end
    end

    if rval != 0
        return errorPce(s, NAME_socket, NAME_bind, SockError())
    end

    return SUCCEED
end

# PORT: socket.c accept_failed
# SYNC: 11.1.0 xpce 1f13eef57
"""
The listening socket is non-blocking on Windows (see add_socket_to_watch()), so accept() may find nothing. That is not an error.
"""
@pce function accept_failed(s::Socket)::status
    @static if Sys.iswindows()
        WSAGetLastError() == WSAEWOULDBLOCK && return FAIL
    else
        # C also asks for EWOULDBLOCK, which Base.Libc has not: it is the number of EAGAIN on Linux, macOS and the BSDs
        Libc.errno() == Libc.EAGAIN && return FAIL
    end
    return errorPce(s, NAME_socket, NAME_accept, SockError())
end

# PORT: socket.c acceptSocket
# SYNC: 11.1.0 xpce 1f13eef57
"(C also asks for the name of the client, `client_address`, and does not use it.)"
@pce function acceptSocket(s::Socket)::status
    address = zeros(UInt8, SOCKADDR_UN_SIZE)
    len = Ref{Cuint}(s.domain == NAME_unix ? SOCKADDR_UN_SIZE : SOCKADDR_IN_SIZE)
    id2 = @winsock accept(
        SocketHandle(s)::SOCKET, address::Ptr{UInt8}, len::Ptr{Cuint}
    )::SOCKET
    id2 == INVALID_SOCKET && return accept_failed(s)

    clone = getPCE(s, NAME_clone)
    clone === nothing && return errorPce(s, NAME_failedToClone)
    s2 = Socket(clone)
    s2.rdfd = s2.wrfd = id2 % Int
    @assign s2 input_message s.input_message
    @assign s2 status NAME_accepted
    registerClientSocket(s, s2)

    inputStream(s2, DEFAULT)
    if notNil(s.accept_message)
        forwardReceiverCode(s.accept_message, s, s2)
    end

    return SUCCEED
end

# PORT: socket.c RANDOM
RANDOM()::Int = Int(@ccall rand()::Cint)

# PORT: socket.c listenSocket
@pce function listenSocket(
    s::Socket, accept_message::Code, backlog::PceInt, reuse::BoolObj
)::status
    isDefault(backlog) && (backlog = toInt(5))

    @TRY bindSocket(s, reuse)

    if (@winsock listen(SocketHandle(s)::SOCKET, valInt(backlog)::Cint)::Cint) != 0
        return errorPce(s, NAME_socket, NAME_listen, SockError())
    end

    @assign s status NAME_listen
    notDefault(accept_message) && @assign s accept_message accept_message
    @assign s clients newObject(GD.ClassChain)
    registerSocket(s)

    if notNil(s.authority)
        passwd = toInt(RANDOM())

        @TRY openFile(s.authority, NAME_write, DEFAULT, DEFAULT)
        if instanceOfObject(s.address, GD.ClassFile)
            sendPCE(
                s.authority, NAME_format, CtoName("unix %s\n%d\n"),
                getAbsolutePathFile(s.address)
            )
        elseif instanceOfObject(s.address, GD.ClassTuple)
            t = PceTuple(s.address)

            sendPCE(
                s.authority, NAME_format, CtoName("inet %s:%d\n%d\n"),
                t.first, t.second, passwd
            )
        else
            sendPCE(
                s.authority, NAME_format, CtoName("inet %s:%d\n%d\n"),
                getHostnamePce(GD.PCE), s.address, passwd
            )
        end
        @TRY closeFile(s.authority)
    end

    ws_listen_socket(s)

    return SUCCEED
end

# PORT: socket.c connectSocket
@pce function connectSocket(s::Socket)::status
    address = Ref(UInt8[])
    len = Ref(0)

    s.status == NAME_connected && return SUCCEED

    @TRY createSocket(s)

    if s.domain == NAME_unix
        @TRY unix_address_socket(s, address, len)
    else # if s.domain == NAME_inet
        @TRY inet_address_socket(s, address, len)
    end
    rval = @winsock connect(
        SocketHandle(s)::SOCKET, address[]::Ptr{UInt8}, len[]::Cuint
    )::Cint

    rval != 0 && return errorPce(s, NAME_socket, NAME_connect, SockError())

    @assign s status NAME_connected
    registerSocket(s)

    inputStream(s, DEFAULT)

    return SUCCEED
end

# PORT: socket.c getPeerNameSocket
@pce function getPeerNameSocket(s::Socket)::PceAny
    unix = s.domain == NAME_unix
    address = zeros(UInt8, SOCKADDR_UN_SIZE)
    len = Ref{Cuint}(unix ? SOCKADDR_UN_SIZE : SOCKADDR_IN_SIZE)

    rc = @winsock getpeername(
        SocketHandle(s)::SOCKET, address::Ptr{UInt8}, len::Ptr{Cuint}
    )::Cint
    if rc < 0
        errorPce(s, NAME_socket, NAME_peerName, SockError())
        return nothing
    end

    if unix
        path = address[3:end]
        n = something(findfirst(==(0x00), path), length(path) + 1) - 1
        return CtoName(String(path[1:n]))
    else # if s.domain == NAME_inet
        port = sin_port_socket(address)
        addr = Int(sin_addr_socket(address))    # TBD
        aname = string(
            (addr >> 24) & 0xff, '.', (addr >> 16) & 0xff, '.',
            (addr >> 8) & 0xff, '.', addr & 0xff
        )

        return answerObject(GD.ClassTuple, CtoName(aname), toInt(port))
    end
end

# ── exceptions ──────────────────────────────────────────────────────────────────────────────────────────

# PORT: socket.c eofSocket
@pce function eofSocket(s::Socket)::status
    s.status == NAME_accepted && freeObject(s)

    return SUCCEED
end

# PORT: socket.c brokenPipeSocket
@pce function brokenPipeSocket(s::Socket)::status
    return SUCCEED
end

# PORT: socket.c closeSocket
@pce function closeSocket(s::Socket)::status
    closeStream(s)

    if notNil(s.clients)                        # destroy clients
        @for_chain s.clients client closeSocket(client)
    end
    if notNil(s.master)                         # delete client <->master link
        unregisterClientSocket(s.master, s)
    end

    if s.domain == NAME_unix && s.status == NAME_listen # remove from file-system
        removeFile(s.address)
    end

    @assign s status NAME_idle
    unregisterSocket(s)

    return SUCCEED
end

# ── class declaration ───────────────────────────────────────────────────────────────────────────────────

# PORT: socket.c T_listen as T_listen_socket
const T_listen_socket = ["accept_message=[code]*", "backlog=[{1..5}]", "reuse=[bool]"]
# PORT: socket.c T_initialise as T_initialise_socket
const T_initialise_socket = ["address=file|tuple|int*", "domain=[{unix,inet}]"]

# PORT: socket.c var_socket
const var_socket = vardecl[
    IV(
        NAME_address, "file|tuple|int*", IV_GET,
        NAME_address, "Address for the connection end-point"
    ),
    IV(NAME_domain, "{unix,inet}", IV_GET, NAME_address, "Domain for the connection"),
    IV(
        NAME_status, "{idle,listen,accepted,connected}", IV_GET,
        NAME_status, "Status of the associated socket"
    ),
    IV(NAME_acceptMessage, "code*", IV_BOTH, NAME_connect, "Message to accept new client"),
    IV(NAME_clients, "chain*", IV_GET, NAME_server, "Chain with accepted connections"),
    IV(
        NAME_master, "socket*", IV_GET,
        NAME_server, "Socket I accepted a connection for"
    ),
    IV(
        NAME_authority, "file*", IV_GET,
        NAME_authority, "Name of authority-file (if any)"
    )
]

# PORT: socket.c send_socket
const send_socket = senddecl[
    SM(
        NAME_initialise, 2, T_initialise_socket, initialiseSocket,
        DEFAULT, "Create socket from address and domain"
    ),
    SM(NAME_unlink, 0, nothing, unlinkSocket, DEFAULT, "Cleanup socket"),
    SM(
        NAME_connect, 0, nothing, connectSocket,
        NAME_connect, "Connect with server socket"
    ),
    SM(
        NAME_listen, 3, T_listen_socket, listenSocket,
        NAME_connect, "Listen for connection requests]"
    ),
    SM(
        NAME_brokenPipe, 0, nothing, brokenPipeSocket,
        NAME_control, "Attempt to write on broken connection"
    ),
    SM(NAME_endOfFile, 0, nothing, eofSocket, NAME_input, "EOF read"),
    SM(NAME_close, 0, nothing, closeSocket, NAME_output, "Close communication to socket")
]

# PORT: socket.c get_socket
const get_socket = getdecl[
    GM(
        NAME_printName, 0, "string", nothing, getPrintNameSocket,
        DEFAULT, "returns <classname>(<address>)"
    ),
    GM(
        NAME_peerName, 0, "name|tuple", nothing, getPeerNameSocket,
        NAME_address, "Description of the other-sides address"
    )
]

# PORT: socket.c rc_socket
const rc_socket = nothing

# PORT: socket.c socket_termnames
const socket_termnames = Name[NAME_address]

# PORT: socket.c socket_decls
const socket_decls = ClassDecl(
    var_socket, send_socket, get_socket, rc_socket, 1, socket_termnames
)

# PORT: socket.c makeClassSocket
@pce function makeClassSocket(class::Class)::status
    declareClass(class, socket_decls)
    setCloneFunctionClass(class, SendFunc(cloneSocket))
    cloneStyleVariableClass(class, NAME_clients, NAME_nil)
    cloneStyleVariableClass(class, NAME_master, NAME_nil)

    featureClass(class, NAME_unixDomain, ON)    # HAVE_SOCKET
    featureClass(class, NAME_inetDomain, ON)

    S_socket.SocketChain = globalObject(NAME_openSockets, GD.ClassChain)

    return SUCCEED
end
