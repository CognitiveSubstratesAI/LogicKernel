# UPSTREAM: swipl-devel src/pl-nt.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/os/windows/uxnt.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/SWI-Prolog.h @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  1995-2024, University of Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# THE MS-WINDOWS PLATFORM LAYER (pl-nt.c), PLAT2. The kernel runs on Linux, so the Windows API is not called: every Win32 call
# of a function below is an INJECTED CALLABLE, the argument `w` (a `NamedTuple` of the callables the function names in its
# docstring) or a single callable, and the logic around the call (string and path conversion, the table of show commands, the state
# machines of `WinErrorNo` and `PL_dlopen`, flag mapping, error-message selection, the registry walk, the retry loops) is the
# C's, run on Linux against a stand-in the test supplies. A C static is a caller-owned state struct (tools/lint_globals.jl
# refuses module-level mutable state): `WinErrorLang`, `DlState`, `SystemDefaults`. A `wchar_t` is 16 bits on Windows: a wide
# text is a `Vector{UInt16}` of UTF-16 units, NUL-terminated where the C reads to the NUL.
# Left as PLATFORM (the Win32 call and nothing around it, listed in evidence/PLAT2/handoff.md): `CpuCount`, `have_console`,
# `BeginPredDefs`. UNVERIFIED on the kernel: written without a compile (PLAT2 is edit-only); the gate decides.

# ORIGINAL (PLAT2): uxnt.h:128-130's `PATH_MAX` on Windows (the size of the wide buffers `PL_dlopen` fills).
"`PATH_MAX` of the Windows build (src/os/windows/uxnt.h): 32768 wide characters."
const WIN_PATH_MAX = 32768

# ORIGINAL (PLAT2): the Win32 constants the code compares or passes (<winuser.h>, <winbase.h>, <winnt.h>, <shlobj.h>).
const SW_HIDE = 0
const SW_SHOWNORMAL = 1
const SW_SHOWMINIMIZED = 2
const SW_SHOWMAXIMIZED = 3
const SW_MAXIMIZE = 3
const SW_SHOWNOACTIVATE = 4
const SW_SHOW = 5
const SW_MINIMIZE = 6
const SW_SHOWMINNOACTIVE = 7
const SW_SHOWNA = 8
const SW_RESTORE = 9
const SW_SHOWDEFAULT = 10
const WAIT_OBJECT_0 = 0
# pl-nt.c's INVALID_HANDLE_VALUE as the `HANDLE` it is (pl-ntconsole.jl's `INVALID_HANDLE_VALUE` is the UInt one)
const NT_INVALID_HANDLE_VALUE = Ptr{Cvoid}(typemax(UInt))
const MB_OK = 0x00000000
const MB_TASKMODAL = 0x00002000
const CREATE_NO_WINDOW = UInt32(0x08000000)
const EXTENDED_STARTUPINFO_PRESENT = UInt32(0x00080000)
const STARTF_USESTDHANDLES = UInt32(0x00000100)
const LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR = UInt32(0x00000100)
const LOAD_LIBRARY_SEARCH_DEFAULT_DIRS = UInt32(0x00001000)
const REG_SZ = 1
const REG_DWORD = 4
# <winnt.h> MAKELANGID(LANG_ENGLISH, SUBLANG_ENGLISH_UK) = (0x02 << 10) | 0x09; MAKELANGID(LANG_NEUTRAL, SUBLANG_DEFAULT) = (0x01 << 10) | 0x00.
const LANGID_ENGLISH_UK = UInt16(0x0809)
const LANGID_NEUTRAL_DEFAULT = UInt16(0x0400)
# ORIGINAL (PLAT4): the numbers `win_shell`, `win_add_dll_directory`, `win_process_modules`, `win_registry_get_value` and
# `win_get_user_preferred_ui_languages` compare or pass. UNVERIFIED: <winerror.h>, <shellapi.h>, <winnls.h> and <windows.h> are
# not in the pin; the values are the Windows SDK's as recalled, checked by the gate against nothing.
const ERROR_FILE_NOT_FOUND = 2
const ERROR_PATH_NOT_FOUND = 3
const ERROR_BAD_FORMAT = 11
const ERROR_INVALID_PARAMETER = 87
const SE_ERR_FNF = 2
const SE_ERR_PNF = 3
const SE_ERR_ACCESSDENIED = 5
const SE_ERR_OOM = 8
const SE_ERR_SHARE = 26
const SE_ERR_ASSOCINCOMPLETE = 27
const SE_ERR_DDETIMEOUT = 28
const SE_ERR_DDEFAIL = 29
const SE_ERR_DDEBUSY = 30
const SE_ERR_NOASSOC = 31
const SE_ERR_DLLNOTFOUND = 32
const MUI_LANGUAGE_ID = UInt32(0x4)
const MUI_LANGUAGE_NAME = UInt32(0x8)
"`sizeof(HMODULE)` of a 64-bit Windows build, the unit of `win_process_modules`'s buffer."
const HMODULE_SIZE = 8
"`MAXREGSTRLEN` of pl-nt.c: the bytes of the value buffer of `win_registry_get_value`."
const MAXREGSTRLEN = 1024

# PORT: SWI-Prolog.h PL_MSG_EXCEPTION_RAISED
"The value `PL_win_message_proc` returns when handling the message raised an exception (SWI-Prolog.h:1528)."
const PL_MSG_EXCEPTION_RAISED = -1
# PORT: SWI-Prolog.h PL_MSG_IGNORED
"The value `PL_win_message_proc` returns for a message it does not handle (SWI-Prolog.h:1529)."
const PL_MSG_IGNORED = 0
# PORT: SWI-Prolog.h PL_MSG_HANDLED
"The value `PL_win_message_proc` returns for a message it handled (SWI-Prolog.h:1530)."
const PL_MSG_HANDLED = 1

# PORT: pl-nt.c hasConsole
# DIVERGES: `GD->os.gui_app` is the argument `gui_app` (the kernel keeps no such member); `GetStdHandle(STD_OUTPUT_HANDLE)` is
# `get_std_handle()` (a handle, or `nothing` for NT_INVALID_HANDLE_VALUE) and `GetConsoleMode` is `get_console_mode(h)` (a Bool).
"""
    hasConsole(gui_app, get_std_handle, get_console_mode) -> Bool

Whether the process has a console: `gui_app == false` says so, else standard output is a console handle (pl-nt.c).
"""
function hasConsole(
    gui_app::Bool, get_std_handle::Function, get_console_mode::Function
)::Bool
    gui_app == false && return true                     # has been set explicitly
    h = get_std_handle()                                # I found a console
    if h !== nothing && get_console_mode(h)
        return true
    end
    return false                                        # assume we are GUI
end

# PORT: pl-nt.c win_input_ready
# DIVERGES: `Swinhandle(input)` is `swinhandle(input)` (`nothing` for NULL), `WaitForSingleObject(h, 0)` is
# `wait_for_single_object(h, 0)` and `GetNumberOfConsoleInputEvents` is `console_input_events(h)`, which answers the count.
"""
    win_input_ready(input, swinhandle, wait_for_single_object, console_input_events) -> Bool

Whether the console behind `input` has input events pending (pl-nt.c).
"""
function win_input_ready(
    input, swinhandle::Function, wait_for_single_object::Function,
    console_input_events::Function
)::Bool
    hConsole = swinhandle(input)
    hConsole === nothing && return false
    if wait_for_single_object(hConsole, 0) == WAIT_OBJECT_0
        return console_input_events(hConsole) > 0
    end
    return false
end

# PORT: pl-nt.c PlMessage
# DIVERGES: the message is formatted by the caller (`va_list`, `vsprintf` into a 1024-byte buffer); `w` carries `get_std_handle`
# and `get_console_mode` (`hasConsole`), `write_error(text)` (the three `Sfprintf(Serror, ...)`), `hwnd_flag()` (the
# `hwnd` Prolog flag as an integer, or `nothing`) and `message_box(hwnd, text, caption, flags)`; the `static atom_t ATOM_hwnd` is not kept.
"""
    PlMessage(gui_app, w, msg)

Show `msg`: on standard error with the prefix `SWI-Prolog: ` when there is a console, else in a message box owned by the window of
the `hwnd` flag (pl-nt.c).
"""
function PlMessage(gui_app::Bool, w::NamedTuple, msg::String)::Nothing
    if hasConsole(gui_app, w.get_std_handle, w.get_console_mode)
        w.write_error("SWI-Prolog: ")                   # Sfprintf(Serror, "SWI-Prolog: ")
        w.write_error(msg)                              # Svfprintf(Serror, fm, args)
        w.write_error("\n")
    else
        hwndi = w.hwnd_flag()
        hwnd = hwndi === nothing ? 0 : hwndi            # HWND hwnd = NULL; if flag: (HWND)(uintptr_t)hwndi
        w.message_box(hwnd, msg, "SWI-Prolog", MB_OK | MB_TASKMODAL)
    end
    return nothing
end

# ORIGINAL (PLAT2): the two statics of `WinErrorNo` (`lang`, `lang_initialised`), owned by the caller.
"The state of `WinErrorNo`: the language id of the last `FormatMessage` try and whether it is settled."
mutable struct WinErrorLang
    lang::UInt16
    lang_initialised::Int
    WinErrorLang() = new(0, 0)
end

# PORT: pl-nt.c WinErrorNo
# DIVERGES: the statics are `st`; `FormatMessage(...)` is `format_message(id, lang)`, answering the text or `nothing`; the atom made
# of the text (`PL_new_atom`, `stringAtom`) is the text itself (no atom is kept alive); `LocalFree(msg)` has no code yet.
"""
    WinErrorNo(st, format_message, id) -> String

The message of the Windows error `id`: tried in English (UK), then, when no try has yet succeeded, in the neutral language
(pl-nt.c); `Unknown Windows error` when both fail.
"""
function WinErrorNo(st::WinErrorLang, format_message::Function, id::Int)::String
    st.lang_initialised == 0 && (st.lang = LANGID_ENGLISH_UK)       # if ( !lang_initialised ) lang = MAKELANGID(...)
    while true                                                      # again:
        msg = format_message(id, st.lang)
        if msg !== nothing
            st.lang_initialised = 1
            return msg
        else
            if st.lang_initialised == 0
                st.lang = LANGID_NEUTRAL_DEFAULT
                st.lang_initialised = 1
                continue                                            # goto again
            end
            return "Unknown Windows error"
        end
    end
end

# PORT: pl-nt.c WinError
# DIVERGES: `GetLastError()` is `get_last_error()`.
"The message of the last Windows error (pl-nt.c)."
function WinError(
    st::WinErrorLang, format_message::Function, get_last_error::Function
)::String
    id = get_last_error()
    return WinErrorNo(st, format_message, id)
end

# PORT: pl-nt.c Pause as Pause_nt
# DIVERGES: `w` carries `switch_to_thread()`, `create_waitable_timer()` (a handle or `nothing`), `set_waitable_timer(h, ft)`,
# `msg_wait(h)` (the code of `MsgWaitForMultipleObjects`: 0 is `WAIT_OBJECT_0`, 1 `WAIT_OBJECT_0+1`), `pump_messages()` (the
# `PeekMessage`/`TranslateMessage`/`DispatchMessage` loop; false when `PL_exception(0)` was set while dispatching),
# `close_handle(h)`, `sleep_ms(msecs)` and `handle_signals()` (`PL_handle_signals`). The Julia kernel's own `Pause` is
# pl-os.c's `nanosleep` branch (src/os/pl-os.jl); this is the Windows branch, not called by it.
"""
    Pause_nt(w, t) -> Bool

Sleep `t` seconds: a switch of thread for `t <= 0`, else a waitable timer waited for with the message queue served, and, when no
timer can be made, sleeps of 100 ms with the signals handled between (pl-nt.c).
"""
function Pause_nt(w::NamedTuple, t::Float64)::Bool
    if t <= 0.0
        w.switch_to_thread()
        return true
    end

    h = w.create_waitable_timer()
    if h !== nothing
        ft = -unsafe_trunc(Int64, t * 10000000.0)       # -(LONGLONG)(t * 10000000.0), 100 nanosecs per tick
        w.set_waitable_timer(h, ft)
        while true
            rc = w.msg_wait(h)
            if rc == WAIT_OBJECT_0 + 1
                w.pump_messages() || return false       # if ( PL_exception(0) ) return false
                if w.handle_signals() < 0
                    w.close_handle(h)
                    return false
                end
            else
                break
            end
        end
        w.close_handle(h)

        return true
    else                                                # Pre NT implementation
        msecs = unsafe_trunc(UInt32, t * 1000.0)        # (DWORD)(t * 1000.0)

        while msecs >= 100
            w.sleep_ms(100)
            w.handle_signals() < 0 && return false
            msecs -= UInt32(100)
        end
        msecs > 0 && w.sleep_ms(msecs)

        return true
    end
end

# PORT: pl-nt.c ftruncate as ftruncate_nt
# DIVERGES: `_chsize_s` is `chsize_s(fileno, length)`, answering its error number; the C sets the global `errno`, here it is the
# second member of the answer `(return, errno)`. (The branch is `#ifndef HAVE_FTRUNCATE`: `set_end_of_stream/1` of a Windows build.)
"The `ftruncate` of the C runtime without one: `(0, 0)` on success, else `(-1, e)` for the error number `e` (pl-nt.c)."
function ftruncate_nt(chsize_s::Function, fileno::Int, length::Int)::Tuple{Int, Int}
    e = chsize_s(fileno, length)
    e == 0 && return (0, 0)
    return (-1, e)                                      # errno = e
end

# PORT: pl-nt.c CpuTime as CpuTime_nt
# DIVERGES: `GetProcessTimes` is `get_process_times()`, answering `(kernel_high, kernel_low, user_high, user_low)` or `nothing`
# when it fails; the `assert(0)` of the default arm is no code (`CPU_USER` and `CPU_SYSTEM` are the only kinds, src/os/pl-os.jl).
# The Julia kernel's `CpuTime` is pl-os.c's `clock_gettime` branch.
"""
    CpuTime_nt(get_process_times, which) -> Float64

The CPU seconds of the process from the FILETIME of the user (`CPU_USER`) or kernel (`CPU_SYSTEM`) time; 0.0 when the times
cannot be had (pl-nt.c).
"""
function CpuTime_nt(get_process_times::Function, which::Int)::Float64
    times = get_process_times()
    if times !== nothing
        kernel_hi, kernel_lo, user_hi, user_lo = times
        if which == CPU_USER
            hi, lo = user_hi, user_lo
        elseif which == CPU_SYSTEM
            hi, lo = kernel_hi, kernel_lo
        else
            return 0.0                                  # default: assert(0); return 0.0
        end
        t = Float64(hi) * (4294967296.0 * 1.0 * 0.0000001)    # (double)p->dwHighDateTime * (4294967296.0 * ntick nano)
        t += Float64(lo) * (1.0 * 0.0000001)                  # (double)p->dwLowDateTime  * (ntick nano)
    else                                                # '95, Windows 3.1/win32s
        t = 0.0
    end
    return t
end

# ORIGINAL (PLAT2): upstream's `GD->defaults` members `stack_limit` and `table_space` that `setStacksFromKey` writes through
# its `regdefs` table; the kernel keeps them as flags, so the registry defaults land in this caller-owned struct.
"The registry defaults of pl-nt.c: `GD->defaults.stack_limit` and `GD->defaults.table_space`."
mutable struct SystemDefaults
    stack_limit::Int
    table_space::Int
    SystemDefaults() = new(0, 0)
end

# PORT: pl-nt.c setOSPrologFlags as setOSPrologFlags_nt
# DIVERGES: `PL_set_prolog_flag(name, PL_INTEGER | PL_BOOL|FF_READONLY, value)` is the callable `set_flag(name, value)` (the
# kernel's `PL_set_prolog_flag` sets a Boolean only); `CpuCount()` is `cpu_count()` (`GetSystemInfo`, PLATFORM); the `#ifdef MSYS2`
# is the keyword `msys2` (a build property, false here).
"Set the flags of the Windows build: `cpu_count`, and, when built for MSYS2, the read-only `msys2` (pl-nt.c)."
function setOSPrologFlags_nt(
    set_flag::Function, cpu_count::Function; msys2::Bool=false
)::Nothing
    set_flag("cpu_count", cpu_count())
    if msys2
        set_flag("msys2", true)                         # PL_BOOL|FF_READONLY
    end
    return nothing
end

# PORT: pl-nt.c findExecutable
# DIVERGES: `w` carries `get_module_handle(name)` (a handle, `nothing` for NULL), `get_module_file_name(hmod)` (`GetModuleFileNameW`
# of the executable for `nothing`: the path, or `nothing` when 0 characters), `long_file_name(wpath)` (`_xos_long_file_name_toA`)
# and `prolog_path(path)` (`PrologPath`); the path buffers' lengths are Julia strings'; the `DEBUG` message has no code.
"""
    findExecutable(w, module_) -> Union{Nothing, String}

The Prolog path of the executable or, for `module_`, of that module of SWI-Prolog, `nothing` when it cannot be found (pl-nt.c).
"""
function findExecutable(
    w::NamedTuple, module_::Union{Nothing, String}
)::Union{Nothing, String}
    if module_ !== nothing
        hmod = w.get_module_handle(module_)
        if hmod === nothing
            hmod = w.get_module_handle("libswipl.dll")
        end
    else
        hmod = nothing
    end

    wbuf = w.get_module_file_name(hmod)
    if wbuf !== nothing
        p0 = w.long_file_name(wbuf)
        p0 === nothing && return nothing
        return w.prolog_path(p0)
    elseif module_ !== nothing
        return w.prolog_path(module_)
    else
        return nothing
    end
end

# PORT: pl-nt.c findModulePath
# DIVERGES: as `findExecutable`.
"The Prolog path of the loaded module `module_`, `nothing` when it is not loaded or its path is too long (pl-nt.c)."
function findModulePath(w::NamedTuple, module_::String)::Union{Nothing, String}
    hmod = w.get_module_handle(module_)
    if hmod !== nothing
        wbuf = w.get_module_file_name(hmod)
        if wbuf !== nothing
            osp = w.long_file_name(wbuf)
            osp !== nothing && return w.prolog_path(osp)
        end
    end

    return nothing
end

# ORIGINAL (PLAT2): upstream's `showtype types[]` of `get_showCmd`, a table of the names `shell/2` accepts and the `SW_*` command.
"The `SW_*` command of each show name of win_exec/2 and win_shell/2,3, in the order of the C table (pl-nt.c)."
const SHOW_TYPES = (
    ("hide", SW_HIDE), ("maximize", SW_MAXIMIZE), ("minimize", SW_MINIMIZE),
    ("restore", SW_RESTORE), ("show", SW_SHOW), ("showdefault", SW_SHOWDEFAULT),
    ("showmaximized", SW_SHOWMAXIMIZED), ("showminimized", SW_SHOWMINIMIZED),
    ("showminnoactive", SW_SHOWMINNOACTIVE), ("showna", SW_SHOWNA),
    ("shownoactive", SW_SHOWNOACTIVATE), ("shownormal", SW_SHOWNORMAL),
    ("normal", SW_SHOWNORMAL), ("iconic", SW_MINIMIZE)             # compatibility
)

# PORT: pl-nt.c get_showCmd
# DIVERGES: the command is the answer, `nothing` where upstream returns 0 (an error is raised first); `show == 0` is the
# absent argument of win_shell/2.
"""
    get_showCmd(ld, show) -> Union{Nothing, Int}

The `SW_*` command the atom `show` names (`SW_SHOWNORMAL` for the absent argument 0); `domain_error(win_show, Show)` otherwise
(pl-nt.c).
"""
function get_showCmd(ld::PL_local_data{T}, show::term_t)::Union{Nothing, Int} where {T}
    show == 0 && return SW_SHOWNORMAL

    bytes = PL_get_chars(ld, show, CVT_ATOM | CVT_EXCEPTION)
    bytes === nothing && return nothing
    s = String(map(Char, bytes))
    for (name, id) in SHOW_TYPES
        name == s && return id
    end

    PL_error(ld, ERR_DOMAIN, mk_sym(T, :win_show), show)
    return nothing
end

# PORT: pl-nt.c utf8towcs_buffer
# DIVERGES: the buffer is a `Vector{UInt16}` and a code point above 0xFFFF is a surrogate pair (`addWcharBuffer` with a 2-byte
# `wchar_t`: pl-buffer.h:112-122); the text is a `String` (`PL_utf8_code_point` walks its bytes).
"The UTF-16 units of `src` followed by the terminating 0 (pl-nt.c)."
function utf8towcs_buffer(src::String)::Vector{UInt16}
    b = UInt16[]
    for c in src
        _addWcharBuffer!(b, Int(c))
    end
    push!(b, 0)
    return b
end

# ORIGINAL (PLAT2): pl-buffer.h's `addWcharBuffer` and pl-utf8.h's `put_wchar` for a 2-byte `wchar_t` (`utf16_encode`).
"Append the UTF-16 units of the code point `c` to `b`."
function _addWcharBuffer!(b::Vector{UInt16}, c::Int)::Nothing
    if c > 0xffff
        push!(b, UInt16((c >> 10) + 0xd7c0))            # utf16_encode: the lead
        push!(b, UInt16((c & 0x3ff) + 0xdc00))          # the trail
    else
        push!(b, UInt16(c))
    end
    return nothing
end

# ORIGINAL (PLAT2): the `STARTUPINFOW`/`STARTUPINFOEXW` members `win_exec` and `System` set.
"The members of a `STARTUPINFOW` (and the attribute list of a `STARTUPINFOEXW`) the code of pl-nt.c sets."
mutable struct StartupInfoW
    cb::Int
    dwFlags::UInt32
    wShowWindow::Int
    hStdInput::Ptr{Cvoid}
    hStdOutput::Ptr{Cvoid}
    hStdError::Ptr{Cvoid}
    lpAttributeList::Ptr{Cvoid}
    StartupInfoW() = new(0, 0, 0, C_NULL, C_NULL, C_NULL, C_NULL)
end

# PORT: pl-nt.c Swinpseudoconsole_attributes
# DIVERGES: `w` carries `attribute_list_size()` (the first `InitializeProcThreadAttributeList(NULL, 1, 0, &size)`),
# `malloc(size)` (`PL_malloc`: the list as a `Ptr{Cvoid}`, C_NULL when it fails), `init_attribute_list(list, size)`, `update_pseudoconsole(list, hpcon)`
# (`UpdateProcThreadAttribute`) and `free(list)` (`PL_free`).
"""
    Swinpseudoconsole_attributes(w, hpcon)

An attribute list that puts a child on the pseudo console `hpcon`; C_NULL when it cannot be made (pl-nt.c).
"""
function Swinpseudoconsole_attributes(w::NamedTuple, hpcon)
    size = w.attribute_list_size()
    list = w.malloc(size)
    list == C_NULL && return C_NULL

    if w.init_attribute_list(list, size) && w.update_pseudoconsole(list, hpcon)
        return list
    end

    w.free(list)
    return C_NULL
end

# PORT: pl-nt.c Swinfree_pseudoconsole_attributes
# DIVERGES: `w` carries `delete_attribute_list(attributes)` and `free(attributes)`.
"Free an attribute list `Swinpseudoconsole_attributes` made; C_NULL is no list (pl-nt.c)."
function Swinfree_pseudoconsole_attributes(w::NamedTuple, attributes)::Nothing
    if attributes != C_NULL
        w.delete_attribute_list(attributes)
        w.free(attributes)
    end
    return nothing
end

# PORT: pl-nt.c inheritable_stream_handle
# DIVERGES: `w` carries `swinhandle(s)` (a `HANDLE` as `Ptr{Cvoid}`, C_NULL for NULL) and `set_handle_inherit(h)` (`SetHandleInformation(h,
# HANDLE_FLAG_INHERIT, HANDLE_FLAG_INHERIT)`); the stream `s` is `nothing` for NULL.
"The handle of the stream `s`, made inheritable; C_NULL when there is none (pl-nt.c)."
function inheritable_stream_handle(w::NamedTuple, s)
    if s !== nothing
        h = w.swinhandle(s)
        if h != C_NULL && h != NT_INVALID_HANDLE_VALUE && w.set_handle_inherit(h)
            return h
        end
    end
    return C_NULL
end

# PORT: pl-nt.c win_exec
# DIVERGES: the command is the `Vector{UInt16}` `cmd` (its `len` units); `w` carries `create_process(wcmd, inherit, flags,
# startup)` (`CreateProcessW`: the `(hProcess, hThread)` or `nothing`), `close_handle(h)`, `win_error()` (`WinError()`) and
# `shell_failed(cmd, msg)`, which unifies a new term reference with the atom of `cmd` and raises `ERR_SHELL_FAILED` with `msg`.
"""
    win_exec(w, cmd, show) -> Bool

Start the command `cmd` (UTF-16) with the show command `show`; raise `ERR_SHELL_FAILED` with the Windows message when it fails
(pl-nt.c).
"""
function win_exec(w::NamedTuple, cmd::Vector{UInt16}, show::Int)::Bool
    startup = StartupInfoW()
    startup.cb = w.sizeof_startupinfo
    startup.wShowWindow = show

    wcmd = UInt16[cmd; UInt16(0)]                       # ensure 0-terminated
    info = w.create_process(wcmd, false, UInt32(0), startup)

    if info !== nothing
        w.close_handle(info[1])                         # CloseHandle(info.hProcess)
        w.close_handle(info[2])                         # CloseHandle(info.hThread)
        return true
    else
        return w.shell_failed(cmd, w.win_error())
    end
end

# PORT: pl-nt.c System as System_nt
# DIVERGES: the Win32 calls and the three user streams are `w`: `user_input`, `user_output`, `user_error` (the streams),
# `swinpseudoconsole(s)` (the pseudo console of a stream, or `nothing`), `swinrelease_pseudoconsole(s)`, `have_console()`,
# `flush(s)`, `swinhandle(s)`, `set_handle_inherit(h)`, `attribute_list_size()`, `malloc`, `free`, `init_attribute_list`,
# `update_pseudoconsole`, `delete_attribute_list` (the callables of `Swinpseudoconsole_attributes` and `inheritable_stream_handle`),
# `sizeof_startupinfo`, `sizeof_startupinfoex`, `create_process(wcmd, inherit, flags, startup)` (`(hProcess, hThread)` or
# `nothing`), `close_handle`, `set_console_ctrl_handler(add)` (`SetConsoleCtrlHandler(NULL, add)`), `msg_wait(h)` and
# `pump_messages()` (the wait loop; no exception test there), `get_exit_code(h)` (the code or `nothing`), `win_error()` and
# `shell_failed(command, msg)` (`PL_put_chars` of the command and `PL_error(ERR_SHELL_FAILED)`). The kernel's `System` is the
# `__unix__` branch (src/os/pl-os.jl); this is the Windows branch, not called by it.
"""
    System_nt(w, command) -> Int

Run `command` through `CreateProcessW` on the pseudo console of the user streams, else on a console that is shared, else on
the three streams with the console of the child hidden, and wait for it; its exit code, -1 when it cannot be started or waited
for (pl-nt.c).
"""
function System_nt(w::NamedTuple, command::String)::Int
    sinfo = StartupInfoW()
    hpc = w.swinpseudoconsole(w.user_input)
    console = hpc === nothing && w.have_console()
    flags = console ? UInt32(0) : CREATE_NO_WINDOW      # share our console / we have none to share
    inherit = false
    attrs = C_NULL

    sinfo.cb = w.sizeof_startupinfo

    if hpc !== nothing
        attrs = Swinpseudoconsole_attributes(w, hpc)
        if attrs != C_NULL
            sinfo.lpAttributeList = attrs
            sinfo.cb = w.sizeof_startupinfoex
            flags = EXTENDED_STARTUPINFO_PRESENT
            inherit = true
            w.flush(w.user_output)                      # or it lands after the child's
            w.flush(w.user_error)
        else
            w.swinrelease_pseudoconsole(w.user_input)
            hpc = nothing
            console = w.have_console()
            flags = console ? UInt32(0) : CREATE_NO_WINDOW
        end
    end

    if hpc === nothing
        hin = inheritable_stream_handle(w, w.user_input)
        hout = hin == C_NULL ? C_NULL : inheritable_stream_handle(w, w.user_output)
        herr = hout == C_NULL ? C_NULL : inheritable_stream_handle(w, w.user_error)
        if hin != C_NULL && hout != C_NULL && herr != C_NULL
            sinfo.dwFlags = STARTF_USESTDHANDLES
            sinfo.hStdInput = hin
            sinfo.hStdOutput = hout
            sinfo.hStdError = herr
            inherit = true
        end
    end

    wcmd = utf8towcs_buffer(command)

    pinfo = w.create_process(wcmd, inherit, flags, sinfo)
    if pinfo !== nothing
        w.close_handle(pinfo[2])                        # don't need this: pinfo.hThread

        console && w.set_console_ctrl_handler(true)     # ^C belongs to the child while it runs

        while true                                      # wait on the process, serving messages
            rc = w.msg_wait(pinfo[1])
            if rc == WAIT_OBJECT_0                      # the child is gone
                break
            end
            if rc == WAIT_OBJECT_0 + 1                  # messages are waiting
                w.pump_messages()
            else                                        # WAIT_FAILED
                break
            end
        end

        code = w.get_exit_code(pinfo[1])
        shell_rval = code !== nothing ? code : -1

        console && w.set_console_ctrl_handler(false)

        w.close_handle(pinfo[1])
    else
        shell_rval = -1
        w.shell_failed(command, w.win_error())
    end

    if hpc !== nothing                                  # the terminal takes it back
        Swinfree_pseudoconsole_attributes(w, attrs)
        w.swinrelease_pseudoconsole(w.user_input)
    end

    return shell_rval
end

# ORIGINAL (PLAT4): `PL_get_wchars`/`PL_unify_wchars` of the kernel work on 32-bit code points; the wide texts of this file are
# UTF-16 units. The code points of the first `n` units of `units` (`n == -1`: up to the first NUL, `wcslen`); a lead unit
# followed by a trail unit is one code point (pl-utf8.h `utf16_decode`), a lone surrogate is kept as it is.
"The code points of the first `n` UTF-16 units of `units`; `n == -1`: those before its first NUL."
function _utf16_code_points(units::Vector{UInt16}, n::Int)::Vector{UInt32}
    if n == -1
        z = findfirst(iszero, units)
        n = z === nothing ? length(units) : z - 1
    end
    n = min(n, length(units))
    cps = UInt32[]
    i = 1
    while i <= n
        c = units[i]
        if c >= 0xd800 && c <= 0xdbff && i < n &&
            units[i + 1] >= 0xdc00 && units[i + 1] <= 0xdfff
            trail = UInt32(units[i + 1])
            push!(cps, ((UInt32(c) - 0xd800) << 10) + (trail - 0xdc00) + 0x10000)
            i += 2
        else
            push!(cps, UInt32(c))
            i += 1
        end
    end
    return cps
end

# ORIGINAL (PLAT4): upstream's `PL_error(NULL, 0, msg, ERR_SHELL_FAILED, cmd)` (pl-error.c:714-721). The kernel's `PL_error_code`
# has no `ERR_SHELL_FAILED` (src/pl-error.jl:150); one caller family (pl-nt.c), so a function of its own, as
# `PL_shell_signalled_error`. Not a C name: no PORT marker.
"Raise `error(shell(execute, Cmd), context(Pred/Arity, Msg))` for the term `cmd` (pl-error.c `ERR_SHELL_FAILED`); `false`."
function PL_shell_failed_error(
    ld::PL_local_data{T}, msg::String, cmd::term_t
)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    PL_cons_functor(
        ld, formal, _err_functor(ld, :shell, 2), _err_atom(ld, mk_sym(T, :execute)), cmd
    )
    return _PL_error_close!(ld, caller, fid, except, formal, swi, "", 0, msg)
end

# ORIGINAL (PLAT4): the `tmp = PL_new_term_ref(); PL_put_chars(tmp, PL_ATOM|REP_UTF8, -1, command); PL_error(NULL, 0, msg,
# ERR_SHELL_FAILED, tmp)` of `win_exec` and `System` (pl-nt.c:466-469, 703-705), the callable `shell_failed` of their `w`.
"Raise the `ERR_SHELL_FAILED` error for the atom of the text `command` with the message `msg`; `false`."
function _shell_failed_text(
    ld::PL_local_data{T}, command::String, msg::String
)::Bool where {T}
    tmp = PL_new_term_ref(ld)
    PL_put_atom(ld, tmp, mk_sym(T, Symbol(command)))
    return PL_shell_failed_error(ld, msg, tmp)
end

# PORT: pl-nt.c pl_win_exec
# DIVERGES: `ld` and the Win32 callables `w` (those of `win_exec`, but `shell_failed`, which is made here) are arguments;
# `PL_get_wchars` is `PL_get_text` and the UTF-16 units of its text (`utf8towcs_buffer` without its NUL); `get_showCmd` and
# `win_exec` fail the same way (`nothing` is the C's `0`).
"""
    pl_win_exec(ld, w, cmd, how) -> Bool

`win_exec(+Command, +Show)`: start the command text in the window state `how` names (pl-nt.c).
"""
function pl_win_exec(
    ld::PL_local_data{T}, w::NamedTuple, cmd::term_t, how::term_t
)::Bool where {T}
    txt = PL_get_text(ld, cmd, CVT_ALL | CVT_EXCEPTION)
    txt === nothing && return false
    s = utf8towcs_buffer(text_string(txt))
    pop!(s)                                             # (len, s): the text without its NUL
    h = get_showCmd(ld, how)
    h === nothing && return false
    shell_failed = (c, m) -> _shell_failed_text(ld, transcode(String, c), m)
    return win_exec(merge(w, (shell_failed=shell_failed,)), s, h)
end

# ORIGINAL (PLAT4): upstream's `shell_error se_errors[]` of `win_shell`, in the C order (pl-nt.c:731-748), without the `{0, NULL}`
# terminator. The first row whose number equals the answer of `ShellExecute` is the message; `SE_ERR_FNF` and `SE_ERR_PNF` repeat
# the numbers of `ERROR_FILE_NOT_FOUND` and `ERROR_PATH_NOT_FOUND`, so their rows are never reached, as upstream.
"The `(number, message)` rows `win_shell` searches for the answer of `ShellExecute` (pl-nt.c)."
const SHELL_ERRORS = (
    (0, "Out of memory or resources"),
    (ERROR_FILE_NOT_FOUND, "File not found"),
    (ERROR_PATH_NOT_FOUND, "path not found"),
    (ERROR_BAD_FORMAT, "Invalid .EXE"),
    (SE_ERR_ACCESSDENIED, "Access denied"),
    (SE_ERR_ASSOCINCOMPLETE, "Incomplete association"),
    (SE_ERR_DDEBUSY, "DDE server busy"),
    (SE_ERR_DDEFAIL, "DDE transaction failed"),
    (SE_ERR_DDETIMEOUT, "DDE request timed out"),
    (SE_ERR_DLLNOTFOUND, "DLL not found"),
    (SE_ERR_FNF, "File not found (FNF)"),
    (SE_ERR_NOASSOC, "No association"),
    (SE_ERR_OOM, "Not enough memory"),
    (SE_ERR_PNF, "Path not found (PNF)"),
    (SE_ERR_SHARE, "Sharing violation")
)

# PORT: pl-nt.c win_shell
# DIVERGES: `ld` and `w` are arguments; `how == 0` is the absent argument of win_shell/2 (`get_showCmd`); `PL_get_wchars` is
# `PL_get_text` and `utf8towcs_buffer` (the `BUF_STACK` flag has no code yet); `ShellExecuteW(NULL, o, f, NULL, NULL, h)` is
# `w.shell_execute(o, f, h)`, answering `(intptr_t)instance`. As upstream, an answer with no row in `SHELL_ERRORS` raises the
# error with no message and the function still answers true (the C returns `succeed` after the second `PL_error`).
"""
    win_shell(ld, w, op, file, how) -> Bool

`win_shell(+Operation, +File, [+Show])`: run `ShellExecute`; an answer of 32 or less raises `shell(execute, File)` with the
message of the first row of `SHELL_ERRORS` with that number (pl-nt.c).
"""
function win_shell(
    ld::PL_local_data{T}, w::NamedTuple, op::term_t, file::term_t, how::term_t
)::Bool where {T}
    otxt = PL_get_text(ld, op, CVT_ALL | CVT_EXCEPTION)
    otxt === nothing && return false
    ftxt = PL_get_text(ld, file, CVT_ALL | CVT_EXCEPTION)
    ftxt === nothing && return false
    h = get_showCmd(ld, how)
    h === nothing && return false

    instance = w.shell_execute(
        utf8towcs_buffer(text_string(otxt)), utf8towcs_buffer(text_string(ftxt)), h
    )

    if instance <= 32
        for (eno, message) in SHELL_ERRORS
            if eno == instance
                return PL_shell_failed_error(ld, message, file)
            end
        end
        PL_shell_failed_error(ld, "", file)
    end

    return true
end

# PORT: pl-nt.c pl_win_module_file
# DIVERGES: `ld` and `w` (that of `findExecutable`) are arguments; the module name and the path are texts (`PL_get_chars`,
# `PL_unify_atom_chars`: the path is unified as UTF-8 text, a Julia `String` having no Latin-1 bytes); the `char buf[PATH_MAX]`
# is the `String` `findExecutable` answers.
"`win_module_file(+Module, -File)`: the Prolog path of the executable or of the module `Module` (pl-nt.c)."
function pl_win_module_file(
    ld::PL_local_data{T}, w::NamedTuple, module_::term_t, file::term_t
)::Bool where {T}
    bytes = PL_get_chars(ld, module_, CVT_ALL | CVT_EXCEPTION)
    bytes === nothing && return false
    f = findExecutable(w, String(map(Char, bytes)))
    if f !== nothing
        return PL_unify_chars(ld, file, PL_ATOM | Int(REP_UTF8), -1, codeunits(f))
    end

    return false
end

# PORT: pl-nt.c PL_win_message_proc
# DIVERGES: `WM_SIGNALLED` (src/os/windows/pl-thread-win.jl) is the argument
# `wm_signalled`; `PL_handle_signals()` is `handle_signals()`; `O_PLMT` is on (the kernel has threads); `hwnd == NULL` is
# `hwnd === nothing`.
"""
    PL_win_message_proc(handle_signals, wm_signalled, hwnd, message, wParam, lParam) -> Int

Handle the message posted to wake a thread for a signal: `PL_MSG_HANDLED`, or `PL_MSG_EXCEPTION_RAISED` when the signal's handler
raised; any other message is `PL_MSG_IGNORED` (pl-nt.c).
"""
function PL_win_message_proc(
    handle_signals::Function, wm_signalled::Int, hwnd, message::Int, wParam::Int,
    lParam::Int
)::Int
    if hwnd === nothing &&
        message == wm_signalled &&
        wParam == 0 &&                                  # or another constant?
        lParam == 0
        handle_signals() < 0 && return PL_MSG_EXCEPTION_RAISED
        return PL_MSG_HANDLED
    end

    return PL_MSG_IGNORED
end

# ORIGINAL (PLAT2): the statics of the dlopen emulation: `dlmsg`, `f_AddDllDirectoryW`, `f_RemoveDllDirectory`, and the two statics
# of `load_library_search_flags` (`done`, `flags`), owned by the caller.
"The state of the dlopen emulation of pl-nt.c: the last message, the two entry points of kernel32 and the search flags."
mutable struct DlState
    dlmsg::String
    f_AddDllDirectoryW::Ptr{Cvoid}
    f_RemoveDllDirectory::Ptr{Cvoid}
    done::Bool
    flags::UInt32
    DlState() = new("", C_NULL, C_NULL, false, UInt32(0))
end

# PORT: pl-nt.c load_library_search_flags
# DIVERGES: the statics are `st`; `GetProcAddress(kernel, name)` is `get_proc_address(name)` (the entry point, C_NULL when kernel32 has none);
# the two `DEBUG` messages have no code.
"""
    load_library_search_flags(st, get_proc_address) -> UInt32

The `LoadLibraryExW()` flags the system supports: the two `LOAD_LIBRARY_SEARCH_*` flags when kernel32 has `AddDllDirectory` and
`RemoveDllDirectory`, else 0; decided once (pl-nt.c).
"""
function load_library_search_flags(st::DlState, get_proc_address::Function)::UInt32
    if !st.done
        if (st.f_AddDllDirectoryW = get_proc_address("AddDllDirectory")) != C_NULL &&
            (st.f_RemoveDllDirectory = get_proc_address("RemoveDllDirectory")) != C_NULL
            st.flags = LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR | LOAD_LIBRARY_SEARCH_DEFAULT_DIRS
        end
        st.done = true
    end

    return st.flags
end

# PORT: pl-nt.c strip_win_prefix
# DIVERGES: the wide string is a `Vector{UInt16}` and the answer the 1-based index of upstream's returned pointer into it
# (`buf`, `buf + 4` or `buf + 6` become 1, 5 or 7); the overwrite of the `C` of `UNC` is in place, as upstream.
"""
    strip_win_prefix(buf) -> Int

Strip a `\\\\?\\` prefix from the wide path `buf`: `\\\\?\\UNC\\` becomes `\\\\` (the `C` overwritten) and the index 7 is
returned; `\\\\?\\` returns 5; otherwise 1 (pl-nt.c).
"""
function strip_win_prefix(buf::Vector{UInt16})::Int
    if _wcsncmp_eq(buf, "\\\\?\\UNC\\")
        buf[7] = UInt16('\\')                           # overwrite 'C' of "UNC"
        return 7                                        # now begins with "\\host\..."
    end
    _wcsncmp_eq(buf, "\\\\?\\") && return 5

    return 1
end

# ORIGINAL (PLAT2): `wcsncmp(buf, L"...", n) == 0` for the whole of the literal `lit` (a NUL ends `buf`, as in C).
"Whether the wide string `buf` begins with the text `lit` (`wcsncmp(buf, lit, length(lit)) == 0`)."
function _wcsncmp_eq(buf::Vector{UInt16}, lit::String)::Bool
    i = 1
    for c in lit
        bi = i <= length(buf) ? buf[i] : UInt16(0)
        bi == UInt16(c) || return false
        i += 1
    end
    return true
end

# PORT: pl-nt.c win_add_dll_directory
# DIVERGES: `ld`, the dlopen state `st` and `w` are arguments; `w` carries `os_filename_w(dir)` (`_xos_os_filenameW`: the wide
# path, `nothing` when too long), `get_proc_address(name)` (for `load_library_search_flags`), `get_last_error()` and
# `win_error_no(id)` (`WinErrorNo`); `(*f_AddDllDirectoryW)(dir)` is `w.add_dll_directory(st.f_AddDllDirectoryW, dir)`
# answering the cookie or `nothing` for NULL; `PL_get_file_name` is the kernel's with `REP_UTF8`; the `DEBUG` message has no code.
"""
    win_add_dll_directory(ld, st, w, A1, A2) -> Bool

`win_add_dll_directory(+Dir, -Cookie)`: add `Dir` to the DLL search path; `existence_error(directory, Dir)` or
`domain_error(absolute_file_name, Dir)` for the two usual Windows errors, else a system error (pl-nt.c).
"""
function win_add_dll_directory(
    ld::PL_local_data{T}, st::DlState, w::NamedTuple, A1::term_t, A2::term_t
)::Bool where {T}
    dirs = PL_get_file_name(ld, A1, Int(REP_UTF8))
    if dirs !== nothing
        dirw = w.os_filename_w(dirs)
        dirw === nothing && return PL_representation_error(ld, "file_name")
        if load_library_search_flags(st, w.get_proc_address) != 0
            # AddDllDirectoryW() cannot handle "\\?\"
            start = strip_win_prefix(dirw)
            cookie = w.add_dll_directory(st.f_AddDllDirectoryW, dirw[start:end])
            if cookie !== nothing
                return PL_unify_pointer(ld, A2, Int(cookie))
            end

            eno = w.get_last_error()
            if eno == ERROR_FILE_NOT_FOUND
                return PL_existence_error(ld, "directory", A1)
            elseif eno == ERROR_INVALID_PARAMETER
                return PL_domain_error(ld, "absolute_file_name", A1)
            end
            return PL_error(
                ld, "", 0, w.win_error_no(eno), ERR_SYSCALL, "AddDllDirectory()", 0
            )
        else
            return false
        end
    else
        return false
    end
end

# PORT: pl-nt.c win_remove_dll_directory
# DIVERGES: as `win_add_dll_directory`; `(*f_RemoveDllDirectory)(cookie)` is
# `w.remove_dll_directory(st.f_RemoveDllDirectory, cookie)` answering a Bool; `w` carries `win_error()`.
"`win_remove_dll_directory(+Cookie)`: remove a directory `win_add_dll_directory` added (pl-nt.c)."
function win_remove_dll_directory(
    ld::PL_local_data{T}, st::DlState, w::NamedTuple, A1::term_t
)::Bool where {T}
    icookie = PL_get_pointer_ex(ld, A1)
    if icookie !== nothing
        if st.f_RemoveDllDirectory != C_NULL
            w.remove_dll_directory(st.f_RemoveDllDirectory, icookie) && return true

            return PL_error(
                ld, "", 0, w.win_error(), ERR_SYSCALL, "RemoveDllDirectory()", 0
            )
        else
            return false
        end
    else
        return false
    end
end

# ORIGINAL: a read of the NUL-ended wide path; C reads the terminating NUL.
"Unit `i` of `path`, 0 beyond its end."
_wide_at(path::Vector{UInt16}, i::Int)::UInt16 = i <= length(path) ? path[i] : UInt16(0)

# PORT: pl-nt.c is_windows_abs_path
# DIVERGES: the path is a `Vector{UInt16}`; a read beyond its end is the terminating NUL; `iswalpha` of a character below 0x80 is
# `isletter` of the ASCII letter.
"Whether the wide path is a drive path (`C:`) or a UNC path (`\\\\`) (pl-nt.c)."
function is_windows_abs_path(path::Vector{UInt16})::Bool
    if _wide_at(path, 2) == UInt16(':') && _wide_at(path, 1) < 0x80 &&
        isletter(Char(_wide_at(path, 1)))
        return true                                     # drive
    end
    if _wide_at(path, 1) == UInt16('\\') && _wide_at(path, 2) == UInt16('\\')
        return true                                     # UNC
    end

    return false
end

# PORT: pl-nt.c PL_dlopen
# DIVERGES: `st` holds `dlmsg`; `w` carries `os_filename_w(file)` (`_xos_os_filenameW`: the wide path, or `nothing` when too long),
# `get_proc_address(name)` (kernel32's, for `load_library_search_flags`), `load_library_ex(path, flags)` (`LoadLibraryExW`: a
# handle or `nothing`) and `win_error()`; a handle is any non-`nothing` value; `\\?\` of the prefix is stripped in the converted
# copy; the loop over the bytes of a name without a separator is over its characters. `flags` (the `RTLD_*`) is not read, as upstream.
"""
    PL_dlopen(st, w, file, flags) -> Union{Nothing, Any}

Load the library `file`; a path with a separator is converted and its `\\\\?\\` prefix stripped, a bare name is widened
(`Name too long` at `PATH_MAX`); the search flags are added for an absolute path. `nothing` and `dlmsg` set on failure (pl-nt.c).
"""
function PL_dlopen(st::DlState, w::NamedTuple, file::String, flags::Int)
    llflags = UInt32(0)

    if '/' in file || '\\' in file
        wfile = w.os_filename_w(file)
        if wfile === nothing
            st.dlmsg = "Name too long"
            return nothing
        end
        # LoadLibraryExW() rejects "\\?\"-prefixed paths, especially in combination with LOAD_LIBRARY_SEARCH_* flags.
        load_path = wfile[strip_win_prefix(wfile):end]
    else
        buf = UInt16[]
        for c in file
            if length(buf) + 2 >= WIN_PATH_MAX - 1     # if ( w+2 >= e )
                st.dlmsg = "Name too long"
                return nothing
            end
            _addWcharBuffer!(buf, Int(c))
        end
        push!(buf, 0)
        load_path = buf
    end

    if is_windows_abs_path(load_path)
        llflags |= load_library_search_flags(st, w.get_proc_address)
    end

    h = w.load_library_ex(load_path, llflags)
    if h !== nothing
        st.dlmsg = "No Error"
        return h
    end

    st.dlmsg = w.win_error()
    return nothing
end

# PORT: pl-nt.c PL_dlerror
"The message of the last `PL_dlopen` or `PL_dlsym` (pl-nt.c)."
PL_dlerror(st::DlState)::String = st.dlmsg

# PORT: pl-nt.c PL_dlsym
# DIVERGES: `GetProcAddress(handle, symbol)` is `get_proc_address(handle, symbol)` (the address, or `nothing`), `WinError()` is
# `win_error()`.
"The address of `symbol` in the library `handle`; `nothing` and `dlmsg` set when there is none (pl-nt.c)."
function PL_dlsym(
    st::DlState, get_proc_address::Function, win_error::Function, handle, symbol::String
)
    addr = get_proc_address(handle, symbol)

    if addr !== nothing
        st.dlmsg = "No Error"
        return addr
    end

    st.dlmsg = win_error()
    return nothing
end

# PORT: pl-nt.c PL_dlclose
# DIVERGES: `FreeLibrary(handle)` is `free_library(handle)`.
"Free the library `handle`; 0 whatever `FreeLibrary` answered (pl-nt.c)."
function PL_dlclose(free_library::Function, handle)::Int
    free_library(handle)

    return 0
end

# PORT: pl-nt.c win_process_modules
# DIVERGES: `ld` is an argument; `w` carries `get_current_process()`, `enum_process_modules(process, cb)` (`EnumProcessModules`
# with a buffer of `cb` bytes: `(modules, needed)`, the handles and the bytes `needed`, or `nothing` when it fails),
# `get_module_file_name_w(hmod)` (the wide name, `nothing` for 0 characters), `canonical_filename(wname)`
# (`_xos_canonical_filenameW`: UTF-8 text or `nothing`) and `prolog_path(path)` (`PrologPath`: text or `nothing`); the buffer is
# allocated by the callable, so `malloc`, `free` and `PL_no_memory` have no code; the file name is unified as `REP_FN` text (UTF-8 on Windows).
"""
    win_process_modules(ld, w, A1) -> Bool

`win_process_modules(-Modules)`: the Prolog paths of the modules loaded into the process; `representation_error(max_path_length)`
for a name that cannot be converted (pl-nt.c).
"""
function win_process_modules(
    ld::PL_local_data{T}, w::NamedTuple, A1::term_t
)::Bool where {T}
    hProcess = w.get_current_process()
    cb = 100 * HMODULE_SIZE                             # HMODULE lphModule[100]; DWORD cb = sizeof(lphModule)

    while true
        r = w.enum_process_modules(hProcess, cb)
        if r !== nothing
            found, lpcbNeeded = r
            if lpcbNeeded > cb
                cb = lpcbNeeded                         # found = malloc(lpcbNeeded)
            else
                tail = PL_copy_term_ref(ld, A1)
                head = PL_new_term_ref(ld)

                for i in 1:(lpcbNeeded ÷ HMODULE_SIZE)
                    name = w.get_module_file_name_w(found[i])
                    if name !== nothing
                        name_utf8 = w.canonical_filename(name)
                        pname = name_utf8 === nothing ? nothing : w.prolog_path(name_utf8)
                        if pname !== nothing
                            if !PL_unify_list(ld, tail, head, tail) ||
                                !PL_unify_chars(
                                ld, head, PL_ATOM | Int(REP_FN), -1, codeunits(pname)
                            )
                                return false
                            end
                        else
                            return PL_representation_error(ld, "max_path_length")
                        end
                    end
                end

                return PL_unify_nil(ld, tail)
            end
        end
    end
end

# PORT: pl-nt.c c99_snprintf
# DIVERGES: the formatting is the callable `vsnprintf(buffer, n, fmt, args...)`, standing for `_vsnprintf` (the Microsoft one:
# `n` characters at most, no terminator when `n` are written, a negative answer on overflow); the buffer is a `Vector{UInt8}` and
# `count` its size.
"""
    c99_snprintf(vsnprintf, buffer, count, fmt, args...) -> Int

`snprintf` over the Microsoft `_vsnprintf`: on overflow (a negative answer, or `count - 1` characters and more) the buffer is
0-terminated and `count` is the answer (pl-nt.c).
"""
function c99_snprintf(
    vsnprintf::Function, buffer::Vector{UInt8}, count::Int, fmt::String, args...
)::Int
    ret = vsnprintf(buffer, count - 1, fmt, args...)

    if ret < 0 || ret >= count - 1
        ret = count
        buffer[count] = 0x00                            # buffer[count-1] = '\0'
    end

    return ret
end

# ORIGINAL (PLAT4): upstream's `folderid folderids[]` (pl-nt.c:1157-1192): the CSIDL number and the name of each special folder, in
# the C order, the `personal` row twice as upstream, without the `{0, NULL}` terminator. The numbers are those of
# <shlobj.h> (S13PLAT read them in the mingw-w64 headers).
"The `(csidl, name)` rows `win_folder` enumerates and searches (pl-nt.c)."
const FOLDER_IDS = (
    (0x1e, "common_altstartup"),
    (0x1d, "altstartup"),
    (0x1a, "appdata"),
    (0x23, "common_appdata"),
    (0x1c, "local_appdata"),
    (0x03, "controls"),
    (0x21, "cookies"),
    (0x00, "desktop"),
    (0x19, "common_desktopdirectory"),
    (0x10, "desktopdirectory"),
    (0x1f, "common_favorites"),
    (0x06, "favorites"),
    (0x14, "fonts"),
    (0x22, "history"),
    (0x20, "internet_cache"),
    (0x01, "internet"),
    (0x11, "drives"),
    (0x05, "personal"),
    (0x12, "network"),
    (0x13, "nethood"),
    (0x05, "personal"),
    (0x04, "printers"),
    (0x1b, "printhood"),
    (0x17, "common_programs"),
    (0x02, "programs"),
    (0x08, "recent"),
    (0x0a, "bitbucket"),
    (0x09, "sendto"),
    (0x16, "common_startmenu"),
    (0x0b, "startmenu"),
    (0x18, "common_startup"),
    (0x07, "startup"),
    (0x15, "templates")
)

# PORT: pl-nt.c unify_csidl_path
# DIVERGES: `ld` and `w` are arguments; `SHGetSpecialFolderPathW(0, buf, csidl, false)` is `w.get_special_folder_path(csidl)`,
# answering the wide path (a fresh vector) or `nothing`; `WinError()` is `w.win_error()`; the path is unified as the code points
# of its UTF-16 units up to the first NUL.
"Unify `t` with the atom of the path of the special folder `csidl`, `\\\\` made `/`; a system error when there is none (pl-nt.c)."
function unify_csidl_path(
    ld::PL_local_data{T}, w::NamedTuple, t::term_t, csidl::Int
)::Bool where {T}
    buf = w.get_special_folder_path(csidl)
    if buf !== nothing
        for i in eachindex(buf)
            buf[i] == 0 && break
            if buf[i] == UInt16('\\')
                buf[i] = UInt16('/')
            end
        end

        return PL_unify_wchars(ld, t, PL_ATOM, -1, _utf16_code_points(buf, -1))
    else
        return PL_error(ld, "", 0, w.win_error(), ERR_SYSCALL, "SHGetSpecialFolderPath", 0)
    end
end

# PORT: pl-nt.c win_folder
# DIVERGES: `ld`, `w` (that of `unify_csidl_path`) and the call state are arguments, as `current_blob`: `call` is
# `FRG_FIRST_CALL`, `FRG_REDO` or `FRG_CUTTED`, `state` the `CTX_INT` of a redo; the table index `n` is 0-based as upstream and
# `FOLDER_IDS` is 1-based; the atom of the name is `PL_unify_chars` of its bytes (`PL_unify_atom_chars`); `PL_new_atom` and
# `PL_unregister_atom` of the domain atom have no code.
"""
    win_folder(ld, w, A1, A2, call, state) -> foreign_t

`win_folder(?Name, -Path)`: the path of the special folder `Name`, or, with `Name` unbound, each folder and its path in turn;
`domain_error(win_folder, Name)` for an unknown name (pl-nt.c).
"""
function win_folder(
    ld::PL_local_data{T}, w::NamedTuple, A1::term_t, A2::term_t, call::Int, state::Int
)::foreign_t where {T}
    n = 0
    if call == FRG_FIRST_CALL
        if PL_is_variable(ld, A1)
            n = 0
        else
            bytes = PL_get_chars(ld, A1, CVT_ATOM | CVT_EXCEPTION)
            bytes === nothing && return FFALSE
            s = String(map(Char, bytes))

            for (csidl, name) in FOLDER_IDS
                if s == name
                    return unify_csidl_path(ld, w, A2, Int(csidl)) ? FTRUE : FFALSE
                end
            end

            PL_error(ld, ERR_DOMAIN, mk_sym(T, :win_folder), A1)
            return FFALSE
        end
    elseif call == FRG_REDO
        n = state + 1
    else
        return FTRUE                                    # default: succeed
    end

    fid = PL_open_foreign_frame(ld)                     # generate:
    while n < length(FOLDER_IDS)
        csidl, name = FOLDER_IDS[n + 1]
        if unify_csidl_path(ld, w, A2, Int(csidl)) &&
            PL_unify_chars(ld, A1, PL_ATOM, -1, codeunits(name))
            PL_close_foreign_frame(ld, fid)
            return PL_retry(n)                          # ForeignRedoInt(n)
        end
        if PL_exception(ld, 0) != 0
            PL_clear_exception(ld)
        end
        PL_rewind_foreign_frame(ld, fid)
        n += 1
    end
    PL_close_foreign_frame(ld, fid)
    return FFALSE
end

# PORT: pl-nt.c reg_open_key
# DIVERGES: the path is a `String` (`wchar_t *`); a key is any non-`nothing` value, the four roots being the symbols
# `:HKEY_CLASSES_ROOT`, `:HKEY_CURRENT_USER`, `:HKEY_LOCAL_MACHINE` and `:HKEY_USERS`; `w` carries `open_key(key, name)`
# (`RegOpenKeyExW(..., KEY_READ)`), `create_key(key, name)` (`RegCreateKeyExW(..., KEY_ALL_ACCESS)`) and `close_key(key)`, each
# answering the new key or `nothing`; the 256-character component buffer has no bound; the `DEBUG` message has no code.
"""
    reg_open_key(w, which, create) -> Union{Nothing, Any}

Open the registry key of the path `which`, components separated by `/` or `\\`, starting in `HKEY_CURRENT_USER` unless a
component names a root; a missing component is created when `create` (pl-nt.c).
"""
function reg_open_key(w::NamedTuple, which::String, create::Bool)
    key = :HKEY_CURRENT_USER
    chars = collect(which)
    i = 1
    n = length(chars)

    while i <= n                                        # while(*which)
        s = i
        while i <= n && !(chars[i] == '/' || chars[i] == '\\')
            i += 1
        end
        buf = String(chars[s:(i - 1)])
        if i <= n
            i += 1
        end

        if buf == "HKEY_CLASSES_ROOT"
            key = :HKEY_CLASSES_ROOT
            continue
        elseif buf == "HKEY_CURRENT_USER"
            key = :HKEY_CURRENT_USER
            continue
        elseif buf == "HKEY_LOCAL_MACHINE"
            key = :HKEY_LOCAL_MACHINE
            continue
        elseif buf == "HKEY_USERS"
            key = :HKEY_USERS
            continue
        end

        tmp = w.open_key(key, buf)
        if tmp !== nothing
            w.close_key(key)
            key = tmp
            continue
        end

        create || return nothing

        tmp = w.create_key(key, buf)
        w.close_key(key)
        if tmp !== nothing
            key = tmp
        else
            return nothing
        end
    end

    return key
end

# PORT: pl-nt.c win_registry_get_value
# DIVERGES: `ld` and `w` are arguments; `w` carries the callables of `reg_open_key` and `close_key`, and `reg_query_value(key,
# name, maxlen)` (`RegQueryValueExW` into the union `data` of `maxlen` bytes: `(type, data, len)` with `data` the DWORD of a
# `REG_DWORD` or the `Vector{UInt16}` of a `REG_SZ` and `len` the bytes written, or `nothing` when it fails); the key text and the
# name are texts (`PL_get_wchars`), the name handed on as UTF-16 units with the NUL; the value is unified as code points (a
# surrogate pair one character, so the length unified is the number of code points of the `len/sizeof(wchar_t)-1` units); `warning`
# is the kernel's with the `gd` of `ld`; `DEBUG(9, ...)` has no code. The conversion flags of the name are `CVT_ATOM|CVT_ATOM`,
# as pl-nt.c:1350 has them (no `CVT_EXCEPTION`); as upstream the key is closed only when the query succeeded.
"""
    win_registry_get_value(ld, w, Key, Name, Value) -> Bool

`win_registry_get_value(+Key, +Name, -Value)`: the value `Name` of the registry key `Key`: an atom for a `REG_SZ`, an integer for a
`REG_DWORD`; `existence_error(key, Key)` when the key cannot be opened (pl-nt.c).
"""
function win_registry_get_value(
    ld::PL_local_data{T}, w::NamedTuple, Key::term_t, Name::term_t, Value::term_t
)::Bool where {T}
    ktxt = PL_get_text(ld, Key, CVT_ATOM | CVT_EXCEPTION)
    ktxt === nothing && return false
    ntxt = PL_get_text(ld, Name, CVT_ATOM | CVT_ATOM)
    ntxt === nothing && return false
    k = text_string(ktxt)
    name = utf8towcs_buffer(text_string(ntxt))
    key = reg_open_key(w, k, false)
    key === nothing && return PL_existence_error(ld, "key", Key)

    r = w.reg_query_value(key, name, MAXREGSTRLEN)
    if r !== nothing
        rtype, data, len = r
        w.close_key(key)

        if rtype == REG_SZ
            cps = _utf16_code_points(data, len ÷ 2 - 1)         # len/sizeof(wchar_t)-1
            return PL_unify_wchars(ld, Value, PL_ATOM, length(cps), cps)
        elseif rtype == REG_DWORD
            return PL_unify_integer(ld, Value, Int(data))
        else
            warning(
                _query_gd(ld), ld, "get_registry_value/2: Unknown registery-type: $(rtype)"
            )
            return false
        end
    end

    return false
end

# PORT: pl-nt.c setStacksFromKey
# DIVERGES: `RegQueryValueEx(key, name, NULL, &type, data.bytes, &len)` is `query_value(key, name, len)`, answering
# `(type, dword, len)` or `nothing` when it fails; the `regdefs` table (names with the address of a `GD->defaults` member) is
# the table of names and fields of `defaults`; `len`, set once before the loop and updated by each call, is kept as upstream.
"Set the stack limit and the table space of `defaults` from the DWORD values `stackLimit` and `tableSpace` of `key` (pl-nt.c)."
function setStacksFromKey(w::NamedTuple, key, defaults::SystemDefaults)::Nothing
    len = 128                                           # DWORD len = sizeof(data): the union of bytes[128]
    for (name, field) in (("stackLimit", :stack_limit), ("tableSpace", :table_space))
        r = w.query_value(key, name, len)
        if r !== nothing
            len = r[3]
            if r[1] == REG_DWORD
                setfield!(defaults, field, Int(r[2]))   # *rd->address = (size_t)v
            end
        end
    end
    return nothing
end

# PORT: pl-nt.c getDefaultsFromRegistry
# DIVERGES: as `setStacksFromKey`; `close_key` of `w` is `RegCloseKey`.
"Read the stack defaults from `HKEY_LOCAL_MACHINE/Software/SWI/Prolog`, then from the same key of the current user (pl-nt.c)."
function getDefaultsFromRegistry(w::NamedTuple, defaults::SystemDefaults)::Nothing
    key = reg_open_key(w, "HKEY_LOCAL_MACHINE/Software/SWI/Prolog", false)
    if key !== nothing
        setStacksFromKey(w, key, defaults)
        w.close_key(key)
    end
    key = reg_open_key(w, "HKEY_CURRENT_USER/Software/SWI/Prolog", false)
    if key !== nothing
        setStacksFromKey(w, key, defaults)
        w.close_key(key)
    end
    return nothing
end

# PORT: pl-nt.c PL_w32_running_under_wine
# DIVERGES: `w` carries `get_module_handle(name)` and `get_proc_address(hmod, name)` (each answering `nothing` for NULL);
# the entry point's answer (`wine_get_version()`) is the call `wine_get_version()` of the entry point found, a callable.
"The version string of Wine when the process runs under it, else `nothing` (pl-nt.c)."
function PL_w32_running_under_wine(w::NamedTuple)
    hntdll = w.get_module_handle("ntdll.dll")

    if hntdll === nothing
        return nothing
    end

    pwine_get_version = w.get_proc_address(hntdll, "wine_get_version")
    if pwine_get_version !== nothing
        return pwine_get_version()
    end

    return nothing
end

# PORT: pl-nt.c langid_num
# DIVERGES: the wide string is a `Vector{UInt16}`; a character that is no hexadecimal digit is `assert(0)` upstream, here an
# `ArgumentError`; the `int` wraps as 32 bits.
"The number the hexadecimal digits of the wide string `s` (up to its first NUL) spell (pl-nt.c)."
function langid_num(s::Vector{UInt16})::Int
    v = Int32(0)

    for c in s
        c == 0 && break
        v = v << 4
        if c >= UInt16('0') && c <= UInt16('9')
            v += Int32(c) - Int32('0')
        elseif c >= UInt16('A') && c <= UInt16('F')
            v += Int32(c) - Int32('A') + Int32(10)
        elseif c >= UInt16('a') && c <= UInt16('f')
            v += Int32(c) - Int32('a') + Int32(10)
        else
            throw(ArgumentError("langid_num: not a hexadecimal digit"))
        end
    end

    return Int(v)
end

# PORT: pl-nt.c win_get_user_preferred_ui_languages
# DIVERGES: `ld` and `w` are arguments; `GetUserPreferredUILanguages(flags, &num, NULL, &sz)` is `w.ui_languages_size(flags)`
# (`sz`, or `nothing` when it fails) and `GetUserPreferredUILanguages(flags, &num, buf, &sz)` is `w.ui_languages(flags, sz)` (the
# wide multi-string of `sz` units, or `nothing`); the buffer is the callable's, so `store`, `malloc`, `free` and `PL_no_memory`
# have no code; a language of the walk is a `Vector{UInt16}` (`langid_num` and `PL_unify_wchars` read it up to its NUL), and the
# index `s` into the multi-string is 1-based. `PL_get_atom_chars` is `PL_get_atom` of a text atom.
"""
    win_get_user_preferred_ui_languages(ld, w, A1, A2) -> Bool

`win_get_user_preferred_ui_languages(+Format, -Languages)`: the user's preferred UI languages as language ids (`id`) or names
(`name`); `domain_error(format, Format)` for another atom, `type_error(atom, Format)` for another term (pl-nt.c).
"""
function win_get_user_preferred_ui_languages(
    ld::PL_local_data{T}, w::NamedTuple, A1::term_t, A2::term_t
)::Bool where {T}
    a = PL_get_atom(ld, A1)
    if a !== nothing && isTextAtom(a)
        how = sym_text(a)
        if how == "id"
            flags = MUI_LANGUAGE_ID
        elseif how == "name"
            flags = MUI_LANGUAGE_NAME
        else
            return PL_domain_error(ld, "format", A1)
        end
    else
        return PL_type_error(ld, "atom", A1)
    end

    sz = w.ui_languages_size(flags)
    sz === nothing && return false
    buf = w.ui_languages(flags, sz)
    buf === nothing && return false

    tail = PL_copy_term_ref(ld, A2)
    head = PL_new_term_ref(ld)
    s = 1
    rc = true

    while rc && s <= length(buf) && buf[s] != 0
        e = findnext(iszero, buf, s)                    # s += wcslen(s)
        e = e === nothing ? length(buf) + 1 : e
        str = buf[s:(e - 1)]
        rc = PL_unify_list(ld, tail, head, tail)
        if rc
            if flags == MUI_LANGUAGE_NAME
                rc = PL_unify_wchars(ld, head, PL_ATOM, -1, _utf16_code_points(str, -1))
            else
                rc = PL_unify_integer(ld, head, langid_num(str))
            end
        end

        if rc
            s = e + 1                                   # s ++ (past the NUL)
        end
    end

    return rc && PL_unify_nil(ld, tail)
end
