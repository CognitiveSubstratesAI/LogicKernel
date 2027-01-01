# UPSTREAM: swipl-devel packages/xpce/src/sdl/sdlinput.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2025, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# Async FD Watcher Thread for SDL3
# - Listens on file descriptors using poll()
# - Injects SDL_EVENT_USER events into the SDL event loop when FDs are ready
# - Accepts dynamic add/remove via a control pipe

# PORT: sdlinput.c MAX_FDS
const MAX_FDS = 64

# A watch that is free: C's array of them starts as zeros.
@static if Sys.iswindows()
    FDWatch() = FDWatch(
        WATCH_FREE, C_NULL, false, C_NULL, zeros(UInt8, 32), 0, UInt8[], 0, UInt8[],
        false, ReentrantLock(), 0, 0, nothing, false
    )
else
    FDWatch() = FDWatch(WATCH_FREE, 0, UInt8[], 0, 0, 0, false, C_NULL, 0, nothing, false)
end

@static if Sys.iswindows()
    # the statics of sdlinput.c
    mutable struct sdlinput_state
        const handles::Vector{Ptr{Cvoid}}
        control_event::Ptr{Cvoid}
        const meta_id::Vector{Int}
        const fd_meta::Vector{FDWatch}
        @atomic watch_max::Int
        watcher_thread::Ptr{SDL_Thread}
        @atomic watcher_stop::Int      # see stop_fd_watcher_thread()
        reported::Bool                 # poll_thread_fn()
    end
    const S_sdlinput = sdlinput_state(
        fill(C_NULL, MAX_FDS), C_NULL, zeros(Int, MAX_FDS), [FDWatch() for _ in 1:MAX_FDS],
        0, C_NULL, 0,
        false
    )
else
    # the statics of sdlinput.c
    mutable struct sdlinput_state
        const poll_fds::Vector{pollfd}
        const control_pipe::Vector{waitable_t}
        const meta_id::Vector{Int}
        const fd_meta::Vector{FDWatch}
        @atomic watch_max::Int
        watcher_thread::Ptr{SDL_Thread}
        @atomic watcher_stop::Int      # see stop_fd_watcher_thread()
    end
    const S_sdlinput = sdlinput_state(
        fill(pollfd(0, 0, 0), MAX_FDS), waitable_t[0, 0], zeros(Int, MAX_FDS),
        [FDWatch() for _ in 1:MAX_FDS],
        0, C_NULL, 0
    )
end

"C's `watch - fd_meta`."
watch_index(watch::FDWatch)::Int = findfirst(w -> w === watch, S_sdlinput.fd_meta) - 1
"The address of a watch, as SDL_UserEvent.data1; the 64 watches live as long as the program. `watch_of` is C's cast."
watch_pointer(watch::FDWatch)::Ptr{Cvoid} = pointer_from_objref(watch)
watch_of(p::Ptr{Cvoid})::FDWatch = unsafe_pointer_to_objref(p)::FDWatch

# PORT: sdlinput.c cmp_and_set_watch
function cmp_and_set_watch(watch::FDWatch, old::watch_state, new::watch_state)::Bool
    return (@atomicreplace watch.state old => new).success
end

# PORT: sdlinput.c sdl_signal_watch
function sdl_signal_watch(watch::FDWatch)::Nothing
    @static if Sys.iswindows()
        if watch.code == FD_ASYNC_WRITE
            if GetOverlappedResult(watch, Ref(UInt32(0)))
                lock(watch.lock)
                watch.buffer = watch.queue
                watch.buffer_size = watch.queue_size
                watch.queue = UInt8[]
                watch.queue_size = 0
                if !isempty(watch.buffer)
                    start_async_write(watch, false)
                else
                    watch.pending = false
                end
                unlock(watch.lock)
            else
                error = Libc.GetLastError()
                if error != ERROR_IO_PENDING
                    lock(watch.lock)
                    watch.pending = false
                    watch.last_error = error
                    unlock(watch.lock)
                end
            end
            return nothing
        end
    end

    @DEBUG NAME_stream Cprintf("Input on %d\n", Int(watch.fd))
    if cmp_and_set_watch(watch, WATCH_ACTIVE, WATCH_PENDING)
        @DEBUG NAME_stream Cprintf("Posting %d\n", Int(watch.fd))
        data = watch.userdata
        ev = Ref(
            event_of(
                SDL_UserEvent(
                    MY_EVENT_FD_READY, 0, 0, 0, watch.code, watch_pointer(watch),
                    data === nothing ? C_NULL : object_pointer(data)
                )
            )
        )
        lock_watch_userdata(watch)
        SDL_PushEvent(ev)
        @static if Sys.iswindows()
            watch.pending = false
        end
    end
    return nothing
end

# PORT: sdlinput.c releaseWatch
# SYNC: 11.1.0 xpce 1f13eef57 5a054d7be
# SYNC 11.0.4: a193944c8 (the pending read is cancelled; a handle is closed with its watch)
function releaseWatch(watch::FDWatch)::Nothing
    @static if Sys.iswindows()
        if watch.is_socket
            if watch.fd != C_NULL      # closesocket() drops the association
                @ccall "ws2_32".WSACloseEvent(watch.fd::Ptr{Cvoid})::Cint
            end
            watch.fd = C_NULL
            watch.is_socket = false
        elseif watch.hPipe != C_NULL
            # A ReadFile() may still be pending.  The system writes into our buffer until it is done, so cancel it and wait before we free
            # the buffer.
            if watch.pending && watch.code != FD_ASYNC_WRITE
                @ccall "kernel32".CancelIoEx(
                    watch.hPipe::Ptr{Cvoid}, watch.overlapped::Ptr{UInt8}
                )::Cint
                GetOverlappedResult(watch, Ref(UInt32(0)), true)
                watch.pending = false
            end
            # see remove_fd_watch_and_close()
            watch.close_fd &&
                @ccall "kernel32".CloseHandle(watch.hPipe::Ptr{Cvoid})::Cint
            watch.hPipe = C_NULL
            h = watch.fd
            if h != C_NULL
                watch.fd = C_NULL
                @ccall "kernel32".CloseHandle(h::Ptr{Cvoid})::Cint
            end
            watch.buffer = UInt8[]
            watch.queue = UInt8[]      # the lock is Julia's: nothing to delete
        elseif watch.close_fd && watch.fd != C_NULL
            @ccall "kernel32".CloseHandle(watch.fd::Ptr{Cvoid})::Cint  # e.g., a process handle
            watch.fd = C_NULL
        end
    else
        if watch.inbuf_lock != C_NULL
            SDL_DestroyMutex(watch.inbuf_lock)
            watch.inbuf_lock = C_NULL
        end
        watch.inbuf = UInt8[]
        watch.inbuf_size = watch.inbuf_start = watch.inbuf_len = 0
        watch.inbuf_eof = false
        if watch.close_fd && watch.fd >= 0
            @ccall close(watch.fd::Cint)::Cint # see remove_fd_watch_and_close()
            watch.fd = -1
        end
    end
    watch.close_fd = false
    @atomic watch.state = WATCH_FREE
    return nothing
end

@static if !Sys.iswindows()

    # ── watcher-side buffering ──────────────────────────────────────────────────────────────────────────

    # Only the terminal is drained by the watcher thread. Other watches (sockets, process streams) are read by whoever
    # handles the event and do not have the writer-is-also-the-reader problem the console has.

    # PORT: sdlinput.c WATCH_INBUF_CHUNK
    const WATCH_INBUF_CHUNK = 4096
    # PORT: sdlinput.c WATCH_INBUF_MAX
    const WATCH_INBUF_MAX = 4 * 1024 * 1024

    # PORT: sdlinput.c watch_buffers
    watch_buffers(watch::FDWatch)::Bool = watch.code == FD_READY_TERMINAL

    # PORT: sdlinput.c watch_has_room
    function watch_has_room(watch::FDWatch)::Bool
        watch.inbuf_lock == C_NULL && return true

        SDL_LockMutex(watch.inbuf_lock)
        room = watch.inbuf_len < WATCH_INBUF_MAX && !watch.inbuf_eof
        SDL_UnlockMutex(watch.inbuf_lock)

        return room
    end

    # PORT: sdlinput.c watch_fill
    """
    Read what is available into the watch.  Runs on the watcher thread.

    read_watch() takes from the front of the buffer by moving `inbuf_start`.  The data still held is moved back to the
    front only when at least as much as that has been collected since, so each byte is moved at most once on average.
    Moving it on every read_watch() made draining a full buffer quadratic.
    """
    function watch_fill(watch::FDWatch)::Nothing
        buf = Vector{UInt8}(undef, WATCH_INBUF_CHUNK)

        if watch.inbuf_lock == C_NULL
            watch.inbuf_lock = SDL_CreateMutex()
            watch.inbuf_lock == C_NULL && return nothing
        end

        count = Int(
            @ccall read(watch.fd::Cint, buf::Ptr{UInt8}, length(buf)::Csize_t)::Cssize_t
        )
        count < 0 && Libc.errno() in (Libc.EAGAIN, Libc.EINTR) && return nothing

        SDL_LockMutex(watch.inbuf_lock)
        if count > 0 &&
            watch.inbuf_start + watch.inbuf_len + count > watch.inbuf_size &&
            watch.inbuf_start > 0 && watch.inbuf_start >= watch.inbuf_len
            copyto!(watch.inbuf, 1, watch.inbuf, watch.inbuf_start + 1, watch.inbuf_len)
            watch.inbuf_start = 0
        end
        if count <= 0
            watch.inbuf_eof = true     # 0: closed, <0: error
        elseif watch.inbuf_start + watch.inbuf_len + count > watch.inbuf_size
            need = watch.inbuf_start + watch.inbuf_len + count
            size = watch.inbuf_size != 0 ? watch.inbuf_size : WATCH_INBUF_CHUNK

            while size < need
                size *= 2
            end
            resize!(watch.inbuf, size)
            watch.inbuf_size = size
        end
        if count > 0 && watch.inbuf_start + watch.inbuf_len + count <= watch.inbuf_size
            copyto!(watch.inbuf, watch.inbuf_start + watch.inbuf_len + 1, buf, 1, count)
            watch.inbuf_len += count
        end
        SDL_UnlockMutex(watch.inbuf_lock)
        return nothing
    end

    # PORT: sdlinput.c read_watch
    "Collect data the watcher thread already read. Answers 0 at end of file and -1 on error, as read(2) does."
    function read_watch(watch::FDWatch, buffer::Vector{UInt8}, size::Int)::Int
        if watch.inbuf_lock == C_NULL  # not buffered after all
            return Int(
                @ccall read(watch.fd::Cint, buffer::Ptr{UInt8}, size::Csize_t)::Cssize_t
            )
        end

        SDL_LockMutex(watch.inbuf_lock)
        if watch.inbuf_len > 0
            rc = watch.inbuf_len < size ? watch.inbuf_len : size
            copyto!(buffer, 1, watch.inbuf, watch.inbuf_start + 1, rc)
            watch.inbuf_len -= rc
            watch.inbuf_start = watch.inbuf_len != 0 ? watch.inbuf_start + rc : 0
        else
            rc = watch.inbuf_eof ? 0 : -1
        end
        SDL_UnlockMutex(watch.inbuf_lock)
        rc == -1 && Libc.errno(Libc.EAGAIN)

        return rc
    end

    # SYNC: 11.1.0 xpce 8da83961f
    # PORT: sdlinput.c watch_clear_eof
    """
    The end of file the watcher saw was not final: the owner of the watch repaired the fd (see rlc_reclaim_pty()). Without this
    read_watch() keeps answering 0 and the watcher no longer polls the fd. The watcher picks the fd up again with the next
    processed_fd_watch().
    """
    function watch_clear_eof(watch::FDWatch)::Nothing
        watch.inbuf_lock == C_NULL && return nothing

        SDL_LockMutex(watch.inbuf_lock)
        watch.inbuf_eof = false
        SDL_UnlockMutex(watch.inbuf_lock)
        return nothing
    end

    # PORT: sdlinput.c watch_has_data
    "Is there still buffered data the main thread has not collected?"
    function watch_has_data(watch::FDWatch)::Bool
        watch.inbuf_lock == C_NULL && return false

        SDL_LockMutex(watch.inbuf_lock)
        has = watch.inbuf_len > 0
        SDL_UnlockMutex(watch.inbuf_lock)

        return has
    end
end

# PORT: sdlinput.c poll_thread_fn
# SYNC: 11.1.0 xpce 998a3ccd0 1f13eef57
"The watcher thread. Its waiting calls are `gc_safe`, see the block S13X30 of headers.jl."
function poll_thread_fn(unused::Ptr{Cvoid})::Cint
    S = S_sdlinput
    while (@atomic S.watcher_stop) == 0            # SYNC: 11.1.0 xpce 14f6df2df
        nfds = 1                       # 0 is for our control pipe

        i = -1
        while i < @atomic S.watch_max
            i += 1
            watch = S.fd_meta[i + 1]
            state = @atomic watch.state
            poll_it = state == WATCH_ACTIVE

            @static if !Sys.iswindows()
                # A buffered watch stays pollable while its event is outstanding, so the watcher keeps draining even
                # when the main thread is busy.  It stops only when the buffer is full or at EOF.
                if !poll_it && watch_buffers(watch) &&
                    (
                        (@atomic watch.state) == WATCH_PENDING ||
                        (@atomic watch.state) == WATCH_PROCESSING
                    ) &&
                    watch_has_room(watch)
                    poll_it = true
                end
            end

            if poll_it
                @static if Sys.iswindows()
                    if watch.hPipe != C_NULL       # A pipe/...: use overlapped I/O
                        if watch.code == FD_ASYNC_WRITE
                            if watch.pending
                                @DEBUG NAME_stream Cprintf("Wait for output pipe %d\n", i)
                            end
                        else                       # Input pipe
                            if !watch.pending
                                overlapped_event(watch)
                                if @ccall "kernel32".ReadFile(
                                    watch.hPipe::Ptr{Cvoid}, watch.buffer::Ptr{UInt8},
                                    PIPE_READ_CHUNK::UInt32,
                                    C_NULL::Ptr{UInt32}, watch.overlapped::Ptr{UInt8}
                                )::Bool
                                    @DEBUG NAME_stream Cprintf(
                                        "Pipe %d immediately ready\n", i
                                    )
                                    sdl_signal_watch(watch)
                                    continue
                                elseif Libc.GetLastError() == ERROR_IO_PENDING
                                    watch.pending = true
                                    @DEBUG NAME_stream Cprintf("Pipe %d pending\n", i)
                                else
                                    watch.last_error = Libc.GetLastError()
                                    if watch.last_error != ERROR_BROKEN_PIPE
                                        Cprintf(
                                            "Pipe %d: error: %s\n",
                                            i,
                                            pp(WinStrError(watch.last_error))
                                        )
                                    end
                                    sdl_signal_watch(watch)
                                end
                            end
                        end
                        if watch.pending
                            S.handles[nfds + 1] = watch.fd
                        else
                            continue
                        end
                    else
                        S.handles[nfds + 1] = watch.fd     # A normal waitable handle
                    end
                else
                    S.poll_fds[nfds + 1] = pollfd(watch.fd, POLLIN, 0)
                end
                S.meta_id[nfds + 1] = i
                nfds += 1
            elseif (@atomic watch.state) == WATCH_REMOVE
                releaseWatch(watch)
            end
        end
        # watch_max is never lowered: another thread may be reusing a slot, which would then never be polled.  There are only MAX_FDS slots.

        @static if Sys.iswindows()
            rc = @ccall gc_safe = true "kernel32".WaitForMultipleObjects(
                nfds::UInt32, S.handles::Ptr{Ptr{Cvoid}}, false::Cint, 0xffffffff::UInt32
            )::UInt32
            if rc >= WAIT_OBJECT_0 && rc < WAIT_OBJECT_0 + nfds
                i = Int(rc - WAIT_OBJECT_0)
                if i == 0
                    @ccall "kernel32".ResetEvent(S.control_event::Ptr{Cvoid})::Cint
                else
                    watch = S.fd_meta[S.meta_id[i + 1] + 1]
                    # Reset before posting: the handler's recv() or accept() signals again if more is waiting, which we must not lose.
                    watch.is_socket &&
                        @ccall "ws2_32".WSAResetEvent(watch.fd::Ptr{Cvoid})::Cint
                    sdl_signal_watch(watch)
                end
            else
                if !S.reported         # do not flood when spinning
                    S.reported = true
                    Cprintf(
                        "WaitForMultipleObjects(): %s\n",
                        pp(WinStrError(Libc.GetLastError()))
                    )
                end
                @ccall gc_safe = true "kernel32".Sleep(10::UInt32)::Cvoid
            end
        else
            rc = @ccall gc_safe = true poll(
                S.poll_fds::Ptr{pollfd}, nfds::Culong, (-1)::Cint
            )::Cint
            if rc < 0
                Libc.errno() == Libc.EINTR && continue     # e.g., SIGCHLD; see unx/process.c
                @ccall perror("poll"::Cstring)::Cvoid
                break
            end

            if S.poll_fds[1].revents & POLLIN != 0
                buffer = Vector{UInt8}(undef, 128)
                if (@ccall read(
                    S.control_pipe[1]::Cint, buffer::Ptr{UInt8}, length(buffer)::Csize_t
                )::Cssize_t) < 0
                    Cprintf("Read control message failed: %s\n", Libc.strerror())
                end
            end

            for i in 1:(nfds - 1)
                # EOF on a pipe is reported as POLLHUP without POLLIN
                if S.poll_fds[i + 1].revents & (POLLIN | POLLHUP | POLLERR) != 0
                    watch = S.fd_meta[S.meta_id[i + 1] + 1]
                    st = @atomic watch.state

                    # Removed while we were polling: its owner may have closed the fd, and the number may already belong to another
                    # stream, whose data we would read and then drop with this watch. (SYNC: 11.1.0 xpce 5a054d7be)
                    (st == WATCH_ACTIVE || st == WATCH_PENDING || st == WATCH_PROCESSING) ||
                        continue
                    watch_buffers(watch) && watch_fill(watch)      # drain now, not on the main thread
                    sdl_signal_watch(watch)                        # no-op if an event is outstanding
                end
            end
        end
    end

    return 0
end

# PORT: sdlinput.c start_fd_watcher_thread
function start_fd_watcher_thread()::Bool
    S = S_sdlinput
    @static if Sys.iswindows()
        S.control_event = CreateEvent()
        S.control_event == C_NULL && return false
        S.handles[1] = S.control_event
    else
        (@ccall pipe(S.control_pipe::Ptr{Cint})::Cint) < 0 && return false

        @ccall fcntl(
            S.control_pipe[1]::Cint,
            F_SETFL_sdlinput::Cint;
            Base.Filesystem.JL_O_NONBLOCK::Cint
        )::Cint
        S.poll_fds[1] = pollfd(S.control_pipe[1], POLLIN, 0)
    end

    fn = @cfunction(poll_thread_fn, Cint, (Ptr{Cvoid},))
    S.watcher_thread = SDL_CreateThread(fn, "fd-watcher", C_NULL)
    return S.watcher_thread != C_NULL
end
"<fcntl.h>: the same number on Linux and MacOS."
const F_SETFL_sdlinput = 4

# PORT: sdlinput.c stop_fd_watcher_thread
# SYNC: 11.1.0 xpce 14f6df2df
"Stop the watcher thread and wait for it. Called when xpce exits: the code of the thread must not go while it runs."
function stop_fd_watcher_thread()::Nothing
    S = S_sdlinput
    if S.watcher_thread != C_NULL
        @atomic S.watcher_stop = 1
        signal_watcher('q')
        SDL_WaitThread(S.watcher_thread, C_NULL)
        S.watcher_thread = C_NULL
    end
    return nothing
end

# PORT: sdlinput.c signal_watcher
function signal_watcher(c::Char)::Nothing
    @static if Sys.iswindows()
        @ccall "kernel32".SetEvent(S_sdlinput.control_event::Ptr{Cvoid})::Cint
    else
        if (@ccall write(
            S_sdlinput.control_pipe[2]::Cint, Ref(UInt8(c))::Ptr{UInt8}, 1::Csize_t
        )::Cssize_t) < 0
            Cprintf("Write control message failed: %s\n", Libc.strerror())
        end
    end
    return nothing
end

# PORT: sdlinput.c claim_watch
function claim_watch(watch::FDWatch)::Bool
    if cmp_and_set_watch(watch, WATCH_FREE, WATCH_RESERVED)
        empty = FDWatch()              # C clears all but the state
        for name in fieldnames(FDWatch)
            name === :state || setfield!(watch, name, getfield(empty, name))
        end
        @DEBUG NAME_stream Cprintf("Claimed %d\n", watch_index(watch))
        return true
    end

    return false
end

# PORT: sdlinput.c start_watch
# SYNC: 11.1.0 xpce 998a3ccd0
function start_watch(watch::FDWatch, code::Integer, userdata)::FDWatch
    i = watch_index(watch)

    watch.code = code
    watch.userdata = userdata
    @atomic watch.state = WATCH_ACTIVE
    max = @atomic S_sdlinput.watch_max
    while i > max
        (@atomicreplace S_sdlinput.watch_max max => i).success && break
        max = @atomic S_sdlinput.watch_max
    end
    signal_watcher('+')
    return watch
end

# PORT: sdlinput.c add_fd_to_watch
function add_fd_to_watch(
    fd::Union{Integer, Ptr{Cvoid}}, code::Integer, userdata
)::Union{Nothing, FDWatch}
    for watch in S_sdlinput.fd_meta
        if claim_watch(watch)
            watch.fd = fd
            return start_watch(watch, code, userdata)
        end
    end

    return nothing
end

@static if Sys.iswindows()
    const ERROR_SUCCESS = UInt32(0)
    const ERROR_BROKEN_PIPE = UInt32(109)
    const ERROR_IO_PENDING = UInt32(997)
    const WAIT_OBJECT_0 = UInt32(0)

    "CreateEvent(NULL, true, false, NULL)"
    CreateEvent()::Ptr{Cvoid} = @ccall "kernel32".CreateEventW(
        C_NULL::Ptr{Cvoid}, true::Cint, false::Cint, C_NULL::Ptr{Cvoid}
    )::Ptr{Cvoid}
    "GetOverlappedResult() of the pipe of `watch`, without waiting unless `wait`."
    GetOverlappedResult(watch::FDWatch, bytes::Ref{UInt32}, wait::Bool=false)::Bool =
        @ccall gc_safe = true "kernel32".GetOverlappedResult(
            watch.hPipe::Ptr{Cvoid}, watch.overlapped::Ptr{UInt8}, bytes::Ptr{UInt32},
            wait::Cint
        )::Cint
    "Clears the OVERLAPPED of `watch` and stores its hEvent, the last of its 32 bytes."
    function overlapped_event(watch::FDWatch)::Nothing
        fill!(watch.overlapped, 0x00)
        GC.@preserve watch unsafe_store!(
            Ptr{Ptr{Cvoid}}(pointer(watch.overlapped, 25)), watch.fd
        )
        return nothing
    end

    # PORT: sdlinput.c add_pipe_to_watch
    function add_pipe_to_watch(
        hPipe::Ptr{Cvoid}, code::Integer, userdata
    )::Union{Nothing, FDWatch}
        for watch in S_sdlinput.fd_meta
            if claim_watch(watch)
                watch.hPipe = hPipe
                watch.fd = CreateEvent()
                watch.buffer = Vector{UInt8}(undef, PIPE_READ_CHUNK)
                watch.buffer_size = PIPE_READ_CHUNK
                watch.last_error = ERROR_SUCCESS
                return start_watch(watch, code, userdata)
            end
        end

        return nothing
    end

    # PORT: sdlinput.c read_watch
    # SYNC 11.0.4: a193944c8
    """
    Collect the data of the ReadFile() that made the watch signal. A read of zero bytes (the writer wrote zero bytes) answers -2: there is
    nothing, but this is not the end of the data.
    """
    function read_watch(watch::FDWatch, buffer::Vector{UInt8}, size::Int)::Int
        bytes = Ref(UInt32(0))
        if watch.last_error != ERROR_SUCCESS
            return watch.last_error == ERROR_BROKEN_PIPE ? 0 : -1
        elseif GetOverlappedResult(watch, bytes)
            @pceassert bytes[] <= size
            copyto!(buffer, 1, watch.buffer, 1, Int(bytes[]))
            return bytes[] == 0 ? -2 : Int(bytes[])
        else
            error = Libc.GetLastError()

            watch.last_error = error
            error == ERROR_BROKEN_PIPE && return 0         # the writer closed the pipe
            Cprintf("No overlapped result: %s\n", pp(WinStrError(error)))
            return -1
        end
    end

    # PORT: sdlinput.c add_out_pipe_to_watch
    function add_out_pipe_to_watch(hPipe::Ptr{Cvoid})::Union{Nothing, FDWatch}
        for watch in S_sdlinput.fd_meta
            if claim_watch(watch)
                watch.hPipe = hPipe
                watch.fd = CreateEvent()
                watch.last_error = ERROR_SUCCESS
                @DEBUG NAME_stream Cprintf(
                    "Async write watch on %d; event = %d\n", watch_index(watch),
                    Int(watch.fd)
                )
                return start_watch(watch, FD_ASYNC_WRITE, nothing)
            end
        end

        return nothing
    end

    # PORT: sdlinput.c start_async_write
    function start_async_write(watch::FDWatch, signal::Bool)::Int
        written = Ref(UInt32(0))
        overlapped_event(watch)

        if @ccall "kernel32".WriteFile(
            watch.hPipe::Ptr{Cvoid}, watch.buffer::Ptr{UInt8}, watch.buffer_size::UInt32,
            written::Ptr{UInt32},
            watch.overlapped::Ptr{UInt8}
        )::Bool
            watch.pending = false
            @DEBUG NAME_stream Cprintf(
                "Pipe %d: immediate write of %d bytes\n", watch_index(watch),
                watch.buffer_size
            )
            return Int(written[])      # all done immediately
        else
            error = Libc.GetLastError()

            if error == ERROR_IO_PENDING
                watch.pending = true
                signal && signal_watcher('w')
                @DEBUG NAME_stream Cprintf(
                    "Pipe %d: async write of %d bytes\n",
                    watch_index(watch),
                    watch.buffer_size
                )
                return watch.buffer_size
            else
                @DEBUG NAME_stream Cprintf(
                    "Pipe %d: error %s\n", watch_index(watch), pp(WinStrError(error))
                )
                watch.last_error = error
                watch.pending = false
                return -1
            end
        end
    end

    # PORT: sdlinput.c write_watch
    function write_watch(watch::FDWatch, buffer::Vector{UInt8}, size::Int)::Int
        watch.last_error != ERROR_SUCCESS && return -1

        lock(watch.lock)
        if watch.pending
            append!(watch.queue, @view buffer[1:size])
            watch.queue_size += size
            @DEBUG NAME_stream Cprintf(
                "Pipe %d: queued write of %d bytes (qlen = %d)\n", watch_index(watch), size,
                watch.queue_size
            )
            rval = size
        else
            watch.buffer = buffer[1:size]
            watch.buffer_size = size

            rval = start_async_write(watch, true)
        end
        unlock(watch.lock)

        return rval
    end
end

@static if Sys.iswindows()             # winsock2.h
    const FD_READ = 0x01
    const FD_ACCEPT = 0x08
    const FD_CLOSE = 0x20
end

# PORT: sdlinput.c add_socket_to_watch
# SYNC: 11.1.0 xpce 1f13eef57
function add_socket_to_watch(fd::socket_t, code::Integer, userdata)::Union{Nothing, FDWatch}
    for watch in S_sdlinput.fd_meta
        if claim_watch(watch)
            @static if Sys.iswindows()
                # A socket is not waitable.  Wait for an event that Winsock signals.  This makes the socket non-blocking.
                ev = @ccall "ws2_32".WSACreateEvent()::Ptr{Cvoid}
                events = code == FD_READY_STREAM_ACCEPT ? FD_ACCEPT : FD_READ | FD_CLOSE

                if ev == C_NULL        # WSA_INVALID_EVENT
                    @atomic watch.state = WATCH_FREE
                    return nothing
                end
                if (@ccall "ws2_32".WSAEventSelect(
                    fd::socket_t, ev::Ptr{Cvoid}, events::Clong
                )::Cint) != 0
                    @ccall "ws2_32".WSACloseEvent(ev::Ptr{Cvoid})::Cint
                    @atomic watch.state = WATCH_FREE
                    return nothing
                end
                watch.fd = ev
                watch.is_socket = true
            else
                watch.fd = fd
            end
            return start_watch(watch, code, userdata)
        end
    end

    return nothing
end

# PORT: sdlinput.c find_fd_watch
# SYNC 11.0.4: a193944c8
"Find the watch installed with `code` and `userdata`. Only the thread that installs and removes such watches may use this."
function find_fd_watch(code::Integer, userdata)::Union{Nothing, FDWatch}
    for i in 0:(@atomic S_sdlinput.watch_max)
        watch = S_sdlinput.fd_meta[i + 1]
        st = @atomic watch.state

        if (st == WATCH_ACTIVE || st == WATCH_PENDING || st == WATCH_PROCESSING) &&
            watch.code == code &&
            watch.userdata == userdata
            return watch
        end
    end

    return nothing
end

# PORT: sdlinput.c remove_fd_watch
function remove_fd_watch(watch::Union{Nothing, FDWatch})::Nothing
    while watch !== nothing &&
          !((@atomic watch.state) == WATCH_REMOVE || (@atomic watch.state) == WATCH_FREE)
        if cmp_and_set_watch(watch, WATCH_ACTIVE, WATCH_REMOVE)
            signal_watcher('-')
        elseif cmp_and_set_watch(watch, WATCH_PENDING, WATCH_REMOVE)
            unlock_watch_userdata(watch)
            signal_watcher('-')
        elseif cmp_and_set_watch(watch, WATCH_PROCESSING, WATCH_REMOVE)
            nothing                    # delete in processed_fd_watch
        end
    end
    return nothing
end

# SYNC: 11.1.0 xpce 5a054d7be
# PORT: sdlinput.c remove_fd_watch_and_close
"""
Remove the watch and let the watcher thread close the fd when it releases the watch. Closing it ourselves allows the fd number to be
reused while the watcher may still poll and read it.
"""
function remove_fd_watch_and_close(watch::Union{Nothing, FDWatch})::Nothing
    if watch !== nothing
        watch.close_fd = true
        remove_fd_watch(watch)
    end
    return nothing
end

# PORT: sdlinput.c processed_fd_watch
function processed_fd_watch(watch::Union{Nothing, FDWatch})::Nothing
    if watch !== nothing
        if cmp_and_set_watch(watch, WATCH_PROCESSING, WATCH_ACTIVE)
            @DEBUG NAME_stream watch.fd != FDWatch().fd &&
                Cprintf("Re-enabling %d\n", Int(watch.fd))
            unlock_watch_userdata(watch)
            @static if !Sys.iswindows()
                watch_has_data(watch) && sdl_signal_watch(watch)   # more than one event's worth
            end
            signal_watcher('=')
        elseif (@atomic watch.state) == WATCH_REMOVE
            unlock_watch_userdata(watch)
            signal_watcher('-')
        end
    end
    return nothing
end

# PORT: sdlinput.c lock_watch_userdata
function lock_watch_userdata(watch::FDWatch)::Nothing
    if watch.code in (FD_READY_STREAM_INPUT, FD_READY_STREAM_ACCEPT, FD_READY_TERMINAL)
        addCodeReference(watch.userdata)
    end                                # FD_READY_DISPATCH, FD_READY_CHILD, FD_ASYNC_WRITE: no object
    return nothing
end

# PORT: sdlinput.c unlock_watch_userdata
function unlock_watch_userdata(watch::FDWatch)::Nothing
    if watch.code in (FD_READY_STREAM_INPUT, FD_READY_STREAM_ACCEPT, FD_READY_TERMINAL)
        delCodeReference(watch.userdata)
    end
    return nothing
end
