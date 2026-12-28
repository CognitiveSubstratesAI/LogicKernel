# UPSTREAM: swipl-devel packages/tipc/tipc.c @ 55403caaa318
# UPSTREAM: swipl-devel packages/clib/sockcommon.c @ ed3593ebb246
# UPSTREAM: swipl-devel packages/clib/clib.h @ ed3593ebb246
# CLASS: code
# COPYRIGHT: Copyright (c)  2009-2026, Jeffrey Rosenwald
#
# S13TIPC: the foreign library tipc (Linux TIPC sockets, `AF_TIPC`) on the socket layer of packages/clib
# (nonblockio.jl, socket.jl). All of tipc.c, with the functions of sockcommon.c that tipc.c compiles a second time
# (`tipc_open_socket`, `tipc_listen`, `tipc_close_socket`). The structures are those of <linux/tipc.h>, held in byte
# vectors.
#
# DIVERGES (named once here, cited by the functions):
#   (1) Linux only, as upstream: CMakeLists.txt builds the package where <linux/tipc.h> is; the Windows branches are not compiled there;
#   (2) the predicates use the `PL_FA_VARARGS` convention (`t0, ac, ctx`) where upstream registers flags 0;
#   (3) the library is reached by the static-extension route, not by a shared object;
#   (4) the socket blob's data are the socket's number where upstream stores the pointer; its `acquire` hook gets
#       the socket record from `tipc_unify_socket`, which puts the atom table in it first (nonblockio.jl (6));
#   (5) the two `IOFUNCTIONS` records of sockcommon.c, which tipc.c has a second time, are two `AbstractSfilter` types over
#       `Sfilterfunctions`; the record holds the engine that `nbio_read` raises in (as socket.jl (6));
#   (6) the C statics (atoms, functors) do not exist: an atom or functor is made where it is used.

# ── <linux/tipc.h> ────────────────────────────────────────────────────────────────────────────────

# PORT: tipc.c AF_TIPC
const AF_TIPC = Cint(30)
const SOCK_RDM = Cint(4)
const SOCK_SEQPACKET = Cint(5)
const SOL_TIPC = Cint(271)
const TIPC_IMPORTANCE = Cint(127)
const TIPC_SRC_DROPPABLE = Cint(128)
const TIPC_DEST_DROPPABLE = Cint(129)
const TIPC_CONN_TIMEOUT = Cint(130)
const TIPC_ADDR_NAMESEQ = UInt8(1)
const TIPC_ADDR_NAME = UInt8(2)
const TIPC_ADDR_ID = UInt8(3)
const TIPC_ZONE_SCOPE = Int8(1)
const TIPC_CLUSTER_SCOPE = Int8(2)
const TIPC_NODE_SCOPE = Int8(3)
const TIPC_SUB_SERVICE = UInt32(2)
const TIPC_PUBLISHED = UInt32(1)
const TIPC_WITHDRAWN = UInt32(2)
const TIPC_SUBSCR_TIMEOUT = UInt32(3)
const SIZEOF_SOCKADDR_TIPC = 16                                 # family, addrtype, scope, addr (12 bytes)
const SIZEOF_TIPC_SUBSCR = 28                                   # seq (12), timeout, filter, usr_handle[8]
const SIZEOF_TIPC_EVENT = 48                                    # event, found_lower, found_upper, port, s

# PORT: tipc.c TIPC_MAXDATA
const TIPC_MAXDATA = 66000                                      # TIPC_MAX_USER_MSG_SIZE

# PORT: tipc.c V1_TIPC_SUB_SERVICE
const V1_TIPC_SUB_SERVICE = UInt32(0x02)

# PORT: tipc.c tipc_version
const tipc_version = Ref{Int}(2)

# PORT: tipc.c tipc_option as NB_TIPC_IMPORTANCE
const NB_TIPC_IMPORTANCE = 0
const NB_TIPC_SRC_DROPPABLE = 1
const NB_TIPC_DEST_DROPPABLE = 2
const NB_TIPC_CONN_TIMEOUT = 3

# ORIGINAL (S13TIPC): a `__u32` at the 0-based byte offset `off` of a C structure held in bytes (little endian).
_tipc_u32(mem::Vector{UInt8}, off::Int)::UInt32 =
    UInt32(mem[off + 1]) | (UInt32(mem[off + 2]) << 8) | (UInt32(mem[off + 3]) << 16) |
    (UInt32(mem[off + 4]) << 24)

# ORIGINAL (S13TIPC): store a `__u32` (little endian) at the 0-based byte offset `off`.
function _tipc_u32!(mem::Vector{UInt8}, off::Int, v::UInt32)::Nothing
    for i in 0:3
        mem[off + i + 1] = (v >> (8 * i)) % UInt8
    end
    return nothing
end

# ── the symbol ────────────────────────────────────────────────────────────────────────────────────

# PORT: tipc.c compare_tipc_symbols
"Order two tipc socket blobs by their sockets (tipc.c)."
function compare_tipc_symbols(ld::PL_local_data, a::word, b::word)::Int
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

# PORT: tipc.c write_tipc_symbol
"Write the tipc socket blob `symbol` as `<tipc_socket>(0x...)` (tipc.c)."
function write_tipc_symbol(ld::PL_local_data, s::IOSTREAM, symbol::word, flags::Int)::Bool
    Sfprintf(
        s, "<tipc_socket>(%p)",
        _socket_id(PL_blob_data(ld, symbol)[1]::Vector{UInt8})
    )
    return true
end

# PORT: tipc.c acquire_tipc_symbol
"Give the socket of a new blob its atom (tipc.c)."
function acquire_tipc_symbol(s::plsocket, symbol::word)::Nothing
    nbio_set_symbol(s, s.atoms::atoms_t, symbol)
    return nothing
end

# PORT: tipc.c release_tipc_symbol
"Free the record of the socket of a collected blob; an open socket only loses its symbol (tipc.c)."
function release_tipc_symbol(ld::PL_local_data, symbol::word)::Bool
    data = PL_blob_data(ld, symbol)[1]::Vector{UInt8}
    s = _nbio_find(_socket_id(data))
    s === nothing || freeSocket(s)
    return true
end

# PORT: tipc.c tipc_blob
# DIVERGES: (4).
const tipc_blob = PL_blob_t(
    UInt32(0), "tipc_socket", release_tipc_symbol, compare_tipc_symbols, write_tipc_symbol,
    acquire_tipc_symbol, nothing, nothing
)

# PORT: tipc.c tipc_unify_socket
"Unify `handle` with the blob of `socket` (tipc.c)."
function tipc_unify_socket(ld::PL_local_data, handle::term_t, socket::plsocket)::Bool
    data = Vector{UInt8}(reinterpret(UInt8, [socket.id]))
    socket.atoms = ld.atoms                                     # (nonblockio.jl (6))
    PL_unify_blob(ld, handle, data, length(data), tipc_blob, socket) && return true
    PL_is_variable(ld, handle) || return PL_uninstantiation_error(ld, handle)
    return false                                                # (resource) error
end

# PORT: tipc.c tipc_get_socket
# DIVERGES: the socket, or `nothing` with the error raised, where upstream writes `*sp`.
"The open socket of `handle`, a tipc socket blob or a stream of a tipc socket (tipc.c)."
function tipc_get_socket(ld::PL_local_data, handle::term_t)::Union{Nothing, plsocket}
    blob = PL_get_blob(ld, handle)
    if blob !== nothing && blob[3] === tipc_blob
        s = _nbio_find(_socket_id(blob[1]))
        if s === nothing || !is_nbio_socket(s)
            PL_existence_error(ld, "tipc_socket", handle)
            return nothing
        end
        return s
    end
    sp = tipc_get_socket_from_stream(ld, handle)
    sp !== nothing && return sp                                 # TBD upstream: check this is a TIPC socket
    PL_type_error(ld, "tipc_socket", handle)
    return nothing
end

# ── sockcommon.c, compiled into tipc.c ────────────────────────────────────────────────────────────

# PORT: sockcommon.c readFunctions as tipc_readFunctions
# DIVERGES: (5).
struct tipc_readFunctions{T} <: AbstractSfilter
    ld::PL_local_data{T}
    socket::plsocket
end

# PORT: sockcommon.c writeFunctions as tipc_writeFunctions
# DIVERGES: (5).
struct tipc_writeFunctions{T} <: AbstractSfilter
    ld::PL_local_data{T}
    socket::plsocket
end

# PORT: sockcommon.c tcp_read_handle as Sfilter_read
# (both function records name it)
"`recv` into `mem` at `from` (sockcommon.c `tcp_read_handle`, compiled into tipc.c)."
function Sfilter_read(
    h::Union{tipc_readFunctions{T}, tipc_writeFunctions{T}}, mem::Vector{UInt8}, from::Int,
    bufSize::Int
)::Int where {T}
    ld = _callback_ld(_query_gd(h.ld), h.ld)                    # LD: the thread that reads or writes
    return nbio_read(ld, h.socket, mem, from - 1, bufSize)
end

# PORT: sockcommon.c tcp_write_handle as Sfilter_write
# (both function records name it)
"`send` the `bufSize` bytes of `mem` at `from` (sockcommon.c `tcp_write_handle`, compiled into tipc.c)."
function Sfilter_write(
    h::Union{tipc_readFunctions{T}, tipc_writeFunctions{T}}, mem::Vector{UInt8}, from::Int,
    bufSize::Int
)::Int where {T}
    ld = _callback_ld(_query_gd(h.ld), h.ld)                    # LD: the thread that reads or writes
    return nbio_write(ld, h.socket, mem, from - 1, bufSize)
end

# ORIGINAL (S13CLIBC3): the `seek` member of the two function records, which hold `tcp_seek_null` (see below).
"A tipc stream has `seek` (sockcommon.c, compiled into tipc.c)."
Sfilter_seek_slots(::Union{tipc_readFunctions, tipc_writeFunctions})::Int = SSLOT_SEEK

# PORT: sockcommon.c tcp_seek_null as Sfilter_seek64
# (both function records name it; it leaves `errno` as it finds it)
"No tipc stream can seek: -1 and the `errno` of an earlier call (sockcommon.c `tcp_seek_null`, compiled into tipc.c)."
function Sfilter_seek64(
    ::Union{tipc_readFunctions, tipc_writeFunctions}, ::Int64, ::Int
)::Tuple{Int64, Int}
    return (Int64(-1), Int(Libc.errno()))
end

# PORT: sockcommon.c tcp_close_input_handle as Sfilter_close
"Close the input side of the socket (sockcommon.c `tcp_close_input_handle`, compiled into tipc.c)."
Sfilter_close(h::tipc_readFunctions)::Int =
    nbio_close_input(h.socket, _callback_ld(_query_gd(h.ld), h.ld))

# PORT: sockcommon.c tcp_close_output_handle as Sfilter_close
"Close the output side of the socket (sockcommon.c `tcp_close_output_handle`, compiled into tipc.c)."
Sfilter_close(h::tipc_writeFunctions)::Int =
    nbio_close_output(h.socket, _callback_ld(_query_gd(h.ld), h.ld))

# PORT: sockcommon.c tcp_control as Sfilter_control
# DIVERGES: (1); `nbio_last_error` returns NULL outside Windows, so `SIO_LASTERROR` is -1.
"`SIO_GETFILENO`, `SIO_LASTERROR`, `SIO_SETENCODING` and `SIO_FLUSHOUTPUT` of a tipc stream (sockcommon.c, compiled into tipc.c)."
function Sfilter_control(
    h::Union{tipc_readFunctions, tipc_writeFunctions}, action::Int, arg
)::Int
    if action == SIO_GETFILENO
        arg[] = nbio_fd(h.socket)
        return 0
    elseif action == SIO_SETENCODING || action == SIO_FLUSHOUTPUT
        return 0
    end
    return -1
end

# PORT: sockcommon.c pl_open_socket as tipc_open_socket3_va
# (PL_register_foreign("tipc_open_socket", 3, tipc_open_socket, 0))
# DIVERGES: (2) varargs.
"`tipc_open_socket(+Socket, -Read, -Write)`: the streams of the socket; a listening socket has only `Read` (sockcommon.c)."
function tipc_open_socket3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    socket = tipc_get_socket(ld, PL__t0)
    socket === nothing && return FFALSE

    in_ = Snew(
        tipc_readFunctions{T}(ld, socket),
        SIO_INPUT | SIO_RECORDPOS | SIO_FBUF,
        Sfilterfunctions
    )
    in_.encoding = ENC_OCTET
    PL_unify_stream(ld, PL__t0 + 1, in_) || return FFALSE
    nbio_setopt_stream(socket, in_, true)                       # nbio_setopt(socket, TCP_INSTREAM, in)

    if (nbio_get_flags(socket) & PLSOCK_LISTEN) == 0
        out = Snew(
            tipc_writeFunctions{T}(ld, socket),
            SIO_OUTPUT | SIO_RECORDPOS | SIO_FBUF,
            Sfilterfunctions
        )
        out.encoding = ENC_OCTET
        PL_unify_stream(ld, PL__t0 + 2, out) || return FFALSE
        nbio_setopt_stream(socket, out, false)                  # nbio_setopt(socket, TCP_OUTSTREAM, out)
    end

    return FTRUE
end

# PORT: sockcommon.c get_socket_from_stream as tipc_get_socket_from_stream
# DIVERGES: the socket or `nothing`; the stream is always released (no caller asks for it).
"The socket behind the stream `t` of this library, or `nothing` (sockcommon.c, compiled into tipc.c)."
function tipc_get_socket_from_stream(
    ld::PL_local_data, t::term_t
)::Union{Nothing, plsocket}
    s = PL_get_stream(ld, t, SIO_INPUT | SIO_OUTPUT | SIO_NOERROR)
    s === nothing && return nothing
    sp = nothing
    f = s.filter
    if s.functions == Sfilterfunctions && f !== nothing
        h = f[]
        if h isa tipc_readFunctions || h isa tipc_writeFunctions
            sp = h.socket
        end
    end
    PL_release_stream(ld, s)
    return sp
end

# PORT: sockcommon.c pl_listen as tipc_listen2_va
# (PL_register_foreign("tipc_listen", 2, tipc_listen, 0))
# DIVERGES: (2) varargs.
"`tipc_listen(+Socket, +BackLog)` (sockcommon.c)."
function tipc_listen2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    socket = tipc_get_socket(ld, PL__t0)
    socket === nothing && return FFALSE
    BackLog = PL__t0 + 1
    backlog = PL_get_integer(ld, BackLog)
    backlog === nothing && return PL_type_error(ld, "integer", BackLog) ? FTRUE : FFALSE
    return nbio_listen(ld, socket, backlog) < 0 ? FFALSE : FTRUE
end

# PORT: sockcommon.c pl_close_socket as tipc_close_socket1_va
# (PL_register_foreign("tipc_close_socket", 1, tipc_close_socket, 0))
# DIVERGES: (2) varargs.
"`tipc_close_socket(+Socket)` (sockcommon.c)."
function tipc_close_socket1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    sock = tipc_get_socket(ld, PL__t0)
    sock === nothing && return FFALSE
    nbio_closesocket(ld, sock) < 0 &&
        return nbio_error(ld, Int(Libc.errno())) ? FTRUE : FFALSE
    return FTRUE
end

# ── addresses ─────────────────────────────────────────────────────────────────────────────────────

# PORT: tipc.c get_uint
# DIVERGES: the value or `nothing`, where upstream writes `*value`.
"The integer of `term` as an `unsigned` (the low 32 bits), or `nothing` (tipc.c)."
function get_uint(ld::PL_local_data, term::term_t)::Union{Nothing, UInt32}
    v0 = PL_get_int64(ld, term)
    v0 === nothing && return nothing
    return v0 % UInt32
end

# ORIGINAL (S13TIPC): the three `unsigned` arguments of `tipc`, or `nothing` (the blocks of `nbio_get_tipc`).
function _tipc_uint3(
    ld::PL_local_data, tipc::term_t, a::term_t
)::Union{Nothing, NTuple{3, UInt32}}
    _PL_get_arg(ld, 1, tipc, a)
    arg1 = get_uint(ld, a)
    arg1 === nothing && return nothing
    _PL_get_arg(ld, 2, tipc, a)
    arg2 = get_uint(ld, a)
    arg2 === nothing && return nothing
    _PL_get_arg(ld, 3, tipc, a)
    arg3 = get_uint(ld, a)
    arg3 === nothing && return nothing
    return (arg1, arg2, arg3)
end

# PORT: tipc.c nbio_get_tipc
"Fill the `sockaddr_tipc` bytes `sockaddr` from the term `tipc`; false when it is no tipc address (tipc.c)."
function nbio_get_tipc(
    ld::PL_local_data{T}, tipc::term_t, sockaddr::Vector{UInt8}
)::Bool where {T}
    a = PL_new_term_ref(ld)
    sockaddr[1] = AF_TIPC % UInt8                               # sockaddr->family = AF_TIPC
    sockaddr[2] = 0x00

    if PL_is_functor(ld, tipc, mk_sym(T, :port_id), 2)
        _PL_get_arg(ld, 1, tipc, a)
        ref = get_uint(ld, a)
        ref === nothing && return false
        _PL_get_arg(ld, 2, tipc, a)
        node = get_uint(ld, a)
        node === nothing && return false
        sockaddr[3] = TIPC_ADDR_ID
        _tipc_u32!(sockaddr, 4, ref)                            # addr.id.ref
        _tipc_u32!(sockaddr, 8, node)                           # addr.id.node
        return true
    end

    if PL_is_functor(ld, tipc, mk_sym(T, :name), 3)
        args = _tipc_uint3(ld, tipc, a)
        args === nothing && return false
        sockaddr[3] = TIPC_ADDR_NAME
        _tipc_u32!(sockaddr, 4, args[1])                        # addr.name.name.type
        _tipc_u32!(sockaddr, 8, args[2])                        # addr.name.name.instance
        _tipc_u32!(sockaddr, 12, args[3])                       # addr.name.domain
        return true
    end

    if PL_is_functor(ld, tipc, mk_sym(T, :name_seq), 3) ||
        PL_is_functor(ld, tipc, mk_sym(T, :mcast), 3)
        args = _tipc_uint3(ld, tipc, a)
        args === nothing && return false
        sockaddr[3] = TIPC_ADDR_NAMESEQ
        _tipc_u32!(sockaddr, 4, args[1])                        # addr.nameseq.type
        _tipc_u32!(sockaddr, 8, args[2])                        # addr.nameseq.lower
        _tipc_u32!(sockaddr, 12, args[3])                       # addr.nameseq.upper
        return true
    end

    return false
end

# PORT: tipc.c nbio_get_tipc_sockaddr
"`nbio_get_tipc`, raising the error of a term that is no tipc address (tipc.c)."
function nbio_get_tipc_sockaddr(
    ld::PL_local_data, Address::term_t, addr::Vector{UInt8}
)::Bool
    nbio_get_tipc(ld, Address, addr) ||
        return pl_error(ld, CLIB_ERR_ARGTYPE, 1, Address, "tipc address")
    return true
end

# ── setopt ────────────────────────────────────────────────────────────────────────────────────────

# PORT: tipc.c tipc_setopt
# DIVERGES: the one `int` of the C varargs is an argument.
"`setsockopt` of a TIPC option: 0, or -1 with the error raised (tipc.c)."
function tipc_setopt(ld::PL_local_data, socket::plsocket, opt::Int, val::Int)::Int
    is_nbio_socket(socket) || return -1                         # errno = EINVAL
    level = if opt == NB_TIPC_IMPORTANCE
        TIPC_IMPORTANCE
    elseif opt == NB_TIPC_SRC_DROPPABLE
        TIPC_SRC_DROPPABLE
    elseif opt == NB_TIPC_DEST_DROPPABLE
        TIPC_DEST_DROPPABLE
    else
        @assert opt == NB_TIPC_CONN_TIMEOUT
        TIPC_CONN_TIMEOUT
    end
    ref = Ref{Cint}(val)
    rc = @ccall setsockopt(
        socket.socket::Cint, SOL_TIPC::Cint, level::Cint, ref::Ref{Cint}, 4::Cuint
    )::Cint
    if rc == -1
        herr = unsafe_load(@ccall __h_errno_location()::Ptr{Cint})
        nbio_error(ld, Int(herr); herrno=true)                  # nbio_error(h_errno, TCP_HERRNO)
        return -1
    end
    return 0
end

# PORT: tipc.c pl_tipc_setopt as pl_tipc_setopt2_va
# (PL_register_foreign("tipc_setopt", 2, pl_tipc_setopt, 0))
# DIVERGES: (2) varargs. In `conn_timeout/1` a failed `PL_get_float_ex` fails the predicate with that error.
# `nodelay` returns the result of the option call; there is no `rc == -2` branch.
"`tipc_setopt(+Socket, +Option)` (tipc.c)."
function pl_tipc_setopt2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Socket = PL__t0
    opt = PL__t0 + 1
    socket = tipc_get_socket(ld, Socket)
    socket === nothing && return FFALSE

    na = PL_get_name_arity(ld, opt)
    if na !== nothing
        a, arity = na
        if _sym_is(a, :importance) && arity == 1
            a1 = PL_new_term_ref(ld)
            if PL_get_arg(ld, 1, opt, a1)
                val = PL_get_atom_ex(ld, a1)
                val === nothing && return FFALSE
                ival = if _sym_is(val, :low)
                    0                                           # TIPC_LOW_IMPORTANCE
                elseif _sym_is(val, :medium)
                    1
                elseif _sym_is(val, :high)
                    2
                elseif _sym_is(val, :critical)
                    3
                else
                    return if PL_domain_error(ld, "low, medium, high, or critical", a1)
                        FTRUE
                    else
                        FFALSE
                    end
                end
                return if tipc_setopt(ld, socket, NB_TIPC_IMPORTANCE, ival) == 0
                    FTRUE
                else
                    FFALSE
                end
            end
        end

        if (_sym_is(a, :dest_droppable) || _sym_is(a, :src_droppable)) &&
            arity == 1
            a1 = PL_new_term_ref(ld)
            option = if _sym_is(a, :dest_droppable)
                NB_TIPC_DEST_DROPPABLE
            else
                NB_TIPC_SRC_DROPPABLE
            end
            if PL_get_arg(ld, 1, opt, a1)
                bval = PL_get_bool_ex(ld, a1)
                bval === nothing && return FFALSE
                return tipc_setopt(ld, socket, option, Int(bval)) == 0 ? FTRUE : FFALSE
            end
        end

        if _sym_is(a, :conn_timeout) && arity == 1
            a1 = PL_new_term_ref(ld)
            if PL_get_arg(ld, 1, opt, a1)
                secs = PL_get_float_ex(ld, a1)
                secs === nothing && return FFALSE
                ms = secs * 1000                                # time is an int in milliseconds
                if ms < 0 || ms > typemax(Cint)
                    return PL_domain_error(ld, "timeout", a1) ? FTRUE : FFALSE
                end
                ims = unsafe_trunc(Cint, ms)
                return if tipc_setopt(ld, socket, NB_TIPC_CONN_TIMEOUT, Int(ims)) == 0
                    FTRUE
                else
                    FFALSE
                end
            end
        end

        if _sym_is(a, :nodelay) && arity <= 1
            enable = true
            if arity == 1
                v = PL_new_term_ref(ld)
                _PL_get_arg(ld, 1, opt, v)
                b = PL_get_bool_ex(ld, v)
                b === nothing && return FFALSE
                enable = b
            end
            nbio_setopt_int(ld, socket, IPPROTO_TCP, TCP_NODELAY, Cint(enable)) == 0 &&
                return FTRUE
        end

        if _sym_is(a, :nonblock) && arity == 0
            return nbio_setopt_nonblock(ld, socket) == 0 ? FTRUE : FFALSE
        end

        if _sym_is(a, :dispatch) && arity == 1
            a1 = PL_new_term_ref(ld)
            if PL_get_arg(ld, 1, opt, a1)
                dval = PL_get_bool(ld, a1)
                dval !== nothing &&
                    return nbio_setopt_dispatch(socket, dval) == 0 ? FTRUE : FFALSE
            end
        end
    end

    return PL_domain_error(ld, "socket_option", opt) ? FTRUE : FFALSE
end

# PORT: clib.h IntArg as _tipc_IntArg
# (`PL_INTEGER, (long)(i)`: a `__u32` keeps its value in the 64 bits of a `long`)
_tipc_IntArg(i::UInt32)::Tuple{Int, Int} = (PL_INTEGER, Int(i))

# PORT: tipc.c unify_tipc_address
"Unify `t` with the term of the `sockaddr_tipc` bytes `addr` (tipc.c)."
function unify_tipc_address(ld::PL_local_data, t::term_t, addr::Vector{UInt8})::Bool
    addrtype = addr[3]
    if addrtype == TIPC_ADDR_ID
        return PL_unify_term(
            _query_gd(ld), ld, t,
            PL_FUNCTOR_CHARS, codeunits("port_id"), 2,
            _tipc_IntArg(_tipc_u32(addr, 4))...,                # addr->addr.id.ref
            _tipc_IntArg(_tipc_u32(addr, 8))...                 # addr->addr.id.node
        )
    elseif addrtype == TIPC_ADDR_NAME
        return PL_unify_term(
            _query_gd(ld), ld, t,
            PL_FUNCTOR_CHARS, codeunits("name"), 3,
            _tipc_IntArg(_tipc_u32(addr, 4))...,                # addr->addr.name.name.type
            _tipc_IntArg(_tipc_u32(addr, 8))...,                # addr->addr.name.name.instance
            _tipc_IntArg(_tipc_u32(addr, 12))...                # addr->addr.name.domain
        )
    elseif addrtype == TIPC_ADDR_NAMESEQ
        return PL_unify_term(
            _query_gd(ld), ld, t,
            PL_FUNCTOR_CHARS, codeunits("name_seq"), 3,
            _tipc_IntArg(_tipc_u32(addr, 4))...,                # addr->addr.nameseq.type
            _tipc_IntArg(_tipc_u32(addr, 8))...,                # addr->addr.nameseq.lower
            _tipc_IntArg(_tipc_u32(addr, 12))...                # addr->addr.nameseq.upper
        )
    end
    return false
end

# PORT: tipc.c pl_tipc_basic_get_name
"`getsockname(2)` or `getpeername(2)` of the socket, unified with `t` (tipc.c)."
function pl_tipc_basic_get_name(
    ld::PL_local_data, Socket::term_t, t::term_t, peer::Bool
)::Bool
    addr = zeros(UInt8, SIZEOF_SOCKADDR_TIPC)
    alen = Ref{Cuint}(SIZEOF_SOCKADDR_TIPC)
    socket = tipc_get_socket(ld, Socket)
    socket === nothing && return false
    fd = socket.socket
    rc = if peer
        @ccall getpeername(fd::Cint, addr::Ptr{UInt8}, alen::Ref{Cuint})::Cint
    else
        @ccall getsockname(fd::Cint, addr::Ptr{UInt8}, alen::Ref{Cuint})::Cint
    end
    rc != 0 && return nbio_error(ld, Int(Libc.errno()))
    return unify_tipc_address(ld, t, addr)
end

# PORT: tipc.c pl_tipc_get_name as pl_tipc_get_name2_va
# (PL_register_foreign("tipc_get_name", 2, pl_tipc_get_name, 0))
# DIVERGES: (2) varargs.
"`tipc_get_name(+Socket, -Address)` (tipc.c)."
function pl_tipc_get_name2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_tipc_basic_get_name(ld, PL__t0, PL__t0 + 1, false) ? FTRUE : FFALSE
end

# PORT: tipc.c pl_tipc_get_peer_name as pl_tipc_get_peer_name2_va
# (PL_register_foreign("tipc_get_peer_name", 2, pl_tipc_get_peer_name, 0))
# DIVERGES: (2) varargs.
"`tipc_get_peer_name(+Socket, -Address)` (tipc.c)."
function pl_tipc_get_peer_name2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_tipc_basic_get_name(ld, PL__t0, PL__t0 + 1, true) ? FTRUE : FFALSE
end

# ── datagrams ─────────────────────────────────────────────────────────────────────────────────────

# PORT: tipc.c tipc_receive_options
const tipc_receive_options = (PL_option_t(:as, OPT_TERM), PL_option_t(:nonblock, OPT_BOOL))

# PORT: tipc.c pl_tipc_receive as pl_tipc_receive4_va
# (PL_register_foreign("tipc_receive", 4, pl_tipc_receive, 0))
# DIVERGES: (2) varargs.
"`tipc_receive(+Socket, -Data, -From, +Options)` (tipc.c)."
function pl_tipc_receive4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Data = PL__t0 + 1
    From = PL__t0 + 2
    as = PL_STRING

    values = PL_scan_options(
        ld, PL__t0 + 3, 0, "tipc_receive_option", tipc_receive_options
    )
    values === nothing && return FFALSE
    as_opt = values[1]
    if as_opt isa Int
        a = PL_get_atom_ex(ld, as_opt)
        a === nothing && return FFALSE
        if _sym_is(a, :atom)
            as = PL_ATOM
        elseif _sym_is(a, :codes)
            as = PL_CODE_LIST
        elseif _sym_is(a, :string)
            as = PL_STRING
        else
            return PL_domain_error(ld, "as_option", as_opt) ? FTRUE : FFALSE
        end
    end
    nonblock = values[2]
    flags = nonblock isa Bool && nonblock ? MSG_DONTWAIT : Cint(0)

    socket = tipc_get_socket(ld, PL__t0)
    socket === nothing && return FFALSE

    buf = Vector{UInt8}(undef, TIPC_MAXDATA)
    sockaddr = zeros(UInt8, SIZEOF_SOCKADDR_TIPC)
    alen = Ref{Cuint}(SIZEOF_SOCKADDR_TIPC)
    n = nbio_recvfrom(ld, socket, buf, sockaddr, alen; flags=flags)
    n == -1 && return nbio_error(ld, Int(Libc.errno())) ? FTRUE : FFALSE

    PL_unify_chars(ld, Data, Int(as), n, buf) || return FFALSE

    return unify_tipc_address(ld, From, sockaddr) ? FTRUE : FFALSE
end

# PORT: tipc.c pl_tipc_send as pl_tipc_send4_va
# (PL_register_foreign("tipc_send", 4, pl_tipc_send, 0))
# DIVERGES: (2) varargs.
"`tipc_send(+Socket, +Data, +To, +Options)` (tipc.c); the options are not read."
function pl_tipc_send4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    sockaddr = zeros(UInt8, SIZEOF_SOCKADDR_TIPC)
    data = PL_get_nchars(ld, PL__t0 + 1, UInt32(CVT_ALL | CVT_EXCEPTION))
    data === nothing && return FFALSE

    socket = tipc_get_socket(ld, PL__t0)
    socket === nothing && return FFALSE
    nbio_get_tipc_sockaddr(ld, PL__t0 + 2, sockaddr) || return FFALSE

    len, bytes = data
    nbio_sendto(ld, socket, bytes[1:len], sockaddr) == -1 &&
        return nbio_error(ld, Int(Libc.errno())) ? FTRUE : FFALSE
    return FTRUE
end

# ── creation, connection ──────────────────────────────────────────────────────────────────────────

# PORT: tipc.c create_tipc_socket
"A new TIPC socket of `type`, unified with `socket` (tipc.c)."
function create_tipc_socket(ld::PL_local_data, socket::term_t, type::Cint)::Bool
    sock = nbio_socket(ld, AF_TIPC, type, Cint(0))
    sock === nothing && return false
    return tipc_unify_socket(ld, socket, sock)
end

# PORT: tipc.c tipc_socket as tipc_socket2_va
# (PL_register_foreign("tipc_socket", 2, tipc_socket, 0))
# DIVERGES: (2) varargs.
"`tipc_socket(-Socket, +Type)` (tipc.c)."
function tipc_socket2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    opt = PL__t0 + 1
    a = PL_get_atom_ex(ld, opt)
    a === nothing && return FFALSE
    type = if _sym_is(a, :dgram)
        SOCK_DGRAM
    elseif _sym_is(a, :rdm)
        SOCK_RDM
    elseif _sym_is(a, :seqpacket)
        SOCK_SEQPACKET
    elseif _sym_is(a, :stream)
        SOCK_STREAM
    else
        return if PL_domain_error(ld, "rdm, dgram, seqpacket, or stream", opt)
            FTRUE
        else
            FFALSE
        end
    end
    return create_tipc_socket(ld, PL__t0, type) ? FTRUE : FFALSE
end

# PORT: tipc.c pl_tipc_accept as pl_tipc_accept3_va
# (PL_register_foreign("tipc_accept", 3, pl_tipc_accept, 0))
# DIVERGES: (2) varargs.
"`tipc_accept(+Master, -Slave, -Peer)` (tipc.c)."
function pl_tipc_accept3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Slave = PL__t0 + 1
    Peer = PL__t0 + 2
    addr = zeros(UInt8, SIZEOF_SOCKADDR_TIPC)
    master = tipc_get_socket(ld, PL__t0)
    master === nothing && return FFALSE
    slave = nbio_accept(ld, master, addr)
    slave === nothing && return FFALSE
    # TBD upstream: close on failure
    unify_tipc_address(ld, Peer, addr) && tipc_unify_socket(ld, Slave, slave) &&
        return FTRUE
    return FFALSE
end

# PORT: tipc.c pl_tipc_connect as pl_tipc_connect2_va
# (PL_register_foreign("tipc_connect", 2, pl_tipc_connect, 0))
# DIVERGES: (2) varargs.
"`tipc_connect(+Socket, +Address)` (tipc.c)."
function pl_tipc_connect2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    sockaddr = zeros(UInt8, SIZEOF_SOCKADDR_TIPC)
    sock = tipc_get_socket(ld, PL__t0)
    sock === nothing && return FFALSE
    nbio_get_tipc_sockaddr(ld, PL__t0 + 1, sockaddr) || return FFALSE
    return nbio_connect(ld, sock, sockaddr) == 0 ? FTRUE : FFALSE
end

# PORT: tipc.c pl_tipc_bind as pl_tipc_bind3_va
# (PL_register_foreign("tipc_bind", 3, pl_tipc_bind, 0))
# DIVERGES: (2) varargs. An option without name and arity raises the domain error `scope/1` on the option.
"`tipc_bind(+Socket, +Address, +Scope)` (tipc.c)."
function pl_tipc_bind3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    opt = PL__t0 + 2
    sockaddr = zeros(UInt8, SIZEOF_SOCKADDR_TIPC)
    addrlen = SIZEOF_SOCKADDR_TIPC

    socket = tipc_get_socket(ld, PL__t0)
    socket === nothing && return FFALSE
    nbio_get_tipc_sockaddr(ld, PL__t0 + 1, sockaddr) || return FFALSE

    na = PL_get_name_arity(ld, opt)
    na === nothing &&
        return pl_error(ld, CLIB_ERR_DOMAIN, opt, "scope/1") ? FTRUE : FFALSE
    a, arity = na
    if !((_sym_is(a, :scope) || _sym_is(a, :no_scope)) && arity == 1)
        return pl_error(ld, CLIB_ERR_ARGTYPE, 1, opt, "scoping option") ? FTRUE : FFALSE
    end

    a1 = PL_new_term_ref(ld)
    if PL_get_arg(ld, 1, opt, a1)
        ival = Int8(0)
        val = PL_get_atom(ld, a1)
        val === nothing &&
            return pl_error(ld, CLIB_ERR_DOMAIN, a1, "atom") ? FTRUE : FFALSE
        if _sym_is(val, :zone)
            ival = TIPC_ZONE_SCOPE
        elseif _sym_is(val, :cluster)
            ival = TIPC_CLUSTER_SCOPE
        elseif _sym_is(val, :node)
            ival = TIPC_NODE_SCOPE
        elseif _sym_is(val, :all) && _sym_is(a, :no_scope)
            addrlen = 0
        else
            return if pl_error(ld, CLIB_ERR_DOMAIN, a1, "node, cluster, or zone")
                FTRUE
            else
                FFALSE
            end
        end

        scope = _sym_is(a, :scope) ? ival : -ival
        sockaddr[4] = reinterpret(UInt8, scope)

        nbio_bind(ld, socket, sockaddr[1:addrlen]) < 0 && return FFALSE
    end
    return FTRUE
end

# ── subscriptions ─────────────────────────────────────────────────────────────────────────────────

# PORT: tipc.c pl_tipc_subscribe as pl_tipc_subscribe5_va
# (PL_register_foreign("tipc_subscribe", 5, pl_tipc_subscribe, 0))
# DIVERGES: (2) varargs.
"`tipc_subscribe(+Socket, +NameSeq, +TimeOut, +Filter, +Handle)` (tipc.c)."
function pl_tipc_subscribe5_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Address = PL__t0 + 1
    timeout = PL__t0 + 2
    filter_ = PL__t0 + 3
    usr_handle = PL__t0 + 4
    subscr = zeros(UInt8, SIZEOF_TIPC_SUBSCR)
    sockaddr = zeros(UInt8, SIZEOF_SOCKADDR_TIPC)

    socket = tipc_get_socket(ld, PL__t0)
    socket === nothing && return FFALSE
    nbio_get_tipc_sockaddr(ld, Address, sockaddr) || return FFALSE

    sockaddr[3] == TIPC_ADDR_NAMESEQ ||
        return pl_error(ld, CLIB_ERR_DOMAIN, Address, "name_seq/3") ? FTRUE : FFALSE

    time_ = get_uint(ld, timeout)
    time_ === nothing &&
        return pl_error(ld, CLIB_ERR_DOMAIN, timeout, "integer") ? FTRUE : FFALSE

    filt = get_uint(ld, filter_)
    filt === nothing &&
        return pl_error(ld, CLIB_ERR_DOMAIN, filter_, "integer") ? FTRUE : FFALSE

    handle = PL_get_nchars(ld, usr_handle, UInt32(CVT_ALL | CVT_EXCEPTION))
    handle === nothing && return FFALSE
    handle_len, handle_bytes = handle

    if tipc_version[] > 1
        for off in (0, 4, 8)                                    # seq.type, seq.lower, seq.upper
            _tipc_u32!(subscr, off, hton(_tipc_u32(sockaddr, 4 + off)))
        end
        _tipc_u32!(subscr, 12, hton(time_))
        _tipc_u32!(
            subscr, 16, hton(filt == V1_TIPC_SUB_SERVICE ? TIPC_SUB_SERVICE : filt)
        )
    else
        copyto!(subscr, 1, sockaddr, 5, 12)
        _tipc_u32!(subscr, 12, time_)
        _tipc_u32!(subscr, 16, filt)
    end
    copyto!(subscr, 21, handle_bytes, 1, min(handle_len, 8))    # sizeof(subscr.usr_handle)

    # (S13ROWS11: the wait inside the `send` is `nbio_ready`'s, a signal its EINTR)
    fd = socket.socket
    nbio_ready(ld, socket, _POLLOUT) ||
        return nbio_error(ld, Int(Libc.EINTR)) ? FTRUE : FFALSE
    sent = @ccall gc_safe = true send(
        fd::Cint, subscr::Ptr{UInt8}, length(subscr)::Csize_t, 0::Cint
    )::Cssize_t
    sent != length(subscr) && return nbio_error(ld, Int(Libc.errno())) ? FTRUE : FFALSE
    return FTRUE
end

# ORIGINAL (S13TIPC): the second half of `pl_tipc_receive_subscr_event`: unify `Data` with the event in `buf`
# (a `struct tipc_event`), converted from network order when `tipc_version > 1`. The fields `s.timeout` and `s.filter`,
# which upstream converts too, are read by nothing.
function _tipc_unify_event(ld::PL_local_data, Data::term_t, buf::Vector{UInt8})::Bool
    gd = _query_gd(ld)
    v2 = tipc_version[] > 1
    event, found_lower, found_upper, ref, node, type, lower, upper = ntuple(Val(8)) do i
        v = _tipc_u32(buf, 4 * (i - 1))
        v2 ? ntoh(v) : v
    end

    if event == TIPC_PUBLISHED || event == TIPC_WITHDRAWN
        Found = PL_new_term_ref(ld)
        Port_id = PL_new_term_ref(ld)
        Subscr = PL_new_term_ref(ld)
        event_chars = event == TIPC_PUBLISHED ? "published" : "withdrawn"

        PL_unify_term(
            gd, ld, Subscr,
            PL_FUNCTOR_CHARS, codeunits("name_seq"), 3,
            _tipc_IntArg(type)...,
            _tipc_IntArg(lower)...,
            _tipc_IntArg(upper)...
        ) || return false

        PL_unify_term(
            gd, ld, Found,
            PL_FUNCTOR_CHARS, codeunits("name_seq"), 3,
            _tipc_IntArg(type)...,
            _tipc_IntArg(found_lower)...,
            _tipc_IntArg(found_upper)...
        ) || return false

        PL_unify_term(
            gd, ld, Port_id,
            PL_FUNCTOR_CHARS, codeunits("port_id"), 2,
            _tipc_IntArg(ref)...,
            _tipc_IntArg(node)...
        ) || return false

        PL_unify_term(
            gd, ld, Data,
            PL_FUNCTOR_CHARS, codeunits("tipc_event"), 4,
            PL_CHARS, codeunits(event_chars),
            PL_TERM, Subscr,
            PL_TERM, Found,
            PL_TERM, Port_id
        ) || return false

        return true
    elseif event == TIPC_SUBSCR_TIMEOUT
        # a functor of arity 0 unifies as its name (pl-fli.c PL_unify_functor)
        return PL_unify_term(gd, ld, Data, PL_FUNCTOR_CHARS, codeunits("subscr_timeout"), 0)
    end
    return false
end

# PORT: tipc.c pl_tipc_receive_subscr_event as pl_tipc_receive_subscr_event2_va
# (PL_register_foreign("tipc_receive_subscr_event", 2, pl_tipc_receive_subscr_event, 0))
# DIVERGES: (2) varargs.
"`tipc_receive_subscr_event(+Socket, -Event)` (tipc.c)."
function pl_tipc_receive_subscr_event2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    sockaddr = zeros(UInt8, SIZEOF_SOCKADDR_TIPC)
    alen = Ref{Cuint}(SIZEOF_SOCKADDR_TIPC)
    buf = zeros(UInt8, SIZEOF_TIPC_EVENT)

    socket = tipc_get_socket(ld, PL__t0)
    socket === nothing && return FFALSE

    n = nbio_recvfrom(ld, socket, buf, sockaddr, alen)
    n == -1 && return nbio_error(ld, Int(Libc.errno())) ? FTRUE : FFALSE
    n != SIZEOF_TIPC_EVENT && return FFALSE

    return _tipc_unify_event(ld, PL__t0 + 1, buf) ? FTRUE : FFALSE
end

# ── registration ──────────────────────────────────────────────────────────────────────────────────

# PORT: tipc.c install_tipc as tipc_extension
# (the registration table, in upstream's order)
# DIVERGES: (2) varargs; (3) a table of the static-extension route (src/pl-ext.jl).
"tipc.c's registration table (`install_tipc`'s `PL_register_foreign` calls)."
const tipc_extension = (
    PL_extension("tipc_socket", 2, tipc_socket2_va, PL_FA_VARARGS),
    PL_extension("tipc_close_socket", 1, tipc_close_socket1_va, PL_FA_VARARGS),
    PL_extension("tipc_setopt", 2, pl_tipc_setopt2_va, PL_FA_VARARGS),
    PL_extension("tipc_bind", 3, pl_tipc_bind3_va, PL_FA_VARARGS),
    PL_extension("tipc_listen", 2, tipc_listen2_va, PL_FA_VARARGS),
    PL_extension("tipc_open_socket", 3, tipc_open_socket3_va, PL_FA_VARARGS),
    PL_extension("tipc_accept", 3, pl_tipc_accept3_va, PL_FA_VARARGS),
    PL_extension("tipc_connect", 2, pl_tipc_connect2_va, PL_FA_VARARGS),
    PL_extension("tipc_get_name", 2, pl_tipc_get_name2_va, PL_FA_VARARGS),
    PL_extension("tipc_get_peer_name", 2, pl_tipc_get_peer_name2_va, PL_FA_VARARGS),
    PL_extension("tipc_receive", 4, pl_tipc_receive4_va, PL_FA_VARARGS),
    PL_extension("tipc_send", 4, pl_tipc_send4_va, PL_FA_VARARGS),
    PL_extension("tipc_subscribe", 5, pl_tipc_subscribe5_va, PL_FA_VARARGS),
    PL_extension(
        "tipc_receive_subscr_event", 2, pl_tipc_receive_subscr_event2_va, PL_FA_VARARGS
    )
)

# PORT: tipc.c install_tipc
# DIVERGES: (3) each predicate is bound into `m` with the dispatch index its entry has in `_FOREIGN_VA`
# (`_EXT_TIPC_FIRST + k`), by `bindForeign!` (src/pl-fli.jl), where upstream calls `PL_register_foreign`; the call of
# `nbio_init`, which on Linux fills C statics only (nonblockio.c:856-871), is left out: (6).
"Register the predicates of library(tipc/tipc) in the module `m` (tipc.c `install_tipc`)."
function install_tipc(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    PL_register_blob_type(gd.atoms, tipc_blob)
    path = "/sys/module/tipc/version"
    if isfile(path)
        buf = read(path)
        isempty(buf) || (tipc_version[] = Int(buf[1]) - Int('0'))
    end
    for (k, e) in enumerate(tipc_extension)
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, _EXT_TIPC_FIRST + k, e.flags)
    end
    return nothing
end
