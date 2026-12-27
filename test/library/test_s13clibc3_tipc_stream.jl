# ORIGINAL: S13CLIBC3 — the streams of library(tipc/tipc) (packages/clib/sockcommon.c compiled a second time into
# packages/tipc/tipc.c, at 1bf95202fc6b and aade2981e622), on every term type.
# tipc.c includes sockcommon.c, so its `readFunctions` and `writeFunctions` are not those of socket.c: each library knows
# its own streams only. swipl cannot be asked on a host without the TIPC module (`tipc_socket/2` raises there); the expected
# values are read from the C. An AF_UNIX stream pair stands for a TIPC connection.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — streams and terms of tipc.c: packages/tipc/tipc.jl, src/pl-fli.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _C3T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _c3_new()
    gd = LK.PL_global_data{_C3T}()
    ld = LK.PL_local_data{_C3T}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    return ld
end

_c3_ctx() = LK.foreign_context{_C3T}(LK.FRG_FIRST_CALL, UInt(0), nothing)

"The error a call left: `(type_error, Type)` of its formal term, which is cleared; `nothing` without one."
function _c3_error(ld)
    LK.PL_exception(ld, 0) == 0 && return nothing
    e = LK.child(lk_answer(ld, LK.PL_exception(ld, 0)), 2)
    LK.PL_clear_exception(ld)
    return (LK.sym_text(LK.child(e, 1)), LK.sym_text(LK.child(e, 2)))
end

"A connected AF_UNIX stream pair, one end given to `unify` as a socket of `domain`: its handle (of 3 references), the record, the other end."
function _c3_pair(ld, unify, domain)
    fds = Cint[-1, -1]
    @test ccall(:socketpair, Cint, (Cint, Cint, Cint, Ptr{Cint}), 1, 1, 0, fds) == 0
    h = LK.PL_new_term_refs(ld, 3)
    s = LK.allocSocket(fds[1], domain)
    @test unify(ld, h, s)
    return (h, s, fds[2])
end

_c3_stream(ld, t, flag) = LK.PL_get_stream(ld, t, flag)

@testset "S13CLIBC3: tipc_open_socket/3 reads, writes, controls and closes" begin
    ld = _c3_new()
    h, s, peer = _c3_pair(ld, LK.tipc_unify_socket, LK.AF_TIPC)
    @test LK.tipc_open_socket3_va(ld, h, 3, _c3_ctx()) == LK.FTRUE
    in_ = _c3_stream(ld, h + 1, LK.SIO_INPUT)
    out = _c3_stream(ld, h + 2, LK.SIO_OUTPUT)
    @test in_ isa LK.IOSTREAM && out isa LK.IOSTREAM
    @test in_.filter[] isa LK.tipc_readFunctions && out.filter[] isa LK.tipc_writeFunctions
    @test in_.encoding == LK.ENC_OCTET && out.encoding == LK.ENC_OCTET

    bytes = UInt8[0x61, 0xe9, 0x00]
    @test ccall(:send, Cssize_t, (Cint, Ptr{UInt8}, Csize_t, Cint), peer, bytes, 3, 0) == 3
    @test [LK.Sgetc(in_) for _ in 1:3] == Int.(bytes)
    for b in bytes
        LK.Sputc(Int(b), out)
    end
    @test LK.Sflush(out) == 0
    back = zeros(UInt8, 8)
    @test ccall(:recv, Cssize_t, (Cint, Ptr{UInt8}, Csize_t, Cint), peer, back, 8, 0) == 3
    @test back[1:3] == bytes

    # tcp_control: the descriptor; two actions are accepted; no last error; any other action is refused
    for f in (in_.filter[], out.filter[])
        fd = Ref{Int64}(-5)
        @test LK.Sfilter_control(f, LK.SIO_GETFILENO, fd) == 0 && fd[] == s.socket
        @test LK.Sfilter_control(f, LK.SIO_SETENCODING, nothing) == 0
        @test LK.Sfilter_control(f, LK.SIO_FLUSHOUTPUT, nothing) == 0
        @test LK.Sfilter_control(f, LK.SIO_LASTERROR, nothing) == -1
        @test LK.Sfilter_seek_slots(f) == LK.SSLOT_SEEK
        @test LK.Sfilter_seek64(f, Int64(0), 0)[1] == -1
    end

    # tcp_close_output_handle shuts the sending side only; the descriptor goes with the input side
    @test LK.Sfilter_close(out.filter[]) == 0
    @test LK.is_nbio_socket(s) && s.output === nothing && s.input === in_
    @test ccall(:recv, Cssize_t, (Cint, Ptr{UInt8}, Csize_t, Cint), peer, back, 8, 0) == 0
    @test LK.Sfilter_close(in_.filter[]) == 0
    @test !LK.is_nbio_socket(s)
    LK.PL_release_stream(ld, in_)
    LK.PL_release_stream(ld, out)
    ccall(:close, Cint, (Cint,), peer)
end

@testset "S13CLIBC3: each library takes its own streams only" begin
    ld = _c3_new()
    h, s, peer = _c3_pair(ld, LK.tipc_unify_socket, LK.AF_TIPC)
    @test LK.tipc_open_socket3_va(ld, h, 3, _c3_ctx()) == LK.FTRUE
    c, cs, cpeer = _c3_pair(ld, LK.tcp_unify_socket, LK.AF_UNIX)
    @test LK.pl_open_socket3_va(ld, c, 3, _c3_ctx()) == LK.FTRUE
    for i in 1:2
        @test LK.tipc_get_socket(ld, h + i) === s
        @test _c3_error(ld) === nothing
        @test LK.tcp_get_socket(ld, h + i) === nothing
        @test _c3_error(ld) == ("type_error", "socket")
        @test LK.tcp_get_socket(ld, c + i) === cs
        @test _c3_error(ld) === nothing
        @test LK.tipc_get_socket(ld, c + i) === nothing
        @test _c3_error(ld) == ("type_error", "tipc_socket")
    end
    # the predicates of sockcommon.c go the same way
    @test LK.pl_listen2_va(ld, h + 1, 2, _c3_ctx()) == LK.FFALSE
    @test _c3_error(ld) == ("type_error", "socket")
    @test LK.tipc_listen2_va(ld, c + 1, 2, _c3_ctx()) == LK.FFALSE
    @test _c3_error(ld) == ("type_error", "tipc_socket")
    # a stream of neither library, a term that is no stream
    @test LK.tipc_get_socket(ld, c) === nothing
    @test _c3_error(ld) == ("type_error", "tipc_socket")
    ccall(:close, Cint, (Cint,), peer)
    ccall(:close, Cint, (Cint,), cpeer)
end

@testset "S13DIVCLIB3: a receive that must not wait fails on an empty socket" begin
    ld = _c3_new()
    h, s, _ = _c3_pair(ld, LK.tipc_unify_socket, LK.AF_TIPC)
    from, len = zeros(UInt8, 16), Ref{Cuint}(16)
    @test LK.nbio_recvfrom(ld, s, zeros(UInt8, 8), from, len; flags=LK.MSG_DONTWAIT) == -1
    @test Libc.errno() == Libc.EAGAIN && LK.PL_exception(ld, 0) == 0     # the caller raises
    opts = h + 2                                            # [nonblock(true)]
    @test LK.PL_put_term_from_chars(
        ld, opts, LK.REP_UTF8, 16, codeunits("[nonblock(true)]")
    )
    @test LK.PL_put_variable(ld, h + 1)
    a = LK.PL_new_term_refs(ld, 4)
    @test LK.PL_put_term(ld, a, h) && LK.PL_put_term(ld, a + 3, opts)
    @test LK.pl_tipc_receive4_va(ld, a, 4, _c3_ctx()) == LK.FFALSE
    @test _c3_error(ld) == ("socket_error", "eagain")
end

@testset "S13CLIBC3: a listening socket has the input stream only" begin
    ld = _c3_new()
    h, s, peer = _c3_pair(ld, LK.tipc_unify_socket, LK.AF_TIPC)
    s.flags |= LK.PLSOCK_LISTEN
    @test LK.tipc_open_socket3_va(ld, h, 3, _c3_ctx()) == LK.FTRUE
    @test LK.tipc_get_socket(ld, h + 1) === s
    @test LK.PL_is_variable(ld, h + 2)
    @test s.input isa LK.IOSTREAM && s.output === nothing
    ccall(:close, Cint, (Cint,), peer)
end

@testset "S13CLIBC3: the errors of the datagram calls, and the blob type of install_tipc" begin
    gd = LK.PL_global_data{_C3T}()
    ld = LK.PL_local_data{_C3T}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    # a descriptor that is no socket: recvfrom(2) and sendto(2) fail with ENOTSOCK, once
    fds = Cint[-1, -1]
    @test ccall(:pipe, Cint, (Ptr{Cint},), fds) == 0
    h = LK.PL_new_term_refs(ld, 4)
    @test LK.tipc_unify_socket(ld, h, LK.allocSocket(fds[1], LK.AF_TIPC))
    LK.PL_put_nil(ld, h + 3)
    @test LK.pl_tipc_receive4_va(ld, h, 4, _c3_ctx()) == LK.FFALSE
    @test _c3_error(ld) == ("socket_error", "enotsock")
    @test LK.pl_tipc_receive_subscr_event2_va(ld, h, 2, _c3_ctx()) == LK.FFALSE
    @test _c3_error(ld) == ("socket_error", "enotsock")
    LK.PL_put_atom(ld, h + 1, LK.mk_sym(_C3T, :data))
    @test LK.PL_unify_term(
        gd, ld, h + 2, LK.PL_FUNCTOR_CHARS, codeunits("port_id"), 2, LK.PL_INTEGER, 1,
        LK.PL_INTEGER, 2
    )
    @test LK.pl_tipc_send4_va(ld, h, 4, _c3_ctx()) == LK.FFALSE
    @test _c3_error(ld) == ("socket_error", "enotsock")
    ccall(:close, Cint, (Cint,), fds[2])

    # install_tipc registers the type before a socket exists
    gd2 = LK.PL_global_data{_C3T}()
    ld2 = LK.PL_local_data{_C3T}(gd2)
    @test LK._blob_registration(gd2.atoms, LK.tipc_blob) === nothing
    LK.install_tipc(gd2, ld2, LK.MODULE_user(gd2))
    @test LK._blob_registration(gd2.atoms, LK.tipc_blob) !== nothing
end

# sockcommon.c calls PL_raise_exception in the thread that reads or writes, not in the one that opened the stream
@testset "S13DIVCLIB4: a tipc stream raises in the engine of the calling thread" begin
    gd = LK.PL_global_data{_C3T}()
    ld = LK.PL_local_data{_C3T}(gd)
    LK.PL_open_foreign_frame(ld)
    other = LK.alloc_thread(gd).thread_data::LK.PL_local_data{_C3T}
    LK.PL_open_foreign_frame(other)
    h, s, peer = _c3_pair(ld, LK.tipc_unify_socket, LK.AF_TIPC)
    @test LK.tipc_open_socket3_va(ld, h, 3, _c3_ctx()) == LK.FTRUE
    in_ = _c3_stream(ld, h + 1, LK.SIO_INPUT).filter[]
    out = _c3_stream(ld, h + 2, LK.SIO_OUTPUT).filter[]
    fd = s.socket
    old = LK.GLOBAL_LD()
    try
        s.socket = Cint(1000000)                                    # EBADF
        LK.TLD_set_LD(other)
        @test LK.Sfilter_read(in_, zeros(UInt8, 8), 1, 8) == -1
        @test LK.PL_exception(other, 0) != 0 && LK.PL_exception(ld, 0) == 0
        LK.PL_clear_exception(other)
        @test LK.Sfilter_write(out, zeros(UInt8, 8), 1, 8) == -1
        @test LK.PL_exception(other, 0) != 0 && LK.PL_exception(ld, 0) == 0
        LK.PL_clear_exception(other)
    finally
        LK.TLD_set_LD(old)
        s.socket = fd
    end
    @test LK.nbio_closesocket(ld, s) == 0
    ccall(:close, Cint, (Cint,), peer)
end

@testset "S13DIVCLIB4: the installers of socket and archive register their blob type" begin
    for (install, type) in
        ((LK.install_socket, LK.socket_blob), (LK.install_archive4pl, LK.archive_blob))
        gd = LK.PL_global_data{_C3T}()
        ld = LK.PL_local_data{_C3T}(gd)
        @test LK._blob_registration(gd.atoms, type) === nothing
        install(gd, ld, LK.MODULE_user(gd))
        @test LK._blob_registration(gd.atoms, type) !== nothing
    end
end
