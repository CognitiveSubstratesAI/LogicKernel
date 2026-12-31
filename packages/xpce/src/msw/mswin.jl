# UPSTREAM: swipl-devel packages/xpce/src/msw/mswin.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1995-2025, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# XPCE.jl includes the file on Windows only; it loads on every system, ws_default_scrollbar_width() excepted, whose name sdl/sdl.jl
# defines elsewhere. Written, not verified on the system itself. C defines UNICODE here: a function of Windows is the `W` one, a TCHAR
# is a `Cwchar_t`. The C types of the functions called are those of the headers msw/headers.jl names: GetCurrentProcessId()
# processthreadsapi.h:303, SHGetSpecialFolderPathW() shlobj.h:719, GetSystemMetrics() winuser.h:3192,
# FormatMessageW() winbase.h:1203, GetLogicalDriveStringsA() winbase.h:1386, CreateNamedPipeA() winbase.h:2258,
# CreateFileA() fileapi.h:53.

"The global and static variables of mswin.c."
mutable struct mswin_state
    ThePceHInstance::Ptr{Cvoid}        # Global handle
    ThePceThread::UInt32               # Dispatching thread
    @atomic pipe_gensym::Int32         # of CreatePipeEx()
end
const S_mswin = mswin_state(C_NULL, 0, 0)

# PORT: mswin.c nameToTCHAR
nameToTCHAR(nm)::Vector{Cwchar_t} = nameToWC(nm, nothing)
# PORT: mswin.c TCHARToName
TCHARToName(s::Vector{Cwchar_t})::Union{Nothing, Name} =
    WCToName(s, something(findfirst(iszero, s), length(s) + 1) - 1)

# ── DLL STUFF ───────────────────────────────────────────────────────────────────────────────────────────

# PORT: mswin.c DllMain
# DIVERGES: nothing calls it. Windows does when it loads the DLL xpce is in, and here there is no such DLL: ThePceHInstance, which only a
# debug message prints, stays 0.
function DllMain(instance_::Ptr{Cvoid}, reason::Int, reserved::Ptr{Cvoid})::Bool
    if reason == DLL_PROCESS_ATTACH
        S_mswin.ThePceHInstance = instance_
    elseif reason == DLL_THREAD_ATTACH
    elseif reason == DLL_THREAD_DETACH
    end

    return true
end

# PORT: mswin.c ws_getpid
function ws_getpid()::Int
    @DEBUG NAME_instance Cprintf("HINSTANCE is %d\n", UInt(S_mswin.ThePceHInstance))

    return Int(@ccall "kernel32".GetCurrentProcessId()::UInt32)
end

# ORIGINAL: the loops of ws_appdata(): the directory `buf` with `/` for `\`, and `/sub` after it.
function appdata_mswin(buf::Vector{Cwchar_t}, sub::Union{Nothing, String})::Vector{Cwchar_t}
    e = something(findfirst(iszero, buf), length(buf) + 1) - 1
    path = Cwchar_t[c == Cwchar_t('\\') ? Cwchar_t('/') : c for c in view(buf, 1:e)]

    if sub !== nothing
        push!(path, Cwchar_t('/'))
        append!(path, Cwchar_t.(codeunits(sub)))
    end

    return path
end

# PORT: mswin.c ws_appdata
"The application data directory of the user, `sub` in it."
function ws_appdata(sub::Union{Nothing, String})::Union{Nothing, Name}
    buf = zeros(Cwchar_t, max(PATH_MAX, MAX_PATH))

    if (@ccall "shell32".SHGetSpecialFolderPathW(
        C_NULL::Ptr{Cvoid}, buf::Ptr{Cwchar_t}, CSIDL_APPDATA::Cint, 1::Cint
    )::Cint) != 0
        return TCHARToName(appdata_mswin(buf, sub))
    end

    return nothing
end

# PORT: mswin.c ws_mousebuttons
ws_mousebuttons()::Int = Int(@ccall "user32".GetSystemMetrics(SM_CMOUSEBUTTONS::Cint)::Cint)

@static if Sys.iswindows()
    # PORT: mswin.c ws_default_scrollbar_width
    function ws_default_scrollbar_width()::PceInt
        w = @ccall "user32".GetSystemMetrics(SM_CXHSCROLL::Cint)::Cint     # Is this the right one?

        return toInt(Int(w))
    end
end

# PORT: mswin.c MAXMESSAGE
const MAXMESSAGE = 1024

# PORT: mswin.c WinStrError
# SYNC 11.0.4: c1de7c73d (the language of the system, no ".\r\n" at the end)
"The message of the system for `error`."
function WinStrError(error::Integer)::Union{Nothing, Name}
    msg = zeros(Cwchar_t, MAXMESSAGE)
    len = @ccall "kernel32".FormatMessageW(
        (FORMAT_MESSAGE_FROM_SYSTEM | FORMAT_MESSAGE_IGNORE_INSERTS)::UInt32,
        C_NULL::Ptr{Cvoid}, (error % UInt32)::UInt32,
        0::UInt32, msg::Ptr{Cwchar_t}, MAXMESSAGE::UInt32, C_NULL::Ptr{Cvoid}
    )::UInt32

    return TCHARToName(message_mswin(msg, Int(len), error))
end

# ORIGINAL: the end of WinStrError(): what becomes of the `len` characters FormatMessage() has put into `msg`.
function message_mswin(msg::Vector{Cwchar_t}, len::Int, error::Integer)::Vector{Cwchar_t}
    len == 0 && return Cwchar_t.(codeunits("Windows error $(error % Int32)"))
    # delete the trailing ".\r\n"
    while len > 0 &&
          msg[len] in (Cwchar_t('\n'), Cwchar_t('\r'), Cwchar_t(' '), Cwchar_t('.'))
        len -= 1
    end

    return msg[1:len]
end

# PORT: mswin.c get_logical_drive_strings
function get_logical_drive_strings(bufsize::Int, buf::Vector{UInt8})::Int
    return Int(
        @ccall "kernel32".GetLogicalDriveStringsA(bufsize::UInt32, buf::Ptr{UInt8})::UInt32
    )
end

# ── PIPES ───────────────────────────────────────────────────────────────────────────────────────────────

# ORIGINAL: the lines of CreatePipeEx() that generate a unique name using process ID + tick count
function pipe_name_mswin(pid::UInt32)::String
    n = @atomic S_mswin.pipe_gensym += Int32(1)
    return "\\\\.\\Pipe\\anon.$(pid).$(n % UInt32)"
end

# PORT: mswin.c CreatePipeEx
"""
Create an anonymous-like pipe with optional overlapped support.  Works by creating a local named pipe with a unique name and connecting
both ends.

  - `hReadPipe`, `hWritePipe`: receive the handles
  - `lpPipeAttributes`: security attributes
  - `nSize`: buffer size
  - `dwReadMode`, `dwWriteMode`: flags for the handles (e.g., FILE_FLAG_OVERLAPPED)

True on success, false on failure (call GetLastError()).
"""
@pce function CreatePipeEx(
    hReadPipe::Ref{Ptr{Cvoid}},
    hWritePipe::Ref{Ptr{Cvoid}},
    lpPipeAttributes::Ptr{Cvoid},
    nSize::UInt32,
    dwReadMode::UInt32,
    dwWriteMode::UInt32
)::Bool
    pipeName = pipe_name_mswin(@ccall "kernel32".GetCurrentProcessId()::UInt32)

    hReadTmp = @ccall "kernel32".CreateNamedPipeA(
        pipeName::Cstring,
        (PIPE_ACCESS_INBOUND | dwReadMode)::UInt32,
        (PIPE_TYPE_BYTE | PIPE_WAIT)::UInt32,
        1::UInt32,                                 # max instances
        nSize::UInt32, nSize::UInt32,
        0::UInt32,                                 # default timeout
        lpPipeAttributes::Ptr{Cvoid}
    )::Ptr{Cvoid}
    hReadTmp == INVALID_HANDLE_VALUE && return false

    hWriteTmp = @ccall "kernel32".CreateFileA(
        pipeName::Cstring,
        GENERIC_WRITE::UInt32,
        0::UInt32,                                 # no sharing
        lpPipeAttributes::Ptr{Cvoid},
        OPEN_EXISTING::UInt32,
        (FILE_ATTRIBUTE_NORMAL | dwWriteMode)::UInt32,
        C_NULL::Ptr{Cvoid}
    )::Ptr{Cvoid}
    if hWriteTmp == INVALID_HANDLE_VALUE
        CloseHandle(hReadTmp)
        return false
    end

    hReadPipe[] = hReadTmp
    hWritePipe[] = hWriteTmp
    return true
end
