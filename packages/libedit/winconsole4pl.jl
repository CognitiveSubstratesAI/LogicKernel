# UPSTREAM: swipl-devel packages/libedit/winconsole4pl.c @ 93ce36effec2
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# AUTHOR: Jan Wielemaker
# allow-new-artifact: packages/libedit C port (Phase 1), winconsole4pl.c (S13PKNAMES)
#
# The predicates win_console_*: run a program on a Windows console and read back what it drew. The C is all Windows; here the logic takes a
# record `w` of callables (as src/pl-nt.jl's) and the console `c`, and the block behind `Sys.iswindows()` has the calls, the one
# console of the process and the predicates. Upstream's CMakeLists.txt builds the library with `if(WIN32 AND LIBEDIT_DEBUG)` only, an
# option that is off: `LIBEDIT_DEBUG` below is that option, and with it off `foreign(winconsole4pl)` names no extension. NOT RUN on Windows.
# The numbers are those of <wincon.h>, <consoleapi.h>, <winbase.h> and <winuser.h>.

"packages/libedit/CMakeLists.txt `option(LIBEDIT_DEBUG \"Compile in the libedit debugging aids\" OFF)`."
const LIBEDIT_DEBUG = false

const WINCON_QUICK_EDIT_MODE = Int(0x0040)
const WINCON_MOUSE_INPUT = Int(0x0010)
const WINCON_EXTENDED_FLAGS = Int(0x0080)
const WINCON_WAIT_TIMEOUT = 258
const WINCON_LVB_TRAILING_BYTE = UInt16(0x0200)

"The console, the screen buffer and the program under test (winconsole4pl.c `wincon`)."
mutable struct wincon
    hIn::Ptr{Cvoid}                                         # CONIN$, shared with our console
    hOut::Ptr{Cvoid}                                        # screen buffer of our own
    hProcess::Ptr{Cvoid}                                    # the program, if any
    pid::Int
    saved_in_mode::Int                                      # input mode as we found it
    have_saved_mode::Bool
    allocated::Bool                                         # we called AllocConsole()
    wincon() = new(C_NULL, C_NULL, C_NULL, 0, 0, false, false)
end

"What `GetConsoleScreenBufferInfo` says that this file reads: the cursor and the window (`srWindow`)."
struct wincon_buffer_info
    X::Int
    Y::Int
    Left::Int
    Top::Int
    Right::Int
    Bottom::Int
end

# PORT: winconsole4pl.c free_wincon
"Give up the console and everything we hold on it (winconsole4pl.c)."
function free_wincon(w::NamedTuple, c::wincon)::Nothing
    if c.hProcess != C_NULL
        w.terminate_process(c.hProcess, 0)
        w.close_handle(c.hProcess)
        c.hProcess = C_NULL
    end
    if c.hIn != C_NULL && c.hIn != NT_INVALID_HANDLE_VALUE
        w.close_handle(c.hIn)
        c.hIn = C_NULL
    end
    if c.hOut != C_NULL && c.hOut != NT_INVALID_HANDLE_VALUE
        w.close_handle(c.hOut)
        c.hOut = C_NULL
    end
    if c.allocated
        w.free_console()
        c.allocated = false
    end
    c.pid = 0
    return nothing
end

# PORT: winconsole4pl.c get_wincon
# DIVERGES: the console is an argument, the C's static `console`; where the C hands it back this answers true.
"Whether a console has been opened; an existence_error when not (winconsole4pl.c)."
function get_wincon(ld::PL_local_data{T}, c::wincon)::Bool where {T}
    c.hOut != C_NULL && return true
    t = PL_new_term_ref(ld)
    PL_put_atom(ld, t, mk_sym(T, :win_console))
    return PL_existence_error(ld, "win_console", t)
end

# PORT: winconsole4pl.c win_error_id
# DIVERGES: `w.format_message(id)` is `FormatMessageW` for `id`: the UTF-16 units of the message, none when it fails.
"Raise `error(system_error(Code, Message), context(Pred, _))` for the Windows error `id`; false (winconsole4pl.c)."
function win_error_id(
    ld::PL_local_data{T}, w::NamedTuple, id::Int, pred::String
)::Bool where {T}
    msgw = w.format_message(id)::Vector{UInt16}
    len = length(msgw)
    while len > 0 && msgw[len] in (UInt16('\r'), UInt16('\n'), UInt16('.'), UInt16(' '))
        len -= 1
    end
    ex = PL_new_term_ref(ld)
    msg = PL_new_term_ref(ld)
    text = _utf16_code_points(msgw, len)
    if PL_unify_wchars(ld, msg, PL_ATOM, length(text), text) && PL_unify_term(
        _query_gd(ld), ld, ex, PL_FUNCTOR_CHARS, codeunits("error"), 2,
        PL_FUNCTOR_CHARS, codeunits("system_error"), 2,
        PL_INTPTR, id,
        PL_TERM, msg,
        PL_FUNCTOR_CHARS, codeunits("context"), 2,
        PL_CHARS, codeunits(pred),
        PL_VARIABLE
    )
        PL_raise_exception(ld, ex)
    end
    return false
end

# PORT: winconsole4pl.c win_error as wincon_error
"`win_error_id` for the last Windows error (winconsole4pl.c)."
wincon_error(ld::PL_local_data, w::NamedTuple, pred::String)::Bool =
    win_error_id(ld, w, w.last_error(), pred)

# PORT: winconsole4pl.c set_console_size
"Make buffer and window both exactly `cols` x `rows`: shrink the window, set the buffer, grow the window (winconsole4pl.c)."
function set_console_size(
    ld::PL_local_data, w::NamedTuple, hOut::Ptr{Cvoid}, cols::Int, rows::Int, pred::String
)::Bool
    w.set_window_info(hOut, 0, 0, 1, 1) || return wincon_error(ld, w, pred)
    w.set_screen_buffer_size(hOut, cols, rows) || return wincon_error(ld, w, pred)
    w.set_window_info(hOut, 0, 0, cols - 1, rows - 1) || return wincon_error(ld, w, pred)
    return true
end

# PORT: winconsole4pl.c win_console_open
"`win_console_open(+Columns, +Rows)`: a console of that size to draw on (winconsole4pl.c)."
function win_console_open(
    ld::PL_local_data, w::NamedTuple, c::wincon, A1::term_t, A2::term_t
)::Bool
    cols = PL_get_integer_ex(ld, A1)
    cols === nothing && return false
    rows = PL_get_integer_ex(ld, A2)
    rows === nothing && return false
    (cols < 2 || rows < 2) && return PL_domain_error(ld, "console_size", A1)

    c.hOut != C_NULL && return PL_permission_error(ld, "open", "win_console", A1)

    # The program gets a screen buffer of our own, on the console we have where we can: allocating one takes the caller's output with it.
    c.hIn = w.open_conin()
    if c.hIn == NT_INVALID_HANDLE_VALUE
        w.free_console()                                    # we may not have one; never mind
        w.alloc_console() ||
            return win_error_id(ld, w, w.last_error(), "win_console_open/2: AllocConsole")
        c.allocated = true
        w.hide_console_window()                             # of no use to anyone
        c.hIn = w.open_conin()
        if c.hIn == NT_INVALID_HANDLE_VALUE
            err = w.last_error()
            free_wincon(w, c)
            return win_error_id(ld, w, err, "win_console_open/2: CONIN\$")
        end
    end

    c.hOut = w.create_screen_buffer()
    if c.hOut == NT_INVALID_HANDLE_VALUE
        err = w.last_error()
        c.hOut = C_NULL
        free_wincon(w, c)
        return win_error_id(
            ld, w, err, "win_console_open/2: CreateConsoleScreenBuffer"
        )
    end

    saved = w.get_console_mode(c.hIn)
    if saved !== nothing
        c.saved_in_mode = saved
        c.have_saved_mode = true
    end

    # Quick-edit turns a stray mouse event into a selection, which freezes everything the child writes
    mode = w.get_console_mode(c.hIn)
    if mode !== nothing
        mode &= ~(WINCON_QUICK_EDIT_MODE | WINCON_MOUSE_INPUT)
        w.set_console_mode(c.hIn, mode | WINCON_EXTENDED_FLAGS)
    end

    if !set_console_size(ld, w, c.hOut, cols, rows, "win_console_open/2")
        free_wincon(w, c)
        return false                                        # exception already raised
    end
    return true
end

# PORT: winconsole4pl.c win_console_spawn
# DIVERGES: `w.create_process(cmd, hIn, hOut)` is `CreateProcessW` on the three standard handles, `cmd` a copy of the command in UTF-16
# with its NUL: `(hProcess, hThread, pid)`, or `nothing`.
"`win_console_spawn(+Command)`: start `Command` on the console (winconsole4pl.c)."
function win_console_spawn(
    ld::PL_local_data, w::NamedTuple, c::wincon, A1::term_t
)::Bool
    get_wincon(ld, c) || return false
    cmd = PL_get_wchars(ld, A1, CVT_ALL | CVT_EXCEPTION)
    cmd === nothing && return false
    pi = w.create_process(_wincon_units(cmd), c.hIn, c.hOut)
    pi === nothing && return wincon_error(ld, w, "win_console_spawn/1")
    w.close_handle(pi[2])
    c.hProcess != C_NULL && w.close_handle(c.hProcess)
    c.hProcess = pi[1]
    c.pid = pi[3]
    return true
end

# PORT: winconsole4pl.c win_console_wait
"`win_console_wait(+TimeoutMs, -Status)`: wait for the program; fails after the time (winconsole4pl.c)."
function win_console_wait(
    ld::PL_local_data, w::NamedTuple, c::wincon, A1::term_t, A2::term_t
)::Bool
    get_wincon(ld, c) || return false
    timeout = PL_get_integer_ex(ld, A1)
    timeout === nothing && return false
    c.hProcess == C_NULL && return PL_existence_error(ld, "process", A1)

    rc = w.wait_for_single_object(c.hProcess, timeout < 0 ? Int(WIN32_INFINITE) : timeout)
    rc == WINCON_WAIT_TIMEOUT && return false
    rc != WAIT_OBJECT_0 && return wincon_error(ld, w, "win_console_wait/2")
    status = w.get_exit_code(c.hProcess)
    status === nothing && return wincon_error(ld, w, "win_console_wait/2")
    return PL_unify_integer(ld, A2, status)
end

# PORT: winconsole4pl.c win_console_kill
"`win_console_kill`: end the program, if there is one (winconsole4pl.c)."
function win_console_kill(ld::PL_local_data, w::NamedTuple, c::wincon)::Bool
    get_wincon(ld, c) || return false
    c.hProcess != C_NULL && w.terminate_process(c.hProcess, 1)
    return true
end

"The UTF-16 units of the code points `s`, what `PL_get_wchars` gives on Windows; a lone surrogate stays."
function _wincon_units(s::Vector{UInt32})::Vector{UInt16}
    units = UInt16[]
    for ch in s
        if ch > 0xffff
            push!(units, (0xd7c0 + (ch >> 10)) % UInt16, (0xdc00 | (ch & 0x3ff)) % UInt16)
        else
            push!(units, ch % UInt16)
        end
    end
    return units
end

# PORT: winconsole4pl.c add_key as wincon_add_key!
# DIVERGES: `ir` is the bytes of the `INPUT_RECORD`s as five 32-bit words each: `EventType`; `bKeyDown`; `wRepeatCount` and
# `wVirtualKeyCode`; `wVirtualScanCode` and `UnicodeChar`; `dwControlKeyState`. The count `*np` is their number.
"Append a key-down and key-up record for one event (winconsole4pl.c)."
function wincon_add_key!(ir::Vector{UInt32}, vk::UInt16, chr::UInt16, ctrl::UInt32)::Bool
    for i in 0:1
        push!(
            ir, UInt32(EL_KEY_EVENT), UInt32(i == 0), UInt32(1) | (UInt32(vk) << 16),
            UInt32(chr) << 16, ctrl
        )
    end
    return true
end

# PORT: winconsole4pl.c send_records
# DIVERGES: `w.write_console_input(h, words)` is `WriteConsoleInputW`: the number of records written, or `nothing` when it fails.
"Write the records `ir` to the console's input (winconsole4pl.c)."
function send_records(
    ld::PL_local_data, w::NamedTuple, c::wincon, ir::Vector{UInt32}, pred::String
)::Bool
    n = length(ir) ÷ 5
    done = 0
    while done < n
        written = w.write_console_input(c.hIn, ir[(5 * done + 1):end])
        written === nothing && return wincon_error(ld, w, pred)
        written == 0 && break
        done += written
    end
    return true
end

# PORT: winconsole4pl.c win_console_send
"`win_console_send(+Text)`: type `Text`, one key event for each UTF-16 unit (winconsole4pl.c)."
function win_console_send(ld::PL_local_data, w::NamedTuple, c::wincon, A1::term_t)::Bool
    get_wincon(ld, c) || return false
    s = PL_get_wchars(ld, A1, CVT_ALL | CVT_EXCEPTION)
    s === nothing && return false
    isempty(s) && return true
    ir = UInt32[]
    for unit in _wincon_units(s)
        wincon_add_key!(ir, 0x0000, unit, UInt32(0))
    end
    return send_records(ld, w, c, ir, "win_console_send/1")
end

# PORT: winconsole4pl.c named_keys as WINCON_NAMED_KEYS
"The keys `win_console_key/1` knows: the name, the virtual key code, the character."
const WINCON_NAMED_KEYS = (
    ("cursor_up", 0x0026, 0x0000),
    ("cursor_down", 0x0028, 0x0000),
    ("cursor_left", 0x0025, 0x0000),
    ("cursor_right", 0x0027, 0x0000),
    ("home", 0x0024, 0x0000),
    ("end", 0x0023, 0x0000),
    ("delete", 0x002e, 0x0000),
    ("backspace", 0x0008, 0x0008),
    ("enter", 0x000d, 0x000d),
    ("tab", 0x0009, 0x0009)
)

# PORT: winconsole4pl.c win_console_key
"`win_console_key(+Key)`: press a named key, as its virtual key code (winconsole4pl.c)."
function win_console_key(ld::PL_local_data, w::NamedTuple, c::wincon, A1::term_t)::Bool
    get_wincon(ld, c) || return false
    name = PL_get_chars(ld, A1, CVT_ATOM | CVT_EXCEPTION)
    name === nothing && return false
    for (key, vk, chr) in WINCON_NAMED_KEYS
        if name == codeunits(key)
            ir = UInt32[]
            wincon_add_key!(ir, vk, chr, UInt32(0))
            return send_records(ld, w, c, ir, "win_console_key/1")
        end
    end
    return PL_domain_error(ld, "win_console_key", A1)
end

# PORT: winconsole4pl.c win_console_mode
"`win_console_mode(-InMode, -OutMode)`: the console's input and output modes (winconsole4pl.c)."
function win_console_mode(
    ld::PL_local_data, w::NamedTuple, c::wincon, A1::term_t, A2::term_t
)::Bool
    get_wincon(ld, c) || return false
    in_mode = w.get_console_mode(c.hIn)
    out_mode = in_mode === nothing ? nothing : w.get_console_mode(c.hOut)
    (in_mode === nothing || out_mode === nothing) &&
        return wincon_error(ld, w, "win_console_mode/2")
    return PL_unify_integer(ld, A1, in_mode) && PL_unify_integer(ld, A2, out_mode)
end

# PORT: winconsole4pl.c win_console_size
# DIVERGES: `w.screen_buffer_info(h)` is `GetConsoleScreenBufferInfo`: a `wincon_buffer_info`, or `nothing` when it fails.
"`win_console_size(-Columns, -Rows)`: the size of the window (winconsole4pl.c)."
function win_console_size(
    ld::PL_local_data, w::NamedTuple, c::wincon, A1::term_t, A2::term_t
)::Bool
    get_wincon(ld, c) || return false
    csbi = w.screen_buffer_info(c.hOut)
    csbi === nothing && return wincon_error(ld, w, "win_console_size/2")
    return PL_unify_integer(ld, A1, csbi.Right - csbi.Left + 1) &&
           PL_unify_integer(ld, A2, csbi.Bottom - csbi.Top + 1)
end

# PORT: winconsole4pl.c win_console_resize
"`win_console_resize(+Columns, +Rows)` (winconsole4pl.c)."
function win_console_resize(
    ld::PL_local_data, w::NamedTuple, c::wincon, A1::term_t, A2::term_t
)::Bool
    get_wincon(ld, c) || return false
    cols = PL_get_integer_ex(ld, A1)
    cols === nothing && return false
    rows = PL_get_integer_ex(ld, A2)
    rows === nothing && return false
    return set_console_size(ld, w, c.hOut, cols, rows, "win_console_resize/2")
end

# PORT: winconsole4pl.c win_console_cursor
"`win_console_cursor(-Column, -Row)`: the cursor in the window, from 0 (winconsole4pl.c)."
function win_console_cursor(
    ld::PL_local_data, w::NamedTuple, c::wincon, A1::term_t, A2::term_t
)::Bool
    get_wincon(ld, c) || return false
    csbi = w.screen_buffer_info(c.hOut)
    csbi === nothing && return wincon_error(ld, w, "win_console_cursor/2")
    return PL_unify_integer(ld, A1, csbi.X - csbi.Left) &&
           PL_unify_integer(ld, A2, csbi.Y - csbi.Top)
end

# PORT: winconsole4pl.c win_console_row
# DIVERGES: `w.read_console_output(h, left, right, top)` is `ReadConsoleOutputW` of one row: a `CHAR_INFO` a cell as one 32-bit word, the
# UTF-16 unit low and the attributes high, or `nothing` when it fails.
"`win_console_row(+Row, -Text)`: the text of one visible row without its trailing blanks (winconsole4pl.c)."
function win_console_row(
    ld::PL_local_data{T}, w::NamedTuple, c::wincon, A1::term_t, A2::term_t
)::Bool where {T}
    get_wincon(ld, c) || return false
    row = PL_get_integer_ex(ld, A1)
    row === nothing && return false
    csbi = w.screen_buffer_info(c.hOut)
    csbi === nothing && return wincon_error(ld, w, "win_console_row/2")

    (row < 0 || row > csbi.Bottom - csbi.Top) &&
        return PL_unify_atom(ld, A2, mk_sym(T, Symbol("")))

    cbuf = w.read_console_output(c.hOut, csbi.Left, csbi.Right, csbi.Top + row)
    cbuf === nothing && return wincon_error(ld, w, "win_console_row/2")

    text = UInt16[]
    for cell in cbuf::Vector{UInt32}
        ch = cell % UInt16
        if ((cell >> 16) % UInt16) & WINCON_LVB_TRAILING_BYTE != 0
            # The right half of a double-width character repeats it and is dropped; a low surrogate here completes the high one before it.
            if !isempty(text) && 0xd800 <= text[end] <= 0xdbff && 0xdc00 <= ch <= 0xdfff
                push!(text, ch)
            end
            continue
        end
        push!(text, ch)
    end
    while !isempty(text) && text[end] == UInt16(' ')
        pop!(text)
    end
    s = _utf16_code_points(text, length(text))
    return PL_unify_wchars(ld, A2, PL_ATOM, length(s), s)
end

# PORT: winconsole4pl.c win_console_close
"`win_console_close`: give the console up (winconsole4pl.c)."
function win_console_close(ld::PL_local_data, w::NamedTuple, c::wincon)::Bool
    get_wincon(ld, c) || return false
    free_wincon(w, c)
    return true
end

if Sys.iswindows() && LIBEDIT_DEBUG
    "`SECURITY_ATTRIBUTES` that let a child inherit the handle: `nLength`, no descriptor, `bInheritHandle`."
    _wincon_sa()::Vector{UInt64} = UInt64[24, 0, 1]

    function _wincon_open_conin()::Ptr{Cvoid}
        return @ccall "kernel32".CreateFileW(
            _win32_z(_win32_w("CONIN\$"))::Ptr{UInt16}, 0xc0000000::UInt32, 3::UInt32,
            _wincon_sa()::Ptr{UInt64}, 3::UInt32, 0::UInt32, C_NULL::Ptr{Cvoid}
        )::Ptr{Cvoid}
    end

    function _wincon_format_message(id::Int)::Vector{UInt16}
        buf = Vector{UInt16}(undef, 32768)
        n = @ccall "kernel32".FormatMessageW(
            WIN32_FORMAT_MESSAGE_FLAGS::UInt32, C_NULL::Ptr{Cvoid}, (id % UInt32)::UInt32,
            0::UInt32, buf::Ptr{UInt16}, length(buf)::UInt32, C_NULL::Ptr{Cvoid}
        )::UInt32
        return resize!(buf, Int(n))
    end

    function _wincon_hide_window()::Nothing
        hwnd = win32_get_console_window()
        hwnd == C_NULL || @ccall "user32".ShowWindow(hwnd::Ptr{Cvoid}, 0::Cint)::WIN_BOOL
        return nothing
    end

    function _wincon_set_window_info(
        h::Ptr{Cvoid}, left::Int, top::Int, right::Int, bottom::Int
    )::Bool
        rect = Int16[left % Int16, top % Int16, right % Int16, bottom % Int16]
        return (@ccall "kernel32".SetConsoleWindowInfo(
            h::Ptr{Cvoid}, 1::WIN_BOOL, rect::Ptr{Int16}
        )::WIN_BOOL) != 0
    end

    "A `COORD` passed by value: `X` in the low half."
    _wincon_coord(x::Int, y::Int)::UInt32 = UInt32(x % UInt16) | (UInt32(y % UInt16) << 16)

    function _wincon_create_process(
        cmd::Vector{UInt16}, hIn::Ptr{Cvoid}, hOut::Ptr{Cvoid}
    )::Union{Nothing, Tuple{Ptr{Cvoid}, Ptr{Cvoid}, Int}}
        si = StartupInfoW()
        si.cb = WIN32_SIZEOF_STARTUPINFOW
        si.dwFlags = 0x00000100                             # STARTF_USESTDHANDLES
        si.hStdInput = hIn
        si.hStdOutput = hOut
        si.hStdError = hOut
        s = Ref(_win32_startupinfo(si))
        info = Ref(WIN32_PROCESS_INFORMATION(C_NULL, C_NULL, 0, 0))
        rc = @ccall "kernel32".CreateProcessW(
            C_NULL::Ptr{UInt16}, _win32_z(cmd)::Ptr{UInt16}, C_NULL::Ptr{Cvoid},
            C_NULL::Ptr{Cvoid}, 1::WIN_BOOL, 0::UInt32, C_NULL::Ptr{Cvoid},
            C_NULL::Ptr{UInt16}, s::Ref{WIN32_STARTUPINFOEXW},
            info::Ref{WIN32_PROCESS_INFORMATION}
        )::WIN_BOOL
        rc == 0 && return nothing
        return (info[].hProcess, info[].hThread, Int(info[].dwProcessId))
    end

    function _wincon_write_input(h::Ptr{Cvoid}, ir::Vector{UInt32})::Union{Nothing, Int}
        written = Ref{UInt32}(0)
        rc = @ccall "kernel32".WriteConsoleInputW(
            h::Ptr{Cvoid}, ir::Ptr{UInt32}, (length(ir) ÷ 5)::UInt32, written::Ref{UInt32}
        )::WIN_BOOL
        return rc == 0 ? nothing : Int(written[])
    end

    "`CONSOLE_SCREEN_BUFFER_INFO` is 11 words: `dwSize`, `dwCursorPosition` at 3, `wAttributes`, `srWindow` at 6, `dwMaximumWindowSize`."
    function _wincon_buffer_info(h::Ptr{Cvoid})::Union{Nothing, wincon_buffer_info}
        v = zeros(Int16, 11)
        rc = @ccall "kernel32".GetConsoleScreenBufferInfo(
            h::Ptr{Cvoid}, v::Ptr{Int16}
        )::WIN_BOOL
        rc == 0 && return nothing
        return wincon_buffer_info(v[3], v[4], v[6], v[7], v[8], v[9])
    end

    function _wincon_read_output(
        h::Ptr{Cvoid}, left::Int, right::Int, top::Int
    )::Union{Nothing, Vector{UInt32}}
        cols = right - left + 1
        cbuf = zeros(UInt32, cols)
        region = Int16[left % Int16, top % Int16, right % Int16, top % Int16]
        rc = @ccall "kernel32".ReadConsoleOutputW(
            h::Ptr{Cvoid}, cbuf::Ptr{UInt32}, _wincon_coord(cols, 1)::UInt32, 0::UInt32,
            region::Ptr{Int16}
        )::WIN_BOOL
        return rc == 0 ? nothing : cbuf
    end

    "The calls of Windows the functions above make."
    const WINCON_WIN32 = (
        last_error=win32_get_last_error,
        format_message=_wincon_format_message,
        open_conin=_wincon_open_conin,
        create_screen_buffer=() -> (@ccall "kernel32".CreateConsoleScreenBuffer(
            0xc0000000::UInt32, 3::UInt32, _wincon_sa()::Ptr{UInt64}, 1::UInt32,
            C_NULL::Ptr{Cvoid}
        )::Ptr{Cvoid}),
        alloc_console=() -> (@ccall "kernel32".AllocConsole()::WIN_BOOL) != 0,
        free_console=() -> (@ccall "kernel32".FreeConsole()::WIN_BOOL) != 0,
        hide_console_window=_wincon_hide_window,
        close_handle=win32_close_handle,
        get_console_mode=win32_get_console_mode,
        set_console_mode=(h, mode) ->
            (@ccall "kernel32".SetConsoleMode(
                h::Ptr{Cvoid}, mode::UInt32
            )::WIN_BOOL) != 0,
        set_window_info=_wincon_set_window_info,
        set_screen_buffer_size=(h, cols, rows) ->
            (@ccall "kernel32".SetConsoleScreenBufferSize(
                h::Ptr{Cvoid}, _wincon_coord(cols, rows)::UInt32
            )::WIN_BOOL) != 0,
        create_process=_wincon_create_process,
        terminate_process=(h, code) ->
            (@ccall "kernel32".TerminateProcess(
                h::Ptr{Cvoid}, code::UInt32
            )::WIN_BOOL) != 0,
        wait_for_single_object=win32_wait_for_single_object,
        get_exit_code=win32_get_exit_code,
        write_console_input=_wincon_write_input,
        screen_buffer_info=_wincon_buffer_info,
        read_console_output=_wincon_read_output
    )

    "The one console of the process (winconsole4pl.c `static wincon console`)."
    const WINCON_CONSOLE = wincon()

    # ORIGINAL (S13PKNAMES): the foreign call shapes of the predicates (the extension tables are varargs).
    for (va, f, n) in (
        (:win_console_open2_va, :win_console_open, 2),
        (:win_console_spawn1_va, :win_console_spawn, 1),
        (:win_console_wait2_va, :win_console_wait, 2),
        (:win_console_kill0_va, :win_console_kill, 0),
        (:win_console_send1_va, :win_console_send, 1),
        (:win_console_key1_va, :win_console_key, 1),
        (:win_console_mode2_va, :win_console_mode, 2),
        (:win_console_size2_va, :win_console_size, 2),
        (:win_console_resize2_va, :win_console_resize, 2),
        (:win_console_cursor2_va, :win_console_cursor, 2),
        (:win_console_row2_va, :win_console_row, 2),
        (:win_console_close0_va, :win_console_close, 0)
    )
        args = [:(PL__t0 + $i) for i in 0:(n - 1)]
        @eval function $va(
            ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
        )::foreign_t where {T}
            return $f(ld, WINCON_WIN32, WINCON_CONSOLE, $(args...)) ? FTRUE : FFALSE
        end
    end

    # ORIGINAL (S13PKNAMES): the `PL_register_foreign` calls of `install_winconsole4pl`, as the table src/pl-ext.jl binds.
    "The predicates `install_winconsole4pl` registers."
    const winconsole4pl_extension = (
        PL_extension("win_console_open", 2, win_console_open2_va, PL_FA_VARARGS),
        PL_extension("win_console_spawn", 1, win_console_spawn1_va, PL_FA_VARARGS),
        PL_extension("win_console_wait", 2, win_console_wait2_va, PL_FA_VARARGS),
        PL_extension("win_console_kill", 0, win_console_kill0_va, PL_FA_VARARGS),
        PL_extension("win_console_send", 1, win_console_send1_va, PL_FA_VARARGS),
        PL_extension("win_console_key", 1, win_console_key1_va, PL_FA_VARARGS),
        PL_extension("win_console_mode", 2, win_console_mode2_va, PL_FA_VARARGS),
        PL_extension("win_console_size", 2, win_console_size2_va, PL_FA_VARARGS),
        PL_extension("win_console_resize", 2, win_console_resize2_va, PL_FA_VARARGS),
        PL_extension("win_console_cursor", 2, win_console_cursor2_va, PL_FA_VARARGS),
        PL_extension("win_console_row", 2, win_console_row2_va, PL_FA_VARARGS),
        PL_extension("win_console_close", 0, win_console_close0_va, PL_FA_VARARGS)
    )

    # PORT: winconsole4pl.c install_winconsole4pl
    # DIVERGES: binds the predicates into `m` at `_EXT_WINCONSOLE4PL_FIRST + k` (src/pl-ext.jl).
    "Register the predicates of `library(win_console)` in the module `m` (winconsole4pl.c)."
    function install_winconsole4pl(
        gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
    )::Nothing where {T}
        for (k, e) in enumerate(winconsole4pl_extension)
            bindForeign!(
                gd, ld, m, e.predicate_name, e.arity, _EXT_WINCONSOLE4PL_FIRST + k, e.flags
            )
        end
        return nothing
    end
    "The row of `static_extensions` (src/pl-load.jl) for the library."
    const _WINCONSOLE_EXTENSIONS = (("winconsole4pl", install_winconsole4pl),)
else
    "The predicates of winconsole4pl.c: an empty list, this build does not have the library."
    const winconsole4pl_extension = ()
    "The row of `static_extensions` for the library: an empty list, as above."
    const _WINCONSOLE_EXTENSIONS = ()
end
