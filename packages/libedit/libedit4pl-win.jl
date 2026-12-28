# UPSTREAM: swipl-devel packages/libedit/libedit4pl.c @ 5fef39cef071
# CLASS: code
# COPYRIGHT: Copyright (c)  2017-2026, VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13PLAT, S13PLAT2: libedit4pl.c's `__WINDOWS__` arms, over a record `w` of callables as src/pl-nt.jl's; `LIBEDIT_WIN32`, behind
# `Sys.iswindows()`, has the ones that do call Windows, and libedit4pl.jl's functions pass it. The numbers and the layout of
# `INPUT_RECORD` are those of <wincon.h>, <wincontypes.h>, <winbase.h>, <winerror.h> and <winuser.h>, read in the mingw-w64 headers;
# EL_GETSZFN and EL_GETHANDLE those of the bundled fork's histedit.h. NOT RUN on Windows, where the fork must be a DLL of its own.

# libedit/src/histedit.h EL_GETSZFN
const EL_GETSZFN = Cint(27)
# libedit/src/histedit.h EL_GETHANDLE
const EL_GETHANDLE = Cint(28)
"`FILE_TYPE_PIPE` of <winbase.h>."
const EL_FILE_TYPE_PIPE = 3
"`WM_QUIT` of <winuser.h>."
const EL_WM_QUIT = 0x0012
"`ERROR_IO_PENDING` and `ERROR_BROKEN_PIPE` of <winerror.h>."
const EL_ERROR_IO_PENDING = 997
const EL_ERROR_BROKEN_PIPE = 109
# PORT: libedit4pl.c PIPE_READ_EOF
const PIPE_READ_EOF = 0
# PORT: libedit4pl.c PIPE_READ_ERROR
const PIPE_READ_ERROR = -1
# PORT: libedit4pl.c PIPE_READ_PROLOG_EXCEPTION
const PIPE_READ_PROLOG_EXCEPTION = -2
"What `read_char_nt` answers for `goto again`."
const EL_READ_AGAIN = -3

"`KEY_EVENT` and `WINDOW_BUFFER_SIZE_EVENT` of <wincon.h>."
const EL_KEY_EVENT = 0x0001
const EL_WINDOW_BUFFER_SIZE_EVENT = 0x0004
"`sizeof(INPUT_RECORD)`: `WORD EventType`, two bytes of padding, and a union of 16 bytes that starts with `BOOL bKeyDown`."
const EL_SIZEOF_INPUT_RECORD = 20
# PORT: libedit4pl.c MAX_PEEK as EL_MAX_PEEK
"The events `has_interesting_event` looks at (libedit4pl.c)."
const EL_MAX_PEEK = 64
"The virtual keys of <winuser.h> `is_modifier_key` names, in its order."
const EL_MODIFIER_KEYS = (
    0x10, 0x11, 0x12, 0xa0, 0xa1, 0xa2, 0xa3, 0xa4, 0xa5, 0x5b, 0x5c, 0x14, 0x90, 0x91
)

# PORT: libedit4pl.c isconsole
"Whether the handle `h` is a console (libedit4pl.c)."
isconsole(w::NamedTuple, h::Ptr{Cvoid})::Bool = w.get_console_mode(h) !== nothing

# PORT: libedit4pl.c is_modifier_key
"Whether the event of the virtual key `vk` only says that a modifier went down (libedit4pl.c)."
is_modifier_key(vk::Integer)::Bool = vk in EL_MODIFIER_KEYS

# PORT: libedit4pl.c has_interesting_event
# DIVERGES: `w.peek_console_input(h, n)` is `PeekConsoleInput`: the bytes of the records there are, or `nothing` when it fails.
"Whether a key went down or the window changed its size; true also after an error, to wake up (libedit4pl.c)."
function has_interesting_event(w::NamedTuple, h::Ptr{Cvoid})::Bool
    b = w.peek_console_input(h, EL_MAX_PEEK)
    b === nothing && return true
    for at in 0:EL_SIZEOF_INPUT_RECORD:(length(b) - EL_SIZEOF_INPUT_RECORD)
        type = b[at + 1] | (UInt16(b[at + 2]) << 8)
        type == EL_KEY_EVENT && any(!iszero, b[(at + 5):(at + 8)]) && return true
        type == EL_WINDOW_BUFFER_SIZE_EVENT && return true
    end
    return false
end

# PORT: libedit4pl.c win_wait_for_key_down
"Wait at most `timeout` milliseconds for an interesting event of the console `h` (libedit4pl.c)."
function win_wait_for_key_down(w::NamedTuple, h::Ptr{Cvoid}, timeout::Int)::Bool
    start = w.get_tick_count()
    while true
        wait = timeout - (w.get_tick_count() - start)
        (wait > 0 && w.wait_for_single_object(h, wait) == WAIT_OBJECT_0) || return false
        has_interesting_event(w, h) && return true
        w.flush_console_input(h)
    end
end

# PORT: libedit4pl.c win_wait_for_pipe_input
# DIVERGES: `w.peek_named_pipe(h)` is `PeekNamedPipe`: the bytes in the pipe, or `nothing` when it fails.
"Wait at most `timeout` milliseconds for bytes in the pipe `h`; true also at its end (libedit4pl.c)."
function win_wait_for_pipe_input(w::NamedTuple, h::Ptr{Cvoid}, timeout::Int)::Bool
    start = w.get_tick_count()
    while true
        avail = w.peek_named_pipe(h)
        (avail === nothing || avail > 0) && return true
        wait = timeout - (w.get_tick_count() - start)
        wait <= 0 && return false
        w.sleep(min(wait, 10))
    end
end

# PORT: libedit4pl.c Soshandle as el_handle_int
"The `HANDLE` `h` as the context's integer: -1 for none (libedit4pl.c)."
el_handle_int(h::Ptr{Cvoid})::Int = h == C_NULL ? -1 : reinterpret(Int, UInt(h))

# PORT: libedit4pl.c el_write_terminal as el_write_terminal_nt
"Write the control sequence `seq` straight to the terminal (libedit4pl.c)."
function el_write_terminal_nt(w::NamedTuple, el::Ptr{Cvoid}, seq::String)::Nothing
    hOut = w.get_handle(el, 1)
    hOut === nothing || w.write_file(hOut, seq)
    return nothing
end

# PORT: libedit4pl.c wait_for_input as wait_for_input_nt
"Wait up to `timeout` milliseconds for input on libedit's input, a pipe or a console (libedit4pl.c)."
function wait_for_input_nt(w::NamedTuple, el::Ptr{Cvoid}, timeout::Int)::Bool
    hIn = w.get_handle(el, 0)
    w.get_file_type(hIn) == EL_FILE_TYPE_PIPE &&
        return win_wait_for_pipe_input(w, hIn, timeout)
    return win_wait_for_key_down(w, hIn, timeout)
end

# PORT: libedit4pl.c terminal_size_changed as el_epilog_size
"The columns and rows an Epilog window recorded on the output stream; `nothing` for a console (libedit4pl.c)."
function el_epilog_size(ctx::el_context)::Union{Nothing, NTuple{2, Int}}
    (ctx.flags & EPILOG) == 0 && return nothing
    rc, cols, rows = Sgetttysize(ctx.ostream::IOSTREAM)
    return rc == 0 ? (Int(cols), Int(rows)) : nothing
end

# PORT: libedit4pl.c terminal_get_size as el_terminal_size
# DIVERGES: `el_terminal_size` has the body; `terminal_get_size` (libedit4pl.jl) is what C calls.
"The size of an Epilog window for libedit's EL_GETSZFN: `(cols, rows)`, or `nothing`: libedit asks the console (libedit4pl.c)."
function el_terminal_size(ctx::el_context)::Union{Nothing, NTuple{2, Int}}
    size = el_epilog_size(ctx)
    return size !== nothing && size[1] > 0 && size[2] > 0 ? size : nothing
end

# PORT: libedit4pl.c cancel_pending_read
"Take the pending read of `hPipe` down, and wait until the kernel is done with `ov` and its buffer (libedit4pl.c)."
function cancel_pending_read(w::NamedTuple, hPipe::Ptr{Cvoid}, ov)::Nothing
    w.cancel_io(hPipe, ov)
    w.get_overlapped_result(hPipe, ov, true)                    # ERROR_OPERATION_ABORTED
    return nothing
end

# PORT: libedit4pl.c pipe_read_or_msg
# DIVERGES: `ov` is what `w.new_overlapped()` gives (`nothing`: no event); `w.read_file(h, buf, len, ov)` and
# `w.get_overlapped_result(h, ov, wait)` answer the bytes read or `nothing`; `w.peek_message()` takes, translates and dispatches one
# message and answers its number, or `nothing`: WM_QUIT is not dispatched.
"Read at most `len` bytes of the pipe into `buf`, running the Windows messages: the count, or a `PIPE_READ_*` (libedit4pl.c)."
function pipe_read_or_msg(
    ld::PL_local_data, w::NamedTuple, hPipe::Ptr{Cvoid}, buf::Ptr{UInt8}, len::Int
)::Int
    ov = w.new_overlapped()
    ov === nothing && return PIPE_READ_ERROR
    return try
        _pipe_read_or_msg(ld, w, hPipe, buf, len, ov)
    finally
        w.close_overlapped(ov)
    end
end

# ORIGINAL (S13R1110): the part of `pipe_read_or_msg` between the making of `ov` and its closing.
"The read of `pipe_read_or_msg` with its event `ov`, which the caller closes."
function _pipe_read_or_msg(
    ld::PL_local_data, w::NamedTuple, hPipe::Ptr{Cvoid}, buf::Ptr{UInt8}, len::Int, ov
)::Int
    n = w.read_file(hPipe, buf, len, ov)
    n === nothing || return n::Int                              # immediate completion
    err = w.last_error()
    err == EL_ERROR_BROKEN_PIPE && return PIPE_READ_EOF
    if err == ERROR_INVALID_PARAMETER
        Sdprintf(
            Serror(ld)::IOSTREAM, "Input pipe did not enable FILE_FLAG_OVERLAPPED?\n"
        )
        return PIPE_READ_ERROR
    end
    err == EL_ERROR_IO_PENDING || return PIPE_READ_ERROR
    while true
        res = w.msg_wait_ex(ov)
        if res == WAIT_OBJECT_0                             # read completed
            n = w.get_overlapped_result(hPipe, ov, false)
            n === nothing || return n::Int
            return if w.last_error() == EL_ERROR_BROKEN_PIPE
                PIPE_READ_EOF
            else
                PIPE_READ_ERROR
            end
        elseif res == WAIT_OBJECT_0 + 1                     # message in queue
            while true
                msg = w.peek_message()
                msg === nothing && break
                if msg == EL_WM_QUIT
                    cancel_pending_read(w, hPipe, ov)
                    return PIPE_READ_EOF
                end
            end
            if PL_handle_signals(ld) < 0
                cancel_pending_read(w, hPipe, ov)
                return PIPE_READ_PROLOG_EXCEPTION
            end
        else
            cancel_pending_read(w, hPipe, ov)
            return PIPE_READ_ERROR
        end
    end
end

# PORT: libedit4pl.c UTF8_FBN as utf8_fbn
"The bytes that follow the first byte `c` of a character; -1 for a byte that starts none (libedit4pl.c)."
utf8_fbn(c::UInt8)::Int =
    if c < 0x80
        0
    elseif (c & 0xe0) == 0xc0
        1
    elseif (c & 0xf0) == 0xe0
        2
    elseif (c & 0xf8) == 0xf0
        3
    else
        -1
    end

# ORIGINAL (S13PLAT2): the Epilog branch of `read_char`.
"Read one UTF-16 unit of the UTF-8 text of an Epilog window's pipe: 1 and the unit in `cp`, 0 at the end, -1 for an error."
function read_char_pipe(
    ld::PL_local_data, w::NamedTuple, ctx::el_context, hIn::Ptr{Cvoid}, cp::Ptr{Cwchar_t}
)::Int
    if ctx.pending_trail != 0                                   # the rest of a supplementary code point
        unsafe_store!(cp, Cwchar_t(ctx.pending_trail))
        ctx.pending_trail = 0x0000
        return 1
    end
    buffer = zeros(UInt8, 10)
    rd =
        (start::Int, len::Int) -> begin
            ctx.dispatching += 1
            n = GC.@preserve buffer pipe_read_or_msg(
                ld, w, hIn, pointer(buffer) + start, len
            )
            ctx.dispatching -= 1
            return n
        end
    failed =
        (bytes::Int) -> begin
            bytes == PIPE_READ_PROLOG_EXCEPTION &&
                Sset_exception(ld, ctx.istream::IOSTREAM, PL_exception(ld, 0))
            unsafe_store!(cp, Cwchar_t(0))
            return -1
        end
    bytes = rd(0, 1)
    w.check_size(ctx)                                           # a resize during the wait raises no signal here
    if bytes == 0
        unsafe_store!(cp, Cwchar_t(0))                          # end of file
        return 0
    end
    bytes > 0 || return failed(bytes)
    more = utf8_fbn(buffer[1])
    if more == 0
        unsafe_store!(cp, Cwchar_t(buffer[1]))
        return 1
    end
    start = 1
    while more > 0
        bytes = rd(start, more)
        bytes > 0 || return failed(bytes)
        more -= bytes
        start += bytes
    end
    chr = utf8_get_char(buffer, 1)[2]
    if chr > 0xffff
        c = chr - 0x10000
        ctx.pending_trail = (0xdc00 | (c & 0x3ff)) % UInt16
        chr = 0xd800 | (c >> 10)
    end
    unsafe_store!(cp, Cwchar_t(chr))
    return 1
end

# PORT: libedit4pl.c read_char as read_char_nt
# DIVERGES: `w.read_console_input(h)` is `ReadConsoleInputW` of one event: its 20 bytes, none, or `nothing` when it fails.
"Read one character of the console or the pipe: `read_char`'s answer, or `EL_READ_AGAIN` (libedit4pl.c)."
function read_char_nt(
    ld::PL_local_data, w::NamedTuple, ctx::el_context, el::Ptr{Cvoid}, cp::Ptr{Cwchar_t}
)::Int
    hIn = w.get_handle(el, 0)
    (ctx.flags & EPILOG) != 0 && return read_char_pipe(ld, w, ctx, hIn, cp)
    oreader = ctx.reader                                        # Swrite_libedit() asks which thread waits for a key
    ctx.reader = PL_thread_self(ld)
    ev = w.read_console_input(hIn)
    ctx.reader = oreader
    ev === nothing && return -1
    if length(ev) == EL_SIZEOF_INPUT_RECORD
        u16 = at -> UInt16(ev[at + 1]) | (UInt16(ev[at + 2]) << 8)
        type = u16(0)
        if type == EL_KEY_EVENT
            # KEY_EVENT_RECORD at 4: bKeyDown, wRepeatCount, wVirtualKeyCode at 10, wVirtualScanCode, UnicodeChar at 14
            if any(!iszero, view(ev, 5:8)) && !is_modifier_key(u16(10))
                unsafe_store!(cp, Cwchar_t(u16(14)))
                return 1
            end
        elseif type == EL_WINDOW_BUFFER_SIZE_EVENT
            w.refresh(ctx)
        end
    end
    return EL_READ_AGAIN
end

if Sys.iswindows()
    "An `OVERLAPPED` of <minwinbase.h> (32 bytes, `hEvent` last) that stays where it is while Windows has it."
    mutable struct el_overlapped
        Internal::UInt
        InternalHigh::UInt
        Offset::UInt
        hEvent::Ptr{Cvoid}
    end

    function _el_get_handle(el::Ptr{Cvoid}, i::Int)::Union{Nothing, Ptr{Cvoid}}
        h = Ref{Ptr{Cvoid}}(C_NULL)
        rc = @ccall libedit.el_get(
            el::Ptr{Cvoid}, EL_GETHANDLE::Cint; i::Cint, h::Ref{Ptr{Cvoid}}
        )::Cint
        return rc == 0 ? h[] : nothing
    end

    function _el_write_file(h::Ptr{Cvoid}, seq::String)::Bool
        n = Ref{UInt32}(0)
        return (@ccall "kernel32".WriteFile(
            h::Ptr{Cvoid}, seq::Ptr{UInt8}, sizeof(seq)::UInt32, n::Ref{UInt32},
            C_NULL::Ptr{Cvoid}
        )::WIN_BOOL) != 0
    end

    function _el_write_console(h::Ptr{Cvoid}, s::Vector{UInt16})::Bool
        n = Ref{UInt32}(0)
        return (@ccall "kernel32".WriteConsoleW(
            h::Ptr{Cvoid}, s::Ptr{UInt16}, length(s)::UInt32, n::Ref{UInt32},
            C_NULL::Ptr{Cvoid}
        )::WIN_BOOL) != 0
    end

    "`ReadConsoleW` into `size` bytes at `buf`: the bytes read, or -1."
    function _el_read_console(h::Ptr{Cvoid}, buf::Ptr{UInt8}, size::Int)::Int
        n = Ref{UInt32}(0)
        rc = @ccall gc_safe = true "kernel32".ReadConsoleW(
            h::Ptr{Cvoid}, buf::Ptr{UInt8}, (size ÷ 2)::UInt32, n::Ref{UInt32},
            C_NULL::Ptr{Cvoid}
        )::WIN_BOOL
        return rc == 0 ? -1 : 2 * Int(n[])
    end

    function _el_console_input(h::Ptr{Cvoid})::Union{Nothing, Vector{UInt8}}
        b = zeros(UInt32, 5)
        n = Ref{UInt32}(0)
        rc = @ccall gc_safe = true "kernel32".ReadConsoleInputW(
            h::Ptr{Cvoid}, b::Ptr{UInt32}, 1::UInt32, n::Ref{UInt32}
        )::WIN_BOOL
        rc == 0 && return nothing
        return n[] == 1 ? collect(reinterpret(UInt8, b)) : UInt8[]
    end

    function _el_peek_console_input(
        h::Ptr{Cvoid}, max::Int
    )::Union{Nothing, Vector{UInt8}}
        b = zeros(UInt32, 5 * max)
        n = Ref{UInt32}(0)
        rc = @ccall "kernel32".PeekConsoleInputW(
            h::Ptr{Cvoid}, b::Ptr{UInt32}, max::UInt32, n::Ref{UInt32}
        )::WIN_BOOL
        rc == 0 && return nothing
        return collect(reinterpret(UInt8, b[1:(5 * Int(n[]))]))
    end

    function _el_peek_named_pipe(h::Ptr{Cvoid})::Union{Nothing, Int}
        n = Ref{UInt32}(0)
        rc = @ccall "kernel32".PeekNamedPipe(
            h::Ptr{Cvoid}, C_NULL::Ptr{Cvoid}, 0::UInt32, C_NULL::Ptr{UInt32},
            n::Ref{UInt32}, C_NULL::Ptr{UInt32}
        )::WIN_BOOL
        return rc == 0 ? nothing : Int(n[])
    end

    function _el_new_overlapped()::Union{Nothing, el_overlapped}
        ev = @ccall "kernel32".CreateEventW(
            C_NULL::Ptr{Cvoid}, 1::WIN_BOOL, 0::WIN_BOOL, C_NULL::Ptr{UInt16}
        )::Ptr{Cvoid}
        return ev == C_NULL ? nothing : el_overlapped(0, 0, 0, ev)
    end

    # The count goes to `InternalHigh` too; a pending read must not write into a `Ref` that is gone: NULL.
    function _el_read_file(
        h::Ptr{Cvoid}, buf::Ptr{UInt8}, len::Int, ov::el_overlapped
    )::Union{Nothing, Int}
        rc = @ccall "kernel32".ReadFile(
            h::Ptr{Cvoid}, buf::Ptr{UInt8}, len::UInt32, C_NULL::Ptr{UInt32},
            ov::Ref{el_overlapped}
        )::WIN_BOOL
        return rc == 0 ? nothing : Int(ov.InternalHigh)
    end

    function _el_overlapped_result(
        h::Ptr{Cvoid}, ov::el_overlapped, wait::Bool
    )::Union{Nothing, Int}
        n = Ref{UInt32}(0)
        rc = @ccall gc_safe = true "kernel32".GetOverlappedResult(
            h::Ptr{Cvoid}, ov::Ref{el_overlapped}, n::Ref{UInt32}, wait::WIN_BOOL
        )::WIN_BOOL
        return rc == 0 ? nothing : Int(n[])
    end

    "`MsgWaitForMultipleObjectsEx(1, &ov.hEvent, INFINITE, QS_POSTMESSAGE, MWMO_INPUTAVAILABLE)`."
    function _el_msg_wait_ex(ov::el_overlapped)::Int
        hs = Ref(ov.hEvent)
        return Int(
            @ccall gc_safe = true "user32".MsgWaitForMultipleObjectsEx(
                1::UInt32, hs::Ref{Ptr{Cvoid}}, WIN32_INFINITE::UInt32, 0x0008::UInt32,
                0x0004::UInt32
            )::UInt32
        )
    end

    function _el_peek_message()::Union{Nothing, Int}
        msg = Ref(WIN32_MSG(C_NULL, 0, 0, 0, 0, 0, 0))
        rc = @ccall "user32".PeekMessageW(
            msg::Ref{WIN32_MSG}, C_NULL::Ptr{Cvoid}, 0::UInt32, 0::UInt32,
            WIN32_PM_REMOVE::UInt32
        )::WIN_BOOL
        rc == 0 && return nothing
        if msg[].message != EL_WM_QUIT
            @ccall "user32".TranslateMessage(msg::Ref{WIN32_MSG})::WIN_BOOL
            @ccall "user32".DispatchMessageW(msg::Ref{WIN32_MSG})::Int
        end
        return Int(msg[].message)
    end

    "The calls of Windows and of the fork the functions above make."
    const LIBEDIT_WIN32 = (
        get_handle=_el_get_handle,
        write_file=_el_write_file,
        write_console=_el_write_console,
        read_console=_el_read_console,
        read_console_input=_el_console_input,
        peek_console_input=_el_peek_console_input,
        flush_console_input=h ->
            (@ccall "kernel32".FlushConsoleInputBuffer(
                h::Ptr{Cvoid}
            )::WIN_BOOL) != 0,
        peek_named_pipe=_el_peek_named_pipe,
        get_file_type=h ->
            Int(@ccall "kernel32".GetFileType(h::Ptr{Cvoid})::UInt32),
        get_console_mode=win32_get_console_mode,
        get_tick_count=() -> (@ccall "kernel32".GetTickCount64()::UInt64) % Int,
        wait_for_single_object=win32_wait_for_single_object,
        sleep=win32_sleep_ms,
        last_error=win32_get_last_error,
        new_overlapped=_el_new_overlapped,
        close_overlapped=ov -> win32_close_handle(ov.hEvent),
        read_file=_el_read_file,
        cancel_io=(h, ov) ->
            (@ccall "kernel32".CancelIoEx(
                h::Ptr{Cvoid}, ov::Ref{el_overlapped}
            )::WIN_BOOL) != 0,
        get_overlapped_result=_el_overlapped_result,
        msg_wait_ex=_el_msg_wait_ex,
        peek_message=_el_peek_message,
        check_size=check_terminal_size,
        refresh=refresh
    )
end
