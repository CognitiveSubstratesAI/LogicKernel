# UPSTREAM: swipl-devel packages/clib/socket.c @ ed3593ebb246
# UPSTREAM: swipl-devel packages/clib/sockcommon.c @ ed3593ebb246
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13CSOCK, S13CSK3 (packages/clib/socket.c with sockcommon.c, which it includes): the foreign half of
# library(socket), registered by `install_socket` when `use_foreign_library(foreign(socket))` runs.
#
# DIVERGES (named once here, cited by the functions):
#   (1) the `__WINDOWS__` branches are tests of `Sys.iswindows()` in the functions; Winsock's own part is nonblockio-win.jl;
#   (2) the predicates use the `PL_FA_VARARGS` convention (`t0, ac, ctx`) where upstream registers flags 0;
#   (3) the library is reached by the static-extension route, not by a shared object;
#   (4) where upstream hands an atom to a parameter that takes a term reference ('\$host_address'/3 with an unknown
#       `domain` or `type`), the domain error is raised on a term reference holding the atom;
#   (5) the socket blob's data are the socket's number where upstream stores the pointer; its `acquire` hook gets
#       the socket record from `tcp_unify_socket`, which puts the atom table in it first (nonblockio.jl (6));
#   (6) the two `IOFUNCTIONS` records are two `AbstractSfilter` types over `Sfilterfunctions`.
# NOT PORTED: winpipe.c (`tcp_pipe`, `install_winpipe` and its `create_pipe`, `destroy_pipe`, `write_pipe`, `read_pipe`, `reader_close_pipe`,
# `writer_close_pipe`), a file that packages/clib/CMakeLists.txt does not compile on any system and no Prolog file loads.

# ── the symbol ────────────────────────────────────────────────────────────────────────────────────

# PORT: socket.c acquire_socket_symbol
# DIVERGES: (5): the socket record is the argument (upstream: `PL_blob_data` of the atom).
"The `acquire` hook of the socket blob: the socket holds its symbol (socket.c)."
function acquire_socket_symbol(s::plsocket, symbol::word)::Nothing
    nbio_set_symbol(s, s.atoms::atoms_t, symbol)
    return nothing
end

# PORT: socket.c release_socket_symbol
# DIVERGES: (5) the socket is looked up by its number; one that is freed is not there.
"The `release` hook of the socket blob: close the socket and free its record; true (socket.c)."
function release_socket_symbol(ld::PL_local_data, aref::word)::Bool
    id = _socket_id(PL_blob_data(ld, aref)[1]::Vector{UInt8})
    s = _nbio_find(id)
    s === nothing && return true
    nbio_closesocket(ld, s)                                     # no-op if already done
    freeSocket(s)
    return true
end

# PORT: socket.c compare_socket_symbols
"Order two socket blobs by their sockets (socket.c)."
function compare_socket_symbols(ld::PL_local_data, a::word, b::word)::Int
    sa = _socket_id(PL_blob_data(ld, a)[1]::Vector{UInt8})
    sb = _socket_id(PL_blob_data(ld, b)[1]::Vector{UInt8})
    return if sa > sb
        1
    elseif sa < sb
        -1
    else
        0
    end
end

# PORT: socket.c write_socket_symbol
"Write the socket blob `symbol` as `<socket>(0x...)` (socket.c)."
function write_socket_symbol(ld::PL_local_data, s::IOSTREAM, symbol::word, flags::Int)::Bool
    Sfprintf(
        s, "<socket>(%p)", _socket_id(PL_blob_data(ld, symbol)[1]::Vector{UInt8})
    )
    return true
end

# ORIGINAL (S13CSOCK): the socket number held by the 8 bytes of a socket blob (upstream: the pointer).
_socket_id(data::Vector{UInt8})::Int64 = reinterpret(Int64, data[1:8])[1]

# PORT: socket.c socket_blob
# DIVERGES: (5).
const socket_blob = PL_blob_t(
    UInt32(0), "socket", release_socket_symbol, compare_socket_symbols,
    write_socket_symbol, acquire_socket_symbol, nothing, nothing
)

# PORT: socket.c tcp_unify_socket
"Unify `handle` with the blob of `socket` (socket.c)."
function tcp_unify_socket(ld::PL_local_data, handle::term_t, socket::plsocket)::Bool
    data = Vector{UInt8}(reinterpret(UInt8, [socket.id]))
    socket.atoms = ld.atoms                                     # (nonblockio.jl (6))
    a = PL_new_blob(ld, data, length(data), socket_blob, socket)    # PL_unify_blob: lookupBlob
    rc = PL_unify_atom(ld, handle, a)
    PL_unregister_atom(ld, a)                                   # PL_unify_blob: the reference of lookupBlob
    rc && return true
    PL_is_variable(ld, handle) || return PL_uninstantiation_error(ld, handle)
    return false                                                # (resource) error
end

# PORT: socket.c tcp_get_socket
# DIVERGES: the socket, or `nothing` with the error raised, where upstream writes `*sp`.
"The open socket of `handle`, a socket blob or a stream of a socket (socket.c)."
function tcp_get_socket(ld::PL_local_data, handle::term_t)::Union{Nothing, plsocket}
    blob = PL_get_blob(ld, handle)
    if blob !== nothing && blob[3] === socket_blob
        s = _nbio_find(_socket_id(blob[1]))
        if s === nothing || !is_nbio_socket(s)
            PL_existence_error(ld, "socket", handle)
            return nothing
        end
        return s
    end
    sp = get_socket_from_stream(ld, handle)
    sp === nothing || return sp
    PL_type_error(ld, "socket", handle)
    return nothing
end

# ── options ───────────────────────────────────────────────────────────────────────────────────────

# PORT: socket.c pl_setopt as pl_setopt2_va
# (PL_register_foreign("tcp_setopt", 2, pl_setopt, 0))
# DIVERGES: (2) varargs.
"`tcp_setopt(+Socket, +Option)` (socket.c)."
function pl_setopt2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Socket = PL__t0
    opt = PL__t0 + 1
    socket = tcp_get_socket(ld, Socket)
    socket === nothing && return FFALSE

    na = PL_get_name_arity(ld, opt)
    if na !== nothing
        a, arity = na
        if _sym_is(a, :reuseaddr) && arity == 0
            return if nbio_setopt_int(ld, socket, SOL_SOCKET, SO_REUSEADDR, Cint(1)) == 0
                FTRUE
            else
                FFALSE
            end
        elseif _sym_is(a, :bindtodevice) && arity == 1
            v = PL_new_term_ref(ld)
            _PL_get_arg(ld, 1, opt, v)
            dev = PL_get_chars(ld, v, CVT_ATOM | CVT_EXCEPTION)
            dev === nothing && return FFALSE
            rc = nbio_setopt_device(ld, socket, copy(dev))
            rc == -2 || return rc == 0 ? FTRUE : FFALSE
            return PL_domain_error(ld, "socket_option", opt) ? FTRUE : FFALSE    # not_implemented
        elseif _sym_is(a, :nodelay) && arity <= 1
            enable = true
            if arity == 1
                v = PL_new_term_ref(ld)
                _PL_get_arg(ld, 1, opt, v)
                b = PL_get_bool(ld, v)
                b === nothing && return PL_domain_error(ld, "boolean", v) ? FTRUE : FFALSE
                enable = b
            end
            rc = nbio_setopt_int(ld, socket, IPPROTO_TCP, TCP_NODELAY, Cint(enable))
            return rc == 0 ? FTRUE : FFALSE
        elseif _sym_is(a, :broadcast) && arity == 0
            rc = nbio_setopt_int(ld, socket, SOL_SOCKET, SO_BROADCAST, Cint(1))
            return rc == 0 ? FTRUE : FFALSE
        elseif _sym_is(a, :dispatch) && arity == 1
            v = PL_new_term_ref(ld)
            if PL_get_arg(ld, 1, opt, v)
                val = PL_get_bool(ld, v)
                val === nothing ||
                    return nbio_setopt_dispatch(socket, val) == 0 ? FTRUE : FFALSE
            end
        elseif _sym_is(a, :nonblock) && arity == 0
            return nbio_setopt_nonblock(ld, socket) == 0 ? FTRUE : FFALSE
        elseif (
            _sym_is(a, :ip_add_membership) || _sym_is(a, :ip_drop_membership)
        ) && arity >= 1
            add = _sym_is(a, :ip_add_membership)
            if socket.domain != AF_INET
                what = add ? "ip_add_membership" : "ip_drop_membership"
                ok = PL_permission_error(ld, what, "socket", Socket)
                return ok ? FTRUE : FFALSE
            end
            v = PL_new_term_ref(ld)
            _PL_get_arg(ld, 1, opt, v)
            multiaddr = zeros(UInt8, 16)
            nbio_get_ip4(ld, v, multiaddr, true) || return FFALSE   # the error is pending
            address = zeros(UInt8, 16)                              # htonl(INADDR_ANY)
            if arity >= 2
                _PL_get_arg(ld, 2, opt, v)
                nbio_get_ip4(ld, v, address, true) || return FFALSE
            end
            ifindex = 0
            if arity == 3 && !Sys.iswindows()                       # #ifdef HAVE_IP_MREQN
                _PL_get_arg(ld, 3, opt, v)
                i = PL_get_integer(ld, v)
                i === nothing && return FFALSE
                ifindex = i
            end
            if arity <= 3
                mreq = vcat(                                        # struct ip_mreqn
                    multiaddr[5:8], address[5:8],
                    collect(reinterpret(UInt8, [ifindex % Cint]))
                )
                @static Sys.iswindows() && resize!(mreq, 8)          # struct ip_mreq: no interface index
                opname = add ? IP_ADD_MEMBERSHIP : IP_DROP_MEMBERSHIP
                rc = @nbio_ccall setsockopt(
                    nbio_fd(socket)::SOCKET, IPPROTO_IP::Cint, opname::Cint,
                    mreq::Ptr{UInt8},
                    length(mreq)::Cuint
                )::Cint
                if rc < 0
                    return nbio_error(ld, nbio_errno()) ? FTRUE : FFALSE
                end
                return FTRUE
            end
        elseif _sym_is(a, :sndbuf) && arity == 1
            v = PL_new_term_ref(ld)
            _PL_get_arg(ld, 1, opt, v)
            bufsize = PL_get_integer(ld, v)
            bufsize === nothing && return PL_domain_error(ld, "integer", v) ? FTRUE : FFALSE
            rc = nbio_setopt_int(ld, socket, SOL_SOCKET, SO_SNDBUF, Cint(bufsize))
            return rc == 0 ? FTRUE : FFALSE
        end
    end

    return PL_domain_error(ld, "socket_option", opt) ? FTRUE : FFALSE
end

# PORT: socket.c pl_getopt as pl_getopt2_va
# (PL_register_foreign("tcp_getopt", 2, pl_getopt, 0))
# DIVERGES: (2) varargs.
"`tcp_getopt(+Socket, file_no(-Fd))` (socket.c)."
function pl_getopt2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Socket = PL__t0
    opt = PL__t0 + 1
    socket = tcp_get_socket(ld, Socket)
    socket === nothing && return FFALSE

    na = PL_get_name_arity(ld, opt)
    if na !== nothing && na[2] >= 1
        a, arity = na
        a1 = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, opt, a1)
        if _sym_is(a, :file_no) && arity == 1
            s = nbio_fd(socket)
            s != -1 && return PL_unify_integer(ld, a1, Int(s)) ? FTRUE : FFALSE
            return FFALSE
        end
    end

    return PL_domain_error(ld, "socket_option", opt) ? FTRUE : FFALSE
end

# ── the streams (sockcommon.c) ────────────────────────────────────────────────────────────────────

# PORT: sockcommon.c readFunctions as tcp_readFunctions
# DIVERGES: (6); the record holds the engine of the open, from which `_callback_ld` finds the calling thread's.
struct tcp_readFunctions{T} <: AbstractSfilter
    ld::PL_local_data{T}
    socket::plsocket
end

# PORT: sockcommon.c writeFunctions as tcp_writeFunctions
# DIVERGES: (6).
struct tcp_writeFunctions{T} <: AbstractSfilter
    ld::PL_local_data{T}
    socket::plsocket
end

# PORT: sockcommon.c tcp_read_handle as Sfilter_read
# (both function records name it)
"`recv` into `mem` at `from` (sockcommon.c `tcp_read_handle`)."
function Sfilter_read(
    h::Union{tcp_readFunctions{T}, tcp_writeFunctions{T}}, mem::Vector{UInt8}, from::Int,
    bufSize::Int
)::Int where {T}
    ld = _callback_ld(_query_gd(h.ld), h.ld)                    # LD: the thread that reads or writes
    return nbio_read(ld, h.socket, mem, from - 1, bufSize)
end

# PORT: sockcommon.c tcp_write_handle as Sfilter_write
# (both function records name it)
"`send` the `bufSize` bytes of `mem` at `from` (sockcommon.c `tcp_write_handle`)."
function Sfilter_write(
    h::Union{tcp_readFunctions{T}, tcp_writeFunctions{T}}, mem::Vector{UInt8}, from::Int,
    bufSize::Int
)::Int where {T}
    ld = _callback_ld(_query_gd(h.ld), h.ld)                    # LD: the thread that reads or writes
    return nbio_write(ld, h.socket, mem, from - 1, bufSize)
end

# ORIGINAL (S13PKGNB): the `seek` member of the two function records, which hold `tcp_seek_null` (see below).
"A socket stream has `seek` (sockcommon.c `tcp_read_handle`, `tcp_write_handle`)."
Sfilter_seek_slots(::Union{tcp_readFunctions, tcp_writeFunctions})::Int = SSLOT_SEEK

# PORT: sockcommon.c tcp_seek_null as Sfilter_seek64
# (both function records name it; it leaves `errno` as it finds it)
"No socket stream can seek: -1 and the `errno` of an earlier call (sockcommon.c `tcp_seek_null`)."
function Sfilter_seek64(
    ::Union{tcp_readFunctions, tcp_writeFunctions}, ::Int64, ::Int
)::Tuple{Int64, Int}
    return (Int64(-1), Int(Libc.errno()))
end

# PORT: sockcommon.c tcp_close_input_handle as Sfilter_close
"Close the input side of the socket (sockcommon.c `tcp_close_input_handle`)."
Sfilter_close(h::tcp_readFunctions)::Int =
    nbio_close_input(h.socket, _callback_ld(_query_gd(h.ld), h.ld))

# PORT: sockcommon.c tcp_close_output_handle as Sfilter_close
"Close the output side of the socket (sockcommon.c `tcp_close_output_handle`)."
Sfilter_close(h::tcp_writeFunctions)::Int =
    nbio_close_output(h.socket, _callback_ld(_query_gd(h.ld), h.ld))

# PORT: sockcommon.c tcp_control as Sfilter_control
# DIVERGES: (1).
"`SIO_GETFILENO`, `SIO_LASTERROR`, `SIO_SETENCODING` and `SIO_FLUSHOUTPUT` of a socket stream (sockcommon.c)."
function Sfilter_control(
    h::Union{tcp_readFunctions, tcp_writeFunctions}, action::Int, arg
)::Int
    if action == SIO_GETFILENO
        @static Sys.iswindows() && return -1
        arg[] = nbio_fd(h.socket)
        return 0
    elseif Sys.iswindows() && action == SIO_GETWINSOCK
        arg[] = nbio_fd(h.socket) % SOCKET
        return 0
    elseif action == SIO_LASTERROR
        s = nbio_last_error(h.socket)
        s === nothing && return -1
        arg[] = s
        return 0
    elseif action == SIO_SETENCODING || action == SIO_FLUSHOUTPUT
        return 0
    end
    return -1
end

# PORT: sockcommon.c pl_open_socket as pl_open_socket3_va
# (PL_register_foreign("tcp_open_socket", 3, pl_open_socket, 0))
# DIVERGES: (2) varargs.
"`tcp_open_socket(+Socket, -Read, -Write)`: the streams of the socket; a listening socket has only `Read` (sockcommon.c)."
function pl_open_socket3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Socket = PL__t0
    Read = PL__t0 + 1
    Write = PL__t0 + 2
    socket = tcp_get_socket(ld, Socket)
    socket === nothing && return FFALSE

    in_ = Snew(
        tcp_readFunctions{T}(ld, socket),
        SIO_INPUT | SIO_RECORDPOS | SIO_FBUF,
        Sfilterfunctions
    )
    in_.encoding = ENC_OCTET
    PL_unify_stream(ld, Read, in_) || return FFALSE
    nbio_setopt_stream(socket, in_, true)                       # nbio_setopt(socket, TCP_INSTREAM, in)

    if (nbio_get_flags(socket) & PLSOCK_LISTEN) == 0
        out = Snew(
            tcp_writeFunctions{T}(ld, socket),
            SIO_OUTPUT | SIO_RECORDPOS | SIO_FBUF,
            Sfilterfunctions
        )
        out.encoding = ENC_OCTET
        PL_unify_stream(ld, Write, out) || return FFALSE
        nbio_setopt_stream(socket, out, false)                  # nbio_setopt(socket, TCP_OUTSTREAM, out)
    end

    return FTRUE
end

# PORT: sockcommon.c get_socket_from_stream
# DIVERGES: the socket or `nothing`; the stream is always released (no caller asks for it).
"The socket behind the stream `t`, or `nothing` (sockcommon.c)."
function get_socket_from_stream(ld::PL_local_data, t::term_t)::Union{Nothing, plsocket}
    s = PL_get_stream(ld, t, SIO_INPUT | SIO_OUTPUT | SIO_NOERROR)
    s === nothing && return nothing
    sp = nothing
    f = s.filter
    if s.functions == Sfilterfunctions && f !== nothing
        h = f[]
        if h isa tcp_readFunctions || h isa tcp_writeFunctions
            sp = h.socket
        end
    end
    PL_release_stream(ld, s)
    return sp
end

# PORT: sockcommon.c pl_listen as pl_listen2_va
# (PL_register_foreign("tcp_listen", 2, pl_listen, 0))
# DIVERGES: (2) varargs.
"`tcp_listen(+Socket, +BackLog)` (sockcommon.c)."
function pl_listen2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    socket = tcp_get_socket(ld, PL__t0)
    socket === nothing && return FFALSE
    BackLog = PL__t0 + 1
    backlog = PL_get_integer(ld, BackLog)
    backlog === nothing && return PL_type_error(ld, "integer", BackLog) ? FTRUE : FFALSE
    return nbio_listen(ld, socket, backlog) < 0 ? FFALSE : FTRUE
end

# PORT: sockcommon.c pl_close_socket as pl_close_socket1_va
# (PL_register_foreign("tcp_close_socket", 1, pl_close_socket, 0))
# DIVERGES: (2) varargs.
"`tcp_close_socket(+Socket)` (sockcommon.c)."
function pl_close_socket1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    sock = tcp_get_socket(ld, PL__t0)
    sock === nothing && return FFALSE
    nbio_closesocket(ld, sock) < 0 &&
        return nbio_error(ld, nbio_errno()) ? FTRUE : FFALSE
    return FTRUE
end

# ── creation, connection ──────────────────────────────────────────────────────────────────────────

const socket_options = (PL_option_t(:domain, OPT_ATOM), PL_option_t(:type, OPT_ATOM))

# PORT: socket.c socket_create as socket_create2_va
# (PL_register_foreign("socket_create", 2, socket_create, 0))
# DIVERGES: (2) varargs.
"`socket_create(-Socket, +Options)` (socket.c)."
function socket_create2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    socket = PL__t0
    values = PL_scan_options(ld, PL__t0 + 1, 0, "socket_options", socket_options)
    values === nothing && return FFALSE
    a_domain = _opt_atom(T, values[1])
    a_type = _opt_atom(T, values[2])

    domain = if a_domain === nothing || _sym_is(a_domain, :inet)
        AF_INET
    elseif _sym_is(a_domain, :inet6)
        AF_INET6
    elseif _sym_is(a_domain, :unix) || _sym_is(a_domain, :local)
        AF_UNIX
    else
        return _atom_domain_error(ld, "socket_domain", a_domain) ? FTRUE : FFALSE
    end

    type = if a_type === nothing || _sym_is(a_type, :stream)
        SOCK_STREAM
    elseif _sym_is(a_type, :dgram)
        SOCK_DGRAM
    else
        return _atom_domain_error(ld, "socket_type", a_type) ? FTRUE : FFALSE
    end

    return create_socket(ld, domain, type, socket) ? FTRUE : FFALSE
end

# PORT: socket.c atom_domain_error as _atom_domain_error
# (the underscore: src/pl-load.jl has its own `atom_domain_error`)
function _atom_domain_error(ld::PL_local_data{T}, domain::String, a::T)::Bool where {T}
    t = PL_new_term_ref(ld)
    PL_put_atom(ld, t, a)
    return PL_domain_error(ld, domain, t)
end

# PORT: socket.c create_socket
"A new socket of `domain` and `type`, unified with `socket` (socket.c)."
function create_socket(ld::PL_local_data, domain::Cint, type::Cint, socket::term_t)::Bool
    sock = nbio_socket(ld, domain, type, Cint(0))
    sock === nothing && return false
    return tcp_unify_socket(ld, socket, sock)
end

# PORT: socket.c tcp_socket as tcp_socket1_va
# (PL_register_foreign("tcp_socket", 1, tcp_socket, 0))
# DIVERGES: (2) varargs.
"`tcp_socket(-Socket)` (socket.c)."
function tcp_socket1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return create_socket(ld, AF_INET, SOCK_STREAM, PL__t0) ? FTRUE : FFALSE
end

# PORT: socket.c udp_socket as udp_socket1_va
# (PL_register_foreign("udp_socket", 1, udp_socket, 0))
# DIVERGES: (2) varargs.
"`udp_socket(-Socket)` (socket.c)."
function udp_socket1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return create_socket(ld, AF_INET, SOCK_DGRAM, PL__t0) ? FTRUE : FFALSE
end

# ── datagrams ─────────────────────────────────────────────────────────────────────────────────────

const UDP_MAXDATA = 65535
const UDP_DEFAULT_BUFSIZE = 4096

const udp_receive_options = (
    PL_option_t(:as, OPT_TERM), PL_option_t(:max_message_size, OPT_TERM),
    PL_option_t(:encoding, OPT_TERM)
)
const udp_send_options = (PL_option_t(:as, OPT_TERM), PL_option_t(:encoding, OPT_TERM))

# PORT: socket.c unify_address
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: the term of `PL_unify_term` is built and then unified.
"Unify `t` with `ip(..):Port` of the `sockaddr_in` or `sockaddr_in6` bytes `addr` (socket.c)."
function unify_address(
    ld::PL_local_data{T}, t::term_t, addr::Vector{UInt8}
)::Bool where {T}
    ip = PL_new_term_ref(ld)
    port = PL_new_term_ref(ld)
    family = os_sockaddr_family(addr)
    if family != AF_INET && family != AF_INET6
        ex = PL_new_term_ref(ld)
        PL_put_integer(ld, ex, Int(family))
        return PL_domain_error(ld, "socket_address_family", ex)
    end
    nbio_unify_addr(ld, ip, addr) || return false
    PL_unify_integer(ld, port, (Int(addr[3]) << 8) | Int(addr[4])) || return false
    pair = PL_new_term_ref(ld)
    PL_cons_functor(ld, pair, _err_functor(ld, :(:), 2), ip, port) || return false
    return PL_unify(ld, t, pair)
end

# PORT: socket.c get_representation
# DIVERGES: the representation flags, or `nothing` after the error, where upstream writes `*rp`.
"The `REP_*` flags of the encoding atom `arg` (socket.c)."
function get_representation(
    ld::PL_local_data{T}, arg::term_t
)::Union{Nothing, UInt32} where {T}
    a = PL_get_atom_ex(ld, arg)
    a === nothing && return nothing
    enc = PL_atom_to_encoding(a)
    (enc === ENC_OCTET || enc === ENC_ISO_LATIN_1) && return UInt32(REP_ISO_LATIN_1)
    enc === ENC_UTF8 && return UInt32(REP_UTF8)
    enc === ENC_ANSI && return UInt32(REP_MB)
    PL_domain_error(ld, "encoding", arg)
    return nothing
end

# PORT: socket.c get_as
# DIVERGES: the type, or `nothing` after the error, where upstream writes `*asp`.
"The `PL_*` type of the `as` atom `arg` (socket.c)."
function get_as(ld::PL_local_data{T}, arg::term_t)::Union{Nothing, Int} where {T}
    a = PL_get_atom_ex(ld, arg)
    a === nothing && return nothing
    _sym_is(a, :atom) && return PL_ATOM
    _sym_is(a, :codes) && return PL_CODE_LIST
    _sym_is(a, :string) && return PL_STRING
    _sym_is(a, :term) && return PL_TERM
    PL_domain_error(ld, "as", arg)
    return nothing
end

# PORT: socket.c udp_receive as udp_receive4_va
# (PL_register_foreign("udp_receive", 4, udp_receive, 0))
# DIVERGES: (2) varargs.
"`udp_receive(+Socket, -Data, -From, +Options)` (socket.c)."
function udp_receive4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Data = PL__t0 + 1
    From = PL__t0 + 2
    bufsize = UDP_DEFAULT_BUFSIZE
    as = PL_STRING
    rep = UInt32(REP_ISO_LATIN_1)

    values = PL_scan_options(ld, PL__t0 + 3, 0, "udp_option", udp_receive_options)
    values === nothing && return FFALSE
    as_opt = values[1]
    if as_opt isa Int
        v = get_as(ld, as_opt)
        v === nothing && return FFALSE
        as = v
    end
    enc_opt = values[3]
    if enc_opt isa Int
        r = get_representation(ld, enc_opt)
        r === nothing && return FFALSE
        rep = r
    end
    mms_opt = values[2]
    if mms_opt isa Int
        n = PL_get_integer_ex(ld, mms_opt)
        n === nothing && return FFALSE
        if n < 0 || n > UDP_MAXDATA
            return PL_domain_error(ld, "0 - 65535", mms_opt) ? FTRUE : FFALSE
        end
        bufsize = n
    end

    socket = tcp_get_socket(ld, PL__t0)
    socket === nothing && return FFALSE

    buf = Vector{UInt8}(undef, bufsize)
    sockaddr = zeros(UInt8, 28)                                 # sockaddr_storage, up to sockaddr_in6
    alen = Ref{Cuint}(28)
    n = nbio_recvfrom(ld, socket, buf, sockaddr, alen)
    n == -1 && return FFALSE

    if as == PL_TERM
        tmp = PL_new_term_ref(ld)
        PL_put_term_from_chars(ld, tmp, rep | CVT_EXCEPTION, n, buf) || return FFALSE
        PL_unify(ld, tmp, Data) || return FFALSE
    else
        PL_unify_chars(ld, Data, as | Int(rep), n, buf) || return FFALSE
    end

    return unify_address(ld, From, sockaddr) ? FTRUE : FFALSE
end

# PORT: socket.c udp_send as udp_send4_va
# (PL_register_foreign("udp_send", 4, udp_send, 0))
# DIVERGES: (2) varargs.
"`udp_send(+Socket, +Data, +To, +Options)` (socket.c)."
function udp_send4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Data = PL__t0 + 1
    To = PL__t0 + 2
    rep = UInt32(REP_ISO_LATIN_1)
    as = PL_VARIABLE                                            # any

    values = PL_scan_options(ld, PL__t0 + 3, 0, "udp_option", udp_send_options)
    values === nothing && return FFALSE
    as_opt = values[1]
    if as_opt isa Int
        v = get_as(ld, as_opt)
        v === nothing && return FFALSE
        as = v
    end
    enc_opt = values[2]
    if enc_opt isa Int
        r = get_representation(ld, enc_opt)
        r === nothing && return FFALSE
        rep = r
    end

    cvt = if as == PL_VARIABLE
        CVT_ALL
    elseif as == PL_ATOM
        CVT_ATOM
    elseif as == PL_STRING || as == PL_CODE_LIST
        CVT_STRING | CVT_LIST
    else                                                        # PL_TERM
        CVT_WRITE_CANONICAL
    end

    data = PL_get_nchars(ld, Data, UInt32(cvt | CVT_EXCEPTION | rep))
    data === nothing && return FFALSE

    socket = tcp_get_socket(ld, PL__t0)
    socket === nothing && return FFALSE
    sockaddr = zeros(UInt8, sizeof_sockaddr_domain(socket.domain))
    nbio_get_sockaddr(ld, socket, To, sockaddr, nothing) || return FFALSE

    len, bytes = data
    nbio_sendto(ld, socket, bytes[1:len], sockaddr) == -1 && return FFALSE
    return FTRUE
end

# ── AF_UNIX ───────────────────────────────────────────────────────────────────────────────────────

# PORT: socket.c unix_domain_socket as unix_domain_socket1_va
# (PL_register_foreign("unix_domain_socket", 1, unix_domain_socket, 0))
# DIVERGES: (2) varargs.
"`unix_domain_socket(-Socket)` (socket.c)."
function unix_domain_socket1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return create_socket(ld, AF_UNIX, SOCK_STREAM, PL__t0) ? FTRUE : FFALSE
end

# PORT: socket.c af_unix_address
# DIVERGES: the bytes of `sockaddr_un` (their count is `*addrlen`), or `nothing` after the error.
"The `sockaddr_un` of the file `Address` (socket.c)."
function af_unix_address(
    ld::PL_local_data{T}, Address::term_t, flags::Int
)::Union{Nothing, Vector{UInt8}} where {T}
    name = PL_get_file_name(ld, Address, PL_FILE_OSPATH | flags)
    name === nothing && return nothing
    nmlen = ncodeunits(name)
    if nmlen >= UNIX_PATH_SIZE
        PL_representation_error(ld, "af_unix_name")
        return nothing
    end
    sockaddr = zeros(UInt8, 2 + nmlen + 1)
    os_sockaddr_family!(sockaddr, AF_UNIX, length(sockaddr))
    copyto!(sockaddr, 3, codeunits(name), 1, nmlen)
    return sockaddr
end

# PORT: socket.c af_unix_connect
"-1 if `sock` is not an `AF_UNIX` socket, else whether it connected (socket.c)."
function af_unix_connect(ld::PL_local_data, sock::plsocket, Address::term_t)::Int
    sock.domain == AF_UNIX || return -1
    sockaddr = af_unix_address(ld, Address, Int(PL_FILE_READ))
    sockaddr === nothing && return 0
    return Int(nbio_connect(ld, sock, sockaddr) == 0)
end

# PORT: socket.c af_unix_bind
"-1 if `sock` is not an `AF_UNIX` socket, else whether it was bound (socket.c)."
function af_unix_bind(ld::PL_local_data, sock::plsocket, Address::term_t)::Int
    sock.domain == AF_UNIX || return -1
    sockaddr = af_unix_address(ld, Address, 0)
    sockaddr === nothing && return 0
    return Int(nbio_bind(ld, sock, sockaddr) == 0)
end

# ── host names ────────────────────────────────────────────────────────────────────────────────────

# PORT: socket.c put_socket_domain
"Put `inet` or `inet6` for `domain` in `t`; false for another family (socket.c)."
function put_socket_domain(ld::PL_local_data{T}, t::term_t, domain::Cint)::Bool where {T}
    domain == AF_INET && return PL_put_atom(ld, t, mk_sym(T, :inet))
    domain == AF_INET6 && return PL_put_atom(ld, t, mk_sym(T, :inet6))
    return false
end

# PORT: socket.c put_socket_type
"Put `stream` or `dgram` for `type` in `t`; false for another type (socket.c)."
function put_socket_type(ld::PL_local_data{T}, t::term_t, type::Cint)::Bool where {T}
    type == SOCK_STREAM && return PL_put_atom(ld, t, mk_sym(T, :stream))
    type == SOCK_DGRAM && return PL_put_atom(ld, t, mk_sym(T, :dgram))
    return false
end

const host_address_options = (
    PL_option_t(:domain, OPT_ATOM), PL_option_t(:type, OPT_ATOM),
    PL_option_t(:canonname, OPT_BOOL)
)

# ORIGINAL (S13CSK3): the bytes of a C string.
_c_bytes(p::Ptr{UInt8})::Vector{UInt8} = Vector{UInt8}(unsafe_string(p))

# PORT: socket.c pl_host_address as pl_host_address3_va
# (PL_register_foreign("$host_address", 3, pl_host_address, 0))
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: (2) varargs; (4) the domain errors take a term reference.
"`'\$host_address'(?Host, ?Address, +Options)` (socket.c)."
function pl_host_address3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Host = PL__t0
    Ip = PL__t0 + 1
    values = PL_scan_options(ld, PL__t0 + 2, 0, "socket_options", host_address_options)
    values === nothing && return FFALSE
    a_domain = _opt_atom(T, values[1])
    a_type = _opt_atom(T, values[2])
    cname = values[3] === true

    host_name = PL_get_chars(ld, Host, CVT_ATOM | CVT_STRING | CVT_LIST)
    if host_name === nothing
        sin = zeros(UInt8, 16)
        nbio_get_ip(ld, AF_INET, Ip, sin) || return FFALSE
        in_addr = sin[5:8]
        ent = @nbio_ccall gc_safe = true gethostbyaddr(
            in_addr::Ptr{UInt8}, 4::Cuint, AF_INET::Cint
        )::Ptr{Ptr{UInt8}}
        if ent == C_NULL
            return nbio_error(ld, nbio_h_errno(); herrno=true) ? FTRUE : FFALSE
        end
        return PL_unify_atom_chars(ld, Host, _c_bytes(unsafe_load(ent))) ? FTRUE : FFALSE
    end

    ai_family = AF_UNSPEC                                       # hints
    if a_domain !== nothing
        if _sym_is(a_domain, :inet)
            ai_family = AF_INET
        elseif _sym_is(a_domain, :inet6)
            ai_family = AF_INET6
        else
            return _atom_domain_error(ld, "socket_domain", a_domain) ? FTRUE : FFALSE
        end
    end
    ai_socktype = Cint(0)
    if a_type !== nothing
        if _sym_is(a_type, :stream)
            ai_socktype = SOCK_STREAM
        elseif _sym_is(a_type, :dgram)
            ai_socktype = SOCK_DGRAM
        else
            return _atom_domain_error(ld, "socket_type", a_type) ? FTRUE : FFALSE
        end
    end
    ai_flags = cname ? AI_CANONNAME : Cint(0)

    hints = zeros(UInt8, 48)
    res = Ref{Ptr{addrinfo}}(C_NULL)
    host = String(copy(host_name))
    rc = GC.@preserve hints begin
        unsafe_store!(Ptr{Cint}(pointer(hints)), ai_flags)
        unsafe_store!(Ptr{Cint}(pointer(hints) + 4), ai_family)
        unsafe_store!(Ptr{Cint}(pointer(hints) + 8), ai_socktype)
        @nbio_ccall gc_safe = true getaddrinfo(
            host::Cstring, C_NULL::Ptr{UInt8}, pointer(hints)::Ptr{UInt8},
            res::Ref{Ptr{addrinfo}}
        )::Cint
    end
    rc == 0 || return nbio_error(ld, Int(rc); gai=true) ? FTRUE : FFALSE

    ok = _unify_addrinfo_list(ld, Ip, res[])
    @nbio_ccall freeaddrinfo(res[]::Ptr{addrinfo})::Cvoid
    return ok ? FTRUE : FFALSE
end

# ORIGINAL (S13CSK3): the `for( ; addri; addri = addri->ai_next )` loop of `pl_host_address`, split out so that one
# `freeaddrinfo` serves both ends.
function _unify_addrinfo_list(
    ld::PL_local_data{T}, Ip::term_t, res::Ptr{addrinfo}
)::Bool where {T}
    tail = PL_copy_term_ref(ld, Ip)
    head = PL_new_term_ref(ld)
    dict = PL_new_term_ref(ld)
    keys = T[mk_sym(T, :host), mk_sym(T, :domain), mk_sym(T, :type), mk_sym(T, :address)]
    values = PL_new_term_refs(ld, 4)
    canonname = unsafe_load(res).ai_canonname

    addri = res
    while addri != C_NULL
        ai = unsafe_load(addri)
        addri = ai.ai_next
        addr = UInt8[unsafe_load(ai.ai_addr, i) for i in 1:Int(ai.ai_addrlen)]
        if !put_socket_domain(ld, values + 1, ai.ai_family) ||
            !put_socket_type(ld, values + 2, ai.ai_socktype) ||
            !PL_put_variable(ld, values + 3) ||
            !nbio_unify_addr(ld, values + 3, addr) ||
            !PL_unify_list(ld, tail, head, tail)
            PL_exception(ld, 0) == 0 && continue
            return false
        end
        if canonname != C_NULL
            PL_put_chars(
                ld, values, PL_ATOM | Int(REP_MB), -1, _c_bytes(canonname)
            ) || return false
            PL_put_dict(ld, dict, mk_sym(T, :sockaddr), 4, keys, values) || return false
        else
            PL_put_dict(ld, dict, mk_sym(T, :sockaddr), 3, keys[2:4], values + 1) ||
                return false
        end
        PL_unify(ld, head, dict) || return false
    end

    return PL_unify_nil(ld, tail)
end

const GETHOSTNAME_CACHE = Ref{Union{Nothing, Vector{UInt8}}}(nothing)

# PORT: socket.c pl_gethostname as pl_gethostname1_va
# (PL_register_foreign("gethostname", 1, pl_gethostname, 0))
# DIVERGES: (2) varargs; the cache holds the name's bytes where upstream holds an atom.
"`gethostname(-Name)`: the canonical name of this host (socket.c)."
function pl_gethostname1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    hname = GETHOSTNAME_CACHE[]
    if hname === nothing
        buf = zeros(UInt8, 256)
        if (@nbio_ccall gethostname(buf::Ptr{UInt8}, 256::os_bufsize_t)::Cint) != 0
            return nbio_error(ld, nbio_errno()) ? FTRUE : FFALSE
        end
        buf[end] = 0x00
        hints = zeros(UInt8, 48)
        res = Ref{Ptr{addrinfo}}(C_NULL)
        rc = GC.@preserve hints buf begin
            unsafe_store!(Ptr{Cint}(pointer(hints)), AI_CANONNAME)
            @nbio_ccall gc_safe = true getaddrinfo(
                pointer(buf)::Ptr{UInt8}, C_NULL::Ptr{UInt8}, pointer(hints)::Ptr{UInt8},
                res::Ref{Ptr{addrinfo}}
            )::Cint
        end
        if rc == 0
            hname = _c_bytes(unsafe_load(res[]).ai_canonname)
            @nbio_ccall freeaddrinfo(res[]::Ptr{addrinfo})::Cvoid
        else
            hname = buf[1:(findfirst(==(0x00), buf)::Int - 1)]  # `buf[end]` is 0
        end
        GETHOSTNAME_CACHE[] = hname
    end

    return PL_unify_atom_chars(ld, PL__t0, hname) ? FTRUE : FFALSE
end

# PORT: socket.c pl_connect as pl_connect2_va
# (PL_register_foreign("tcp_connect_", 2, pl_connect, 0))
# DIVERGES: (2) varargs.
"`tcp_connect_(+Socket, +Host:Port)` (socket.c)."
function pl_connect2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Address = PL__t0 + 1
    sock = tcp_get_socket(ld, PL__t0)
    sock === nothing && return FFALSE

    rc = af_unix_connect(ld, sock, Address)
    rc != -1 && return rc == 1 ? FTRUE : FFALSE

    sockaddr = zeros(UInt8, sizeof_sockaddr_domain(sock.domain))
    nbio_get_sockaddr(ld, sock, Address, sockaddr, nothing) || return FFALSE

    return nbio_connect(ld, sock, sockaddr) == 0 ? FTRUE : FFALSE
end

# PORT: socket.c pl_bind as pl_bind2_va
# (PL_register_foreign("tcp_bind", 2, pl_bind, 0))
# DIVERGES: (2) varargs.
"`tcp_bind(+Socket, ?Address)`: an unbound port is given by the system (socket.c)."
function pl_bind2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Address = PL__t0 + 1
    socket = tcp_get_socket(ld, PL__t0)
    socket === nothing && return FFALSE

    rc = af_unix_bind(ld, socket, Address)
    rc != -1 && return rc == 1 ? FTRUE : FFALSE

    sockaddr = zeros(UInt8, sizeof_sockaddr_domain(socket.domain))
    varport = Ref{term_t}(0)
    nbio_get_sockaddr(ld, socket, Address, sockaddr, varport) || return FFALSE

    nbio_bind(ld, socket, sockaddr) < 0 && return FFALSE

    if varport[] != 0
        fd = nbio_fd(socket)
        addr = zeros(UInt8, 16)
        len = Ref{Cuint}(16)
        if (@nbio_ccall getsockname(fd::SOCKET, addr::Ptr{UInt8}, len::Ref{Cuint})::Cint) !=
            0  # getsockname(fd, &addr, &len)
            return nbio_error(ld, nbio_errno()) ? FTRUE : FFALSE
        end
        port = (Int(addr[3]) << 8) | Int(addr[4])               # ntohs(addr.sin_port)
        return PL_unify_integer(ld, varport[], port) ? FTRUE : FFALSE
    end

    return FTRUE
end

# PORT: socket.c pl_accept as pl_accept3_va
# (PL_register_foreign("tcp_accept", 3, pl_accept, 0))
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: (2) varargs.
"`tcp_accept(+Master, -Slave, -Peer)`: `Peer` is `ip(A,B,C,D)`, `ip(A,..,H)` or `af_unix` (socket.c)."
function pl_accept3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Slave = PL__t0 + 1
    Peer = PL__t0 + 2
    master = tcp_get_socket(ld, PL__t0)
    master === nothing && return FFALSE

    if master.domain == AF_UNIX
        PL_unify_atom(ld, Peer, mk_sym(T, :af_unix)) || return FFALSE
        slave = nbio_accept(ld, master, zeros(UInt8, 110))      # sizeof(struct sockaddr_un)
        slave === nothing && return FFALSE
    else
        addr = zeros(UInt8, 128)                                # struct sockaddr_storage
        slave = nbio_accept(ld, master, addr)
        slave === nothing && return FFALSE
        if !nbio_unify_addr(ld, Peer, addr)
            nbio_closesocket(ld, slave)
            return FFALSE
        end
    end
    tcp_unify_socket(ld, Slave, slave) && return FTRUE

    nbio_closesocket(ld, slave)                                 # failure:
    return FFALSE
end

# ── registration ──────────────────────────────────────────────────────────────────────────────────

# PORT: socket.c pl_debug as tcp_debug1_va
# (PL_register_foreign("tcp_debug", 1, pl_debug, 0))
# DIVERGES: (2) varargs.
"`tcp_debug(+Level)`: set the debug level of the socket calls (socket.c)."
function tcp_debug1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    dbg = PL_get_integer(ld, PL__t0)
    (dbg === nothing || !(typemin(Cint) <= dbg <= typemax(Cint))) && return FFALSE
    nbio_debug(dbg)
    return FTRUE
end

# PORT: socket.c install_socket as clib_socket_extension
# (the registration table, in upstream's order; `tcp_debug` is under O_DEBUG, which the released library has)
# DIVERGES: (2) varargs; (3) a table of the static-extension route (src/pl-ext.jl).
"socket.c's registration table (`install_socket`'s `PL_register_foreign` calls)."
const clib_socket_extension = (
    PL_extension("tcp_accept", 3, pl_accept3_va, PL_FA_VARARGS),
    PL_extension("tcp_bind", 2, pl_bind2_va, PL_FA_VARARGS),
    PL_extension("tcp_connect_", 2, pl_connect2_va, PL_FA_VARARGS),
    PL_extension("tcp_listen", 2, pl_listen2_va, PL_FA_VARARGS),
    PL_extension("tcp_open_socket", 3, pl_open_socket3_va, PL_FA_VARARGS),
    PL_extension("tcp_socket", 1, tcp_socket1_va, PL_FA_VARARGS),
    PL_extension("tcp_close_socket", 1, pl_close_socket1_va, PL_FA_VARARGS),
    PL_extension("tcp_setopt", 2, pl_setopt2_va, PL_FA_VARARGS),
    PL_extension("tcp_getopt", 2, pl_getopt2_va, PL_FA_VARARGS),
    PL_extension("\$host_address", 3, pl_host_address3_va, PL_FA_VARARGS),
    PL_extension("gethostname", 1, pl_gethostname1_va, PL_FA_VARARGS),
    PL_extension("socket_create", 2, socket_create2_va, PL_FA_VARARGS),
    PL_extension("udp_socket", 1, udp_socket1_va, PL_FA_VARARGS),
    PL_extension("udp_receive", 4, udp_receive4_va, PL_FA_VARARGS),
    PL_extension("udp_send", 4, udp_send4_va, PL_FA_VARARGS),
    PL_extension("unix_domain_socket", 1, unix_domain_socket1_va, PL_FA_VARARGS),
    PL_extension("tcp_debug", 1, tcp_debug1_va, PL_FA_VARARGS)
)

# PORT: socket.c install_socket
# DIVERGES: (3) each predicate is bound into `m` with the dispatch index its entry has in `_FOREIGN_VA`
# (`_EXT_SOCKET_FIRST + k`), by `bindForeign!` (src/pl-fli.jl), where upstream calls `PL_register_foreign`.
"Register the predicates of library(socket) in the module `m` (socket.c `install_socket`)."
function install_socket(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    PL_register_blob_type(gd.atoms, socket_blob)
    nbio_init("socket", ld)
    for (k, e) in enumerate(clib_socket_extension)
        Sys.iswindows() && e.predicate_name == "unix_domain_socket" && continue   # #ifndef __WINDOWS__
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, _EXT_SOCKET_FIRST + k, e.flags)
    end
    return nothing
end

# PORT: socket.c uninstall_socket
"End the use of the socket calls (socket.c)."
function uninstall_socket()::Nothing
    nbio_cleanup()
    return nothing
end
