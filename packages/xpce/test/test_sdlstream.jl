# ORIGINAL: test of packages/xpce/src/sdl/sdlstream.jl. Pipes and sockets of the system, streams of xpce as bare records, those of the kernel in memory; the watcher of
# sdlinput.jl and the SDL library are stand-ins. Expected values are worked out from the C, whose lines are named. For systems with
# pipe() and socketpair() only.
include("kernel_streams.jl")
include("bare_records.jl")

const Stream_, Socket_, Terminal_ = bareclass(10, 13), bareclass(12, 13), bareclass(14, 15)
X.GD.ClassStream, X.GD.ClassSocket, X.GD.ClassTerminalImage = Stream_, Socket_, Terminal_
X.GD.PCE = bare(X.Pce, Other_)
const WATCH = X.FDWatch(
    X.WATCH_PENDING, 3, UInt8[], 0, 0, 0, false, C_NULL, 0, nothing, false
)
const FOUND = Ref{Any}(nothing)                        # the object SDL gives back
const HANDLED = Ref(true)                              # what handleInputStream() answers
const REGISTERED = Ref{Any}(WATCH)
define_function(:watch_of, p -> WATCH)
define_function(:object_of, p -> p == C_NULL ? nothing : X.instance(FOUND[]))
define_function(
    :cmp_and_set_watch, (w, old, new) -> (@atomicreplace w.state old => new).success
)
replace_function(:processed_fd_watch, nothing)
replace_function(:remove_fd_watch, nothing)
replace_function(:add_socket_to_watch, (fd, code, data) -> REGISTERED[])
replace_function(:add_fd_to_watch, (fd, code, data) -> REGISTERED[])
replace_function(:handleInputStream, s -> HANDLED[])
replace_function(:acceptSocket)
replace_function(:reapChildProcesses, nothing)
const CONSOLE_FRAME = bare(X.FrameObj, Other_)
const UPDATING = Any[]                                 # the frame that is updated while the terminal reads
define_function(:getFrameGraphical, gr -> CONSOLE_FRAME)
replace_function(
    :receiveTerminalImage, ti -> (push!(UPDATING, X.S_terminal.UpdatingFrame); true)
)
replace_function(:errorPce, false)
replace_function(:getOsErrorPce, X.NAME_ioError)
define_function(:pceMTLock, () -> nothing)
define_function(:pceMTUnlock, () -> nothing)

a_stream(rdfd, wrfd; class=Stream_, T=X.Stream) =
    bare(T, class; rdfd=rdfd, wrfd=wrfd, ws_ref=nothing, rdstream=nothing)
function two(what)
    fds = zeros(Cint, 2)
    rc = if what == :pipe
        (@ccall pipe(fds::Ptr{Cint})::Cint)
    else
        @ccall socketpair(1::Cint, 1::Cint, 0::Cint, fds::Ptr{Cint})::Cint
    end
    rc == 0 || error("no $what")
    return Int.(fds)
end
is_open(fd) = (@ccall fcntl(fd::Cint, 1::Cint)::Cint) != -1                # F_GETFD
close_fd(fd) = @ccall close(fd::Cint)::Cint
bytes(s) = Vector{UInt8}(s)
event(code; type=X.MY_EVENT_FD_READY, data=X.watch_data(WATCH)) =
    X.event_of(X.SDL_UserEvent(type, 0, 0, 0, code, Ptr{Cvoid}(1), data))
called() = first.(calls())

@testset "reading and writing (sdlstream.c:237-327)" begin
    r, w = two(:pipe)
    s = a_stream(r, w)
    buf = zeros(UInt8, 8)
    @test !X.stream_readable(s)
    @test X.ws_read_stream_data(s, buf, 8, X.toNum(0.0)) == -2
    @test X.ws_write_stream_data(s, bytes("hello!"), 5)
    @test X.stream_readable(s)
    @test X.ws_read_stream_data(s, buf, 3, X.toNum(0.0)) == 3 && buf[1:3] == b"hel"
    @test X.ws_read_stream_data(s, buf, 8, X.DEFAULT) == 2 && buf[1:2] == b"lo"
    X.ws_close_output_stream(s)
    @test s.wrfd == -1 && !is_open(w)
    @test X.stream_readable(s)                         # the end of the file is something to read
    @test X.ws_read_stream_data(s, buf, 8, X.toNum(0.0)) == 0
    calls()
    @test !X.ws_write_stream_data(s, bytes("x"), 1)
    @test calls() == [(:errorPce, s, X.NAME_notOpen)]
    X.ws_close_input_stream(s)
    @test s.rdfd == -1 && !is_open(r)
    @test X.ws_read_stream_data(s, buf, 8, X.DEFAULT) == -1 && Libc.errno() == Libc.EINVAL
    @test !X.stream_readable(s)
    s.wrfd = w                                         # closed: the system refuses
    @test !X.ws_write_stream_data(s, bytes("x"), 1)
    @test calls() ==
        [(:getOsErrorPce, X.GD.PCE), (:errorPce, s, X.NAME_ioError, X.NAME_ioError)]
end

@testset "closing a socket (sdlstream.c:143-186)" begin
    a, b = two(:socketpair)
    s = a_stream(a, a; class=Socket_)
    X.ws_close_input_stream(s)
    @test s.rdfd == -1 && is_open(a)                   # shut down for reading only
    @test X.ws_write_stream_data(s, bytes("x"), 1)
    X.ws_close_output_stream(s)
    @test s.wrfd == -1 && !is_open(a)
    close_fd(b)
    a, b = two(:socketpair)                            # the output side first (xpce 1f13eef57)
    s = a_stream(a, a; class=Socket_)
    X.ws_close_output_stream(s)
    @test s.wrfd == -1 && is_open(a)                   # the last side closes it
    X.ws_close_input_stream(s)
    @test s.rdfd == -1 && !is_open(a)
    close_fd(b)
end

@testset "the watch of a stream (sdlstream.c:195-250, 340-347)" begin
    s = a_stream(7, -1)
    calls()
    X.ws_input_stream(s)
    @test calls() == [(:add_socket_to_watch, 7, X.FD_READY_STREAM_INPUT, s)] &&
        X.getStreamWatch(s) === WATCH
    X.ws_input_stream(s)                               # it is watched already (11.0.4: a193944c8)
    @test isempty(calls())
    X.ws_no_input_stream(s)
    @test calls() == [(:remove_fd_watch, WATCH)] && X.getStreamWatch(s) === nothing
    X.ws_no_input_stream(s)
    X.ws_input_stream(a_stream(-1, -1))
    @test isempty(calls())
    X.ws_listen_socket(s)
    @test calls() == [(:add_socket_to_watch, 7, X.FD_READY_STREAM_ACCEPT, s)] &&
        X.getStreamWatch(s) === WATCH
    X.ws_watch_child_processes(9)
    @test calls() == [(:add_fd_to_watch, 9, X.FD_READY_CHILD, nothing)]
end

@testset "events (sdlstream.c:81-138)" begin
    r, w = two(:pipe)
    s = a_stream(r, w)
    function found(o)                                  # the object of the watch, as a record at an address: a bare one has none
        old = X.instance(o)
        new = X.instance(old.flags, old.references, UInt(4096), length(old.slots))
        copyto!(new.slots, old.slots)
        new.class = old.class
        WATCH.userdata = new
        return FOUND[] = typeof(o)(new)
    end
    s = found(s)
    pending() = @atomic WATCH.state = X.WATCH_PENDING
    calls()
    @test !X.sdl_stream_event(event(X.FD_READY_STREAM_INPUT; type=X.MY_EVENT_TIMER)) &&
        isempty(calls())
    @atomic WATCH.state = X.WATCH_REMOVE
    @test X.sdl_stream_event(event(X.FD_READY_STREAM_INPUT)) && isempty(calls())   # the watch was removed
    pending()
    # the slot has another object now (xpce add7c4025): its event stays outstanding
    @test X.sdl_stream_event(event(X.FD_READY_STREAM_INPUT; data=Ptr{Cvoid}(64))) &&
        isempty(calls())
    @test (@atomic WATCH.state) == X.WATCH_PENDING
    @test X.sdl_stream_event(event(X.FD_READY_STREAM_INPUT)) &&
        called() == [:processed_fd_watch]   # read already
    @test (@atomic WATCH.state) == X.WATCH_PROCESSING
    X.ws_write_stream_data(s, bytes("x"), 1)
    pending()
    X.sdl_stream_event(event(X.FD_READY_STREAM_INPUT))
    @test called() == [:handleInputStream, :processed_fd_watch]
    HANDLED[] = false                                  # the end: no more input wanted
    X.setStreamWatch(s, WATCH)
    pending()
    X.sdl_stream_event(event(X.FD_READY_STREAM_INPUT))
    @test called() == [:handleInputStream, :remove_fd_watch, :processed_fd_watch]
    found(bare(X.Socket, Socket_))
    pending()
    X.sdl_stream_event(event(X.FD_READY_STREAM_ACCEPT))
    @test called() == [:acceptSocket, :processed_fd_watch]
    X.setFlag(FOUND[], X.F_FREED)
    pending()
    X.sdl_stream_event(event(X.FD_READY_STREAM_ACCEPT))
    @test called() == [:processed_fd_watch]
    pending()
    WATCH.userdata = nothing
    X.sdl_stream_event(event(X.FD_READY_CHILD))
    @test calls() == [(:reapChildProcesses, 3), (:processed_fd_watch, WATCH)]
    found(bare(X.Graphical, Terminal_))
    pending()
    X.sdl_stream_event(event(X.FD_READY_TERMINAL))
    @test called() == [:receiveTerminalImage, :processed_fd_watch]
    @test UPDATING == [CONSOLE_FRAME] && X.S_terminal.UpdatingFrame === nothing    # sdlstream.c:174-176 of 11.0.4
    WATCH.userdata = nothing
    close_fd(r)
    close_fd(w)
end

# ── a Prolog stream for SDL ───────────────────────────────────────────────────────────────────────────────────
"A stream of the kernel whose write function takes `limit` bytes, then none."
mutable struct Limited <: LK.AbstractSfilter
    bytes::Vector{UInt8}
    limit::Int
end
function LK.Sfilter_write(h::Limited, mem::Vector{UInt8}, from::Int, size::Int)::Int
    n = min(size, h.limit - length(h.bytes))
    n > 0 || return -1
    append!(h.bytes, mem[from:(from + n - 1)])
    return n
end
limited(n, flags) = LK.Snew(Limited(UInt8[], n), LK.SIO_OUTPUT | flags, LK.Sfilterfunctions)
const INTERFACE = Ref{Any}(nothing)
const OPENS = Ref(true)
define_function(
    :SDL_OpenIO,
    (iface, data) -> (INTERFACE[]=(iface[], data); Ptr{X.SDL_IOStream}(OPENS[] ? 1 : 0))
)

@testset "a Prolog stream as SDL_IOStream (sdlstream.c:354-431)" begin
    fd = memory("abcdef")
    fd.encoding = X.ENC_UTF8
    @test X.IOSTREAM_to_SDL_IOStream(fd) != C_NULL
    @test fd.encoding == X.ENC_OCTET
    face, data = INTERFACE[]
    @test face.version == sizeof(X.SDL_IOStreamInterface) == 56
    @test length(X.S_sdlstream.open) == 1
    status_ = Ref(Cint(0))
    buf = zeros(UInt8, 8)
    size_() = @ccall $(face.size)(data::Ptr{Cvoid})::Int64
    @test size_() == 0                                           # SIO_GETSIZE of a stream in memory is its place there (pl-stream.c:4251)
    seek_(pos, whence) =
        @ccall $(face.seek)(data::Ptr{Cvoid}, pos::Int64, whence::Cint)::Int64
    @test seek_(2, X.SDL_IO_SEEK_SET) == 2 && size_() == 2
    read_(n) = @ccall $(face.read)(
        data::Ptr{Cvoid}, buf::Ptr{UInt8}, n::Csize_t, status_::Ptr{Cint}
    )::Csize_t
    @test read_(3) == 3 && buf[1:3] == b"cde" && status_[] == 0
    @test size_() == 6                                           # all of it is in the buffer of the stream
    @test read_(3) == 1 && status_[] == X.SDL_IO_STATUS_EOF
    # a seek that fails leaves SIO_FERR, and such a stream reads nothing (pl-stream.c:1805, 656), which Sfeof() calls its end (1778)
    status_[] = 0
    @test seek_(2, X.SDL_IO_SEEK_SET) == 2 && seek_(-1, X.SDL_IO_SEEK_SET) == -1
    @test read_(3) == 0 && status_[] == X.SDL_IO_STATUS_EOF
    @test @ccall $(face.close)(data::Ptr{Cvoid})::Bool
    @test isempty(X.S_sdlstream.open) && !closed(fd)             # the caller's stream stays open

    write_(n) = @ccall $(face.write)(
        data::Ptr{Cvoid}, buf::Ptr{UInt8}, n::Csize_t, status_::Ptr{Cint}
    )::Csize_t
    flush_() = @ccall $(face.flush)(data::Ptr{Cvoid}, status_::Ptr{Cint})::Bool
    copyto!(buf, b"12345678")
    fd = limited(4, X.SIO_NBUF)                                  # each byte goes to the function
    @test X.IOSTREAM_to_SDL_IOStream(fd) != C_NULL
    face, data = INTERFACE[]
    status_[] = 0
    @test write_(3) == 3 && status_[] == 0
    @test write_(8) == 1 && status_[] == X.SDL_IO_STATUS_ERROR &&
        fd.filter[].bytes == b"1231"
    @ccall $(face.close)(data::Ptr{Cvoid})::Bool
    fd = limited(4, X.SIO_FBUF)                                  # what is in the buffer goes with the flush
    @test X.IOSTREAM_to_SDL_IOStream(fd) != C_NULL
    face, data = INTERFACE[]
    status_[] = 0
    @test write_(3) == 3 && isempty(fd.filter[].bytes) && flush_() &&
        fd.filter[].bytes == b"123" && status_[] == 0
    @test write_(3) == 3 && !flush_() && status_[] == X.SDL_IO_STATUS_ERROR
    @ccall $(face.close)(data::Ptr{Cvoid})::Bool
    @test isempty(X.S_sdlstream.open)
    OPENS[] = false
    @test X.IOSTREAM_to_SDL_IOStream(fd) == C_NULL && isempty(X.S_sdlstream.open)
end
