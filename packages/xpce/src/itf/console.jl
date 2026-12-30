# UPSTREAM: swipl-devel packages/xpce/src/itf/console.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1995-2013, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# XPCE Console IO is only used for debugging purposes. On Unix systems this IO will normally be bound to Unix stdout/stdin. On
# strictly window based systems you may redefine these functions to use a window.
#
#   vCprintf(fmt, args)    Behaves like: vprintf(fmt, args)
#   Cputchar(chr)          Behaves like: putchar(chr)
#   Cflush()               Behaves like: fflush(stdout)
#   Cgetline(buf, size)    Behaves like: fgets(buf, size, stdin)
#
# C's `stdin` and `stdout` are Julia's, of a type that is known only when the program runs: a call on one goes through `Base.invokelatest`,
# as C's stdio goes through the `FILE *`.

"The variables of console.c."
mutable struct console_state
    console_in::Union{Nothing, IO}
    console_out::Union{Nothing, IO}
    allocated::Bool                # ensure_console
end
const S_console = console_state(nothing, nothing, false)

@static if Sys.iswindows()
    # PORT: console.c ensure_console
    """
    Whenever a stand-alone XPCE/Something application writes explicitely to the console, this stub will allocate a console to
    write to. Note the use of _IONBF, instead of _IOLBF which would be much more natural. It doesn't appear to work however
    (Windows-NT 4.0, MSVC 4.2).
    """
    function ensure_console()::Bool
        S = S_console

        if !S.allocated
            S.allocated = true
            if @ccall("kernel32".AllocConsole()::Cint) != 0
                hin = @ccall "kernel32".GetStdHandle((-10 % UInt32)::UInt32)::Ptr{Cvoid}
                hout = @ccall "kernel32".GetStdHandle((-11 % UInt32)::UInt32)::Ptr{Cvoid}
                in_ = @ccall _open_osfhandle(hin::Ptr{Cvoid}, 0x0000::Cint)::Cint        # _O_RDONLY
                out = @ccall _open_osfhandle(hout::Ptr{Cvoid}, 0x0008::Cint)::Cint       # _O_APPEND

                S.console_in = Base.fdio(Int(in_))
                S.console_out = Base.fdio(Int(out))
            end
        end

        return true
    end
else
    # PORT: console.c ensure_console
    function ensure_console()::Bool
        S_console.console_in = stdin
        S_console.console_out = stdout

        return true
    end
end

# PORT: console.c Stub__vCprintf
function Stub__vCprintf(fmt::String, args::Tuple)::Nothing
    if ensure_console()
        out = S_console.console_out::IO
        Base.invokelatest(print, out, cformat(fmt, args))
        Sys.iswindows() && Base.invokelatest(flush, out)                      # _IONBF
    end
    return nothing
end

# PORT: console.c Stub__Cputchar
@pce function Stub__Cputchar(chr::Int)::Int
    if ensure_console()
        out = S_console.console_out::IO
        Base.invokelatest(write, out, chr % UInt8)
        Sys.iswindows() && Base.invokelatest(flush, out)
        return Int(chr % UInt8)
    else
        return EOF                                         # signal error
    end
end

# PORT: console.c Stub__Cgetline
"C's fgets(): at most `size - 1` bytes, up to and with the first newline, and a 0 byte; `nothing` at the end of the input."
@pce function Stub__Cgetline(line::Vector{charA}, size::Int)::Union{Nothing, Vector{charA}}
    if ensure_console()
        in_ = S_console.console_in::IO
        return Base.invokelatest(
            fgets_console, line, size, in_
        )::Union{Nothing, Vector{charA}}
    else
        return nothing                                     # signal error
    end
end
function fgets_console(
    line::Vector{charA}, size::Int, in_::IO
)::Union{Nothing, Vector{charA}}
    n = 0
    while n < size - 1 && !eof(in_)
        line[n += 1] = read(in_, UInt8)
        line[n] == UInt8('\n') && break
    end
    n == 0 && size > 1 && return nothing
    line[n + 1] = 0x00
    return line
end

# PORT: console.c Stub__Cflush
@pce function Stub__Cflush()::Nothing
    if ensure_console()
        Base.invokelatest(flush, S_console.console_out::IO)
    end
end
