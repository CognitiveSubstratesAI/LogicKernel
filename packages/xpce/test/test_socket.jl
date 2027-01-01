# ORIGINAL: test of packages/xpce/src/unx/socket.jl: a server in the file system and its client. The expected values are worked out from
# socket.c; nothing watches the sockets. For systems with sockets in the file system.
include("booted_streams.jl")

standin(:add_socket_to_watch, (fd, code, data) -> nothing)
socket(path) = kept(X.Socket(new(:ClassSocket, new(:ClassFile, name(path)))))
"`f()` and the error it raised, without one NIL. Called twice: the first call compiles, which has its own `errno`."
function outcome(f)
    f()
    X.@assign X.GD.PCE last_error X.NIL
    return caught(f, X.NAME_socket)
end

if !Sys.iswindows()
    @testset "a server (socket.c bindSocket, acceptSocket; xpce 7111d37c2, 1f13eef57)" begin
        path = joinpath(mktempdir(), "s")
        s = socket(path)
        @test s.domain == X.NAME_unix && s.status == X.NAME_idle && s.rdfd == -1
        old = @ccall umask(0::Base.Cmode_t)::Base.Cmode_t
        @test X.listenSocket(s, X.DEFAULT, X.DEFAULT, X.DEFAULT) &&
            s.status == X.NAME_listen
        @ccall umask(old::Base.Cmode_t)::Base.Cmode_t
        @test issocket(path) && filemode(path) & 0o777 == 0o600            # whatever the umask
        @test s.rdfd == s.wrfd >= 0

        # nobody has connected: accept() fails without an error (F_SETFL)
        @ccall fcntl(s.rdfd::Cint, 4::Cint; Base.Filesystem.JL_O_NONBLOCK::Cint)::Cint
        @test outcome(() -> X.acceptSocket(s)) == (false, X.NIL)
        @test X.emptyChain(s.clients)

        c = socket(path)
        @test X.connectSocket(c) && c.status == X.NAME_connected
        @test X.acceptSocket(s) && s.clients.size == int(1)
        peer = X.Socket(X.getHeadChain(s.clients))
        @test peer.status == X.NAME_accepted && peer.master == s &&
            peer.rdfd == peer.wrfd != s.rdfd
        buf = zeros(UInt8, 4)
        @test X.ws_write_stream_data(c, Vector{UInt8}("ab"), 2)
        @test X.ws_read_stream_data(peer, buf, 4, X.DEFAULT) == 2 && buf[1:2] == b"ab"
        X.closeSocket(c)
        X.closeSocket(s)
        @test !ispath(path) && s.rdfd == s.wrfd == -1 && s.status == X.NAME_idle
        # accept() on no descriptor (EBADF) is an error
        @test outcome(() -> X.acceptSocket(s)) == (false, X.NAME_socket)
    end
end

# last: it replaces errorPce for the rest of this process (at top level, so that the testset runs in the world that has it)
const SEEN = Any[]
standin(
    :errorPce, (obj, id, args...) -> (push!(SEEN, (id, map(X.strName, args)...)); false)
)
@testset "the fault texts and rows (debug.c errorSignal, self.c crashPce, socket.c wsock_err_list)" begin
    # a method of @pce that C ends the process with: an error the host can catch
    @test X.hasSendMethodObject(X.GD.PCE, X.NAME_crash)
    @test_throws ErrorException("Segmentation violation") X.crashPce(X.GD.PCE)

    X.errorSignal(11)
    X.errorSignal(8)
    #! format: off
    @test SEEN == [(X.NAME_signal, "Segmentation violation"), (X.NAME_signal, "Floating point exception")]
    #! format: on

    # declarations.c:487
    @test X.strName(X.GD.ClassLine.summary) == "Line segment"

    # the Windows table: read from the source, this system does not define it
    rows = Any[]
    collect_rows(e) =
        e isa Expr &&
        (
            if e.head === :tuple && e.args[1:1] == [10053]
                push!(rows, e.args[2])
            else
                foreach(collect_rows, e.args)
            end
        )
    source = read(joinpath(@__DIR__, "..", "src", "unx", "socket.jl"), String)
    collect_rows(Meta.parseall(source))
    @test rows == ["Software caused connection abort"]
end
