# ORIGINAL: S13PKNAMES's rows — packages/libedit/winconsole4pl.c (5fef39cef071), the win_console_* predicates. The Windows calls are stand-ins (a
# `NamedTuple` over a small console), so the C's logic runs on any host. swipl on Linux has no such library (CMakeLists.txt builds it for
# WIN32 with LIBEDIT_DEBUG only) and cannot be asked: the expected values are the C's, hand-written, and each testset names the
# function it follows. Mutation-tested by tools/mutants/S13PKNAMES.py.
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — packages/libedit/winconsole4pl.jl, included by src/LogicKernel.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

const _PN_BAD = Ptr{Cvoid}(typemax(UInt))                       # INVALID_HANDLE_VALUE
_pn_h(n::Int) = Ptr{Cvoid}(n)
_pn_atom(ld, s::String) = (t=LK.PL_new_term_ref(ld); LK.PL_put_atom(ld, t, _rs(s)); t)
_pn_int(ld, i::Int) = (t=LK.PL_new_term_ref(ld); LK.PL_unify_integer(ld, t, i); t)
_pn_new(ld) = LK.PL_new_term_ref(ld)
_pn_text(ld, t) = _rcanonical(lk_answer(ld, t))
function _pn_ball(ld)
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    s = _rcanonical(lk_answer(ld, ex))
    LK.PL_clear_exception(ld)
    return s
end

# every callable of `w`, writing its name and arguments to `log`; one given in `kw` takes the place of the usual one
function _pn_w(log::Vector{Any}; kw...)
    say(name, answer) = (args...) -> (push!(log, (name, args...)); answer)
    usual = (
        last_error=() -> 5,
        format_message=id -> transcode(UInt16, "Access is denied $id. \r\n"),
        open_conin=say(:open_conin, _pn_h(1)),
        create_screen_buffer=say(:create_screen_buffer, _pn_h(2)),
        alloc_console=say(:alloc_console, true),
        free_console=say(:free_console, true),
        hide_console_window=say(:hide, nothing),
        close_handle=say(:close, true),
        get_console_mode=h -> h == _pn_h(1) ? 65911 : 7,
        set_console_mode=say(:mode, true),
        set_window_info=say(:window, true),
        set_screen_buffer_size=say(:buffer, true),
        create_process=say(:create, (_pn_h(10), _pn_h(11), 4321)),
        terminate_process=say(:terminate, true),
        wait_for_single_object=say(:wait, 0),
        get_exit_code=say(:exit, -3),
        write_console_input=(h, ir) -> (push!(log, (:input, h, copy(ir))); length(ir) ÷ 5),
        screen_buffer_info=h -> LK.wincon_buffer_info(7, 12, 2, 10, 6, 14),
        read_console_output=say(:read, UInt32[])
    )
    return merge(usual, NamedTuple(kw))
end
_pn_open() = (c=LK.wincon(); c.hIn=_pn_h(1); c.hOut=_pn_h(2); c)
_pn_err(id, pred) = "error(system_error($id,'Access is denied $id'),context('$pred',_))"

@testset "win_console_open/2: on the console there is" begin
    ld = _RDB().ld
    log = Any[]
    w = _pn_w(log)
    c = LK.wincon()
    @test LK.win_console_open(ld, w, c, _pn_int(ld, 80), _pn_int(ld, 25))
    @test log == Any[
        (:open_conin,), (:create_screen_buffer,),
        (:mode, _pn_h(1), 0x101a7),                             # 0x10177 without 0x40 and 0x10, with 0x80
        (:window, _pn_h(2), 0, 0, 1, 1), (:buffer, _pn_h(2), 80, 25),
        (:window, _pn_h(2), 0, 0, 79, 24)
    ]
    @test (c.hIn, c.hOut, c.allocated) == (_pn_h(1), _pn_h(2), false)
    @test c.have_saved_mode && c.saved_in_mode == 65911
    # a second one is an error
    @test !LK.win_console_open(ld, w, c, _pn_int(ld, 80), _pn_int(ld, 25))
    @test startswith(
        something(_pn_ball(ld), ""), "error(permission_error(open,win_console,80),"
    )
    # a size below 2, the first argument named
    @test !LK.win_console_open(ld, w, LK.wincon(), _pn_int(ld, 80), _pn_int(ld, 1))
    @test startswith(something(_pn_ball(ld), ""), "error(domain_error(console_size,80),")
    @test !LK.win_console_open(ld, w, LK.wincon(), _pn_atom(ld, "a"), _pn_int(ld, 5))
    @test startswith(something(_pn_ball(ld), ""), "error(type_error(integer,a),")
end

@testset "win_console_open/2: a console of its own, and what fails on the way" begin
    ld = _RDB().ld
    open!(c; kw...) = (
        log=Any[];
        (
            LK.win_console_open(ld, _pn_w(log; kw...), c, _pn_int(ld, 9), _pn_int(ld, 3)),
            log
        )
    )
    c = LK.wincon()
    n = Ref(0)
    rc, log = open!(c; open_conin=() -> (n[] += 1) == 1 ? _PN_BAD : _pn_h(5))
    @test rc && c.allocated && c.hIn == _pn_h(5)
    @test log[1:4] ==
        Any[(:free_console,), (:alloc_console,), (:hide,), (:create_screen_buffer,)]
    # no console at all
    c = LK.wincon()
    @test !open!(c; open_conin=() -> _PN_BAD, alloc_console=() -> false)[1]
    @test _pn_ball(ld) == _pn_err(5, "win_console_open/2: AllocConsole")
    @test !c.allocated
    c = LK.wincon()
    rc, log = open!(c; open_conin=() -> _PN_BAD)
    @test !rc && _pn_ball(ld) == _pn_err(5, "win_console_open/2: CONIN\$")
    @test !c.allocated && log[end] == (:free_console,)
    # no screen buffer: the input is closed; the error is the one before the closing
    c = LK.wincon()
    last = Ref(6)
    rc, _ = open!(
        c; create_screen_buffer=() -> _PN_BAD, last_error=() -> last[],
        close_handle=h -> (last[]=99; true)
    )
    @test !rc && _pn_ball(ld) == _pn_err(6, "win_console_open/2: CreateConsoleScreenBuffer")
    @test (c.hIn, c.hOut) == (C_NULL, C_NULL)
    # the console refuses the size: all of it is given up
    c = LK.wincon()
    rc, log = open!(c; set_screen_buffer_size=(h, x, y) -> false)
    @test !rc && _pn_ball(ld) == _pn_err(5, "win_console_open/2")
    @test c.hOut == C_NULL &&
        log[(end - 1):end] == Any[(:close, _pn_h(1)), (:close, _pn_h(2))]
end

@testset "get_wincon: every predicate wants an open console" begin
    ld = _RDB().ld
    w = _pn_w(Any[])
    c = LK.wincon()
    for (f, n) in (
        (LK.win_console_spawn, 1), (LK.win_console_wait, 2), (LK.win_console_kill, 0),
        (LK.win_console_send, 1),
        (LK.win_console_key, 1), (LK.win_console_mode, 2), (LK.win_console_size, 2),
        (LK.win_console_resize, 2),
        (LK.win_console_cursor, 2), (LK.win_console_row, 2), (LK.win_console_close, 0)
    )
        @test !f(ld, w, c, (_pn_new(ld) for _ in 1:n)...)
        @test startswith(
            something(_pn_ball(ld), ""), "error(existence_error(win_console,win_console),"
        )
    end
end

@testset "the program: spawn, wait, kill, close" begin
    ld = _RDB().ld
    log = Any[]
    w = _pn_w(log)
    c = _pn_open()
    @test !LK.win_console_wait(ld, w, c, _pn_int(ld, 10), _pn_new(ld))
    @test startswith(something(_pn_ball(ld), ""), "error(existence_error(process,10),")
    @test LK.win_console_spawn(ld, w, c, _pn_atom(ld, "a\U1F600"))
    @test log == Any[
        (:create, UInt16[0x61, 0xd83d, 0xde00], _pn_h(1), _pn_h(2)), (:close, _pn_h(11))
    ]
    @test (c.hProcess, c.pid) == (_pn_h(10), 4321)
    empty!(log)                                                 # another program: the handle of the first is closed
    @test LK.win_console_spawn(ld, w, c, _pn_atom(ld, "b")) &&
        log[2:3] == Any[(:close, _pn_h(11)), (:close, _pn_h(10))]
    empty!(log)
    status = _pn_new(ld)
    @test LK.win_console_wait(ld, w, c, _pn_int(ld, -5), status) &&
        _pn_text(ld, status) == "-3"
    @test log[1] == (:wait, _pn_h(10), 0xffffffff)              # INFINITE
    @test !LK.win_console_wait(
        ld, _pn_w(log; wait_for_single_object=(_, _) -> 258), c, _pn_int(ld, 5), _pn_new(ld)
    )
    @test _pn_ball(ld) === nothing                              # out of time: only fails
    @test !LK.win_console_wait(
        ld, _pn_w(log; wait_for_single_object=(_, _) -> -1), c, _pn_int(ld, 5), _pn_new(ld)
    )
    @test _pn_ball(ld) == _pn_err(5, "win_console_wait/2")
    @test !LK.win_console_spawn(
        ld, _pn_w(log; create_process=(_...) -> nothing), c, _pn_atom(ld, "b")
    )
    @test _pn_ball(ld) == _pn_err(5, "win_console_spawn/1")
    empty!(log)
    @test LK.win_console_kill(ld, w, c) && log == Any[(:terminate, _pn_h(10), 1)]
    empty!(log)
    @test LK.win_console_close(ld, w, c)
    @test log == Any[
        (:terminate, _pn_h(10), 0),
        (:close, _pn_h(10)),
        (:close, _pn_h(1)),
        (:close, _pn_h(2))
    ]
    @test (c.hIn, c.hOut, c.hProcess, c.pid) == (C_NULL, C_NULL, C_NULL, 0)
end

@testset "the keys: a record down and one up, five 32-bit words each" begin
    ld = _RDB().ld
    log = Any[]
    w = _pn_w(log)
    c = _pn_open()
    # the literals 0xd83d and 0xde00 are 16 bits wide: widened before the shift
    key(vk, ch) = UInt32[
        1,
        1,
        1 | (vk << 16),
        UInt32(ch) << 16,
        0,
        1,
        0,
        1 | (vk << 16),
        UInt32(ch) << 16,
        0
    ]
    @test LK.win_console_send(ld, w, c, _pn_atom(ld, "")) && isempty(log)
    @test LK.win_console_send(ld, w, c, _pn_atom(ld, "a\U1F600"))
    @test log == Any[(:input, _pn_h(1), vcat(key(0, 0x61), key(0, 0xd83d), key(0, 0xde00)))]
    # Windows takes one record at a time: the rest is sent again; none at all ends it
    empty!(log)
    one = (h, ir) -> (push!(log, length(ir)); 1)
    @test LK.win_console_send(
        ld, _pn_w(log; write_console_input=one), c, _pn_atom(ld, "ab")
    ) && log == Any[20, 15, 10, 5]
    empty!(log)
    @test LK.win_console_send(
        ld,
        _pn_w(log; write_console_input=(h, ir) -> (push!(log, 0); 0)),
        c,
        _pn_atom(ld, "ab")
    )
    @test log == Any[0]
    @test !LK.win_console_send(
        ld, _pn_w(log; write_console_input=(_, _) -> nothing), c, _pn_atom(ld, "ab")
    )
    @test _pn_ball(ld) == _pn_err(5, "win_console_send/1")
    for (name, vk, ch) in (
        ("cursor_up", 0x26, 0), ("cursor_down", 0x28, 0), ("cursor_left", 0x25, 0),
        ("cursor_right", 0x27, 0),
        ("home", 0x24, 0), ("end", 0x23, 0), ("delete", 0x2e, 0), ("backspace", 8, 8),
        ("enter", 13, 13), ("tab", 9, 9)
    )
        empty!(log)
        @test LK.win_console_key(ld, w, c, _pn_atom(ld, name))
        @test log == Any[(:input, _pn_h(1), key(Int(vk), ch))]
    end
    @test !LK.win_console_key(ld, w, c, _pn_atom(ld, "f1"))
    @test startswith(something(_pn_ball(ld), ""), "error(domain_error(win_console_key,f1),")
end

@testset "the screen: mode, size, cursor, resize, row" begin
    ld = _RDB().ld
    log = Any[]
    w = _pn_w(log)
    c = _pn_open()
    two(f, w) = (
        a=_pn_new(ld);
        b=_pn_new(ld);
        f(ld, w, c, a, b) ? (_pn_text(ld, a), _pn_text(ld, b)) : nothing
    )
    @test two(LK.win_console_mode, w) == ("65911", "7")
    @test two(LK.win_console_size, w) == ("5", "5")             # columns 2 to 6, rows 10 to 14
    @test two(LK.win_console_cursor, w) == ("5", "2")           # (7, 12) seen from (2, 10)
    bad = _pn_w(
        log;
        get_console_mode=h -> h == _pn_h(1) ? 1 : nothing,
        screen_buffer_info=h -> nothing
    )
    for (f, pred) in (
        (LK.win_console_mode, "win_console_mode/2"),
        (LK.win_console_size, "win_console_size/2"),
        (LK.win_console_cursor, "win_console_cursor/2")
    )
        @test two(f, bad) === nothing && _pn_ball(ld) == _pn_err(5, pred)
    end
    @test LK.win_console_resize(ld, w, c, _pn_int(ld, 4), _pn_int(ld, 3))
    @test log == Any[
        (:window, _pn_h(2), 0, 0, 1, 1),
        (:buffer, _pn_h(2), 4, 3),
        (:window, _pn_h(2), 0, 0, 3, 2)
    ]
    @test !LK.win_console_resize(
        ld, _pn_w(log; set_window_info=(_...) -> false), c, _pn_int(ld, 4), _pn_int(ld, 3)
    )
    @test _pn_ball(ld) == _pn_err(5, "win_console_resize/2")

    right = UInt32(0x0200) << 16                                # COMMON_LVB_TRAILING_BYTE
    row(n, cells) = (
        t=_pn_new(ld);
        if LK.win_console_row(
            ld,
            _pn_w(empty!(log); read_console_output=(a...) -> (push!(log, a); cells)),
            c,
            _pn_int(ld, n),
            t
        )
            String(lk_name(lk_answer(ld, t)))
        else
            nothing
        end
    )
    @test row(3, UInt32[0x61, 0x20, 0x62, 0x00070020, 0x20]) == "a b"
    @test log == Any[(_pn_h(2), 2, 6, 13)]
    # a double-width character is read once; a character outside the BMP has its halves in the two cells
    @test row(0, UInt32[0x65e5, right | 0x65e5, 0x61]) == "日a"
    @test row(0, UInt32[0xd83d, right | 0xde00, 0x61]) == "\U0001F600a"
    @test row(4, UInt32[0x20, 0x20]) == ""
    @test row(5, UInt32[0x61]) == "" && isempty(log)          # outside the window: not read
    @test row(-1, UInt32[0x61]) == "" && isempty(log)
    @test row(0, nothing) === nothing && _pn_ball(ld) == _pn_err(5, "win_console_row/2")
end

@testset "a build without LIBEDIT_DEBUG has no such library" begin
    @test !LK.LIBEDIT_DEBUG
    @test LK.winconsole4pl_extension === ()
    @test !LK._is_static_extension("winconsole4pl", LK.static_extensions)
end

@testset "process.c win_create_process: a job that refuses breaking away (clib 4501cd6)" begin
    breakaway = LK.CREATE_BREAKAWAY_FROM_JOB
    seen = UInt32[]
    refuse(err) = (
        create_process=(exe, line, flags, env, cwd, si) ->
            (push!(seen, flags); flags & breakaway != 0 ? nothing : 7),
        get_last_error=() -> UInt32(err)
    )
    start(w, flags) = LK.win_create_process(
        w, UInt16[], UInt16[], flags, nothing, nothing, LK.StartupInfoW()
    )
    @test start(refuse(5), breakaway | UInt32(0x10)) == 7       # ERROR_ACCESS_DENIED: again without the flag
    @test seen == [breakaway | UInt32(0x10), UInt32(0x10)]
    empty!(seen)
    @test start(refuse(2), breakaway) === nothing               # another error: as it was
    @test seen == [breakaway]
end
