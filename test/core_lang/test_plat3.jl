# ORIGINAL: PLAT3/PLAT6's rows — pl-ntconsole.c of swipl-devel 18168e629eab (the pin) over a fake Win32 console (the seam of
# src/pl-ntconsole.jl), and the small platform names pl-gmp.c `isascii` (as `_gmp_isascii`) and pl-prologflag.c
# `set_win_file_access_check` / `get_win_file_access_check` (the O_XOS branch). The files are compiled upstream only for Windows;
# swipl on Linux cannot be asked, so every testset names the C lines it follows and the expected values are hand-written from them
# (convention of test_locgap1.jl and test_plat1.jl).
# test/core_lang/test_plat3.jl — on every term type:
#   * send_ansi / flush_ansi (pl-ntconsole.c:99-159): the flush at 255 buffered units, at a newline only on SIO_LBUF, a surrogate lead
#     at 255 and at 256, the truncation to 16 bits, WriteConsoleW or WriteFile, the partial-write loop, a failed write;
#   * set_ansi_attributes, rlc_need_arg, put_ansi (:166-346): the escape machine, the foreground and background tables for 30-39 and
#     40-49 (the odd/>= 4/{2,3,6,7} rules, 38 and 48 included), the default colours from `def_attr`, reset, intensity, `ESC [ m`, the
#     negative-number path, more than ten arguments, an unknown final byte, `ESC ESC`, a failed GetConsoleScreenBufferInfo;
#   * write_ansi, close_ansi, control_ansi (:349-417): vt passthrough, SIO_NBUF, an error answer, the magic, the five operations;
#   * Sread_win32_console (:433-476): the cooked read, the raw read (mode bits cleared and restored, the buffer zeroed), the zero-read
#     hack, a failed read, a refused SetConsoleMode;
#   * wrap_console, init_output, win_isconsole, PL_w32_wrap_ansi_console, win32_console_size (:480-594);
#   * the seam's default refuses each of its 9 Win32 calls by name;
#   * `_gmp_isascii` (pl-gmp.c:388-394) and the two `win_file_access_check` handlers (pl-prologflag.c:1028-1062).
# NOT HERE: `Message` (USE_MESSAGE, a modal MessageBox: PLATFORM) and `mp_test_alloc` (an O_DEBUG self-test of the C allocator: PLATFORM).
# Mutation-tested by tools/mutants/PLAT1.py.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const _D3 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A scripted Win32 console: a log of the calls, the units written, what the modes, the screen buffer and the reads answer."
mutable struct FakeConsole <: LK.console_api
    log::Vector{Any}
    written::Vector{UInt16}
    chunk::Int                              # the most units one write call accepts (0: all)
    failwrite::Bool
    failafter::Int                          # the write calls that succeed before every one fails (-1: no limit)
    info::Union{Nothing, LK.console_screen_buffer_info}
    modes::Dict{UInt, Int}                  # GetConsoleMode answers; a handle with no entry is no console
    setmode_ok::Bool
    reads::Vector{Any}                      # `nothing` (the read fails) or `(units stored, units reported)`
    std::Dict{Int, UInt}
    winerror::Union{Nothing, String}
    infos::Dict{UInt, Union{Nothing, LK.console_screen_buffer_info}}   # a per-handle answer of GetConsoleScreenBufferInfo; a handle with no entry gets `info`
end
FakeConsole() = FakeConsole(
    Any[], UInt16[], 0, false, -1, LK.console_screen_buffer_info(0x0024, 80, 300),
    Dict{UInt, Int}(), true, Any[], Dict{Int, UInt}(),
    nothing, Dict{UInt, Union{Nothing, LK.console_screen_buffer_info}}()
)
function _nc_write(
    a::FakeConsole, kind::Symbol, h::UInt, buf::Vector{UInt16}, from::Int, n::Int
)
    push!(a.log, (kind, h, from, n))
    a.failwrite && return nothing
    if a.failafter == 0
        return nothing
    elseif a.failafter > 0
        a.failafter -= 1
    end
    k = a.chunk > 0 ? min(n, a.chunk) : n
    append!(a.written, buf[(from + 1):(from + k)])
    return k
end
LK.WriteConsoleW(a::FakeConsole, h::UInt, buf::Vector{UInt16}, from::Int, n::Int) =
    _nc_write(a, :WriteConsoleW, h, buf, from, n)
LK.WriteFile(a::FakeConsole, h::UInt, buf::Vector{UInt16}, from::Int, n::Int) =
    _nc_write(a, :WriteFile, h, buf, from, n)
LK.GetConsoleScreenBufferInfo(a::FakeConsole, h::UInt) =
    (push!(a.log, (:info, h)); haskey(a.infos, h) ? a.infos[h] : a.info)
LK.SetConsoleTextAttribute(a::FakeConsole, h::UInt, attr::Int) =
    (push!(a.log, (:attr, h, attr)); nothing)
LK.GetConsoleMode(a::FakeConsole, h::UInt) =
    (push!(a.log, (:getmode, h)); get(a.modes, h, nothing))
function LK.SetConsoleMode(a::FakeConsole, h::UInt, mode::Int)
    push!(a.log, (:setmode, h, mode))
    a.setmode_ok || return false
    a.modes[h] = mode
    return true
end
function LK.ReadConsoleW(a::FakeConsole, h::UInt, buf::Vector{UInt16})
    push!(a.log, (:read, h, length(buf), count(!=(0), buf)))
    r = popfirst!(a.reads)
    r === nothing && return nothing
    units, reported = r
    buf[1:length(units)] .= units
    return reported
end
LK.GetStdHandle(a::FakeConsole, which::Int) = (push!(a.log, (:std, which)); a.std[which])
LK.WinError(a::FakeConsole) = (push!(a.log, (:winerror,)); a.winerror)

_nc_writes(api) = [e for e in api.log if e[1] in (:WriteConsoleW, :WriteFile)]
_nc_attrs(api) = [e[3] for e in api.log if e[1] == :attr]
_nc_units(str) = UInt16.(codeunits(str))                                   # ASCII only
"A console `ansi_stream` of handle `handle`, default attributes `def_attr`, over a stream with `flags`."
function _nc_as(api; flags=UInt32(0), handle=UInt(5), file=false, def_attr=0x0053)
    s = LK.ansi_iostream(flags)
    as = LK.ansi_stream(s)
    as.hConsole = handle
    as.handletype = file ? LK.HDL_FILE : LK.HDL_CONSOLE
    as.def_attr = def_attr
    return as
end
_nc_put(api, as, str) = [LK.put_ansi(api, as, Int(c)) for c in str]
function _nc_state(api)
    sin = LK.ansi_iostream(
        LK.SIO_FILE;
        handle=0,
        functions=LK.console_functions(;
            read=:r0, write=:w0, close=:c0, control=:k0, seek=:s0
        )
    )
    sout = LK.ansi_iostream(LK.SIO_FILE; handle=1)
    serr = LK.ansi_iostream(LK.SIO_FILE; handle=2)
    return LK.console_state(api, sin, sout, serr)
end
"A console state whose three handles 10, 11, 12 are consoles that accept any mode."
function _nc_console_state(api)
    api.std = Dict(
        LK.STD_INPUT_HANDLE => UInt(10),
        LK.STD_OUTPUT_HANDLE => UInt(11),
        LK.STD_ERROR_HANDLE => UInt(12)
    )
    api.modes = Dict(UInt(10) => 3, UInt(11) => 3, UInt(12) => 3)
    return _nc_state(api)
end
_nc_ld() = LK.PL_local_data{_D3}(LK.PL_global_data{_D3}())

@testset "constants and records (pl-ntconsole.c:45-79)" begin
    @test LK.ANSI_MAGIC == 0x734ab9de && LK.ANSI_BUFFER_SIZE == 256 &&
        LK.ANSI_MAX_ARGC == 10
    @test (LK.CMD_INITIAL, LK.CMD_ESC, LK.CMD_ANSI) == (0, 1, 2) &&
        (LK.HDL_CONSOLE, LK.HDL_FILE) == (0, 1)
    @test LK.ENABLE_VIRTUAL_TERMINAL_PROCESSING == 0x0004                         # :45-47
    # <wincon.h>: the flag values the tables below build on
    @test (
        LK.FOREGROUND_BLUE, LK.FOREGROUND_GREEN, LK.FOREGROUND_RED, LK.FOREGROUND_INTENSITY
    ) == (0x1, 0x2, 0x4, 0x8)
    @test (LK.BACKGROUND_BLUE, LK.BACKGROUND_GREEN, LK.BACKGROUND_RED) == (0x10, 0x20, 0x40)
    @test LK.FG_MASK == 0x7 && LK.BG_MASK == 0x70                                  # :162-163
    @test (LK.STD_INPUT_HANDLE, LK.STD_OUTPUT_HANDLE, LK.STD_ERROR_HANDLE) ==
        (-10, -11, -12)
    @test LK.INVALID_HANDLE_VALUE == typemax(UInt)
    s = LK.ansi_iostream(UInt32(0))
    as = LK.ansi_stream(s)                                                        # the C's memset(as, 0, ...)
    @test as.magic == 0 && as.hConsole == 0 && as.pStream === s &&
        as.saved_handle === nothing
    @test length(as.buffer) == 256 && as.buffered == 0 && length(as.argv) == 10 &&
        as.argc == 0 && as.argstat == 0
    @test as.cmdstat == LK.CMD_INITIAL && as.def_attr == 0 &&
        as.handletype == LK.HDL_CONSOLE && !as.vt_passthrough
    api = FakeConsole()
    sin = LK.ansi_iostream(UInt32(0))
    sout = LK.ansi_iostream(UInt32(0))
    serr = LK.ansi_iostream(UInt32(0))
    cs = LK.console_state(api, sin, sout, serr)
    @test cs.api === api && cs.Sinput === sin && cs.Soutput === sout &&
        cs.Serror === serr && cs.Suser_input === sin
    @test !cs.tty_control && cs.con_functions == LK.console_functions() &&
        cs.saved_functions == LK.console_functions()
    @test LK.console_state(api, sin, sout, serr; user_input=nothing).Suser_input === nothing
end

@testset "send_ansi and flush_ansi (pl-ntconsole.c:99-159)" begin
    # a unit is buffered; no write below ANSI_BUFFER_SIZE-1 = 255 buffered units (:152)
    api = FakeConsole()
    as = _nc_as(api)
    for _ in 1:254
        @test LK.send_ansi(api, as, Int('a')) == 0
    end
    @test isempty(api.log) && as.buffered == 254
    @test LK.send_ansi(api, as, Int('a')) == 0                                    # the 255th unit flushes
    @test _nc_writes(api) == [(:WriteConsoleW, UInt(5), 0, 255)]
    @test api.written == fill(UInt16('a'), 255) && as.buffered == 0
    # a surrogate lead flushes only at 256 buffered units (:147-148)
    api = FakeConsole()
    as = _nc_as(api)
    as.buffered = 254
    @test LK.send_ansi(api, as, Int(0xD83D)) == 0
    @test isempty(api.log) && as.buffered == 255 && as.buffer[255] == 0xD83D
    @test LK.send_ansi(api, as, Int(0xD83D)) == 0                                      # buffered is now 256: flushed
    @test _nc_writes(api) == [(:WriteConsoleW, UInt(5), 0, 256)] && as.buffered == 0 &&
        api.written[256] == 0xD83D
    # a trail (not a lead) flushes at 255 (:150)
    api = FakeConsole()
    as = _nc_as(api)
    as.buffered = 254
    @test LK.send_ansi(api, as, Int(0xDC00)) == 0
    @test _nc_writes(api) == [(:WriteConsoleW, UInt(5), 0, 255)]
    # a newline flushes only a line-buffered stream (:150-151)
    api = FakeConsole()
    as = _nc_as(api; flags=LK.SIO_LBUF)
    @test LK.send_ansi(api, as, Int('a')) == 0 && isempty(api.log)
    @test LK.send_ansi(api, as, Int('\n')) == 0
    @test _nc_writes(api) == [(:WriteConsoleW, UInt(5), 0, 2)] &&
        api.written == UInt16[0x61, 0x0a]
    api = FakeConsole()
    as = _nc_as(api; flags=LK.SIO_NBUF)
    @test LK.send_ansi(api, as, Int('\n')) == 0 && isempty(api.log) && as.buffered == 1
    # the unit is a 16-bit wchar_t: 0x1F600 is stored as 0xF600 and is no surrogate lead
    api = FakeConsole()
    as = _nc_as(api)
    @test LK.send_ansi(api, as, Int(0x1F600)) == 0
    @test as.buffer[1] == 0xF600 && as.buffered == 1
    # a failed write: -1 and the buffer is emptied (:121-125)
    api = FakeConsole()
    as = _nc_as(api)
    api.failwrite = true
    as.buffered = 254
    @test LK.send_ansi(api, as, Int('a')) == -1
    @test as.buffered == 0
    # flush_ansi: a file handle goes to WriteFile (:111-117); an empty buffer calls nothing
    api = FakeConsole()
    as = _nc_as(api; file=true)
    for c in "abc"
        LK.send_ansi(api, as, Int(c))
    end
    @test LK.flush_ansi(api, as) == 0
    @test _nc_writes(api) == [(:WriteFile, UInt(5), 0, 3)] &&
        api.written == _nc_units("abc") && as.buffered == 0
    empty!(api.log)
    @test LK.flush_ansi(api, as) == 0 && isempty(api.log)
    # a partial write: the loop goes on from `written` with `buffered-written` units (:103-108)
    api = FakeConsole()
    as = _nc_as(api)
    api.chunk = 2
    for c in "abcde"
        LK.send_ansi(api, as, Int(c))
    end
    @test LK.flush_ansi(api, as) == 0
    @test _nc_writes(api) == [
        (:WriteConsoleW, UInt(5), 0, 5),
        (:WriteConsoleW, UInt(5), 2, 3),
        (:WriteConsoleW, UInt(5), 4, 1)
    ]
    @test api.written == _nc_units("abcde") && as.buffered == 0
    # the second chunk fails: -1, the buffer is emptied, the first chunk was written
    api = FakeConsole()
    as = _nc_as(api)
    api.chunk = 2
    api.failafter = 1
    for c in "abcde"
        LK.send_ansi(api, as, Int(c))
    end
    @test LK.flush_ansi(api, as) == -1 && as.buffered == 0
    @test _nc_writes(api) ==
          [(:WriteConsoleW, UInt(5), 0, 5), (:WriteConsoleW, UInt(5), 2, 3)] &&
        api.written == _nc_units("ab")
end

@testset "rlc_need_arg (pl-ntconsole.c:227-232)" begin
    api = FakeConsole()
    as = _nc_as(api)
    LK.rlc_need_arg(as, 1, 5)
    @test as.argc == 1 && as.argv[1] == 5                                         # argv[arg-1] = def; argc = arg
    LK.rlc_need_arg(as, 1, 9)
    @test as.argc == 1 && as.argv[1] == 5                                         # argc >= arg: untouched
    LK.rlc_need_arg(as, 3, 9)
    @test as.argc == 3 && as.argv[3] == 9 && as.argv[2] == 0 && as.argv[1] == 5
    LK.rlc_need_arg(as, 2, 8)
    @test as.argc == 3 && as.argv[2] == 0
end

@testset "set_ansi_attributes and put_ansi: colours (pl-ntconsole.c:166-223, 236-346)" begin
    # the screen buffer's attributes are 0x24 (background green 0x20, foreground red 0x04); the defaults are 0x53 (background
    # blue 0x10 + red 0x40, foreground blue 0x01 + green 0x02)
    fgbits = (0x0, 0x4, 0x2, 0x6, 0x1, 0x5, 0x3, 0x7, 0x1, 0x3)                   # fg 0..9: odd -> RED, >= 4 -> BLUE, {2,3,6,7} -> GREEN, 9 -> def & 7
    bgbits = (0x00, 0x40, 0x20, 0x60, 0x10, 0x50, 0x30, 0x70, 0x10, 0x50)         # bg 0..9, 9 -> def & 0x70
    for k in 0:9
        api = FakeConsole()
        as = _nc_as(api)
        @test all(==(0), _nc_put(api, as, "\e[$(30 + k)m"))
        want = 0x20 | fgbits[k + 1]                                               # attr &= ~FG_MASK: 0x24 -> 0x20
        @test _nc_attrs(api) == (want == 0x24 ? Int[] : Int[want])                # equal to the current attributes: no call
        @test as.cmdstat == LK.CMD_INITIAL && as.argc == 1 && as.argv[1] == 30 + k
        api = FakeConsole()
        as = _nc_as(api)
        @test all(==(0), _nc_put(api, as, "\e[$(40 + k)m"))
        want = 0x04 | bgbits[k + 1]                                               # attr &= ~BG_MASK: 0x24 -> 0x04
        @test _nc_attrs(api) == (want == 0x24 ? Int[] : Int[want])
    end
    # spot values written out: 31 leaves the attributes as they are (0x24), 32 -> 0x22, 33 -> 0x26, 37 -> 0x27, 38 -> 0x21, 39 -> 0x23
    for (arg, want) in (
        (32, 0x22),
        (33, 0x26),
        (37, 0x27),
        (38, 0x21),
        (39, 0x23),
        (42, nothing),
        (43, 0x64),
        (47, 0x74),
        (48, 0x14),
        (49, 0x54)
    )
        api = FakeConsole()
        as = _nc_as(api)
        _nc_put(api, as, "\e[$(arg)m")
        @test _nc_attrs(api) == (want === nothing ? Int[] : Int[want])
    end
    # the edges of the two ranges (:26 `>= 30 && <= 39`, :41 `>= 40 && <= 49`): 21 and 23 mean nothing here, 28, 29 and 50 are outside both
    # (the attributes stay 0x24, no call), 30 and 40 are the first colour of each range (0x20 and 0x04)
    for (arg, want) in (
        (21, nothing),
        (23, nothing),
        (28, nothing),
        (29, nothing),
        (30, 0x20),
        (40, 0x04),
        (50, nothing),
        (-1, nothing)
    )
        api = FakeConsole()
        as = _nc_as(api)
        @test all(==(0), _nc_put(api, as, "\e[$(arg)m"))
        @test _nc_attrs(api) == (want === nothing ? Int[] : Int[want])
        @test !any(e -> e[1] == :WriteConsoleW, api.log)
    end
    # 1: intensity on; 22: off; 0: the defaults; 1;32: both in order
    api = FakeConsole()
    as = _nc_as(api)
    _nc_put(api, as, "\e[1m")
    @test _nc_attrs(api) == [0x2C]
    api = FakeConsole()
    as = _nc_as(api)
    _nc_put(api, as, "\e[1;22m")
    @test _nc_attrs(api) == Int[]                                                 # 0x24 -> 0x2C -> 0x24: the end result is the start
    api = FakeConsole()
    as = _nc_as(api)
    api.info = LK.console_screen_buffer_info(0x002C, 80, 300)
    _nc_put(api, as, "\e[22m")
    @test _nc_attrs(api) == [0x24]
    api = FakeConsole()
    as = _nc_as(api)
    _nc_put(api, as, "\e[1;32m")
    @test _nc_attrs(api) == [0x2A] && as.argc == 2 && as.argv[1:2] == [1, 32]
    api = FakeConsole()
    as = _nc_as(api)
    _nc_put(api, as, "\e[0m")
    @test _nc_attrs(api) == [0x53]
    # `ESC [ m` has no argument: rlc_need_arg(1, 0) makes it a reset (:336-337); a stale argv[0] is overwritten
    api = FakeConsole()
    as = _nc_as(api)
    as.argv .= 99
    _nc_put(api, as, "\e[m")
    @test _nc_attrs(api) == [0x53] && as.argc == 1 && as.argv[1] == 0
    # text before an attribute call is flushed first (:216-217), text after it is buffered
    api = FakeConsole()
    as = _nc_as(api)
    @test all(==(0), _nc_put(api, as, "ab\e[32mcd"))
    @test api.log ==
        [(:info, UInt(5)), (:WriteConsoleW, UInt(5), 0, 2), (:attr, UInt(5), 0x22)]
    @test api.written == _nc_units("ab") && as.buffered == 2 &&
        as.buffer[1:2] == _nc_units("cd")
    # attributes left as they were: no flush, the text stays buffered
    api = FakeConsole()
    as = _nc_as(api)
    _nc_put(api, as, "ab\e[31m")
    @test api.log == [(:info, UInt(5))] && as.buffered == 2
    # GetConsoleScreenBufferInfo fails: nothing is done, the machine is back in its initial state
    api = FakeConsole()
    as = _nc_as(api)
    api.info = nothing
    _nc_put(api, as, "ab\e[32m")
    @test api.log == [(:info, UInt(5))] && as.buffered == 2 && as.cmdstat == LK.CMD_INITIAL
end

@testset "put_ansi: the escape machine (pl-ntconsole.c:236-346)" begin
    # a plain unit is buffered
    api = FakeConsole()
    as = _nc_as(api)
    @test LK.put_ansi(api, as, Int('x')) == 0
    @test as.buffered == 1 && as.buffer[1] == 0x78 && as.cmdstat == LK.CMD_INITIAL
    # ESC: the state moves, nothing is buffered
    @test LK.put_ansi(api, as, 27) == 0 && as.cmdstat == LK.CMD_ESC && as.buffered == 1
    # ESC then not '[': back to the initial state, that unit is eaten (:263-266)
    @test LK.put_ansi(api, as, Int('x')) == 0
    @test as.cmdstat == LK.CMD_INITIAL && as.buffered == 1
    # ESC ESC [ 3 1 m: the second ESC ends the sequence and is eaten; "[31m" is text
    api = FakeConsole()
    as = _nc_as(api)
    @test all(==(0), _nc_put(api, as, "\e\e[31m"))
    @test as.buffered == 4 && as.buffer[1:4] == _nc_units("[31m") && isempty(api.log)
    # ESC [ resets the arguments (:268-271)
    api = FakeConsole()
    as = _nc_as(api)
    as.argc = 5
    as.argstat = 1
    _nc_put(api, as, "\e[")
    @test as.cmdstat == LK.CMD_ANSI && as.argc == 0 && as.argstat == 0
    # ';' keeps the machine in CMD_ANSI (:297-299)
    api = FakeConsole()
    as = _nc_as(api)
    _nc_put(api, as, "\e[1;")
    @test as.cmdstat == LK.CMD_ANSI && as.argc == 1 && as.argv[1] == 1 && isempty(api.log)
    # the number is closed with `argstat = 0` (:296, C `as->argstat = 0` after `as->argc++`), and the `;` itself answers 0 (:141, `return 0`)
    api = FakeConsole()
    as = _nc_as(api)
    @test _nc_put(api, as, "\e[1") == [0, 0, 0]
    @test as.argstat == 1                                                         # a number is open
    @test LK.put_ansi(api, as, Int(';')) == 0
    @test as.argstat == 0 && as.argc == 1 && as.cmdstat == LK.CMD_ANSI
    # a stale argv[2] (7): the digit after the ';' starts a NEW number (argstat 0: argv[1] = 5), it does not extend the stale one (7*10+5)
    api = FakeConsole()
    as = _nc_as(api)
    as.argv[2] = 7
    @test all(==(0), _nc_put(api, as, "\e[1;5"))
    @test as.argv[2] == 5 && as.argc == 1 && as.argstat == 1
    @test LK.put_ansi(api, as, Int('x')) == 0                                     # any other final byte closes it
    @test as.argc == 2 && as.argv[1:2] == [1, 5] && as.cmdstat == LK.CMD_INITIAL &&
        isempty(api.log)
    # a stale argv[2] and a '-' after the ';': argstat is 0 again, so '-' is a sign (argstat -1); the digit then extends the stale 7: 75, signed -75
    api = FakeConsole()
    as = _nc_as(api)
    as.argv[2] = 7
    @test all(==(0), _nc_put(api, as, "\e[1;-5"))
    @test as.argstat == -1 && as.argv[2] == 75
    @test LK.put_ansi(api, as, Int('x')) == 0
    @test as.argc == 2 && as.argv[1:2] == [1, -75] && as.cmdstat == LK.CMD_INITIAL
    # digits make a number (:277-285): 12 then ';' then 3
    api = FakeConsole()
    as = _nc_as(api)
    _nc_put(api, as, "\e[12;3x")
    @test as.argc == 2 && as.argv[1:2] == [12, 3] && as.cmdstat == LK.CMD_INITIAL &&
        isempty(api.log)
    # an unknown final byte is eaten and the state is initial again (nothing buffered, no attribute call)
    api = FakeConsole()
    as = _nc_as(api)
    @test all(==(0), _nc_put(api, as, "\e[2J"))
    @test as.cmdstat == LK.CMD_INITIAL && as.buffered == 0 && as.argc == 1 &&
        as.argv[1] == 2 && isempty(api.log)
    # a negative number: '-' only with no digit yet; the digit after it takes the else branch (:277-285, argstat is -1, not 0), so it
    # is built on the stale argv[0]: 0*10+5 then *-1; with a stale 7 it is 7*10+5 = 75 then -75
    api = FakeConsole()
    as = _nc_as(api)
    _nc_put(api, as, "\e[-5m")
    @test as.argc == 1 && as.argv[1] == -5 && _nc_attrs(api) == Int[]
    api = FakeConsole()
    as = _nc_as(api)
    as.argv[1] = 7
    _nc_put(api, as, "\e[-5m")
    @test as.argc == 1 && as.argv[1] == -75
    # a '-' after a digit is no sign: it ends the number (argstat 1) and, not being ';' or 'm', the sequence
    api = FakeConsole()
    as = _nc_as(api)
    _nc_put(api, as, "\e[5-")
    @test as.cmdstat == LK.CMD_INITIAL && as.argc == 1 && as.argv[1] == 5
    # more than ten arguments: argc stops at ANSI_MAX_ARGC-1 = 9, the tenth and later land in argv[9] and are not counted (:290-292)
    api = FakeConsole()
    as = _nc_as(api)
    _nc_put(api, as, "\e[1;2;3;4;5;6;7;8;9;10;11m")
    @test as.argc == 9 && as.argv[1:9] == collect(1:9) && as.argv[10] == 11
    @test _nc_attrs(api) == [0x2C]                                                # only the 1 among the nine counted ones means something
    # a failed flush inside send_ansi is the answer of put_ansi (:241)
    api = FakeConsole()
    as = _nc_as(api)
    as.buffered = 254
    api.failwrite = true
    @test LK.put_ansi(api, as, Int('a')) == -1
end

@testset "write_ansi (pl-ntconsole.c:349-366)" begin
    # not passthrough: the units go through the escape machine; the answer is bytes (2 per unit)
    api = FakeConsole()
    as = _nc_as(api)
    @test LK.write_ansi(api, as, _nc_units("ab\e[32mc")) == 16
    @test as.buffered == 1 && api.written == _nc_units("ab") && _nc_attrs(api) == [0x22]
    # passthrough: the escape goes through as text, no attribute call, no GetConsoleScreenBufferInfo
    api = FakeConsole()
    as = _nc_as(api)
    as.vt_passthrough = true
    @test LK.write_ansi(api, as, _nc_units("\e[31m")) == 10
    @test as.buffered == 5 && as.buffer[1] == 27 && isempty(api.log)
    # SIO_NBUF flushes at the end; no NBUF: it does not
    api = FakeConsole()
    as = _nc_as(api; flags=LK.SIO_NBUF)
    @test LK.write_ansi(api, as, _nc_units("ab")) == 4
    @test _nc_writes(api) == [(:WriteConsoleW, UInt(5), 0, 2)] && as.buffered == 0
    api = FakeConsole()
    as = _nc_as(api; flags=LK.SIO_LBUF)
    @test LK.write_ansi(api, as, _nc_units("ab")) == 4 && isempty(api.log)
    # an empty write answers 0 and flushes nothing (an empty buffer calls no write)
    api = FakeConsole()
    as = _nc_as(api; flags=LK.SIO_NBUF)
    @test LK.write_ansi(api, as, UInt16[]) == 0 && isempty(api.log)
    # an error of a unit stops the loop: -1, the later units are not taken
    api = FakeConsole()
    as = _nc_as(api)
    as.buffered = 254
    api.failwrite = true
    @test LK.write_ansi(api, as, _nc_units("ab")) == -1
    @test as.buffered == 0 && length(api.log) == 1
    # the flush after the loop does not decide the answer (:360-361)
    api = FakeConsole()
    as = _nc_as(api; flags=LK.SIO_NBUF)
    api.failwrite = true
    @test LK.write_ansi(api, as, _nc_units("a")) == 2
end

@testset "close_ansi (pl-ntconsole.c:370-382)" begin
    api = FakeConsole()
    cs = _nc_state(api)
    cs.saved_functions = LK.console_functions(; read=:oldread)
    s = LK.ansi_iostream(UInt32(0); functions=LK.console_functions(; write=:write_ansi))
    as = LK.ansi_stream(s)
    as.saved_handle = 2
    s.handle = as
    as.magic = LK.ANSI_MAGIC
    @test LK.close_ansi(cs, as) == 0
    @test s.functions == LK.console_functions(; read=:oldread) && s.handle == 2
    # another magic: -1, the stream is left as it was
    s = LK.ansi_iostream(UInt32(0); functions=LK.console_functions(; write=:write_ansi))
    as = LK.ansi_stream(s)
    as.saved_handle = 2
    s.handle = as
    as.magic = LK.ANSI_MAGIC + 1
    @test LK.close_ansi(cs, as) == -1
    @test s.functions == LK.console_functions(; write=:write_ansi) && s.handle === as
    # a stream wrapped by wrap_console has magic 0: -1, the stream stays wrapped
    s = LK.ansi_iostream(UInt32(0); handle=1)
    @test LK.wrap_console(api, UInt(7), s, LK.console_functions(; close=:close_ansi))
    as = s.handle
    @test as isa LK.ansi_stream && as.magic == 0
    @test LK.close_ansi(cs, as) == -1
    @test s.handle === as && s.functions == LK.console_functions(; close=:close_ansi)
end

@testset "control_ansi (pl-ntconsole.c:386-417)" begin
    # SIO_FLUSHOUTPUT (4): the answer of flush_ansi
    api = FakeConsole()
    as = _nc_as(api)
    LK.send_ansi(api, as, Int('a'))
    @test LK.control_ansi(api, as, 4) == (0, nothing)
    @test _nc_writes(api) == [(:WriteConsoleW, UInt(5), 0, 1)]
    LK.send_ansi(api, as, Int('a'))
    api.failwrite = true
    @test LK.control_ansi(api, as, 4) == (-1, nothing)
    # SIO_SETENCODING (3): refused
    api = FakeConsole()
    as = _nc_as(api)
    @test LK.control_ansi(api, as, 3) == (-1, nothing) && isempty(api.log)
    # SIO_LASTERROR (5): the text of WinError() or -1 (:398-406)
    api.winerror = "boom"
    @test LK.control_ansi(api, as, 5) == (0, "boom")
    api.winerror = nothing
    @test LK.control_ansi(api, as, 5) == (-1, nothing)
    # SIO_GETFILENO (2): the saved handle (0, 1 or 2); nothing flushed
    as.saved_handle = 2
    @test LK.control_ansi(api, as, 2) == (0, 2)
    as.saved_handle = 1
    @test LK.control_ansi(api, as, 2) == (0, 1)
    as.saved_handle = nothing
    @test LK.control_ansi(api, as, 2) == (0, 0)
    @test isempty(_nc_writes(api))
    # SIO_GETWINHANDLE (9): the console handle
    @test LK.control_ansi(api, as, 9) == (0, UInt(5))
    # any other operation: -1
    for op in (0, 1, 6, 7, 8, 10, 99, -1)
        @test LK.control_ansi(api, as, op) == (-1, nothing)
    end
end

@testset "Sread_win32_console (pl-ntconsole.c:433-476)" begin
    abc = (UInt16[0x61, 0x62, 0x63], 3)
    # cooked: the user input is not this stream, no mode is touched, the buffer is not zeroed; the answer is 2 bytes per unit
    api = FakeConsole()
    cs = _nc_state(api)
    as = _nc_as(api)
    api.modes[UInt(5)] = 0x0207
    push!(api.reads, abc)
    buf = fill(UInt16(0x58), 8)
    @test LK.Sread_win32_console(cs, as, buf) == 6
    @test api.log == [(:read, UInt(5), 8, 8)] && buf[1:3] == UInt16[0x61, 0x62, 0x63] &&
        buf[4] == 0x58
    # raw (Suser_input's handle is this stream and its ttymode is PL_RAWTTY): ENABLE_LINE_INPUT (2) and ENABLE_ECHO_INPUT (4) are
    # cleared for the read, the buffer is zeroed first, the mode is put back after (:437-443, 458-460)
    api = FakeConsole()
    cs = _nc_state(api)
    as = _nc_as(api)
    api.modes[UInt(5)] = 0x0207
    cs.Suser_input.handle = as
    cs.Suser_input.ttymode = LK.PL_RAWTTY
    push!(api.reads, abc)
    buf = fill(UInt16(0x58), 8)
    @test LK.Sread_win32_console(cs, as, buf) == 6
    @test api.log == [
        (:getmode, UInt(5)),
        (:setmode, UInt(5), 0x0201),
        (:read, UInt(5), 8, 0),
        (:setmode, UInt(5), 0x0207)
    ]
    @test buf == UInt16[0x61, 0x62, 0x63, 0, 0, 0, 0, 0] && api.modes[UInt(5)] == 0x0207
    # raw and the console answers 0 units although it left some: the units up to the first 0 are the answer (:447-454)
    api = FakeConsole()
    cs = _nc_state(api)
    as = _nc_as(api)
    api.modes[UInt(5)] = 0x0207
    cs.Suser_input.handle = as
    cs.Suser_input.ttymode = LK.PL_RAWTTY
    push!(api.reads, (UInt16[0x61, 0x62, 0x63], 0))
    @test LK.Sread_win32_console(cs, as, fill(UInt16(0x58), 8)) == 6
    push!(api.reads, (fill(UInt16(0x41), 8), 0))                                  # no 0 in the whole buffer: all 8 units
    @test LK.Sread_win32_console(cs, as, fill(UInt16(0x58), 8)) == 16
    push!(api.reads, (UInt16[], 0))                                               # nothing left: 0
    @test LK.Sread_win32_console(cs, as, fill(UInt16(0x58), 8)) == 0
    # not raw: a read of 0 units is 0 (no hack) and the buffer is not searched
    api = FakeConsole()
    cs = _nc_state(api)
    as = _nc_as(api)
    push!(api.reads, (UInt16[0x61, 0x62, 0x63], 0))
    @test LK.Sread_win32_console(cs, as, fill(UInt16(0x58), 8)) == 0
    # a failed read: -1; raw restores the mode (:469-471), cooked touches none
    api = FakeConsole()
    cs = _nc_state(api)
    as = _nc_as(api)
    api.modes[UInt(5)] = 0x0207
    cs.Suser_input.handle = as
    cs.Suser_input.ttymode = LK.PL_RAWTTY
    push!(api.reads, nothing)
    @test LK.Sread_win32_console(cs, as, fill(UInt16(0x58), 8)) == -1
    @test api.log[end] == (:setmode, UInt(5), 0x0207) && api.modes[UInt(5)] == 0x0207
    api = FakeConsole()
    cs = _nc_state(api)
    as = _nc_as(api)
    push!(api.reads, nothing)
    @test LK.Sread_win32_console(cs, as, fill(UInt16(0x58), 8)) == -1
    @test api.log == [(:read, UInt(5), 8, 8)]
    # raw wanted but SetConsoleMode refuses: not raw, the buffer is not zeroed and the mode is not restored
    api = FakeConsole()
    cs = _nc_state(api)
    as = _nc_as(api)
    api.modes[UInt(5)] = 0x0207
    api.setmode_ok = false
    cs.Suser_input.handle = as
    cs.Suser_input.ttymode = LK.PL_RAWTTY
    push!(api.reads, abc)
    @test LK.Sread_win32_console(cs, as, fill(UInt16(0x58), 8)) == 6
    @test api.log ==
        [(:getmode, UInt(5)), (:setmode, UInt(5), 0x0201), (:read, UInt(5), 8, 8)]
    # raw wanted but GetConsoleMode fails (no mode): not raw, no SetConsoleMode
    api = FakeConsole()
    cs = _nc_state(api)
    as = _nc_as(api)
    cs.Suser_input.handle = as
    cs.Suser_input.ttymode = LK.PL_RAWTTY
    push!(api.reads, abc)
    @test LK.Sread_win32_console(cs, as, fill(UInt16(0x58), 8)) == 6
    @test api.log == [(:getmode, UInt(5)), (:read, UInt(5), 8, 8)]
    # the tty mode is not raw, the user input has no stream, or another handle: cooked
    for variant in 1:3
        api = FakeConsole()
        cs = _nc_state(api)
        as = _nc_as(api)
        api.modes[UInt(5)] = 0x0207
        if variant == 1
            cs.Suser_input.handle = as
            cs.Suser_input.ttymode = 0
        elseif variant == 2
            cs.Suser_input = nothing
        else
            cs.Suser_input.handle = 1
            cs.Suser_input.ttymode = LK.PL_RAWTTY
        end
        push!(api.reads, abc)
        @test LK.Sread_win32_console(cs, as, fill(UInt16(0x58), 8)) == 6
        @test api.log == [(:read, UInt(5), 8, 8)]
    end
end

@testset "wrap_console (pl-ntconsole.c:480-502)" begin
    funcs = LK.console_functions(; read=:a, write=:b, close=:c, control=:d)
    # a console handle (GetConsoleMode answers, even with mode 0)
    api = FakeConsole()
    api.modes[UInt(7)] = 0
    s = LK.ansi_iostream(
        LK.SIO_FILE | LK.SIO_LBUF;
        handle=41,
        functions=LK.console_functions(; read=:old),
        encoding=LK.ENC_UTF8
    )
    @test LK.wrap_console(api, UInt(7), s, funcs)
    as = s.handle
    @test as isa LK.ansi_stream && as.handletype == LK.HDL_CONSOLE &&
        as.hConsole == UInt(7) && as.pStream === s
    @test as.saved_handle == 41 && as.magic == 0 && as.buffered == 0 && !as.vt_passthrough
    @test s.encoding == LK.ENC_WCHAR && s.functions == funcs && s.flags == LK.SIO_LBUF         # SIO_FILE cleared, the rest kept
    # a file handle (GetConsoleMode fails)
    api = FakeConsole()
    s = LK.ansi_iostream(UInt32(0); handle=1)
    @test LK.wrap_console(api, UInt(8), s, funcs)
    @test s.handle.handletype == LK.HDL_FILE && s.handle.hConsole == UInt(8) &&
        s.handle.saved_handle == 1
    @test api.log == [(:getmode, UInt(8))]
end

@testset "init_output and win_isconsole (pl-ntconsole.c:519-536)" begin
    # a console that accepts ENABLE_VIRTUAL_TERMINAL_PROCESSING: the default attributes are kept, the flag is set, passthrough
    api = FakeConsole()
    as = _nc_as(api)
    api.modes[UInt(5)] = 3
    LK.init_output(api, as, LK.console_screen_buffer_info(0x0047, 80, 300))
    @test as.def_attr == 0x47 && as.vt_passthrough
    @test api.log == [(:getmode, UInt(5)), (:setmode, UInt(5), 7)] &&
        api.modes[UInt(5)] == 7
    # an older Windows refuses the flag: no passthrough
    api = FakeConsole()
    as = _nc_as(api)
    api.modes[UInt(5)] = 3
    api.setmode_ok = false
    LK.init_output(api, as, LK.console_screen_buffer_info(0x0047, 80, 300))
    @test as.def_attr == 0x47 && !as.vt_passthrough &&
        api.log == [(:getmode, UInt(5)), (:setmode, UInt(5), 7)]
    # a file handle: the default attributes only, no mode call
    api = FakeConsole()
    as = _nc_as(api; file=true)
    api.modes[UInt(5)] = 3
    LK.init_output(api, as, LK.console_screen_buffer_info(0x0047, 80, 300))
    @test as.def_attr == 0x47 && !as.vt_passthrough && isempty(api.log)
    # a console handle that answers no mode: no SetConsoleMode
    api = FakeConsole()
    as = _nc_as(api)
    LK.init_output(api, as, LK.console_screen_buffer_info(0x0047, 80, 300))
    @test !as.vt_passthrough && api.log == [(:getmode, UInt(5))]
    # win_isconsole is whether GetConsoleMode answers: mode 0 is an answer
    api = FakeConsole()
    api.modes[UInt(1)] = 0
    api.modes[UInt(2)] = 0x0207
    @test LK.win_isconsole(api, UInt(1)) && LK.win_isconsole(api, UInt(2)) &&
        !LK.win_isconsole(api, UInt(3))
end

@testset "PL_w32_wrap_ansi_console and win32_console_size (pl-ntconsole.c:539-594)" begin
    api = FakeConsole()
    cs = _nc_console_state(api)
    api.info = LK.console_screen_buffer_info(0x0024, 80, 300)
    old = cs.Sinput.functions
    @test LK.PL_w32_wrap_ansi_console(cs)
    @test [e for e in api.log if e[1] == :std] == [(:std, -10), (:std, -11), (:std, -12)]
    @test cs.saved_functions == old
    want = LK.console_functions(;
        read=:Sread_win32_console,
        write=:write_ansi,
        close=:close_ansi,
        control=:control_ansi,
        seek=nothing
    )
    @test cs.con_functions == want && cs.tty_control
    for (s, h, saved) in ((cs.Sinput, 10, 0), (cs.Soutput, 11, 1), (cs.Serror, 12, 2))
        @test s.handle isa LK.ansi_stream && s.handle.hConsole == UInt(h) &&
            s.handle.saved_handle == saved
        @test s.handle.handletype == LK.HDL_CONSOLE && s.handle.pStream === s
        @test s.functions == want && s.encoding == LK.ENC_WCHAR && s.flags == UInt32(0)           # SIO_FILE cleared
    end
    # init_output ran for the output and the error stream only (:561-562)
    @test cs.Soutput.handle.def_attr == 0x24 && cs.Soutput.handle.vt_passthrough
    @test cs.Serror.handle.def_attr == 0x24 && cs.Serror.handle.vt_passthrough
    @test cs.Sinput.handle.def_attr == 0 && !cs.Sinput.handle.vt_passthrough
    @test [e for e in api.log if e[1] == :setmode] ==
        [(:setmode, UInt(11), 7), (:setmode, UInt(12), 7)]
    # win32_console_size: the screen buffer of the stream's console handle (dwSize.X, dwSize.Y)
    empty!(api.log)
    @test LK.win32_console_size(api, cs.Soutput) == (80, 300)
    @test api.log == [(:info, UInt(11))]
    @test LK._ntc_Swinhandle(api, cs.Serror) == UInt(12)
    # the size answers nothing for: no stream, a stream that is not wrapped, a NULL handle, a failed screen-buffer call
    @test LK.win32_console_size(api, nothing) === nothing
    @test LK._ntc_Swinhandle(api, LK.ansi_iostream(UInt32(0))) == UInt(0)
    @test LK.win32_console_size(api, LK.ansi_iostream(UInt32(0))) === nothing
    api2 = FakeConsole()
    s0 = LK.ansi_iostream(UInt32(0); handle=1)
    LK.wrap_console(api2, UInt(0), s0, want)
    @test LK.win32_console_size(api2, s0) === nothing && isempty(_nc_writes(api2)) &&
        !any(e -> e[1] == :info, api2.log)
    api.info = nothing
    @test LK.win32_console_size(api, cs.Soutput) === nothing
    # a stream whose control function is control_ansi but whose handle is no ansi_stream (an Int): no handle, so nothing (the
    # `h isa ansi_stream` test); control_ansi is never asked, so the fake logs no call
    api3 = FakeConsole()
    s1 = LK.ansi_iostream(
        UInt32(0); handle=1, functions=LK.console_functions(; control=:control_ansi)
    )
    @test LK._ntc_Swinhandle(api3, s1) == UInt(0)
    @test LK.win32_console_size(api3, s1) === nothing && isempty(api3.log)
    # the same stream with an ansi_stream handle answers its console handle (the row above is the other side of the test)
    s2 = LK.ansi_iostream(
        UInt32(0); functions=LK.console_functions(; control=:control_ansi)
    )
    s2.handle = _nc_as(api3; handle=UInt(9))
    @test LK._ntc_Swinhandle(api3, s2) == UInt(9)
    # a handle that is an ansi_stream but a stream whose control is another function: the C's fallback (no handle here), 0
    s3 = LK.ansi_iostream(UInt32(0); functions=LK.console_functions(; control=:other))
    s3.handle = _nc_as(api3; handle=UInt(9))
    @test LK._ntc_Swinhandle(api3, s3) == UInt(0)
end

@testset "PL_w32_wrap_ansi_console asks the OUTPUT handle for the screen buffer (pl-ntconsole.c:548, :564-565)" begin
    # the fake answers per handle: 10 (input), 11 (output), 12 (error) each have their own default attributes and size, so a call on
    # another handle shows in the default attributes of both output streams and in the log
    api = FakeConsole()
    cs = _nc_console_state(api)
    api.infos[UInt(10)] = LK.console_screen_buffer_info(0x0011, 10, 10)
    api.infos[UInt(11)] = LK.console_screen_buffer_info(0x0024, 80, 300)
    api.infos[UInt(12)] = LK.console_screen_buffer_info(0x0042, 120, 50)
    @test LK.PL_w32_wrap_ansi_console(cs)
    @test [e for e in api.log if e[1] == :info] == [(:info, UInt(11))]
    @test cs.Soutput.handle.def_attr == 0x24 && cs.Serror.handle.def_attr == 0x24 &&
        cs.Sinput.handle.def_attr == 0
    # each stream's own size is its own handle's (win32_console_size goes through the stream's handle)
    @test LK.win32_console_size(api, cs.Sinput) == (10, 10)
    @test LK.win32_console_size(api, cs.Soutput) == (80, 300)
    @test LK.win32_console_size(api, cs.Serror) == (120, 50)
    # the output handle is the one that must answer: 11 refused, 10 and 12 answering, the wrap is refused and nothing is wrapped
    api = FakeConsole()
    cs = _nc_console_state(api)
    api.infos[UInt(10)] = LK.console_screen_buffer_info(0x0011, 10, 10)
    api.infos[UInt(11)] = nothing
    api.infos[UInt(12)] = LK.console_screen_buffer_info(0x0042, 120, 50)
    @test !LK.PL_w32_wrap_ansi_console(cs)
    @test [e for e in api.log if e[1] == :info] == [(:info, UInt(11))]
    @test cs.Sinput.handle == 0 && cs.Soutput.handle == 1 && cs.Serror.handle == 2 &&
        !cs.tty_control
end

@testset "PL_w32_wrap_ansi_console: every refusal leaves the streams alone (pl-ntconsole.c:546-551)" begin
    inv = typemax(UInt)
    # each standard handle INVALID_HANDLE_VALUE, then each not a console, then no screen-buffer info
    for variant in 1:7
        api = FakeConsole()
        cs = _nc_console_state(api)
        if variant == 1
            api.std[LK.STD_INPUT_HANDLE] = inv
        elseif variant == 2
            api.std[LK.STD_OUTPUT_HANDLE] = inv
        elseif variant == 3
            api.std[LK.STD_ERROR_HANDLE] = inv
        elseif variant == 4
            delete!(api.modes, UInt(10))
        elseif variant == 5
            delete!(api.modes, UInt(11))
        elseif variant == 6
            delete!(api.modes, UInt(12))
        else
            api.info = nothing
        end
        @test !LK.PL_w32_wrap_ansi_console(cs)
        @test cs.Sinput.handle == 0 && cs.Soutput.handle == 1 && cs.Serror.handle == 2
        @test cs.Sinput.functions ==
            LK.console_functions(; read=:r0, write=:w0, close=:c0, control=:k0, seek=:s0)
        @test cs.Sinput.flags == LK.SIO_FILE && cs.Soutput.flags == LK.SIO_FILE
        @test !cs.tty_control && cs.saved_functions == LK.console_functions() &&
            cs.con_functions == LK.console_functions()
        @test !any(e -> e[1] == :setmode, api.log)
        # `||` stops at the first failing test: an INVALID handle is never asked for its mode
        if variant == 1
            @test !any(e -> e[1] == :getmode && e[2] == inv, api.log)
        end
        if variant <= 6
            @test !any(e -> e[1] == :info, api.log)           # the screen buffer is asked for after the three handles are good
        end
    end
end

# The layout is wincon.h's: COORD dwSize, COORD dwCursorPosition, WORD wAttributes, SMALL_RECT srWindow, COORD dwMaximumWindowSize, all of 16 bits.
@testset "CONSOLE_SCREEN_BUFFER_INFO: the words Windows fills (src/os/windows/pl-ntconsole-win.jl)" begin
    #                       dwSize      cursor    attr    srWindow                  maximum
    words = UInt16[120, 9001, 7, 8, 0x0017, 0, 8972, 119, 9000, 121, 63]
    @test sizeof(words) == 22
    @test LK._ntc_buffer_info(words) == LK.console_screen_buffer_info(0x17, 120, 9001)
    words[1] = 0xffff                       # a SHORT has a sign, a WORD has none
    words[5] = 0xffff
    @test LK._ntc_buffer_info(words) == LK.console_screen_buffer_info(65535, -1, 9001)
end

@testset "the seam's default refuses each Win32 call by name (src/pl-ntconsole.jl)" begin
    api = LK.console_refusal_api{_D3}()
    refusals = (
        ("WriteConsoleW", () -> LK.WriteConsoleW(api, UInt(1), UInt16[0], 0, 1)),
        ("WriteFile", () -> LK.WriteFile(api, UInt(1), UInt16[0], 0, 1)),
        ("GetConsoleScreenBufferInfo", () -> LK.GetConsoleScreenBufferInfo(api, UInt(1))),
        ("SetConsoleTextAttribute", () -> LK.SetConsoleTextAttribute(api, UInt(1), 7)),
        ("GetConsoleMode", () -> LK.GetConsoleMode(api, UInt(1))),
        ("SetConsoleMode", () -> LK.SetConsoleMode(api, UInt(1), 7)),
        ("ReadConsoleW", () -> LK.ReadConsoleW(api, UInt(1), UInt16[0])),
        ("GetStdHandle", () -> LK.GetStdHandle(api, -10)),
        ("WinError", () -> LK.WinError(api))
    )
    @test length(refusals) == 9
    for (name, call) in refusals
        e = try
            call()
            nothing
        catch err
            err
        end
        @test e isa LK.NotPortedError
        @test e.what ==
            "the Win32 call `$name` (Windows only, pl-ntconsole.c): no Julia equivalent"
        @test e.step == "PLAT3" && String(lk_name(e.culprit)) == name
    end
    # the machine over the default seam stops at the first call it makes
    e = try
        LK.win_isconsole(api, UInt(1))
        nothing
    catch err
        err
    end
    @test e isa LK.NotPortedError && String(lk_name(e.culprit)) == "GetConsoleMode"
end

@testset "_gmp_isascii (pl-gmp.c:388-394)" begin
    @test LK._gmp_isascii(0) && LK._gmp_isascii(65) && LK._gmp_isascii(127)
    @test !LK._gmp_isascii(128) && !LK._gmp_isascii(255) && !LK._gmp_isascii(-1) &&
        !LK._gmp_isascii(typemax(Int)) && !LK._gmp_isascii(typemin(Int))
    @test Base.isascii('a')                                  # Base's own function is untouched
end

@testset "set_win_file_access_check and get_win_file_access_check (pl-prologflag.c:1028-1062; uxnt.c:1119)" begin
    @test (LK.XOS_ACCESS_ACCESS, LK.XOS_ACCESS_GETFILESECURITY, LK.XOS_ACCESS_OPENCLOSE) ==
        (0, 1, 2)       # uxnt.h:134-136
    @test LK.access_id_list == (("access", 0), ("getfilesecurity", 1), ("openclose", 2))
    ld = _nc_ld()
    xs = LK.XosState()
    @test xs.win_file_access_check == 2 && LK.get_win_file_access_check(xs) == "openclose"            # uxnt.c:1119 initialiser
    t = LK.PL_new_term_ref(ld)
    for (name, id) in
        (("access", 0), ("getfilesecurity", 1), ("openclose", 2), ("access", 0))
        LK.PL_put_atom(ld, t, lk_sym(_D3, Symbol(name)))
        @test LK.set_win_file_access_check(ld, xs, t)
        @test xs.win_file_access_check == id && LK.get_win_file_access_check(xs) == name
    end
    # an atom not in the list (the compare is exact), a non-atom: domain_error(win_file_access_check, Value), the value is kept
    for bad in ("Access", "openclose ", "", "foo")
        LK.PL_put_atom(ld, t, lk_sym(_D3, Symbol(bad)))
        @test !LK.set_win_file_access_check(ld, xs, t)
        ex = LK.PL_exception(ld, 0)
        @test ex != 0
        f = LK.PL_new_term_refs(ld, 3)
        @test LK._PL_get_arg(ld, 1, ex, f)
        na = LK.PL_get_name_arity(ld, f)
        @test na !== nothing && String(lk_name(na[1])) == "domain_error" && na[2] == 2
        @test LK._PL_get_arg(ld, 1, f, f + 1) &&
            String(lk_name(LK.PL_get_atom(ld, f + 1))) == "win_file_access_check"
        @test LK._PL_get_arg(ld, 2, f, f + 2) &&
            String(lk_name(LK.PL_get_atom(ld, f + 2))) == bad
        LK.PL_clear_exception(ld)
        @test xs.win_file_access_check == 0
    end
    LK.PL_put_integer(ld, t, 1)
    @test !LK.set_win_file_access_check(ld, xs, t)
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
    @test xs.win_file_access_check == 0
    # a value not in the list reads as "unknown" (:1058-1063)
    xs.win_file_access_check = 7
    @test LK.get_win_file_access_check(xs) == "unknown"
    xs.win_file_access_check = -1
    @test LK.get_win_file_access_check(xs) == "unknown"
end
