# ORIGINAL: S13PLAT, the Windows arm of process.c (packages/clib/process-win.jl), run on any system: the command line, the environment block,
# and the process functions over a record of callables that note each call. No expected value comes from swipl: no Windows build
# is at hand; they are read off process.c.
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
using Test
const LK = LogicKernel
const _UT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

w16(s) = transcode(UInt16, s)
u8(v) = transcode(String, v)
# whether the program `text` loads (`load_file!` takes the name of a file)
_loads(gd, ld, text) = mktempdir() do dir
    file = joinpath(dir, "a.pl")
    write(file, text)
    return LK.load_file!(gd, ld, file)[1] === :ok
end
quoted(s, batch=false) = (b=UInt16[]; LK.add_quoted_arg(b, w16(s), batch); u8(b))

@testset "add_quoted_arg" begin
    @test quoted("abc") == "abc"
    @test quoted("") == "\"\""
    @test quoted("a b") == "\"a b\""
    @test quoted("a\\b") == "a\\b"                              # no quotes needed: nothing doubled
    @test quoted("a b\\") == "\"a b\\\\\""                      # backslashes before the closing quote
    @test quoted("a\"b") == "\"a\\\"b\""
    @test quoted("a\\\\\"b") == "\"a\\\\\\\\\\\"b\""            # 2 backslashes and a quote: 5 and the quote
    @test quoted("a \\b") == "\"a \\b\""
    @test quoted("a&b") == "a&b" && quoted("a&b", true) == "\"a&b\""
end

@testset "is_batch_file, batch_safe_arg" begin
    @test all(LK.is_batch_file ∘ w16, ["x.bat", "c:\\x.CMD"])
    @test !any(LK.is_batch_file ∘ w16, [".bat", "x.exe", "bat"])
    @test LK.batch_safe_arg(w16("a b&c"))
    @test !any(LK.batch_safe_arg ∘ w16, ["a\"", "%a", "a!", "a\r", "a\n"])
end

# swipl-devel packages/clib 4501cd6 (11.0.4): upstream has no test for it; the expected values are read off process.c win_create_process.
@testset "win_create_process: a refused CREATE_BREAKAWAY_FROM_JOB is left out" begin
    away, other = LK.CREATE_BREAKAWAY_FROM_JOB, UInt32(0x400)
    done = (Ptr{Cvoid}(1), Ptr{Cvoid}(2), 77)
    # the answer, and the creation flags of each call; the call fails with `err` while its flags hold a bit of `refuse`
    function start(flags, refuse, err)
        seen = UInt32[]
        w = (
            create_process=(exe, line, fl, env, cwd, si) -> begin
                @test exe == w16("a.exe") && line == w16("a") && env === nothing &&
                    cwd === nothing
                push!(seen, fl)
                (fl & refuse) == 0 ? done : nothing
            end,
            last_error=() -> err
        )
        return (
            LK.win_create_process(
                w, w16("a.exe"), w16("a"), flags, nothing, nothing, LK.StartupInfoW()
            ), seen
        )
    end
    @test start(away | other, UInt32(0), 5) == (done, [away | other])
    @test start(away | other, away, 5) == (done, [away | other, other])     # ERROR_ACCESS_DENIED: once more without it
    @test start(away | other, away, 2) == (nothing, [away | other])         # another error is the answer
    @test start(other, other, 5) == (nothing, [other])                      # the flag was not there
    @test start(away | other, other, 5) == (nothing, [away | other, other]) # and never a third time
end

@testset "texts and the environment block" begin
    @test LK._proc_units(UInt32[0x61, 0x1f600, 0, 0x62]) == w16("a😀")
    @test LK._proc_units(UInt8[0x61, 0xc3, 0xa9, 0]) == w16("aé")
    b = LK.win_environment_block([Vector{UInt8}("A=1"), Vector{UInt8}("B=é")])
    @test b == [w16("A=1"); 0; w16("B=é"); 0; 0]
    @test LK.win_environment_block(Vector{UInt8}[]) == [0, 0]
    @test String.(LK._win_environ_entries(b)) == ["A=1", "B=é"]
    @test isempty(LK._win_environ_entries(UInt16[0, 0]))
end

@testset "win_init, on_terminal, console_app" begin
    seen = Any[]
    job = Ptr{Cvoid}(7)
    w = (
        create_job_object=() -> job,
        set_information_job_object=(j, c, i) -> (push!(seen, (j, c, copy(i))); true)
    )
    LK.win_init(w)
    j, c, info = only(seen)
    @test (j, c, length(info)) == (job, 9, 144)                 # <winnt.h>
    @test reinterpret(UInt32, info[17:20])[1] == 0x2000 && count(!iszero, info) == 1
    LK.rootJob[] = C_NULL
    p = LK.p_options{_UT}()
    @test LK.on_terminal(p)
    p.window = true
    @test !LK.on_terminal(p)
    p.window = false
    foreach(s -> s.type = LK.std_null, p.streams)
    @test !LK.on_terminal(p)
    p.streams[3].type = LK.std_std
    @test LK.on_terminal(p)
    p.detached = true
    @test !LK.on_terminal(p)
    con(h, mode) = LK.console_app((get_std_handle=_ -> h, get_console_mode=_ -> mode))
    @test con(job, 3) && !con(job, nothing) && !con(Ptr{Cvoid}(typemax(UInt)), 3)
end

@testset "the table of the children" begin
    h, j = Ptr{Cvoid}(11), Ptr{Cvoid}(12)
    LK.win_register_process(4711, h, j, nothing)
    @test LK._win_process(4711).handle == h && LK._win_process(4711).job == j
    @test LK.win_unregister_process(4711)
    @test !LK.win_unregister_process(4711) && LK._win_process(4711) === nothing
end

@testset "WinSockError, event_name" begin
    @test LK.WinSockError(10061) == "Connection refused"        # <winsock2.h> WSAECONNREFUSED
    @test LK.WinSockError(11001) == "Host not found"
    @test LK.WinSockError(5) == "Unknown error 5"
    @test length(LK.WINSOCK_ERRORS) == length(unique(first.(LK.WINSOCK_ERRORS))) == 38
    @test LK.event_name(0) == "" && LK.event_name(Int(0x21)) == "FD_READ|FD_CLOSE"
    @test LK.event_name(Int(0x04)) == "FD_OOB|FD_???"                # as the C: FD_OOB is not among the known bits
    @test LK.event_name(Int(0x40)) == "FD_???"
end

@testset "nonblockio: symbols, the library of the calls, fcntl" begin
    @test [n for (n, _) in LK.WSA_ERRNO_SYMBOLS] == [n for (n, _) in LK.WINSOCK_ERRORS]
    @test LK.wsa_error_symbol(10061) === :wsaeconnrefused &&
        LK.wsa_error_symbol(5) === :ERROR_5
    ex = :(recv(a::Cint)::Cint)
    @test LK._ws2_call(ex) == :("ws2_32".recv(a::Cint)::Cint)
    @test_throws ArgumentError LK._ws2_call(:(recv(a)))
    @test (LK.gai_errno_symbols(false)[-2], LK.gai_errno_symbols(true)[8]) ==
        (:eai_noname, :eai_noname)
    s = LK.plsocket(
        -7, Cint(9), 0, LK.AF_INET, nothing, nothing, LK.word(0), nothing, C_NULL
    )
    asked = Cint[]
    ioctl(rc) = fd -> (push!(asked, fd); rc)
    @test LK.nbio_fcntl_nt(ioctl(1), s, LK.F_SETFL, LK.O_NONBLOCK) == 0    # as the C: not 0 is taken
    @test s.flags == LK.PLSOCK_NONBLOCK
    @test LK.nbio_fcntl_nt(ioctl(0), s, LK.F_SETFL, LK.O_NONBLOCK) == -1
    @test LK.nbio_fcntl_nt(ioctl(1), s, LK.F_SETFL, Cint(0)) == -1 && asked == [9, 9]
end

@testset "nonblockio: wait_socket on Windows" begin
    gd = LK.PL_global_data{_UT}()
    ld = LK.PL_local_data{_UT}(gd)
    @test _loads(gd, ld, "a.\n")
    ev = Ptr{Cvoid}(5)
    s = LK.plsocket(-7, Cint(9), 0, LK.AF_INET, nothing, nothing, LK.word(0), nothing, ev)
    events(bits, at=0, err=0) = ntuple(i -> Cint(
            if i == 1
                bits
            elseif i == at + 2
                err
            else
                0
            end
        ), 11)
    log = Symbol[]
    function record(waits, evs; pump=true)
        empty!(log)
        waits = copy(waits)
        return (
            msg_wait=h -> (push!(log, :wait); @test h == ev; popfirst!(waits)),
            last_error=() -> 10022,
            wsa_last_error=() -> 10038,
            enum_events=(fd, h) -> (push!(log, :enum); @test (fd, h) == (9, ev); evs),
            pump_messages=stop -> (push!(log, :pump); pump)
        )
    end
    raised() = (e=ld.exception_term; LK.PL_clear_exception(ld); e != 0)
    @test LK.wait_socket_nt(ld, record([0], events(0x01)), s) && log == [:wait, :enum]
    @test LK.wait_socket_nt(ld, record([1, 0], events(0x01)), s) &&
        log == [:wait, :pump, :wait, :enum]
    @test !LK.wait_socket_nt(ld, record([1], nothing; pump=false), s) &&
        Libc.errno() == LK.EPLEXCEPTION
    @test !raised()
    @test !LK.wait_socket_nt(ld, record([0xffffffff], nothing), s) && raised()
    @test !LK.wait_socket_nt(ld, record([0], nothing), s) && raised()
    for (bit, at) in ((0x10, 4), (0x08, 3), (0x01, 0), (0x02, 1))
        @test !LK.wait_socket_nt(ld, record([0], events(bit, at, 10061)), s) && raised()
    end
    @test LK.wait_socket_nt(ld, record([0], events(0x20, 5, 10053)), s)     # FD_CLOSE: not looked at
    @test LK.need_retry_nt(ld, 10035) && LK.need_retry_nt(ld, 10004) &&
        !LK.need_retry_nt(ld, 11)
end

@testset "libedit: the waits" begin
    h = Ptr{Cvoid}(3)
    key(down) = (r=zeros(UInt8, 20); r[1]=1; r[5]=down; r)
    size = (r=zeros(UInt8, 20); r[1]=4; r)
    peek(b) = (peek_console_input=(_, n) -> b,)
    @test LK.has_interesting_event(peek(nothing), h)
    @test !LK.has_interesting_event(peek(UInt8[]), h)
    @test !LK.has_interesting_event(peek([key(0); key(0)]), h)
    @test LK.has_interesting_event(peek([key(0); key(1)]), h)
    @test LK.has_interesting_event(peek(size), h)
    @test all(LK.is_modifier_key, (0x10, 0x11, 0x5c, 0xa5, 0x91)) &&
        !LK.is_modifier_key(0x43)
    @test LK.isconsole((get_console_mode=_ -> 0,), h) &&
        !LK.isconsole((get_console_mode=_ -> nothing,), h)

    now = Ref(0)
    flushed = Ref(0)
    events = [key(0), key(1)]
    w = (
        get_tick_count=() -> now[], wait_for_single_object=(_, t) -> (now[] += 5; 0),
        peek_console_input=(_, n) -> popfirst!(events),
        flush_console_input=_ -> (flushed[] += 1)
    )
    @test LK.win_wait_for_key_down(w, h, 100) && flushed[] == 1
    @test !LK.win_wait_for_key_down(w, h, 0)
    @test !LK.win_wait_for_key_down(
        merge(w, (wait_for_single_object=(_, t) -> 258,)), h, 100
    )

    slept = Int[]
    now[] = 0
    p = (
        get_tick_count=() -> now[],
        peek_named_pipe=_ -> 0,
        sleep=t -> (push!(slept, t); now[] += t)
    )
    @test !LK.win_wait_for_pipe_input(p, h, 25) && slept == [10, 10, 5]
    @test LK.win_wait_for_pipe_input(merge(p, (peek_named_pipe=_ -> 1,)), h, 25)
    @test LK.win_wait_for_pipe_input(merge(p, (peek_named_pipe=_ -> nothing,)), h, 25)
end

@testset "libedit: the pipe and the console" begin
    gd = LK.PL_global_data{_UT}()
    ld = LK.PL_local_data{_UT}(gd)
    @test _loads(gd, ld, "a.\n")
    ctx = LK.alloc_context(gd, 4242)
    h = Ptr{Cvoid}(3)
    ov = Ref(0)
    log = Symbol[]
    buf = zeros(UInt8, 16)
    note(name, v) = (push!(log, name); v)
    # a pipe with the bytes `text`, handed out at most `chunk` at a time; `fail` is the error ReadFile answers
    function pipe(text; chunk=1, fail=0, waits=Int[], msgs=[], result=nothing, err2=0)
        left = collect(text)
        errs = [fail, err2]
        waits, msgs = copy(waits), copy(msgs)
        return (
            get_handle=(_, _) -> h, new_overlapped=() -> ov,
            close_overlapped=_ -> note(:close, nothing),
            read_file=(_, p, len, _) -> begin
                fail == 0 || return nothing
                n = min(len, chunk, length(left))
                foreach(i -> unsafe_store!(p, popfirst!(left), i), 1:n)
                n
            end,
            last_error=() -> popfirst!(errs),
            msg_wait_ex=_ -> note(:wait, popfirst!(waits)),
            get_overlapped_result=(_, _, wait) -> wait ? note(:cancelled, nothing) : result,
            cancel_io=(_, _) -> note(:cancel, true),
            peek_message=() -> isempty(msgs) ? nothing : popfirst!(msgs),
            check_size=_ -> note(:size, nothing), refresh=_ -> note(:refresh, nothing)
        )
    end
    read1(w, len=1) =
        (empty!(log); GC.@preserve buf LK.pipe_read_or_msg(ld, w, h, pointer(buf), len))
    @test read1(pipe(b"x")) == 1 && buf[1] == UInt8('x') && log == [:close]
    @test read1(merge(pipe(b""), (new_overlapped=() -> nothing,))) == LK.PIPE_READ_ERROR &&
        isempty(log)
    @test read1(pipe(b""; fail=109)) == LK.PIPE_READ_EOF && log == [:close]
    @test read1(pipe(b""; fail=5)) == LK.PIPE_READ_ERROR && log == [:close]
    @test read1(pipe(b""; fail=997, waits=[0], result=3)) == 3 && log == [:wait, :close]
    @test read1(pipe(b""; fail=997, waits=[0], err2=109)) == LK.PIPE_READ_EOF
    @test read1(pipe(b""; fail=997, waits=[0], err2=5)) == LK.PIPE_READ_ERROR
    @test read1(pipe(b""; fail=997, waits=[1, 0], msgs=[0x100], result=1)) == 1 &&
        log == [:wait, :wait, :close]
    @test read1(pipe(b""; fail=997, waits=[1], msgs=[0x100, 0x12])) == LK.PIPE_READ_EOF &&
        log == [:wait, :cancel, :cancelled, :close]
    @test read1(pipe(b""; fail=997, waits=[258])) == LK.PIPE_READ_ERROR && :cancel in log

    cp = Ref{Cwchar_t}(-1)
    char(w) = GC.@preserve cp begin
        n = LK.read_char_nt(ld, w, ctx, C_NULL, Base.unsafe_convert(Ptr{Cwchar_t}, cp))
        (n, Int(cp[]))
    end
    ctx.flags = LK.EPILOG
    w = pipe(codeunits("aé\U1F600"); chunk=2)
    @test char(w) == (1, Int('a')) && char(w) == (1, 0xe9)
    @test char(w) == (1, 0xd83d) && ctx.pending_trail == 0xde00
    @test char(w) == (1, 0xde00) && ctx.pending_trail == 0
    @test char(w) == (0, 0) && ctx.dispatching == 0             # end of file
    @test char(pipe(b""; fail=5)) == (-1, 0)
    @test (
        LK.utf8_fbn(0x41),
        LK.utf8_fbn(0xc3),
        LK.utf8_fbn(0xe2),
        LK.utf8_fbn(0xf0),
        LK.utf8_fbn(0x80)
    ) ==
        (0, 1, 2, 3, -1)

    ctx.flags = UInt32(0)
    event(type, down=0, vk=0, unit=0) = begin
        b = zeros(UInt8, 20)
        b[1], b[5], b[11] = type, down, vk
        b[15], b[16] = unit & 0xff, unit >> 8
        b
    end
    console(ev) = merge(pipe(b""), (read_console_input=_ -> ev,))
    @test char(console(event(1, 1, 0x41, 0x20ac))) == (1, 0x20ac)
    @test first(char(console(event(1, 0, 0x41, 0x41)))) == LK.EL_READ_AGAIN     # the key went up
    @test first(char(console(event(1, 1, 0x11, 0)))) == LK.EL_READ_AGAIN        # Control
    empty!(log)
    @test first(char(console(event(4)))) == LK.EL_READ_AGAIN && log == [:refresh]
    @test first(char(console(UInt8[]))) == LK.EL_READ_AGAIN
    @test first(char(console(nothing))) == -1

    @test LK.el_epilog_size(ctx) === nothing                    # a console: libedit asks it
    ctx.flags = LK.EPILOG
    ctx.ostream = LK.Suser_output(ld)
    ctx.ostream.tty_size = (Int32(80) << 16) + Int32(25)
    @test LK.el_epilog_size(ctx) == LK.el_terminal_size(ctx) == (80, 25)
    ctx.ostream.tty_size = Int32(0)
    @test LK.el_epilog_size(ctx) == (0, 0) && LK.el_terminal_size(ctx) === nothing
    @test LK.el_handle_int(C_NULL) == -1 && LK.el_handle_int(h) == 3

    wrote = String[]
    term = (get_handle=(_, i) -> i == 1 ? h : nothing, write_file=(_, s) -> push!(wrote, s))
    LK.el_write_terminal_nt(term, C_NULL, "abc")
    LK.el_write_terminal_nt(merge(term, (get_handle=(_, _) -> nothing,)), C_NULL, "x")
    @test wrote == ["abc"]
    wait = (get_handle=(_, _) -> h, get_file_type=_ -> 3, get_tick_count=() -> 0,
        peek_named_pipe=_ -> 1,
        wait_for_single_object=(_, _) -> 258)
    @test LK.wait_for_input_nt(wait, C_NULL, 5)
    @test !LK.wait_for_input_nt(merge(wait, (get_file_type=_ -> 2,)), C_NULL, 5)
end
