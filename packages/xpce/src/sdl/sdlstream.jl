# UPSTREAM: swipl-devel packages/xpce/src/sdl/sdlstream.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2025, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# Input and output of class stream: the ready file descriptors come from the watcher thread of sdlinput.jl as SDL events. The last part
# makes an SDL_IOStream of a Prolog stream.
#
# A block of bytes is a Vector{UInt8}. HAVE_POLL is what CMake finds on Linux and MacOS; for Windows we take the branches without it: that
# build was not checked. The sockets of Windows are those of Winsock (`@winsock` of unx/socket.jl).

"The structs SDL holds the address of, which keeps them; the lock is ours, as any thread may open a stream."
struct sdlstream_state
    lock::ReentrantLock
    open::IdDict{Ptr{Cvoid}, WsStruct}
end
const S_sdlstream = sdlstream_state(ReentrantLock(), IdDict{Ptr{Cvoid}, WsStruct}())

# PORT: sdlstream.c SHUT_RD
const SHUT_RD = 0
# PORT: sdlstream.c SHUT_WR
const SHUT_WR = 1

# PORT: sdlstream.c SOCK
SOCK(fd::Int)::socket_t = fd % socket_t
shutdown_sdlstream(fd::Int, how::Int)::Int =
    Int(@winsock shutdown(SOCK(fd)::socket_t, how::Cint)::Cint)
# PORT: sdlstream.c closesock
@static if Sys.iswindows()
    closesock(fd::Int)::Int = Int(@ccall "ws2_32".closesocket(SOCK(fd)::socket_t)::Cint)
else
    closesock(fd::Int)::Int = close_unx(fd)
end

@static if Sys.iswindows()
    const SOCKET_ERROR = -1
    # PORT: sdlstream.c socket_send
    "send() of `len` bytes from the `from`-th on (from 1)."
    socket_send(s::socket_t, buf::Vector{UInt8}, from::Int, len::Int)::Int =
        GC.@preserve buf Int(
            @ccall "ws2_32".send(
                s::socket_t, pointer(buf, from)::Ptr{UInt8}, len::Cint, 0::Cint
            )::Cint
        )
    "An `fd_set` with one socket: the count and 64 sockets."
    function fd_set_sdlstream(s::socket_t)::Vector{UInt}
        fds = zeros(UInt, 65)
        fds[1] = 1
        fds[2] = s
        return fds
    end
else
    "poll() of one descriptor for input: C's result and `revents`."
    function poll_sdlstream(fd::Int, timeout::Int)::Tuple{Int, Cshort}
        pfd = Ref(pollfd(fd, POLLIN, 0))
        rc = @ccall poll(pfd::Ptr{pollfd}, 1::Culong, timeout::Cint)::Cint

        return (Int(rc), pfd[].revents)
    end
end

# PORT: sdlstream.c is_socket
@pce function is_socket(s::Stream)::Bool
    return instanceOfObject(s, GD.ClassSocket)
end

@static if Sys.iswindows()
    # PORT: sdlstream.c is_process
    # SYNC 11.0.4: a193944c8
    """
    On Windows the fds of a process are Win32 handles: `rdfd` is the overlapped read end of a pipe, `wrfd` a normal pipe handle. See
    openProcess() in msw/msprocess.jl.
    """
    @pce function is_process(s::Stream)::Bool
        return instanceOfObject(s, GD.ClassProcess)
    end
end

# PORT: sdlstream.c getStreamWatch
@pce function getStreamWatch(s::Stream)::Union{Nothing, FDWatch}
    return s.ws_ref
end

# PORT: sdlstream.c setStreamWatch
@pce function setStreamWatch(s::Stream, watch::Union{Nothing, FDWatch})::Nothing
    s.ws_ref = watch
end

# PORT: sdlstream.c stream_readable
"""
The input that made the watcher post an event may have been read in the meantime by reapChildProcesses(). Then the read would block.
"""
@pce function stream_readable(s::Stream)::Bool
    @static if !Sys.iswindows()
        s.rdfd >= 0 || return false
        rc, revents = poll_sdlstream(s.rdfd, 0)

        return rc > 0 && (revents & (POLLIN | POLLHUP | POLLERR)) != 0
    else
        return true
    end
end

"The object of a watch as SDL_UserEvent.data2 (`object_pointer` without keeping it)."
watch_data(watch::FDWatch)::Ptr{Cvoid} =
    watch.userdata === nothing ? C_NULL : Ptr{Cvoid}(instance(watch.userdata).address)

# PORT: sdlstream.c sdl_stream_event
# SYNC: 11.1.0 xpce add7c4025
# SYNC 11.0.4: a193944c8 (the end of a process on Windows)
function sdl_stream_event(event::SDL_Event)::Bool
    if event_type(event) == MY_EVENT_FD_READY
        user = event_as(SDL_UserEvent, event)
        watch = watch_of(user.data1)

        # The slot may have been removed and reused while this event was queued.  Taking it over would steal the new owner's pending
        # state, so its own event is dropped and its input is never processed.  Only compare: the object of data2 may be freed.
        user.data2 != watch_data(watch) && return true
        cmp_and_set_watch(watch, WATCH_PENDING, WATCH_PROCESSING) || return true   # watch was removed

        if user.code != FD_READY_DISPATCH
            @DEBUG NAME_stream Cprintf(
                "Data on %d (code = %d)\n", Int(watch.fd), Int(user.code)
            )
        end

        if user.code == FD_READY_STREAM_INPUT
            s = object_of(user.data2)
            if s !== nothing && !onFlag(s, F_FREED | F_FREEING) && stream_readable(s)
                @pceassert instanceOfObject(s, GD.ClassStream)
                pceMTLock()
                @DEBUG NAME_stream Cprintf("handleInputStream(%s)\n", pp(s))
                rc = handleInputStream(s)
                pceMTUnlock()
                rc || ws_no_input_stream(s)
            end
            processed_fd_watch(watch)
        elseif user.code == FD_READY_STREAM_ACCEPT
            s = object_of(user.data2)
            if s !== nothing && !onFlag(s, F_FREED | F_FREEING)
                @pceassert instanceOfObject(s, GD.ClassSocket)
                pceMTLock()
                acceptSocket(s)
                pceMTUnlock()
            end
            processed_fd_watch(watch)
        elseif user.code == FD_READY_CHILD
            pceMTLock()
            @static if Sys.iswindows()
                process_terminated(object_of(user.data2), watch)
            else
                reapChildProcesses(Int(watch.fd))
            end
            pceMTUnlock()
            processed_fd_watch(watch)
        elseif user.code == FD_READY_TERMINAL
            ti = object_of(user.data2)
            if ti !== nothing && !onFlag(ti, F_FREED | F_FREEING)
                @pceassert instanceOfObject(ti, GD.ClassTerminalImage)
                ofr = setUpdatingFrame(getFrameGraphical(Graphical(ti))) # SYNC 11.0.4: d4049f59b
                receiveTerminalImage(ti)
                setUpdatingFrame(ofr)
            end
            processed_fd_watch(watch)
        end

        return true
    end

    return false
end

# PORT: sdlstream.c ws_close_input_stream
# SYNC: 11.1.0 xpce 1f13eef57
# SYNC 11.0.4: a193944c8
"Close the input side of the stream."
@pce function ws_close_input_stream(s::Stream)::Nothing
    @static if Sys.iswindows()
        # The watcher thread may have a ReadFile() pending on the pipe.  Let it close the pipe when it is done with it.
        if is_process(s)
            watch = getStreamWatch(s)
            if watch !== nothing
                setStreamWatch(s, nothing)
                remove_fd_watch_and_close(watch)
                s.rdfd = -1
            end
        end
    end
    ws_no_input_stream(s)

    f = s.rdstream
    if f !== nothing
        @ccall fclose(f.ptr::Ptr{Cvoid})::Cint
        s.rdstream = nothing
    end

    if s.rdfd >= 0
        @static if Sys.iswindows()
            if is_process(s)
                @ccall "kernel32".CloseHandle(Ptr{Cvoid}(s.rdfd)::Ptr{Cvoid})::Cint
                s.rdfd = -1
                return nothing
            end
        end
        if is_socket(s)                # A socket has one fd for both sides: the last side closes it
            if s.wrfd == s.rdfd
                shutdown_sdlstream(s.rdfd, SHUT_RD)
            else
                closesock(s.rdfd)
            end
        else
            close_unx(s.rdfd)
        end
        s.rdfd = -1
    end
end

# PORT: sdlstream.c ws_close_output_stream
# SYNC: 11.1.0 xpce 1f13eef57
# SYNC 11.0.4: a193944c8
"Close the output side of the stream."
@pce function ws_close_output_stream(s::Stream)::Nothing
    if s.wrfd >= 0
        @static if Sys.iswindows()
            if is_process(s)
                @ccall "kernel32".CloseHandle(Ptr{Cvoid}(s.wrfd)::Ptr{Cvoid})::Cint
                s.wrfd = -1
                return nothing
            end
        end
        if is_socket(s)
            if s.rdfd == s.wrfd        # see ws_close_input_stream()
                shutdown_sdlstream(s.wrfd, SHUT_WR)
            else
                closesock(s.wrfd)
            end
        else
            close_unx(s.wrfd)
        end
        s.wrfd = -1
    end
end

# PORT: sdlstream.c ws_close_stream
"Fully close the stream."
@pce function ws_close_stream(s::Stream)::Nothing
end

# PORT: sdlstream.c ws_input_stream
# SYNC 11.0.4: a193944c8 (a stream that is watched gets no second watch; the pipe of a process on Windows)
"Prepare the stream to handle new input through messages."
@pce function ws_input_stream(s::Stream)::Nothing
    if s.rdfd >= 0 && getStreamWatch(s) === nothing
        @static if Sys.iswindows()
            if is_process(s)
                watch = add_pipe_to_watch(Ptr{Cvoid}(s.rdfd), FD_READY_STREAM_INPUT, s)
            elseif is_socket(s)
                watch = add_socket_to_watch(SOCK(s.rdfd), FD_READY_STREAM_INPUT, s)
            else
                return nothing         # other handles are not waitable
            end
        else
            watch = add_socket_to_watch(SOCK(s.rdfd), FD_READY_STREAM_INPUT, s)
        end
        @DEBUG NAME_stream Cprintf("Registered %s for async input (fd=%d)\n", pp(s), s.rdfd)
        setStreamWatch(s, watch)
    end
end

# PORT: sdlstream.c ws_no_input_stream
"Unprepare the stream."
@pce function ws_no_input_stream(s::Stream)::Nothing
    watch = getStreamWatch(s)

    if watch !== nothing
        remove_fd_watch(watch)
        @DEBUG NAME_stream Cprintf("Un-registered %s for async input\n", pp(s))
        setStreamWatch(s, nothing)
    end
end

# PORT: sdlstream.c ws_listen_socket
"Begin listening on the socket for incoming connections or data."
@pce function ws_listen_socket(s::Socket)::Nothing
    watch = add_socket_to_watch(SOCK(s.rdfd), FD_READY_STREAM_ACCEPT, s)
    setStreamWatch(s, watch)
    @DEBUG NAME_stream Cprintf("Registered %s for async listen (fd=%d)\n", pp(s), s.rdfd)
end

# PORT: sdlstream.c ws_write_stream_data
# SYNC 11.0.4: a193944c8
"Write the first `len` bytes of `data` to the stream."
@pce function ws_write_stream_data(s::Stream, data::Vector{UInt8}, len::Int)::status
    p = 1

    s.wrfd < 0 && return errorPce(s, NAME_notOpen)

    while len > 0                      # write() may be partial, e.g., on a pipe
        @static if Sys.iswindows()     # SYNC: 11.1.0 xpce 1f13eef57
            if is_process(s)
                written = Ref(UInt32(0))

                ok = GC.@preserve data begin
                    @ccall "kernel32".WriteFile(
                        Ptr{Cvoid}(s.wrfd)::Ptr{Cvoid}, pointer(data, p)::Ptr{UInt8},
                        len::UInt32, written::Ptr{UInt32}, C_NULL::Ptr{Cvoid}
                    )::Cint
                end
                ok == 0 &&
                    return errorPce(s, NAME_ioError, WinStrError(Libc.GetLastError()))
                p += Int(written[])
                len -= Int(written[])
                continue
            end
            if is_socket(s)
                n = socket_send(SOCK(s.wrfd), data, p, len)

                if n == SOCKET_ERROR
                    if WSAGetLastError() == WSAEWOULDBLOCK
                        wfds = fd_set_sdlstream(SOCK(s.wrfd))                  # see add_socket_to_watch()

                        @ccall gc_safe = true "ws2_32".select(
                            0::Cint, C_NULL::Ptr{Cvoid}, wfds::Ptr{UInt},
                            C_NULL::Ptr{Cvoid}, C_NULL::Ptr{Cvoid}
                        )::Cint
                        continue
                    end
                    return errorPce(s, NAME_ioError, WinStrError(WSAGetLastError()))
                end
                p += n
                len -= n
                continue
            end
        end
        n = write_unx(s.wrfd, data, p, len)

        if n < 0
            Libc.errno() == Libc.EINTR && continue
            return errorPce(s, NAME_ioError, getOsErrorPce(GD.PCE))
        end
        p += n
        len -= n
    end

    return SUCCEED
end

# PORT: sdlstream.c ws_read_stream_data
# SYNC 11.0.4: a193944c8
"""
Read input from the stream into `data`, at most `len` bytes. If `timeout` is not DEFAULT, wait at most `timeout` seconds before doing the
system read. The answer is -2: timeout; -1: error; 0: end-of-file; >0: bytes read.
"""
@pce function ws_read_stream_data(
    s::Stream, data::Vector{UInt8}, len::Int, timeout::Num
)::Int
    if s.rdfd < 0
        Libc.errno(Libc.EINVAL)
        return -1
    end

    @static if Sys.iswindows()
        # The watcher thread did the read.  We get here only on its event, so there is no reason to wait.  `len` must be at least
        # PIPE_READ_CHUNK (see BLOCKSIZE in unx/stream.jl).
        if is_process(s)
            watch = getStreamWatch(s)

            if watch === nothing
                Libc.errno(Libc.EINVAL)
                return -1
            end
            return read_watch(watch, data, len)
        end
    end

    if notDefault(timeout)
        v = valNum(timeout)
        @static if !Sys.iswindows()
            to = unsafe_trunc(Int32, v * 1000.0)

            first(poll_sdlstream(s.rdfd, Int(to))) == 0 && return -2
        else
            readfds = fd_set_sdlstream(SOCK(s.rdfd))
            to = Clong[unsafe_trunc(Clong, v), unsafe_trunc(Clong, v * 1000000.0) % 1000000]

            rc = @ccall "ws2_32".select(
                ((s.rdfd + 1) % Cint)::Cint, readfds::Ptr{UInt}, C_NULL::Ptr{Cvoid},
                C_NULL::Ptr{Cvoid}, to::Ptr{Clong}
            )::Cint
            rc == 0 && return -2
        end
    end

    @static if Sys.iswindows()         # SYNC: 11.1.0 xpce 1f13eef57
        if is_socket(s)
            n = @ccall "ws2_32".recv(
                SOCK(s.rdfd)::socket_t, data::Ptr{UInt8}, len::Cint, 0::Cint
            )::Cint

            if n == SOCKET_ERROR       # see add_socket_to_watch()
                return WSAGetLastError() == WSAEWOULDBLOCK ? -2 : -1
            end
            return Int(n)
        end
    end

    return read_unx(s.rdfd, data, len)
end

# PORT: sdlstream.c ws_done_process
# SYNC 11.0.4: a193944c8
"Clean up after a completed process."
@pce function ws_done_process(p::Process)::Nothing
    @static if Sys.iswindows()
        watch = find_fd_watch(FD_READY_CHILD, p)

        watch !== nothing && remove_fd_watch_and_close(watch)      # closes the process handle
    end
end

# A process on Windows is watched through its handle, which becomes signalled when the process terminates.  The watch owns the handle and
# closes it when it is removed.  C compiles the five functions below on Windows only; here they are defined everywhere, so that what calls
# no function of Windows can be tested, and nothing calls them elsewhere.

# PORT: sdlstream.c ws_watch_process
# SYNC 11.0.4: a193944c8
@pce function ws_watch_process(p::Process, hProcess::Ptr{Cvoid})::Nothing
    if add_fd_to_watch(hProcess, FD_READY_CHILD, p) === nothing
        Cprintf("%s: cannot watch for termination\n", pp(p))
        @ccall "kernel32".CloseHandle(hProcess::Ptr{Cvoid})::Cint
    end
end

# consoleapi.h:108 (mingw-w64, as msw/headers.jl): here, for that file loads on Windows only and this one everywhere.
const CTRL_C_EVENT = 0

# PORT: sdlstream.c ws_kill_process
# SYNC 11.0.4: a193944c8
@pce function ws_kill_process(p::Process, sig::Int)::Nothing
    watch = find_fd_watch(FD_READY_CHILD, p)

    watch === nothing && return nothing                # already terminated

    if sig == 1 || sig == 9 || sig == 15
        @ccall "kernel32".TerminateProcess(watch.fd::Ptr{Cvoid}, sig::Cuint)::Cint
    elseif sig == 3
        @ccall "kernel32".GenerateConsoleCtrlEvent(
            CTRL_C_EVENT::UInt32, (valInt(p.pid)::Int)::UInt32
        )::Cint
    else
        Cprintf("%s: process->kill only supports INT, KILL\n", pp(p))
    end
    return nothing
end

# PORT: sdlstream.c report_process_outcome
# SYNC 11.0.4: a193944c8
"""
Report the termination of `p`. <-code holds the outcome: the name of the signal if we killed it (see killProcess()) or the exit status.
"""
@pce function report_process_outcome(p::Process)::Nothing
    code = p.code

    if isName(code)
        sendPCE(p, NAME_killed, code)
    else
        sendPCE(p, NAME_exited, isInteger(code) ? code : ZERO)
    end
    return nothing
end

# PORT: sdlstream.c process_terminated
# SYNC 11.0.4: a193944c8
"""
`p` terminated. If its output is still open, there may be output we did not yet handle, which the terminate message may rely on. Then
ws_end_of_output_process() reports the termination.
"""
@pce function process_terminated(p::Process, watch::FDWatch)::Nothing
    if !isName(p.code)                 # not killed by us
        rc = Ref(UInt32(0))

        if (@ccall "kernel32".GetExitCodeProcess(
            watch.fd::Ptr{Cvoid}, rc::Ptr{UInt32}
        )::Cint) == 0
            rc[] = 1
        end
        @assign p code toInt(Int(rc[]))
    end
    remove_fd_watch_and_close(watch)

    @DEBUG NAME_process Cprintf("%s: terminated (%s)\n", pp(p), pp(p.code))
    p.rdfd < 0 && report_process_outcome(p)
    return nothing
end

# PORT: sdlstream.c ws_end_of_output_process
# SYNC 11.0.4: a193944c8
"Called at the end of the output of `p`. If `p` already terminated, process_terminated() left the reporting to us."
@pce function ws_end_of_output_process(p::Process)::Nothing
    if p.status == NAME_running && find_fd_watch(FD_READY_CHILD, p) === nothing
        report_process_outcome(p)
    end
    return nothing
end

# PORT: sdlstream.c ws_watch_child_processes
"""
Watch `fd`, the read end of the pipe the SIGCHLD handler writes to, and call reapChildProcesses() from the main thread if it is readable.
"""
@pce function ws_watch_child_processes(fd::Int)::Nothing
    @static if !Sys.iswindows()
        if add_fd_to_watch(fd, FD_READY_CHILD, nothing) === nothing
            Cprintf("Cannot watch for terminated processes\n")
        end
    end
end

# ── SDL_IOStream wrapper ────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlstream.c SDLIOStreamData
mutable struct SDLIOStreamData <: WsStruct
    fd::IOSTREAM
end
"C's cast of `userdata`."
iostream_data(p::Ptr{Cvoid})::SDLIOStreamData = unsafe_pointer_to_objref(p)::SDLIOStreamData

# PORT: sdlstream.c iostream_size
function iostream_size(userdata::Ptr{Cvoid})::Int64
    return Ssize(iostream_data(userdata).fd)
end

# PORT: sdlstream.c iostream_seek
function iostream_seek(userdata::Ptr{Cvoid}, offset::Int64, whence::SDL_IOWhence)::Int64
    d = iostream_data(userdata)

    Sseek64(d.fd, offset, Int(whence)) == 0 && return Stell64(d.fd)
    return -1
end

# PORT: sdlstream.c iostream_read
function iostream_read(
    userdata::Ptr{Cvoid}, ptr::Ptr{Cvoid}, size::Csize_t, status_::Ptr{SDL_IOStatus}
)::Csize_t
    d = iostream_data(userdata)
    n = Sfread(unsafe_wrap(Array, Ptr{UInt8}(ptr), Int(size)), 1, Int(size), d.fd)

    if n < size
        unsafe_store!(status_, Sfeof(d.fd) != 0 ? SDL_IO_STATUS_EOF : SDL_IO_STATUS_ERROR)
    end
    return n
end

# PORT: sdlstream.c iostream_write
function iostream_write(
    userdata::Ptr{Cvoid}, ptr::Ptr{Cvoid}, size::Csize_t, status_::Ptr{SDL_IOStatus}
)::Csize_t
    d = iostream_data(userdata)
    n = Sfwrite(unsafe_wrap(Array, Ptr{UInt8}(ptr), Int(size)), 1, 1, Int(size), d.fd)

    n < size && unsafe_store!(status_, SDL_IO_STATUS_ERROR)
    return n
end

# PORT: sdlstream.c iostream_flush
function iostream_flush(userdata::Ptr{Cvoid}, status_::Ptr{SDL_IOStatus})::Bool
    Sflush(iostream_data(userdata).fd) == 0 && return true
    unsafe_store!(status_, SDL_IO_STATUS_ERROR)
    return false
end

# PORT: sdlstream.c iostream_close
function iostream_close(userdata::Ptr{Cvoid})::Bool
    @lock S_sdlstream.lock delete!(S_sdlstream.open, userdata)
    return true
end

# PORT: sdlstream.c IOSTREAM_to_SDL_IOStream
"""
Wrap a Prolog stream as an SDL_IOStream, which delegates all I/O to `fd`. The caller keeps `fd`: it is NOT closed when SDL_CloseIO() is
called on the result. The stream is put into binary (ENC_OCTET) mode before wrapping. NULL if SDL cannot make the stream.
"""
@pce function IOSTREAM_to_SDL_IOStream(fd::IOSTREAM)::Ptr{SDL_IOStream}
    d = SDLIOStreamData(fd)
    p = pointer_from_objref(d)
    fd.encoding = ENC_OCTET

    iface = Ref(
        SDL_IOStreamInterface(             # SDL_INIT_INTERFACE: the size as version
            sizeof(SDL_IOStreamInterface),
            @cfunction(iostream_size, Int64, (Ptr{Cvoid},)),
            @cfunction(iostream_seek, Int64, (Ptr{Cvoid}, Int64, SDL_IOWhence)),
            @cfunction(
                iostream_read, Csize_t, (Ptr{Cvoid}, Ptr{Cvoid}, Csize_t, Ptr{SDL_IOStatus})
            ),
            @cfunction(
                iostream_write,
                Csize_t,
                (Ptr{Cvoid}, Ptr{Cvoid}, Csize_t, Ptr{SDL_IOStatus})
            ),
            @cfunction(iostream_flush, Bool, (Ptr{Cvoid}, Ptr{SDL_IOStatus})),
            @cfunction(iostream_close, Bool, (Ptr{Cvoid},))
        )
    )

    @lock S_sdlstream.lock S_sdlstream.open[p] = d
    io = SDL_OpenIO(iface, p)
    if io == C_NULL
        @lock S_sdlstream.lock delete!(S_sdlstream.open, p)
    end
    return io
end
