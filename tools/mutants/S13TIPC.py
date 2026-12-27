# ORIGINAL: S13TIPC's mutant list — no swipl-devel counterpart.
# tools/mutants/S13TIPC.py — the mutation battery of library(tipc/tipc) (packages/tipc/tipc.jl). Format:
# tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13tipc_swipl.jl"]
S = ["test/library/test_s13clibc3_tipc_stream.jl"]
TARGETS = T + S
F = "packages/tipc/tipc.jl"


def m(id, old, new, targets=T):
    return dict(id=id, file=F, targets=targets, old=old, new=new)


MUTANTS = [
    m("TI-S1 the socket types name another domain", '"rdm, dgram, seqpacket, or stream"', '"socket_type"'),
    m("TI-S2 an unknown importance names another domain", '"low, medium, high, or critical"', '"importance"'),
    m("TI-S3 a timeout out of range names another domain", 'PL_domain_error(ld, "timeout", a1)',
      'PL_domain_error(ld, "conn_timeout", a1)'),
    m("TI-S4 a negative timeout passes", "if ms < 0 || ms > typemax(Cint)", "if ms > typemax(Cint)"),
    m("TI-S5 an unknown option names another domain", 'PL_domain_error(ld, "socket_option", opt)',
      'PL_domain_error(ld, "option", opt)'),
    m("TI-B1 an option without a name names another domain", 'CLIB_ERR_DOMAIN, opt, "scope/1")',
      'CLIB_ERR_DOMAIN, opt, "scope")'),
    m("TI-B2 another option is not a scoping option", '"scoping option"', '"scope option"'),
    m("TI-B3 a scope that is no atom names another domain", 'CLIB_ERR_DOMAIN, a1, "atom")',
      'CLIB_ERR_DOMAIN, a1, "scope")'),
    m("TI-B4 scope(all) is accepted", '_sym_is(val, :all) && _sym_is(a, :no_scope)',
      '_sym_is(val, :all)'),
    m("TI-A1 a bad address names another type", 'CLIB_ERR_ARGTYPE, 1, Address, "tipc address")',
      'CLIB_ERR_ARGTYPE, 1, Address, "address")'),
    m("TI-L1 the backlog type", 'PL_type_error(ld, "integer", BackLog)', 'PL_type_error(ld, "int", BackLog)'),
    m("TI-G1 a closed socket is a type error", 'PL_existence_error(ld, "tipc_socket", handle)',
      'PL_type_error(ld, "tipc_socket", handle)'),
    m("TI-N1 the id address takes another type", "sockaddr[3] = TIPC_ADDR_ID", "sockaddr[3] = TIPC_ADDR_NAME"),
    m("TI-N2 the node of a port id at another offset", "_tipc_u32!(sockaddr, 8, node)", "_tipc_u32!(sockaddr, 12, node)"),
    m("TI-N3 the domain of a name is its instance", "_tipc_u32!(sockaddr, 12, args[3])                       # addr.name.domain",
      "_tipc_u32!(sockaddr, 12, args[2])                       # addr.name.domain"),
    m("TI-N4 the upper bound is not written", "_tipc_u32!(sockaddr, 12, args[3])                       # addr.nameseq.upper",
      "# addr.nameseq.upper"),
    m("TI-N5 mcast is no address", "PL_is_functor(ld, tipc, mk_sym(T, :mcast), 3)", "false"),
    m("TI-U1 addresses are signed", "(PL_INTEGER, Int(i))", "(PL_INTEGER, Int(i % Int32))"),
    m("TI-W1 the range is not in network order", "hton(_tipc_u32(sockaddr, 4 + off))", "_tipc_u32(sockaddr, 4 + off)"),
    m("TI-W2 the timeout is not in network order", "_tipc_u32!(subscr, 12, hton(time_))", "_tipc_u32!(subscr, 12, time_)"),
    m("TI-W3 version 1 copies another range", "copyto!(subscr, 1, sockaddr, 5, 12)", "copyto!(subscr, 1, sockaddr, 1, 12)"),
    m("TI-W4 the user handle at another offset", "copyto!(subscr, 21, handle_bytes", "copyto!(subscr, 20, handle_bytes"),
    m("TI-W5 a failed send succeeds",
      "sent != length(subscr) && return nbio_error(ld, Int(Libc.errno())) ? FTRUE : FFALSE", "sent"),
    m("TI-W6 any address subscribes", "sockaddr[3] == TIPC_ADDR_NAMESEQ ||\n", "true ||\n"),
    m("TI-E1 events are never converted", "v2 ? ntoh(v) : v", "v"),
    m("TI-E2 version 1 events are converted", "v2 = tipc_version[] > 1", "v2 = true"),
    m("TI-E3 withdrawn reads as published", 'event == TIPC_PUBLISHED ? "published" : "withdrawn"', '"published"'),
    m("TI-E4 the found range is the subscribed one", "_tipc_IntArg(found_lower)...", "_tipc_IntArg(lower)..."),
    m("TI-E5 the subscription timeout fails", 'codeunits("subscr_timeout"), 0)', 'codeunits("subscr_timeout"), 1)'),
    m("TI-E6 a short datagram is an event", "n != SIZEOF_TIPC_EVENT && return FFALSE", "n < 0 && return FFALSE"),
    # S13CLIBC3: the own stream records of tipc.c, PL_unify_term, the callers' nbio_error, the blob type
    m("TI-P1 the streams of library(socket) are taken", "h isa tipc_readFunctions || h isa tipc_writeFunctions",
      "h isa tipc_readFunctions || h isa tipc_writeFunctions || h isa tcp_readFunctions || h isa tcp_writeFunctions", S),
    m("TI-P2 the output stream is not taken", "h isa tipc_readFunctions || h isa tipc_writeFunctions",
      "h isa tipc_readFunctions", S),
    m("TI-P3 the input stream is library(socket)'s", "tipc_readFunctions{T}(ld, socket)", "tcp_readFunctions{T}(ld, socket)", S),
    m("TI-P4 the output stream is library(socket)'s", "tipc_writeFunctions{T}(ld, socket)", "tcp_writeFunctions{T}(ld, socket)", S),
    m("TI-P5 closing the output closes the input", "nbio_close_output(h.socket, ", "nbio_close_input(h.socket, ", S),
    m("TI-P6 closing the input closes the output", "nbio_close_input(h.socket, ", "nbio_close_output(h.socket, ", S),
    m("TI-P7 the descriptor is not answered", "arg[] = nbio_fd(h.socket)", "arg[] = -1", S),
    m("TI-P8 a flush is refused", "action == SIO_SETENCODING || action == SIO_FLUSHOUTPUT", "action == SIO_SETENCODING", S),
    m("TI-P9 no seek member", "(::Union{tipc_readFunctions, tipc_writeFunctions})::Int = SSLOT_SEEK",
      "(::Union{tipc_readFunctions, tipc_writeFunctions})::Int = 0", S),
    m("TI-P10 a read is written at another place", "nbio_read(ld, h.socket, mem, from - 1, bufSize)",
      "nbio_read(ld, h.socket, mem, from, bufSize - 1)", S),
    m("TI-P11 a write starts at another place", "nbio_write(ld, h.socket, mem, from - 1, bufSize)",
      "nbio_write(ld, h.socket, mem, from, bufSize)", S),
    m("TI-P12 a listening socket has an output stream", "(nbio_get_flags(socket) & PLSOCK_LISTEN) == 0", "true", S),
    m("TI-I1 the blob type is not registered", "    PL_register_blob_type(gd.atoms, tipc_blob)\n", "", S),
]
