# ORIGINAL: test of packages/xpce/src/sdl/sdlinput.jl. The expected values are worked out from sdlinput.c.
include("booted_sdl.jl")
fakeable(
    :SDL_CreateMutex,
    :SDL_DestroyMutex,
    :SDL_LockMutex,
    :SDL_UnlockMutex,
    :SDL_PushEvent,
    :SDL_WaitThread
)
const PUSHED = X.SDL_Event[]
fake(:SDL_PushEvent, ev -> (push!(PUSHED, ev[]); true))
fake(:SDL_CreateMutex, () -> Ptr{X.SDL_Mutex}(8))
foreach(f -> fake(f, m -> nothing), (:SDL_DestroyMutex, :SDL_LockMutex, :SDL_UnlockMutex))
state(w) = @atomic w.state

if !Sys.iswindows()
    a_pipe() = (p=zeros(Cint, 2); @ccall(pipe(p::Ptr{Cint})::Cint) == 0 || error("pipe"); p)
    send(fd, bytes) =
        @ccall write(fd::Cint, bytes::Ptr{UInt8}, length(bytes)::Csize_t)::Cssize_t
    copyto!(X.S_sdlinput.control_pipe, a_pipe())
    function commands()
        buf = zeros(UInt8, 64)
        n = @ccall read(
            X.S_sdlinput.control_pipe[1]::Cint, buf::Ptr{UInt8}, 64::Csize_t
        )::Cssize_t
        return String(buf[1:n])
    end

    @testset "a watch from start to end (sdlinput.c:84-127, 560-760)" begin
        w = X.add_fd_to_watch(9, X.FD_READY_DISPATCH, nothing)
        w2 = X.add_fd_to_watch(10, X.FD_READY_CHILD, nothing)
        @test w === X.S_sdlinput.fd_meta[1] && w.fd == 9 && state(w) == X.WATCH_ACTIVE &&
            commands() == "++"
        @test X.watch_index(w2) == 1 && (@atomic X.S_sdlinput.watch_max) == 1
        @test X.find_fd_watch(X.FD_READY_CHILD, nothing) === w2    # sdlinput.c:760 of 11.0.4 (a193944c8)
        @test X.find_fd_watch(X.FD_READY_TERMINAL, nothing) === nothing
        X.sdl_signal_watch(w)
        X.sdl_signal_watch(w)                                      # one event at a time
        user = X.event_as(X.SDL_UserEvent, only(PUSHED))
        @test (user.type, user.code, user.data2) ==
            (X.MY_EVENT_FD_READY, X.FD_READY_DISPATCH, C_NULL)
        @test X.watch_of(user.data1) === w && state(w) == X.WATCH_PENDING
        X.processed_fd_watch(w)
        @test state(w) == X.WATCH_PENDING
        @test !X.cmp_and_set_watch(w, X.WATCH_ACTIVE, X.WATCH_PROCESSING)
        @test X.cmp_and_set_watch(w, X.WATCH_PENDING, X.WATCH_PROCESSING)
        X.processed_fd_watch(w)
        @test state(w) == X.WATCH_ACTIVE && commands() == "="
        X.cmp_and_set_watch(w, X.WATCH_ACTIVE, X.WATCH_PROCESSING)
        X.remove_fd_watch(w)
        X.processed_fd_watch(w)
        @test state(w) == X.WATCH_REMOVE && commands() == "-"
        X.remove_fd_watch(w2)
        @test state(w2) == X.WATCH_REMOVE && commands() == "-"
        @test X.find_fd_watch(X.FD_READY_CHILD, nothing) === nothing       # removed
        X.releaseWatch(w)
        X.releaseWatch(w2)
        @test state(w) == X.WATCH_FREE &&
            X.add_socket_to_watch(X.socket_t(3), X.FD_READY_CHILD, nothing) === w
        X.releaseWatch(w)
        empty!(PUSHED)
        commands()
    end

    @testset "the watcher thread stops (sdlinput.c stop_fd_watcher_thread, xpce 14f6df2df)" begin
        S = X.S_sdlinput
        waited = Ptr{Cvoid}[]
        fake(:SDL_WaitThread, (t, st) -> (push!(waited, t); nothing))
        X.stop_fd_watcher_thread()                                 # no thread: nothing to do
        @test isempty(waited) && (@atomic S.watcher_stop) == 0
        S.watcher_thread = Ptr{X.SDL_Thread}(16)
        X.stop_fd_watcher_thread()
        @test waited == [Ptr{Cvoid}(16)] && S.watcher_thread == C_NULL && commands() == "q"
        @test X.poll_thread_fn(C_NULL) == 0                        # the loop ends
        @atomic S.watcher_stop = 0
        # one turn of the loop: a removed watch is free again, and the highest slot is still polled (xpce 998a3ccd0)
        p = a_pipe()
        send(p[2], b"x")
        w = X.add_fd_to_watch(p[1], X.FD_READY_DISPATCH, nothing)
        w2 = X.add_fd_to_watch(10, X.FD_READY_CHILD, nothing)
        X.remove_fd_watch(w2)
        fake(:SDL_PushEvent, ev -> (@atomic S.watcher_stop = 1; true))
        @test X.poll_thread_fn(C_NULL) == 0
        @test state(w) == X.WATCH_PENDING && state(w2) == X.WATCH_FREE &&
            (@atomic S.watch_max) == 1
        fake(:SDL_PushEvent, ev -> (push!(PUSHED, ev[]); true))
        @atomic S.watcher_stop = 0
        X.releaseWatch(w)
        foreach(fd -> @ccall(close(fd::Cint)::Cint), p)
        commands()
    end

    @testset "the object of a watch (sdlinput.c:762-794)" begin
        o = area(1, 2, 3, 4)
        references() = X.instance(o).references
        before = references()
        w = X.add_fd_to_watch(9, X.FD_READY_STREAM_INPUT, o)
        X.sdl_signal_watch(w)
        @test references() == before + X.ONE_CODE_REF
        @test X.object_of(X.event_as(X.SDL_UserEvent, pop!(PUSHED)).data2) == X.instance(o)
        X.remove_fd_watch(w)                                       # pending: the reference goes
        @test references() == before
        X.releaseWatch(w)
        commands()
    end

    @testset "the buffer of the terminal (sdlinput.c:184-330)" begin
        p = a_pipe()
        w = X.add_fd_to_watch(p[1], X.FD_READY_TERMINAL, area(0, 0, 1, 1))
        buf = zeros(UInt8, 8000)
        @test X.watch_buffers(w) && X.watch_has_room(w) && !X.watch_has_data(w)
        send(p[2], UInt8.(1:10))
        X.watch_fill(w)
        @test (w.inbuf_len, w.inbuf_size) == (10, 4096) && X.watch_has_data(w)
        @test X.read_watch(w, buf, 4) == 4 && buf[1:4] == 1:4 &&
            (w.inbuf_start, w.inbuf_len) == (4, 6)
        send(p[2], fill(0x07, 4096))
        X.watch_fill(w)                                            # start < len: grows, does not move
        @test (w.inbuf_start, w.inbuf_len, w.inbuf_size) == (4, 4102, 8192)
        @test X.read_watch(w, buf, 4100) == 4100 && buf[1:7] == [5, 6, 7, 8, 9, 10, 7] &&
            w.inbuf_start == 4104
        send(p[2], fill(0x08, 4096))
        X.watch_fill(w)                                            # 4104 + 2 + 4096 > 8192: the 2 bytes move to the front
        @test (w.inbuf_start, w.inbuf_len, w.inbuf_size) == (0, 4098, 8192)
        @test X.read_watch(w, buf, 8000) == 4098 && buf[1:3] == [7, 7, 8]
        @test X.read_watch(w, buf, 10) == -1 && Libc.errno() == Libc.EAGAIN
        @ccall close(p[2]::Cint)::Cint
        X.watch_fill(w)
        @test w.inbuf_eof && !X.watch_has_room(w) && X.read_watch(w, buf, 10) == 0
        X.watch_clear_eof(w)                                       # the owner repaired it
        @test !w.inbuf_eof && X.watch_has_room(w) && X.read_watch(w, buf, 10) == -1
        X.watch_fill(w)
        is_open(fd) = (@ccall read(fd::Cint, buf::Ptr{UInt8}, 0::Csize_t)::Cssize_t) == 0
        X.remove_fd_watch(w)
        X.releaseWatch(w)
        @test is_open(p[1])                                        # the fd is its owner's
        @test w.inbuf_lock == C_NULL && isempty(w.inbuf) && !w.inbuf_eof
        w = X.add_fd_to_watch(p[1], X.FD_READY_TERMINAL, area(0, 0, 1, 1))
        X.remove_fd_watch_and_close(w)
        @test is_open(p[1]) && state(w) == X.WATCH_REMOVE          # the watcher may still poll it
        X.releaseWatch(w)
        @test !is_open(p[1]) && w.fd == -1 && !w.close_fd && state(w) == X.WATCH_FREE
        commands()
    end
end

@testset "the table of what SDL holds (headers.jl)" begin
    o = area(1, 2, 3, 4)
    p = X.object_pointer(o)
    @test X.object_of(p) == X.instance(o) && X.object_of(Ptr{Cvoid}(3)) === nothing
    X.S_handed.limit = length(X.S_handed.objects)
    X.setFlag(o, X.F_FREED)
    X.instance(o).references = 0
    X.object_pointer(area(5, 6, 7, 8))                             # full: the freed ones go
    @test X.object_of(p) === nothing && X.S_handed.limit >= X.HANDED_LIMIT
    r = X.ws_window()
    q = X.record_pointer(r)
    @test X.record_of(q) === r
    X.forget_record(r)
    @test X.record_of(q) === nothing
end

@testset "the handed table keeps a living object (headers.jl object_pointer)" begin
    o = area(1, 2, 3, 4)
    p = X.object_pointer(o)
    X.S_handed.limit = length(X.S_handed.objects)
    X.object_pointer(area(5, 6, 7, 8))                             # full: only the freed ones go
    @test X.object_of(p) == X.instance(o)
end

@testset "a claimed watch starts empty (sdlinput.c claim_watch)" begin
    w = X.FDWatch()
    w.fd = 9
    @test X.claim_watch(w)
    @test w.fd == 0 && state(w) == X.WATCH_RESERVED
end
