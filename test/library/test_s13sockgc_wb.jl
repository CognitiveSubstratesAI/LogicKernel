# ORIGINAL: S13SOCKGC, the atom references of the socket and memory-file blobs and their `release` hooks, called
# through the slots (atom GC does not run here). The C: socket.c `acquire_socket_symbol`, `release_socket_symbol`;
# nonblockio.c `nbio_setopt`, `nbio_close_input`, `nbio_close_output`, `closeSocket`, `freeSocket`; memfile.c
# `acquire_memfile_symbol`, `release_memfile_symbol`, `close_memfile`, `atom_to_memory_file`.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SG = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"The reference count of the atom of word `w`."
_sg_refs(gd, w) = Int(LK.ATOM_REF_COUNT((@atomic LK.atomValue(gd.atoms, w).references)))

"A new socket with its blob atom: the record and the atom word."
function _sg_socket(gd, ld)
    s = LK.allocSocket(@ccall(socket(2::Cint, 1::Cint, 0::Cint)::Cint), Cint(2))
    bytes = Vector{UInt8}(reinterpret(UInt8, [s.id]))
    s.atoms = gd.atoms
    return s, first(LK.lookupBlob(gd.atoms, bytes, 8, LK.socket_blob, s, ld))
end

"The input and output streams of the socket `s`, recorded in it."
function _sg_streams(ld, s)
    in_ = LK.Snew(
        LK.tcp_readFunctions{_SG}(ld, s), LK.SIO_INPUT | LK.SIO_FBUF, LK.Sfilterfunctions
    )
    LK.nbio_setopt_stream(s, in_, true)
    out = LK.Snew(
        LK.tcp_writeFunctions{_SG}(ld, s), LK.SIO_OUTPUT | LK.SIO_FBUF, LK.Sfilterfunctions
    )
    LK.nbio_setopt_stream(s, out, false)
    return in_, out
end

@testset "socket: the streams count the blob, release frees [$(nameof(_SG))]" begin
    gd = LK.PL_global_data{_SG}()
    ld = LK.PL_local_data{_SG}(gd)
    s, a = _sg_socket(gd, ld)
    @test s.symbol == a                                         # acquire
    c0 = _sg_refs(gd, a)
    in_, out = _sg_streams(ld, s)
    @test _sg_refs(gd, a) == c0 + 2
    LK.Sclose(in_, ld)
    @test _sg_refs(gd, a) == c0 + 1
    LK.Sclose(out, ld)
    @test _sg_refs(gd, a) == c0
    @test s.socket == -1 && haskey(LK.NBIO_SOCKETS, s.id)       # closed, the blob keeps the record
    @test LK.socket_blob.release(ld, a)
    @test !haskey(LK.NBIO_SOCKETS, s.id)

    s, a = _sg_socket(gd, ld)
    c0 = _sg_refs(gd, a)
    _sg_streams(ld, s)
    @test LK.socket_blob.release(ld, a)                         # nbio_closesocket closes the streams
    @test s.socket == -1 && !haskey(LK.NBIO_SOCKETS, s.id)
    @test _sg_refs(gd, a) == c0

    s, a = _sg_socket(gd, ld)
    LK.freeSocket(s)                                            # open: only the symbol goes
    @test s.symbol == 0 && haskey(LK.NBIO_SOCKETS, s.id)
    @test LK.closeSocket(s) == 0                                # no symbol: the record goes
    @test !haskey(LK.NBIO_SOCKETS, s.id)
end

@testset "socket: an accepted socket is nonblocking as its master is [$(nameof(_SG))]" begin
    gd = LK.PL_global_data{_SG}()
    ld = LK.PL_local_data{_SG}(gd)
    getfl(s) = @ccall fcntl(s.socket::Cint, 3::Cint; 0::Cint)::Cint     # F_GETFL
    for nonblock in (false, true)
        master = LK.allocSocket(@ccall(socket(2::Cint, 1::Cint, 0::Cint)::Cint), Cint(2))
        addr = zeros(UInt8, 16)                                 # sockaddr_in of 127.0.0.1, any port
        addr[1:2] = reinterpret(UInt8, [UInt16(2)])
        addr[5:8] = [127, 0, 0, 1]
        @test LK.nbio_bind(ld, master, addr) == 0
        @test LK.nbio_listen(ld, master, 5) == 0
        len = Ref{Cuint}(16)
        @ccall getsockname(master.socket::Cint, addr::Ptr{UInt8}, len::Ref{Cuint})::Cint
        client = LK.allocSocket(@ccall(socket(2::Cint, 1::Cint, 0::Cint)::Cint), Cint(2))
        @test LK.nbio_connect(ld, client, addr) == 0
        nonblock && @test LK.nbio_setopt_nonblock(ld, master) == 0
        slave = LK.nbio_accept(ld, master, zeros(UInt8, 128))
        @test slave isa LK.plsocket
        flags = LK.nbio_get_flags(slave)
        @test (flags & LK.PLSOCK_ACCEPT) != 0
        @test ((flags & LK.PLSOCK_NONBLOCK) != 0) == nonblock
        @test ((getfl(slave) & 0o4000) != 0) == nonblock        # O_NONBLOCK
        foreach(LK.closeSocket, (slave, client, master))
    end
end

const _SG_PROGRAM = """
:- use_module(library(memfile)).
sg_open(S) :- new_memory_file(H), open_memory_file(H, write, S).
sg_closed(H) :- new_memory_file(H), open_memory_file(H, write, S), close(S).
sg_atom(H) :- atom_to_memory_file(s13sockgc_source, H).
"""

# run `name(_)`, one answer, and return the memory file it made
function _sg_mf(gd, ld, name::Symbol)
    goal = LK.mk_expr(_SG, _SG[lk_sym(_SG, name), lk_var(_SG, UInt64(1))])
    q = LK.mk_expr(_SG, _SG[lk_sym(_SG, Symbol(":")), lk_sym(_SG, :user), goal])
    @test length(LK.query_answers(ld, q)) == 1
    return gd.memory_files[end]::LK.clib_memfile
end

@testset "memory file: stream and source atom are counted, release destroys [$(nameof(_SG))]" begin
    gd = LK.PL_global_data{_SG}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_SG}(gd)
    path = joinpath(mktempdir(), "sg.pl")
    write(path, _SG_PROGRAM)
    st, ball = LK.load_file!(gd, ld, path)
    @test st === :ok && ball === nothing

    m = _sg_mf(gd, ld, :sg_open)
    @test m.symbol != 0 && _sg_refs(gd, m.symbol) == 1          # open
    m = _sg_mf(gd, ld, :sg_closed)
    @test m.symbol != 0 && _sg_refs(gd, m.symbol) == 0          # opened and closed

    m = _sg_mf(gd, ld, :sg_atom)
    a = m.atom
    @test a != 0
    c1 = _sg_refs(gd, a)
    @test c1 >= 1
    @test LK.memfile_blob.release(ld, m.symbol)
    @test m.magic == LK.MEMFILE_CMAGIC && m.atom == 0 && isempty(m.data)
    @test _sg_refs(gd, a) == c1 - 1
end
