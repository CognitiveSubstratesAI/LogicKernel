# UPSTREAM: swipl-devel src/pl-ntconsole.c @ b610936f1d70
# CLASS: code
# COPYRIGHT: Copyright (c)  1995-2025, University of Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13PLAT5: the console of a Windows build. src/pl-ntconsole.jl holds the logic of pl-ntconsole.c over a seam (`console_api`) and
# over its own stream record; here are the Win32 calls of that seam and the binding to the three standard streams of an engine.
#
# DIVERGES (cited by number):
# (1) a stream's functions are a filter (`AbstractSfilter`, src/os/pl-stream.jl): `s.functions` and `s.filter` are replaced where the C
#     replaces `s->functions` and `s->handle`, and `close` puts the two back;
# (2) `ENC_WCHAR` of a Windows build is UTF-16 in the machine's order: `ENC_UTF16LE`, the kernel's `ENC_WCHAR` has four bytes.
# The prototypes: mingw-w64 consoleapi.h:101 and :105, consoleapi2.h:64-72 and :91, fileapi.h (WriteFile).

"The words of a `CONSOLE_SCREEN_BUFFER_INFO` (22 bytes: `dwSize` X and Y, `dwCursorPosition`, `wAttributes` at 8, `srWindow`, `dwMaximumWindowSize`)."
_ntc_buffer_info(info::Vector{UInt16})::console_screen_buffer_info =
    console_screen_buffer_info(Int(info[5]), Int(info[1] % Int16), Int(info[2] % Int16))

if Sys.iswindows()
    "The Win32 console calls themselves (pl-ntconsole.c)."
    struct win32_console_api <: console_api end

    _ntc_handle(h::UInt)::Ptr{Cvoid} = Ptr{Cvoid}(h)

    function WriteConsoleW(
        ::win32_console_api, h::UInt, buf::Vector{UInt16}, from::Int, n::Int
    )::Union{Nothing, Int}
        done = Ref{UInt32}(0)
        rc = GC.@preserve buf ccall(
            (:WriteConsoleW, "kernel32"), stdcall, WIN_BOOL,
            (Ptr{Cvoid}, Ptr{UInt16}, UInt32, Ptr{UInt32}, Ptr{Cvoid}), _ntc_handle(h),
            pointer(buf, from + 1), n, done, C_NULL
        )
        return rc == 0 ? nothing : Int(done[])
    end

    function WriteFile(
        ::win32_console_api, h::UInt, buf::Vector{UInt16}, from::Int, n::Int
    )::Union{Nothing, Int}
        done = Ref{UInt32}(0)
        rc = GC.@preserve buf ccall(
            (:WriteFile, "kernel32"), stdcall, WIN_BOOL,
            (Ptr{Cvoid}, Ptr{UInt16}, UInt32, Ptr{UInt32}, Ptr{Cvoid}), _ntc_handle(h),
            pointer(buf, from + 1), n, done, C_NULL
        )
        return rc == 0 ? nothing : Int(done[])
    end

    function GetConsoleScreenBufferInfo(
        ::win32_console_api, h::UInt
    )::Union{Nothing, console_screen_buffer_info}
        info = zeros(UInt16, 11)
        rc = ccall(
            (:GetConsoleScreenBufferInfo, "kernel32"), stdcall, WIN_BOOL,
            (Ptr{Cvoid}, Ptr{UInt16}), _ntc_handle(h), info
        )
        return rc == 0 ? nothing : _ntc_buffer_info(info)
    end

    function SetConsoleTextAttribute(::win32_console_api, h::UInt, attr::Int)::Nothing
        ccall(
            (:SetConsoleTextAttribute, "kernel32"), stdcall, WIN_BOOL,
            (Ptr{Cvoid}, UInt16), _ntc_handle(h), attr % UInt16
        )
        return nothing
    end

    GetConsoleMode(::win32_console_api, h::UInt)::Union{Nothing, Int} =
        win32_get_console_mode(_ntc_handle(h))

    SetConsoleMode(::win32_console_api, h::UInt, mode::Int)::Bool =
        ccall(
            (:SetConsoleMode, "kernel32"), stdcall, WIN_BOOL, (Ptr{Cvoid}, UInt32),
            _ntc_handle(h), mode % UInt32
        ) != 0

    # a read of a console waits for the user: the call is GC-safe, the buffer is preserved by ccall
    function ReadConsoleW(
        ::win32_console_api, h::UInt, buf::Vector{UInt16}
    )::Union{Nothing, Int}
        done = Ref{UInt32}(0)
        rc = @ccall gc_safe = true "kernel32".ReadConsoleW(
            _ntc_handle(h)::Ptr{Cvoid}, buf::Ptr{UInt16}, length(buf)::UInt32,
            done::Ptr{UInt32}, C_NULL::Ptr{Cvoid}
        )::WIN_BOOL
        return rc == 0 ? nothing : Int(done[])
    end

    GetStdHandle(::win32_console_api, which::Int)::UInt =
        UInt(win32_get_std_handle(which % UInt32))

    WinError(::win32_console_api)::Union{Nothing, String} = WinError()

    # PORT: pl-ntconsole.c win32_console_size as win32_console_size
    # (the method on a stream of the engine)
    "The size of the console `s` writes to: `(columns, rows)`, or `nothing` (pl-ntconsole.c)."
    function win32_console_size(
        s::Union{Nothing, IOSTREAM}
    )::Union{Nothing, Tuple{Int, Int}}
        s === nothing && return nothing
        h = Swinhandle(s)
        h == C_NULL && return nothing
        csbi = GetConsoleScreenBufferInfo(win32_console_api(), UInt(h))
        return csbi === nothing ? nothing : (csbi.cols, csbi.rows)
    end

    # ORIGINAL (S13PLAT5): difference (1).
    "The console functions of one standard stream, and what the stream had before."
    mutable struct console_stream{LD} <: AbstractSfilter
        const ld::LD
        const cs::console_state{win32_console_api}
        const as::ansi_stream
        const s::IOSTREAM
        const org_functions::IOFUNCTIONS
        const org_filter::Union{Nothing, Base.RefValue{AbstractSfilter}}
    end

    function Sfilter_read(
        c::console_stream, mem::Vector{UInt8}, from::Int, size::Int
    )::Int
        sui = Suser_input(c.ld)
        c.cs.Suser_input = sui === c.s ? c.as.pStream : nothing
        sui === c.s && (c.as.pStream.ttymode = PL_ttymode(c.ld, c.s))
        buffer = Vector{UInt16}(undef, size ÷ 2)
        n = Sread_win32_console(c.cs, c.as, buffer)
        n > 0 && copyto!(mem, from, reinterpret(UInt8, buffer), 1, n)
        return n
    end

    function Sfilter_write(
        c::console_stream, mem::Vector{UInt8}, from::Int, size::Int
    )::Int
        units = Vector{UInt16}(undef, size ÷ 2)
        copyto!(reinterpret(UInt8, units), 1, mem, from, 2 * length(units))
        c.as.pStream.flags = c.s.flags                  # SIO_LBUF and SIO_NBUF are read there
        return write_ansi(c.cs.api, c.as, units)
    end

    function Sfilter_close(c::console_stream)::Int
        rc = close_ansi(c.cs, c.as)
        if rc == 0
            c.s.functions = c.org_functions
            c.s.filter = c.org_filter
        end
        return rc
    end

    function Sfilter_control(c::console_stream, op::Int, arg)::Int
        rc, out = control_ansi(c.cs.api, c.as, op)
        if out isa UInt && arg isa Base.RefValue{Ptr{Cvoid}}
            arg[] = Ptr{Cvoid}(out)
        elseif out isa Int && arg isa Base.RefValue{Int64}
            arg[] = out
        elseif out isa String && arg isa Base.RefValue{Union{Nothing, String}}
            arg[] = out
        end
        return rc
    end

    # PORT: pl-ntconsole.c PL_w32_wrap_ansi_console as PL_w32_wrap_ansi_console
    # (the method on an engine: its three standard streams)
    "Give the standard streams the console functions where all three are consoles; whether they are (pl-ntconsole.c)."
    function PL_w32_wrap_ansi_console(
        gd::PL_global_data{T}, ld::LD
    )::Bool where {T, LD <: PL_local_data{T}}
        streams = (Sinput(ld), Soutput(ld), Serror(ld))
        any(isnothing, streams) && return false
        sin, sout, serr = map(
            (s, fd) -> ansi_iostream(s.flags; handle=fd, encoding=s.encoding), streams,
            (0, 1, 2)
        )
        cs = console_state(win32_console_api(), sin, sout, serr)
        PL_w32_wrap_ansi_console(cs) || return false
        for (s, a) in zip(streams, (sin, sout, serr))
            as = a.handle
            as isa ansi_stream || continue
            c = console_stream{LD}(ld, cs, as, s, s.functions, s.filter)
            s.filter = Ref{AbstractSfilter}(c)
            s.functions = Sfilterfunctions
            s.encoding = ENC_UTF16LE                    # (2)
            s.flags = a.flags
        end
        PL_set_prolog_flag(gd, ld, "tty_control", true)
        return true
    end
end
