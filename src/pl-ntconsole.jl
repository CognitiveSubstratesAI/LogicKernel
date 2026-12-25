# UPSTREAM: swipl-devel src/pl-ntconsole.c @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  1995-2025, University of Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# COPYRIGHT: Copyright (C): 2009-2017, SCIENTIFIC SOFTWARE AND SYSTEMS LIMITED
# allow-new-artifact: a port of the pin's src/pl-ntconsole.c (Windows only, SRC_OS_SPECIFIC of cmake/port/Windows.cmake), read from the pin (git show 18168e62) for this file
#
# The Windows console (pl-ntconsole.c), step PLAT3: the ANSI-escape state machine `put_ansi` that turns `ESC [ ... m` into console
# attributes, the 256-unit output buffer `send_ansi`/`flush_ansi` with its surrogate-pair rule, the stream functions `write_ansi`,
# `close_ansi`, `control_ansi` and `Sread_win32_console` (the raw-mode read that works around the zero-length read), and the wrapping of
# the three standard streams `wrap_console` / `init_output` / `PL_w32_wrap_ansi_console`. The file is compiled upstream only for Windows;
# the kernel runs elsewhere, so the logic is written over a SEAM and tested on Linux:
#   - the Win32 console calls (`WriteConsoleW`, `WriteFile`, `GetConsoleScreenBufferInfo`, `SetConsoleTextAttribute`, `GetConsoleMode`,
#     `SetConsoleMode`, `ReadConsoleW`, `GetStdHandle`, `WinError`) are generic functions over an `api::console_api`;
#     `console_refusal_api{T}` raises a `NotPortedError` naming the Windows call, a test (or a Windows build) supplies a `console_api`
#     whose methods answer as Windows does;
#   - the two C statics (`con_functions`, `saved_functions`) and what the C reads from globals (`Sinput`, `Soutput`, `Serror`,
#     `Suser_input`, the flag `tty_control` it sets) are fields of the caller-owned `console_state` (tools/lint_globals.jl refuses
#     module-level mutable state);
#   - `ansi_stream` is the C struct of the same name; the stream it wraps is the injected `ansi_iostream`, which carries the four
#     fields of `IOSTREAM` this file reads or writes (`flags`, `handle`, `functions`, `encoding`) and `PL_ttymode`'s answer: the
#     kernel's stream layer (src/os/pl-stream.jl) has no `control` function and refuses `ENC_WCHAR` for a stream of its own.
# `Message` (the `USE_MESSAGE` debug dialog) stays PLATFORM: it is `vsprintf` into a 1024-byte buffer and a modal `MessageBox`, compiled
# only when USE_MESSAGE is defined, which no build does.
# DIVERGES (file-wide):
#   - `wchar_t` is 16 bits on Windows: text is `Vector{UInt16}`, a buffer's byte size is its length times `_NTC_WCHAR_SIZE`;
#   - `HANDLE` is a `UInt` (`INVALID_HANDLE_VALUE` is `typemax(UInt)`, 0 is NULL), `BOOL` calls answer a value or `nothing` for FALSE;
#   - the functions of a stream (`IOFUNCTIONS`) are named by symbols in `console_functions` (the function table the wrapped streams
#     get); `PL_malloc`/`PL_free` of the `ansi_stream` have no Julia equivalent (the garbage collector owns the record);
#   - the output parameters of C (`void *data` of `control_ansi`, `int *cols, int *rows`) are returned as values.

"The magic number of an `ansi_stream` (pl-ntconsole.c:49)."
const ANSI_MAGIC = Int(0x734ab9de)
"The units an `ansi_stream` buffers before it writes (pl-ntconsole.c:50)."
const ANSI_BUFFER_SIZE = 256
"The most numeric arguments of one escape sequence (pl-ntconsole.c:51)."
const ANSI_MAX_ARGC = 10

# astate (pl-ntconsole.c:53-57): the escape-sequence state
const CMD_INITIAL = 0
const CMD_ESC = 1
const CMD_ANSI = 2
# htype (pl-ntconsole.c:59-62): what the handle is
const HDL_CONSOLE = 0
const HDL_FILE = 1

# <wincon.h> and <winbase.h> (the Windows SDK; written from the headers; pl-ntconsole.c:45-47 defines the VT flag itself)
const FOREGROUND_BLUE = 0x0001
const FOREGROUND_GREEN = 0x0002
const FOREGROUND_RED = 0x0004
const FOREGROUND_INTENSITY = 0x0008
const BACKGROUND_BLUE = 0x0010
const BACKGROUND_GREEN = 0x0020
const BACKGROUND_RED = 0x0040
const ENABLE_LINE_INPUT = 0x0002
const ENABLE_ECHO_INPUT = 0x0004
const ENABLE_VIRTUAL_TERMINAL_PROCESSING = 0x0004
"`(DWORD)-10`, `-11`, `-12`: the arguments of `GetStdHandle` (<winbase.h>)."
const STD_INPUT_HANDLE = -10
const STD_OUTPUT_HANDLE = -11
const STD_ERROR_HANDLE = -12
"`(HANDLE)-1`."
const INVALID_HANDLE_VALUE = typemax(UInt)
"The foreground colour bits (pl-ntconsole.c:162)."
const FG_MASK = FOREGROUND_RED | FOREGROUND_BLUE | FOREGROUND_GREEN
"The background colour bits (pl-ntconsole.c:163)."
const BG_MASK = BACKGROUND_RED | BACKGROUND_BLUE | BACKGROUND_GREEN
"`sizeof(wchar_t)` on Windows."
const _NTC_WCHAR_SIZE = 2

# ORIGINAL (PLAT3): the control operations of SWI-Stream.h that `control_ansi` answers (the stream layer of src/os/pl-stream.jl has
# no `control` function, hence no constants of its own).
const _NTC_SIO_GETFILENO = 2
const _NTC_SIO_SETENCODING = 3
const _NTC_SIO_FLUSHOUTPUT = 4
const _NTC_SIO_LASTERROR = 5
const _NTC_SIO_GETWINHANDLE = 9

"""
The Win32 console calls pl-ntconsole.c makes, as generic functions over a subtype of `console_api` (the seam). `HANDLE` is a `UInt`;
a `BOOL` call answers its value or `nothing` for FALSE; text is UTF-16 units:

    WriteConsoleW(api, h, buf, from, n) -> done or nothing    WriteFile(api, h, buf, from, n) -> done or nothing
    GetConsoleScreenBufferInfo(api, h) -> console_screen_buffer_info or nothing
    SetConsoleTextAttribute(api, h, attr)                     GetConsoleMode(api, h) -> mode or nothing
    SetConsoleMode(api, h, mode) -> Bool                      ReadConsoleW(api, h, buf) -> done or nothing
    GetStdHandle(api, which) -> HANDLE                        WinError(api) -> String or nothing (pl-nt.c: `GetLastError()`'s text)

`buf` is the whole buffer and `from` the 0-based index of the first unit (the C's `&buffer[from]`), `n` the count the call is given;
`ReadConsoleW` fills `buf` in place (the C's `nNumberOfCharsToRead` is `length(buf)`) and answers the number of units it stored.
"""
abstract type console_api end

"The seam's default: every Win32 console call is refused by name (`NotPortedError`), there is no Windows to call."
struct console_refusal_api{T} <: console_api end

function _console_refuse(::console_refusal_api{T}, name::String) where {T}
    throw(
        NotPortedError{T}(
            mk_sym(T, Symbol(name)),
            "the Win32 call `$name` (Windows only, pl-ntconsole.c): no Julia equivalent",
            "PLAT3"
        )
    )
end

"What `GetConsoleScreenBufferInfo` answers that pl-ntconsole.c reads: `wAttributes` and `dwSize` (`X` columns, `Y` rows)."
struct console_screen_buffer_info
    wAttributes::Int
    cols::Int
    rows::Int
end

function WriteConsoleW(
    api::console_refusal_api, h::UInt, buf::Vector{UInt16}, from::Int, n::Int
)::Union{Nothing, Int}
    _console_refuse(api, "WriteConsoleW")
end
function WriteFile(
    api::console_refusal_api, h::UInt, buf::Vector{UInt16}, from::Int, n::Int
)::Union{Nothing, Int}
    _console_refuse(api, "WriteFile")
end
function GetConsoleScreenBufferInfo(
    api::console_refusal_api, h::UInt
)::Union{Nothing, console_screen_buffer_info}
    _console_refuse(api, "GetConsoleScreenBufferInfo")
end
function SetConsoleTextAttribute(api::console_refusal_api, h::UInt, attr::Int)::Nothing
    _console_refuse(api, "SetConsoleTextAttribute")
end
function GetConsoleMode(api::console_refusal_api, h::UInt)::Union{Nothing, Int}
    _console_refuse(api, "GetConsoleMode")
end
function SetConsoleMode(api::console_refusal_api, h::UInt, mode::Int)::Bool
    _console_refuse(api, "SetConsoleMode")
end
function ReadConsoleW(
    api::console_refusal_api, h::UInt, buf::Vector{UInt16}
)::Union{Nothing, Int}
    _console_refuse(api, "ReadConsoleW")
end
function GetStdHandle(api::console_refusal_api, which::Int)::UInt
    _console_refuse(api, "GetStdHandle")
end
function WinError(api::console_refusal_api)::Union{Nothing, String}
    _console_refuse(api, "WinError")
end

"The function table of a stream (`IOFUNCTIONS`): the names of its functions; `nothing` is a NULL entry."
struct console_functions
    read::Union{Nothing, Symbol}
    write::Union{Nothing, Symbol}
    close::Union{Nothing, Symbol}
    control::Union{Nothing, Symbol}
    seek::Union{Nothing, Symbol}
end
console_functions(;
    read=nothing, write=nothing, close=nothing, control=nothing, seek=nothing
) =
    console_functions(read, write, close, control, seek)

# `handle` is the `void *` of `IOSTREAM`; `S` is `ansi_stream`, which is declared after this struct and points back to it.
"The stream pl-ntconsole.c wraps: the four fields of `IOSTREAM` it reads or writes, and what `PL_ttymode(s)` answers (`ttymode`)."
mutable struct ansi_iostream{S}
    flags::UInt32
    handle::Union{Nothing, Int, S}
    functions::console_functions
    encoding::IOENC
    ttymode::Int
end
ansi_iostream(
    flags::UInt32; handle=nothing, functions=console_functions(), encoding=ENC_UNKNOWN,
    ttymode=0
) = ansi_iostream{ansi_stream}(flags, handle, functions, encoding, ttymode)

# ORIGINAL (PLAT3): the typedef `ansi_stream`
# (the struct of pl-ntconsole.c:64-79; the C `memset(as, 0, ...)` of `wrap_console` is this constructor)
"The state of one wrapped console stream (pl-ntconsole.c:64-79); `buffer` holds `ANSI_BUFFER_SIZE` units, `argv` `ANSI_MAX_ARGC` ints."
mutable struct ansi_stream
    magic::Int
    hConsole::UInt
    pStream::ansi_iostream{ansi_stream}
    saved_handle::Union{Nothing, Int, ansi_stream}
    buffer::Vector{UInt16}
    buffered::Int
    argv::Vector{Int}
    argc::Int
    argstat::Int
    cmdstat::Int                    # astate
    def_attr::Int                   # WORD
    handletype::Int                 # htype
    vt_passthrough::Bool
end
ansi_stream(s::ansi_iostream) =
    ansi_stream(
        0,
        UInt(0),
        s,
        nothing,
        zeros(UInt16, ANSI_BUFFER_SIZE),
        0,
        zeros(Int, ANSI_MAX_ARGC),
        0,
        0,
        CMD_INITIAL,
        0,
        HDL_CONSOLE,
        false
    )

# ORIGINAL (PLAT3): the C statics and globals this file reads, as a caller-owned record
# (the statics `con_functions` and `saved_functions` of pl-ntconsole.c:82-83 and the standard streams `PL_w32_wrap_ansi_console` reads)
"The state of pl-ntconsole.c over the seam `api`: the two function tables, the three standard streams, `Suser_input`, and the flag `tty_control`."
mutable struct console_state{A}
    api::A
    con_functions::console_functions            # static IOFUNCTIONS con_functions
    saved_functions::console_functions          # static IOFUNCTIONS *saved_functions
    Sinput::ansi_iostream{ansi_stream}
    Soutput::ansi_iostream{ansi_stream}
    Serror::ansi_iostream{ansi_stream}
    Suser_input::Union{Nothing, ansi_iostream{ansi_stream}}
    tty_control::Bool                           # PL_set_prolog_flag("tty_control", PL_BOOL, true)
end

"A `console_state` over `api` and the three standard streams (`Suser_input` is `sin`, as in a normal start)."
function console_state(
    api::A, sin::ansi_iostream, sout::ansi_iostream, serr::ansi_iostream; user_input=sin
) where {A <: console_api}
    return console_state{A}(
        api, console_functions(), console_functions(), sin, sout, serr, user_input, false
    )
end

# PORT: pl-ntconsole.c flush_ansi
# DIVERGES: the Win32 write answers the number of units written or `nothing` (FALSE); the call is given the count `buffered-written`
# whether the handle is a console (`WriteConsoleW`, units) or a file (`WriteFile`, which the C counts in bytes: written as it is).
"Write the buffered units to the console or file; 0, or -1 after a failed write (the buffer is emptied either way; pl-ntconsole.c)."
function flush_ansi(api::console_api, as::ansi_stream)::Int
    written = 0
    while written < as.buffered
        n = as.buffered - written
        if as.handletype == HDL_CONSOLE
            done = WriteConsoleW(api, as.hConsole, as.buffer, written, n)
        else
            done = WriteFile(api, as.hConsole, as.buffer, written, n)
        end
        if done !== nothing
            written += done
        else
            as.buffered = 0
            return -1
        end
    end
    as.buffered = 0
    return 0
end

# PORT: pl-ntconsole.c send_ansi
"Buffer one unit; flush when the buffer is full (a surrogate lead goes with its trail), or at a newline on a line-buffered stream (pl-ntconsole.c)."
function send_ansi(api::console_api, as::ansi_stream, chr::Int)::Int
    flush = false
    as.buffered += 1
    as.buffer[as.buffered] = UInt16(chr & 0xffff)
    if IS_UTF16_LEAD(chr)
        if as.buffered >= ANSI_BUFFER_SIZE
            flush = true
        end
    else
        if as.buffered >= ANSI_BUFFER_SIZE - 1 ||
            (chr == Int('\n') && (as.pStream.flags & SIO_LBUF) != 0)
            flush = true
        end
    end
    if flush
        return flush_ansi(api, as)
    end
    return 0
end

# PORT: pl-ntconsole.c set_ansi_attributes
"Apply the SGR arguments `as.argv[1:argc]` (reset, bold, 30-39 foreground, 40-49 background) to the console's attributes (pl-ntconsole.c)."
function set_ansi_attributes(api::console_api, as::ansi_stream)::Nothing
    info = GetConsoleScreenBufferInfo(api, as.hConsole)
    if info !== nothing
        attr = info.wAttributes
        for i in 1:as.argc
            a = as.argv[i]
            if a == 0
                attr = as.def_attr
            elseif a == 1
                attr |= FOREGROUND_INTENSITY
            elseif a == 22
                attr &= ~FOREGROUND_INTENSITY
            else
                if a >= 30 && a <= 39
                    fg = a - 30
                    attr &= ~FG_MASK
                    if fg == 9                  # default
                        attr |= (as.def_attr & FG_MASK)
                    else
                        if fg % 2 == 1
                            attr |= FOREGROUND_RED
                        end
                        if fg >= 4
                            attr |= FOREGROUND_BLUE
                        end
                        if (fg == 2) || (fg == 3) || (fg == 6) || (fg == 7)
                            attr |= FOREGROUND_GREEN
                        end
                    end
                elseif a >= 40 && a <= 49
                    bg = a - 40
                    attr &= ~BG_MASK
                    if bg == 9                  # default
                        attr |= (as.def_attr & BG_MASK)
                    else
                        if bg % 2 == 1
                            attr |= BACKGROUND_RED
                        end
                        if bg >= 4
                            attr |= BACKGROUND_BLUE
                        end
                        if (bg == 2) || (bg == 3) || (bg == 6) || (bg == 7)
                            attr |= BACKGROUND_GREEN
                        end
                    end
                end
            end
        end
        if attr != info.wAttributes
            flush_ansi(api, as)
            SetConsoleTextAttribute(api, as.hConsole, attr)
        end
    end
    return nothing
end

# PORT: pl-ntconsole.c rlc_need_arg
"Make sure argument number `arg` (1-based) exists: when fewer are known, it is `def` and the count is `arg` (pl-ntconsole.c)."
function rlc_need_arg(as::ansi_stream, arg::Int, def::Int)::Nothing
    if as.argc < arg
        as.argv[arg] = def
        as.argc = arg
    end
    return nothing
end

# PORT: pl-ntconsole.c put_ansi
# DIVERGES: the `#if 0` cursor-motion and erase cases of the C are not written (they are not compiled upstream either).
"Feed one unit to the escape-sequence machine: plain units are buffered, `ESC [ args m` sets the attributes, any other sequence is eaten (pl-ntconsole.c)."
function put_ansi(api::console_api, as::ansi_stream, chr::Int)::Int
    if as.cmdstat == CMD_INITIAL
        if chr == 27                            # ESC
            as.cmdstat = CMD_ESC
        else
            return send_ansi(api, as, chr)
        end
    elseif as.cmdstat == CMD_ESC
        if chr == Int('[')
            as.cmdstat = CMD_ANSI
            as.argc = 0
            as.argstat = 0                      # no arg
        else
            as.cmdstat = CMD_INITIAL
        end
    elseif as.cmdstat == CMD_ANSI               # ESC [
        if chr >= Int('0') && chr <= Int('9')
            if as.argstat == 0
                as.argv[as.argc + 1] = chr - Int('0')
                as.argstat = 1                  # positive
            else
                as.argv[as.argc + 1] = as.argv[as.argc + 1] * 10 + (chr - Int('0'))
            end
            return 0
        end
        if as.argstat == 0 && chr == Int('-')
            as.argstat = -1                     # negative
            return 0
        end
        if as.argstat != 0
            as.argv[as.argc + 1] *= as.argstat
            if as.argc < (ANSI_MAX_ARGC - 1)
                as.argc += 1                    # silently discard more of them
            end
            as.argstat = 0
        end
        if chr == Int(';')
            return 0                            # wait for more args
        elseif chr == Int('m')
            rlc_need_arg(as, 1, 0)
            set_ansi_attributes(api, as)
        end
        as.cmdstat = CMD_INITIAL
    end
    return 0
end

# PORT: pl-ntconsole.c write_ansi
# DIVERGES: the C takes a byte buffer and its size and answers the bytes consumed; `buffer` holds the units (`size/sizeof(wchar_t)`).
"The stream's write function: every unit goes to `send_ansi` (console does the escapes) or `put_ansi`; the bytes consumed, -1 on error (pl-ntconsole.c)."
function write_ansi(api::console_api, as::ansi_stream, buffer::Vector{UInt16})::Int
    n = length(buffer)
    for k in 1:n
        if as.vt_passthrough
            rc = send_ansi(api, as, Int(buffer[k]))     # console's job
        else
            rc = put_ansi(api, as, Int(buffer[k]))
        end
        if rc != 0
            return -1                                   # error
        end
    end
    if (as.pStream.flags & SIO_NBUF) != 0
        flush_ansi(api, as)
    end
    return n * _NTC_WCHAR_SIZE
end

# PORT: pl-ntconsole.c close_ansi
# DIVERGES: `PL_free(as)` has no Julia equivalent; the stream gets its saved functions and handle back.
"The stream's close function: give the stream its saved functions and handle back; 0, or -1 if `as` is not an `ansi_stream` of ours (pl-ntconsole.c)."
function close_ansi(cs::console_state, as::ansi_stream)::Int
    if as.magic == ANSI_MAGIC
        as.pStream.functions = cs.saved_functions
        as.pStream.handle = as.saved_handle
        return 0
    end
    return -1
end

# PORT: pl-ntconsole.c control_ansi
# DIVERGES: the output pointer `data` is the second element of the answer: the message of `SIO_LASTERROR`, the descriptor of
# `SIO_GETFILENO` (the saved handle when it is one of 0, 1, 2, else 0), the handle of `SIO_GETWINHANDLE`; `nothing` otherwise.
"The stream's control function: flush, refuse a new encoding, the last error, the file number, the console handle; `(rc, output)` (pl-ntconsole.c)."
function control_ansi(
    api::console_api, as::ansi_stream, op::Int
)::Tuple{Int, Union{Nothing, String, Int, UInt}}
    if op == _NTC_SIO_FLUSHOUTPUT
        return (flush_ansi(api, as), nothing)
    elseif op == _NTC_SIO_SETENCODING
        return (-1, nothing)                    # We cannot set the encoding!
    elseif op == _NTC_SIO_LASTERROR
        s = WinError(api)
        if s !== nothing
            return (0, s)
        end
        return (-1, nothing)
    elseif op == _NTC_SIO_GETFILENO
        h = as.saved_handle
        return (0, h isa Int ? h : 0)           # is one of 0,1,2
    elseif op == _NTC_SIO_GETWINHANDLE
        return (0, as.hConsole)
    else
        return (-1, nothing)
    end
end

# PORT: pl-ntconsole.c Sread_win32_console
# DIVERGES: `buffer` is the `size/sizeof(wchar_t)` units the C is given as bytes, the answer is in bytes; `GET_LD`, `Suser_input` and
# `PL_ttymode(Suser_input) == PL_RAWTTY` are `cs.Suser_input` and its `ttymode`; the `Suser_input->handle == handle` test is `===`.
"Read from the console; in raw mode the line and echo bits are cleared around the read, and a read of 0 units takes the units the call left (pl-ntconsole.c)."
function Sread_win32_console(
    cs::console_state, as::ansi_stream, buffer::Vector{UInt16}
)::Int
    api = cs.api
    mode = 0
    isRaw = false
    sui = cs.Suser_input
    if sui !== nothing && sui.handle === as && sui.ttymode == PL_RAWTTY
        m = GetConsoleMode(api, as.hConsole)
        if m !== nothing &&
            SetConsoleMode(api, as.hConsole, m & ~(ENABLE_LINE_INPUT | ENABLE_ECHO_INPUT))
            mode = m
            isRaw = true
        end
    end

    if isRaw
        fill!(buffer, UInt16(0))                # see (*)
    end
    done = ReadConsoleW(api, as.hConsole, buffer)
    if done !== nothing && done == 0 && isRaw   # see (*)
        i = 0
        while i < length(buffer) && buffer[i + 1] != 0
            i += 1
        end
        done = i
    end

    if done !== nothing
        if isRaw
            SetConsoleMode(api, as.hConsole, mode)
        end
        return done * _NTC_WCHAR_SIZE
    end

    if isRaw
        SetConsoleMode(api, as.hConsole, mode)
    end

    return -1
end

# PORT: pl-ntconsole.c wrap_console
# DIVERGES: answers `true` as the C; the record is made here (`PL_malloc` and `memset`), `ENC_WCHAR` is the encoding the stream is told.
"Wrap the stream `s` of the handle `h`: a console or a file handle, the stream's handle and functions replaced by ours (pl-ntconsole.c)."
function wrap_console(
    api::console_api, h::UInt, s::ansi_iostream, funcs::console_functions
)::Bool
    as = ansi_stream(s)
    if GetConsoleMode(api, h) !== nothing
        as.handletype = HDL_CONSOLE
    else
        as.handletype = HDL_FILE
    end

    as.hConsole = h
    as.pStream = s
    as.saved_handle = s.handle

    s.handle = as
    s.encoding = ENC_WCHAR
    s.functions = funcs
    s.flags &= ~SIO_FILE

    return true
end

# PORT: pl-ntconsole.c init_output
"Remember the console's attributes as the default and ask the console to act on escape sequences itself, where it will (pl-ntconsole.c)."
function init_output(
    api::console_api, as::ansi_stream, info::console_screen_buffer_info
)::Nothing
    as.def_attr = info.wAttributes

    if as.handletype == HDL_CONSOLE
        mode = GetConsoleMode(api, as.hConsole)
        if mode !== nothing &&
            SetConsoleMode(api, as.hConsole, mode | ENABLE_VIRTUAL_TERMINAL_PROCESSING)
            as.vt_passthrough = true
        end
    end
    return nothing
end

# PORT: pl-ntconsole.c win_isconsole
"Is `h` a console handle (does `GetConsoleMode` accept it)? (pl-ntconsole.c)"
function win_isconsole(api::console_api, h::UInt)::Bool
    return GetConsoleMode(api, h) !== nothing
end

# PORT: pl-ntconsole.c PL_w32_wrap_ansi_console
# DIVERGES: `PL_set_prolog_flag("tty_control", PL_BOOL, true)` sets `cs.tty_control`; `Sinput->handle` after the wrapping is the
# `ansi_stream` the stream now holds (the C reads it back to call `init_output`).
"Wrap the three standard streams when all of them are consoles; `false` when one is not (pl-ntconsole.c)."
function PL_w32_wrap_ansi_console(cs::console_state)::Bool
    api = cs.api
    hIn = GetStdHandle(api, STD_INPUT_HANDLE)
    hOut = GetStdHandle(api, STD_OUTPUT_HANDLE)
    hError = GetStdHandle(api, STD_ERROR_HANDLE)

    if hIn == INVALID_HANDLE_VALUE || !win_isconsole(api, hIn) ||
        hOut == INVALID_HANDLE_VALUE || !win_isconsole(api, hOut) ||
        hError == INVALID_HANDLE_VALUE || !win_isconsole(api, hError)
        return false
    end
    info = GetConsoleScreenBufferInfo(api, hOut)
    if info === nothing
        return false
    end

    old = cs.Sinput.functions
    cs.saved_functions = old
    cs.con_functions = console_functions(;
        read=:Sread_win32_console, write=:write_ansi, close=:close_ansi,
        control=:control_ansi, seek=nothing
    )

    wrap_console(api, hIn, cs.Sinput, cs.con_functions)
    wrap_console(api, hOut, cs.Soutput, cs.con_functions)
    wrap_console(api, hError, cs.Serror, cs.con_functions)

    init_output(api, cs.Soutput.handle::ansi_stream, info)
    init_output(api, cs.Serror.handle::ansi_stream, info)

    cs.tty_control = true
    return true
end

# ORIGINAL (PLAT3): `Swinhandle(s)` of src/os/pl-stream.c:3906 over the injected stream: the stream's control function answers
# `SIO_GETWINHANDLE`; the fallback of the C (`Sfileno` and `_get_osfhandle`) is the Windows C runtime, 0 (NULL) here.
function _ntc_Swinhandle(api::console_api, s::ansi_iostream)::UInt
    h = s.handle
    if s.functions.control === :control_ansi && h isa ansi_stream
        rc, out = control_ansi(api, h, _NTC_SIO_GETWINHANDLE)
        if rc == 0 && out isa UInt
            return out
        end
    end
    return UInt(0)
end

# PORT: pl-ntconsole.c win32_console_size
# DIVERGES: answers `(cols, rows)` where the C writes `*cols`, `*rows` and returns true, `nothing` where it returns false; `s` is
# `nothing` for a NULL stream.
"The size of the console `s` writes to: `(columns, rows)` of its screen buffer, or `nothing` (pl-ntconsole.c)."
function win32_console_size(
    api::console_api, s::Union{Nothing, ansi_iostream}
)::Union{Nothing, Tuple{Int, Int}}
    if s !== nothing
        h = _ntc_Swinhandle(api, s)
        if h != 0
            csbi = GetConsoleScreenBufferInfo(api, h)
            if csbi !== nothing
                return (csbi.cols, csbi.rows)
            end
        end
    end

    return nothing
end
