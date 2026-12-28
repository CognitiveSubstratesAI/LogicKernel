# ORIGINAL: S13WIN1 — the Win32 API calls of pl-nt.c, os/pl-stream.c, pl-thread.c and pl-main.c, as typed foreign calls; no
# swipl-devel file of its own (upstream includes <windows.h>, <psapi.h>, <shlobj.h>, <process.h> and links the import libraries).
#
# Conventions: those of src/os/windows/win32.jl. The struct layouts and the readers of a filled struct are outside the
# `Sys.iswindows()` guard, so a test on any 64-bit system can check them (test/core_lang/test_s13win_nt.jl); only 64-bit x86
# Windows is meant (the term words of the kernel are 64 bits), where the calling conventions `stdcall` and `ccall` are one.
# A call that waits is `@ccall gc_safe = true`: another thread may collect meanwhile.
# A CRT function (`_get_osfhandle`, `_chsize_s`) is named without a library, so it is the one of the C runtime Julia itself uses:
# a CRT descriptor is only valid in the runtime that made it (pl-stream.c:3798-3809).
# UNVERIFIED: written without a Windows machine; layouts and numbers are those of the Windows SDK headers, which are not in the pin.

"`INFINITE` of <winbase.h>."
const WIN32_INFINITE = UInt32(0xffffffff)
"`QS_ALLINPUT` of <winuser.h> for `_WIN32_WINNT` 0x0A00 (pl-nt.c:39), which has the touch and pointer bits."
const WIN32_QS_ALLINPUT = UInt32(0x1cff)
"`PM_REMOVE` of <winuser.h>."
const WIN32_PM_REMOVE = UInt32(0x0001)
"`PROC_THREAD_ATTRIBUTE_PSEUDOCONSOLE` (pl-nt.c:48)."
const WIN32_PROC_THREAD_ATTRIBUTE_PSEUDOCONSOLE = UInt(0x00020016)
"`HANDLE_FLAG_INHERIT` of <winbase.h>."
const WIN32_HANDLE_FLAG_INHERIT = UInt32(0x00000001)
"`STD_INPUT_HANDLE` of <winbase.h>: `(DWORD)-10`."
const WIN32_STD_INPUT_HANDLE = Int32(-10) % UInt32
"`STD_OUTPUT_HANDLE` of <winbase.h>: `(DWORD)-11`."
const WIN32_STD_OUTPUT_HANDLE = Int32(-11) % UInt32
"`STD_ERROR_HANDLE` of <winbase.h>: `(DWORD)-12`."
const WIN32_STD_ERROR_HANDLE = Int32(-12) % UInt32
"`KEY_READ` of <winnt.h>."
const WIN32_KEY_READ = UInt32(0x00020019)
"`KEY_ALL_ACCESS` of <winnt.h>."
const WIN32_KEY_ALL_ACCESS = UInt32(0x000f003f)

"`STARTUPINFOEXW` of <winbase.h>: a `STARTUPINFOW` and the attribute list."
struct WIN32_STARTUPINFOEXW
    cb::UInt32
    lpReserved::Ptr{UInt16}
    lpDesktop::Ptr{UInt16}
    lpTitle::Ptr{UInt16}
    dwX::UInt32
    dwY::UInt32
    dwXSize::UInt32
    dwYSize::UInt32
    dwXCountChars::UInt32
    dwYCountChars::UInt32
    dwFillAttribute::UInt32
    dwFlags::UInt32
    wShowWindow::UInt16
    cbReserved2::UInt16
    lpReserved2::Ptr{UInt8}
    hStdInput::Ptr{Cvoid}
    hStdOutput::Ptr{Cvoid}
    hStdError::Ptr{Cvoid}
    lpAttributeList::Ptr{Cvoid}
end

"`sizeof(STARTUPINFOEXW)`."
const WIN32_SIZEOF_STARTUPINFOEXW = sizeof(WIN32_STARTUPINFOEXW)
"`sizeof(STARTUPINFOW)`: all of a `STARTUPINFOEXW` but its last member, the attribute list."
const WIN32_SIZEOF_STARTUPINFOW = Int(
    fieldoffset(WIN32_STARTUPINFOEXW, fieldcount(WIN32_STARTUPINFOEXW))
)

"The C struct of the members `s` pl-nt.c sets; every other member is 0 (`memset(&startup, 0, ...)`)."
function _win32_startupinfo(s::StartupInfoW)::WIN32_STARTUPINFOEXW
    return WIN32_STARTUPINFOEXW(
        s.cb % UInt32, C_NULL, C_NULL, C_NULL, 0, 0, 0, 0, 0, 0, 0, s.dwFlags,
        s.wShowWindow % UInt16, 0, C_NULL, s.hStdInput, s.hStdOutput, s.hStdError,
        s.lpAttributeList
    )
end

"`PROCESS_INFORMATION` of <processthreadsapi.h>."
struct WIN32_PROCESS_INFORMATION
    hProcess::Ptr{Cvoid}
    hThread::Ptr{Cvoid}
    dwProcessId::UInt32
    dwThreadId::UInt32
end

"`MSG` of <winuser.h>."
struct WIN32_MSG
    hwnd::Ptr{Cvoid}
    message::UInt32
    wParam::UInt
    lParam::Int
    time::UInt32
    pt_x::Int32
    pt_y::Int32
end

"`SYSTEM_INFO` of <sysinfoapi.h>."
struct WIN32_SYSTEM_INFO
    dwOemId::UInt32
    dwPageSize::UInt32
    lpMinimumApplicationAddress::Ptr{Cvoid}
    lpMaximumApplicationAddress::Ptr{Cvoid}
    dwActiveProcessorMask::UInt
    dwNumberOfProcessors::UInt32
    dwProcessorType::UInt32
    dwAllocationGranularity::UInt32
    wProcessorLevel::UInt16
    wProcessorRevision::UInt16
end

"The characters of the ANSI text `b` as a `String`: each byte is the character of that code, as `PL_new_atom` reads a `char *`."
_win32_latin1(b::AbstractVector{UInt8})::String = String(Char[Char(c) for c in b])

"The `UInt16` units held in the first `n` bytes of `b`, low byte first."
_win32_units(b::Vector{UInt8}, n::Int)::Vector{UInt16} =
    UInt16[b[i] | (UInt16(b[i + 1]) << 8) for i in 1:2:(min(n, length(b)) - 1)]

"The `DWORD` in the first four bytes of `b`, low byte first; a byte `b` does not have is 0."
function _win32_dword(b::Vector{UInt8})::UInt32
    d = UInt32(0)
    for i in 1:min(4, length(b))
        d |= UInt32(b[i]) << (8 * (i - 1))
    end
    return d
end

"The high `DWORD` of a 64-bit value (`FILETIME.dwHighDateTime`)."
_win32_hi(t::UInt64)::UInt32 = (t >> 32) % UInt32
"The low `DWORD` of a 64-bit value (`FILETIME.dwLowDateTime`)."
_win32_lo(t::UInt64)::UInt32 = t % UInt32

# ORIGINAL (S13PLAT3): the members of TIME_ZONE_INFORMATION (<timezoneapi.h>) by their offsets: `Bias` 0, `StandardDate.wMonth` 70,
# `StandardBias` 84, both biases in minutes. `StandardBias` "is ignored if a value for the StandardDate member is not supplied" (the
# documentation of the struct): month 0.
"The seconds west of Greenwich of standard time in the `TIME_ZONE_INFORMATION` bytes `tzi`: the C runtime's `timezone`."
function _tzi_timezone(tzi::Vector{UInt8})::Int
    long = o -> Int(reinterpret(Int32, tzi[(o + 1):(o + 4)])[1])
    month = tzi[71] | tzi[72]
    return 60 * (long(0) + (month == 0x00 ? 0 : long(84)))
end

@static if Sys.iswindows()
    # ── handles, processes and the console ───────────────────────────────

    "`CloseHandle(h)`."
    win32_close_handle(h::Ptr{Cvoid})::Bool =
        ccall((:CloseHandle, "kernel32"), stdcall, WIN_BOOL, (Ptr{Cvoid},), h) != 0

    "`GetStdHandle(which)`."
    win32_get_std_handle(which::UInt32)::Ptr{Cvoid} =
        ccall((:GetStdHandle, "kernel32"), stdcall, Ptr{Cvoid}, (UInt32,), which)

    "`GetConsoleMode(h, &mode)`: the mode, or `nothing` when `h` is no console."
    function win32_get_console_mode(h::Ptr{Cvoid})::Union{Nothing, Int}
        mode = Ref{UInt32}(0)
        rc = ccall(
            (:GetConsoleMode, "kernel32"), stdcall, WIN_BOOL, (Ptr{Cvoid}, Ptr{UInt32}), h,
            mode
        )
        return rc == 0 ? nothing : Int(mode[])
    end

    "`GetConsoleWindow()`."
    win32_get_console_window()::Ptr{Cvoid} =
        ccall((:GetConsoleWindow, "kernel32"), stdcall, Ptr{Cvoid}, ())

    "`GetNumberOfConsoleInputEvents(h, &count)`: the count (0 when the call fails)."
    function win32_console_input_events(h::Ptr{Cvoid})::Int
        count = Ref{UInt32}(0)
        ccall(
            (:GetNumberOfConsoleInputEvents, "kernel32"), stdcall, WIN_BOOL,
            (Ptr{Cvoid}, Ptr{UInt32}), h, count
        )
        return Int(count[])
    end

    "`WaitForSingleObject(h, msecs)`."
    function win32_wait_for_single_object(h::Ptr{Cvoid}, msecs::Int)::Int
        rc = @ccall gc_safe = true "kernel32".WaitForSingleObject(
            h::Ptr{Cvoid}, (msecs % UInt32)::UInt32
        )::UInt32
        return Int(rc)
    end

    "`SetConsoleCtrlHandler(handler, add)`; C_NULL is the NULL handler."
    win32_set_console_ctrl_handler(handler::Ptr{Cvoid}, add::Bool)::Bool =
        ccall(
            (:SetConsoleCtrlHandler, "kernel32"), stdcall, WIN_BOOL, (Ptr{Cvoid}, WIN_BOOL),
            handler, add
        ) != 0

    "`GetHandleInformation(h, &flags)`: the flags, `nothing` where the call fails."
    function win32_get_handle_information(h::Ptr{Cvoid})::Union{Nothing, UInt32}
        flags = Ref{UInt32}(0)
        rc = ccall(
            (:GetHandleInformation, "kernel32"), stdcall, WIN_BOOL,
            (Ptr{Cvoid}, Ref{UInt32}),
            h, flags
        )
        return rc == 0 ? nothing : flags[]
    end

    "`LockFileEx(h, flags, 0, low, 0, &ov)` with a zero `OVERLAPPED`: from the start of the file, `low` bytes."
    function win32_lock_file(h::Ptr{Cvoid}, flags::UInt32, low::UInt32, high::UInt32)::Bool
        ov = zeros(UInt8, WIN32_OVERLAPPED_SIZE)
        return (@ccall gc_safe = true "kernel32".LockFileEx(
            h::Ptr{Cvoid}, flags::UInt32, 0::UInt32, low::UInt32, high::UInt32,
            ov::Ptr{UInt8}
        )::WIN_BOOL) != 0
    end

    "`UnlockFileEx(h, 0, low, high, &ov)` with a zero `OVERLAPPED`."
    function win32_unlock_file(h::Ptr{Cvoid}, low::UInt32, high::UInt32)::Bool
        ov = zeros(UInt8, WIN32_OVERLAPPED_SIZE)
        return (@ccall "kernel32".UnlockFileEx(
            h::Ptr{Cvoid}, 0::UInt32, low::UInt32, high::UInt32, ov::Ptr{UInt8}
        )::WIN_BOOL) != 0
    end

    "`SetHandleInformation(h, mask, flags)`."
    win32_set_handle_information(h::Ptr{Cvoid}, mask::UInt32, flags::UInt32)::Bool =
        ccall(
            (:SetHandleInformation, "kernel32"), stdcall, WIN_BOOL,
            (Ptr{Cvoid}, UInt32, UInt32),
            h, mask, flags
        ) != 0

    """
        win32_create_process(wcmd, inherit, flags, startup)

    `CreateProcessW(NULL, wcmd, NULL, NULL, inherit, flags, NULL, NULL, &startup, &info)`: `(hProcess, hThread)`, or `nothing`.
    `wcmd` has its NUL; Windows may write into it.
    """
    function win32_create_process(
        wcmd::Vector{UInt16}, inherit::Bool, flags::UInt32, startup::StartupInfoW
    )::Union{Nothing, Tuple{Ptr{Cvoid}, Ptr{Cvoid}}}
        si = Ref(_win32_startupinfo(startup))
        info = Ref(WIN32_PROCESS_INFORMATION(C_NULL, C_NULL, 0, 0))
        rval = ccall(
            (:CreateProcessW, "kernel32"), stdcall, WIN_BOOL,
            (
                Ptr{UInt16}, Ptr{UInt16}, Ptr{Cvoid}, Ptr{Cvoid}, WIN_BOOL, UInt32,
                Ptr{Cvoid},
                Ptr{UInt16}, Ref{WIN32_STARTUPINFOEXW}, Ref{WIN32_PROCESS_INFORMATION}
            ),
            C_NULL, wcmd, C_NULL, C_NULL, inherit, flags, C_NULL, C_NULL, si, info
        )
        rval == 0 && return nothing
        return (info[].hProcess, info[].hThread)
    end

    "`GetExitCodeProcess(h, &code)`: `(int)code`, or `nothing`."
    function win32_get_exit_code(h::Ptr{Cvoid})::Union{Nothing, Int}
        code = Ref{UInt32}(0)
        rc = ccall(
            (:GetExitCodeProcess, "kernel32"), stdcall, WIN_BOOL, (Ptr{Cvoid}, Ptr{UInt32}),
            h,
            code
        )
        return rc == 0 ? nothing : Int(code[] % Int32)
    end

    "`InitializeProcThreadAttributeList(NULL, 1, 0, &size)`: the size."
    function win32_attribute_list_size()::Int
        size = Ref{UInt}(0)
        ccall(
            (:InitializeProcThreadAttributeList, "kernel32"), stdcall, WIN_BOOL,
            (Ptr{Cvoid}, UInt32, UInt32, Ptr{UInt}), C_NULL, 1, 0, size
        )
        return Int(size[])
    end

    "`InitializeProcThreadAttributeList(list, 1, 0, &size)`."
    function win32_init_attribute_list(list::Ptr{Cvoid}, size::Int)::Bool
        sz = Ref{UInt}(size)
        rc = ccall(
            (:InitializeProcThreadAttributeList, "kernel32"), stdcall, WIN_BOOL,
            (Ptr{Cvoid}, UInt32, UInt32, Ptr{UInt}), list, 1, 0, sz
        )
        return rc != 0
    end

    "`UpdateProcThreadAttribute(list, 0, PROC_THREAD_ATTRIBUTE_PSEUDOCONSOLE, hpcon, sizeof(hpcon), NULL, NULL)`."
    function win32_update_pseudoconsole(list::Ptr{Cvoid}, hpcon::Ptr{Cvoid})::Bool
        rc = ccall(
            (:UpdateProcThreadAttribute, "kernel32"), stdcall, WIN_BOOL,
            (Ptr{Cvoid}, UInt32, UInt, Ptr{Cvoid}, UInt, Ptr{Cvoid}, Ptr{UInt}),
            list, 0, WIN32_PROC_THREAD_ATTRIBUTE_PSEUDOCONSOLE, hpcon, sizeof(Ptr{Cvoid}),
            C_NULL, C_NULL
        )
        return rc != 0
    end

    "`DeleteProcThreadAttributeList(list)`."
    function win32_delete_attribute_list(list::Ptr{Cvoid})::Nothing
        ccall(
            (:DeleteProcThreadAttributeList, "kernel32"), stdcall, Cvoid, (Ptr{Cvoid},),
            list
        )
        return nothing
    end

    # ── waiting, messages and time ───────────────────────────────────

    "`MsgWaitForMultipleObjects(1, &h, false, INFINITE, QS_ALLINPUT)`."
    function win32_msg_wait(h::Ptr{Cvoid})::Int
        hs = Ref(h)
        rc = @ccall gc_safe = true "user32".MsgWaitForMultipleObjects(
            1::UInt32, hs::Ptr{Ptr{Cvoid}}, 0::Cint, WIN32_INFINITE::UInt32,
            WIN32_QS_ALLINPUT::UInt32
        )::UInt32
        return Int(rc)
    end

    """
        win32_pump_messages(stop) -> Bool

    `while(PeekMessage(&msg, NULL, 0, 0, PM_REMOVE)) { TranslateMessage(&msg); DispatchMessage(&msg); }`; after each message
    `stop()` is asked, and true ends the loop with the answer false.
    """
    function win32_pump_messages(stop::F)::Bool where {F}
        msg = Ref(WIN32_MSG(C_NULL, 0, 0, 0, 0, 0, 0))
        while true
            rc = ccall(
                (:PeekMessageA, "user32"), stdcall, WIN_BOOL,
                (Ref{WIN32_MSG}, Ptr{Cvoid}, UInt32, UInt32, UInt32), msg, C_NULL, 0, 0,
                WIN32_PM_REMOVE
            )
            rc == 0 && return true
            ccall((:TranslateMessage, "user32"), stdcall, WIN_BOOL, (Ref{WIN32_MSG},), msg)
            ccall((:DispatchMessageA, "user32"), stdcall, Int, (Ref{WIN32_MSG},), msg)
            stop() && return false
        end
    end

    "`SwitchToThread()`."
    function win32_switch_to_thread()::Nothing
        ccall((:SwitchToThread, "kernel32"), stdcall, WIN_BOOL, ())
        return nothing
    end

    "`CreateWaitableTimer(NULL, true, NULL)`: the handle, or `nothing`."
    function win32_create_waitable_timer()::Union{Nothing, Ptr{Cvoid}}
        h = ccall(
            (:CreateWaitableTimerA, "kernel32"), stdcall, Ptr{Cvoid},
            (Ptr{Cvoid}, WIN_BOOL, Ptr{UInt8}), C_NULL, 1, C_NULL
        )
        return h == C_NULL ? nothing : h
    end

    "`SetWaitableTimer(h, &ft, 0, NULL, NULL, false)`."
    function win32_set_waitable_timer(h::Ptr{Cvoid}, ft::Int64)::Bool
        due = Ref(ft)
        rc = ccall(
            (:SetWaitableTimer, "kernel32"), stdcall, WIN_BOOL,
            (Ptr{Cvoid}, Ptr{Int64}, Int32, Ptr{Cvoid}, Ptr{Cvoid}, WIN_BOOL), h, due, 0,
            C_NULL, C_NULL, 0
        )
        return rc != 0
    end

    "`Sleep(msecs)`."
    function win32_sleep_ms(msecs::Integer)::Nothing
        @ccall gc_safe = true "kernel32".Sleep((msecs % UInt32)::UInt32)::Cvoid
        return nothing
    end

    "`GetCurrentProcess()`."
    win32_get_current_process()::Ptr{Cvoid} =
        ccall((:GetCurrentProcess, "kernel32"), stdcall, Ptr{Cvoid}, ())

    "`GetProcessTimes(GetCurrentProcess(), ...)`: `(kernel_high, kernel_low, user_high, user_low)`, or `nothing`."
    function win32_get_process_times()::Union{Nothing, NTuple{4, UInt32}}
        created, exited = Ref{UInt64}(0), Ref{UInt64}(0)            # FILETIME: the low DWORD, then the high one
        kernel, user = Ref{UInt64}(0), Ref{UInt64}(0)
        rc = ccall(
            (:GetProcessTimes, "kernel32"), stdcall, WIN_BOOL,
            (Ptr{Cvoid}, Ptr{UInt64}, Ptr{UInt64}, Ptr{UInt64}, Ptr{UInt64}),
            win32_get_current_process(), created, exited, kernel, user
        )
        rc == 0 && return nothing
        return (
            _win32_hi(kernel[]), _win32_lo(kernel[]), _win32_hi(user[]), _win32_lo(user[])
        )
    end

    "`GetSystemInfo(&si)`: `si.dwNumberOfProcessors`."
    function win32_number_of_processors()::Int
        si = Ref(WIN32_SYSTEM_INFO(0, 0, C_NULL, C_NULL, 0, 0, 0, 0, 0, 0))
        ccall((:GetSystemInfo, "kernel32"), stdcall, Cvoid, (Ref{WIN32_SYSTEM_INFO},), si)
        return Int(si[].dwNumberOfProcessors)
    end

    # ── modules ───────────────────────────────────────────────

    "`GetModuleHandle(name)`: the module, or `nothing`."
    function win32_get_module_handle(name::String)::Union{Nothing, Ptr{Cvoid}}
        h = ccall((:GetModuleHandleA, "kernel32"), stdcall, Ptr{Cvoid}, (Cstring,), name)
        return h == C_NULL ? nothing : h
    end

    "`GetModuleFileNameW(hmod, buf, PATH_MAX)`: the name, or `nothing` for 0 characters; `hmod === nothing` is the executable."
    function win32_get_module_file_name(
        hmod::Union{Nothing, Ptr{Cvoid}}
    )::Union{Nothing, Vector{UInt16}}
        buf = zeros(UInt16, WIN_PATH_MAX)
        n = ccall(
            (:GetModuleFileNameW, "kernel32"), stdcall, UInt32,
            (Ptr{Cvoid}, Ptr{UInt16}, UInt32), hmod === nothing ? C_NULL : hmod, buf,
            WIN_PATH_MAX
        )
        n == 0 && return nothing
        return _win32_text(buf, Int(n))
    end

    "`GetProcAddress(hmod, name)`: the entry point, C_NULL without one."
    win32_get_proc_address(hmod::Ptr{Cvoid}, name::String)::Ptr{Cvoid} = ccall(
        (:GetProcAddress, "kernel32"), stdcall, Ptr{Cvoid}, (Ptr{Cvoid}, Cstring), hmod,
        name
    )

    "`LoadLibraryExW(path, NULL, flags)`: the module, or `nothing`."
    function win32_load_library_ex(
        path::Vector{UInt16}, flags::UInt32
    )::Union{Nothing, Ptr{Cvoid}}
        h = ccall(
            (:LoadLibraryExW, "kernel32"), stdcall, Ptr{Cvoid},
            (Ptr{UInt16}, Ptr{Cvoid}, UInt32), _win32_z(path), C_NULL, flags
        )
        return h == C_NULL ? nothing : h
    end

    "`FreeLibrary(h)`."
    win32_free_library(h::Ptr{Cvoid})::Bool =
        ccall((:FreeLibrary, "kernel32"), stdcall, WIN_BOOL, (Ptr{Cvoid},), h) != 0

    "`(*f_AddDllDirectoryW)(dir)`: the cookie, or `nothing` for NULL."
    function win32_add_dll_directory(
        f::Ptr{Cvoid}, dir::Vector{UInt16}
    )::Union{Nothing, Int}
        cookie = ccall(f, stdcall, Int, (Ptr{UInt16},), _win32_z(dir))
        return cookie == 0 ? nothing : cookie
    end

    "`(*f_RemoveDllDirectory)(cookie)`."
    win32_remove_dll_directory(f::Ptr{Cvoid}, cookie::Int)::Bool =
        ccall(f, stdcall, WIN_BOOL, (Int,), cookie) != 0

    "`EnumProcessModules(process, found, cb, &needed)`: `(found, needed)`, or `nothing` when it fails."
    function win32_enum_process_modules(
        process::Ptr{Cvoid}, cb::Int
    )::Union{Nothing, Tuple{Vector{Ptr{Cvoid}}, Int}}
        found = fill(Ptr{Cvoid}(0), cb ÷ HMODULE_SIZE)
        needed = Ref{UInt32}(0)
        rc = ccall(
            (:EnumProcessModules, "psapi"), stdcall, WIN_BOOL,
            (Ptr{Cvoid}, Ptr{Ptr{Cvoid}}, UInt32, Ptr{UInt32}), process, found, cb, needed
        )
        rc == 0 && return nothing
        return (found, Int(needed[]))
    end

    # ── the shell, the message box and the user's languages ────────────────────

    "`MessageBox(hwnd, text, caption, flags)`."
    function win32_message_box(hwnd::Int, text::String, caption::String, flags::UInt32)::Int
        rc = @ccall gc_safe = true "user32".MessageBoxA(
            Ptr{Cvoid}(hwnd % UInt)::Ptr{Cvoid}, text::Cstring, caption::Cstring,
            flags::UInt32
        )::Cint
        return Int(rc)
    end

    "`ShellExecuteW(NULL, op, file, NULL, NULL, show)`: `(intptr_t)instance`; `op` and `file` have their NUL."
    win32_shell_execute(op::Vector{UInt16}, file::Vector{UInt16}, show::Int)::Int = ccall(
        (:ShellExecuteW, "shell32"), stdcall, Int,
        (Ptr{Cvoid}, Ptr{UInt16}, Ptr{UInt16}, Ptr{UInt16}, Ptr{UInt16}, Cint),
        C_NULL, op, file, C_NULL, C_NULL, show
    )

    "`SHGetSpecialFolderPathW(0, buf, csidl, false)`: the path, or `nothing`."
    function win32_get_special_folder_path(csidl::Int)::Union{Nothing, Vector{UInt16}}
        buf = zeros(UInt16, WIN_PATH_MAX)
        rc = ccall(
            (:SHGetSpecialFolderPathW, "shell32"), stdcall, WIN_BOOL,
            (Ptr{Cvoid}, Ptr{UInt16}, Cint, WIN_BOOL), C_NULL, buf, csidl, 0
        )
        rc == 0 && return nothing
        return _win32_text(buf, WIN_PATH_MAX)
    end

    "`GetUserPreferredUILanguages(flags, &num, NULL, &sz)`: `sz`, or `nothing` when it fails."
    function win32_ui_languages_size(flags::UInt32)::Union{Nothing, Int}
        num = Ref{UInt32}(0)
        sz = Ref{UInt32}(0)
        rc = ccall(
            (:GetUserPreferredUILanguages, "kernel32"), stdcall, WIN_BOOL,
            (UInt32, Ptr{UInt32}, Ptr{UInt16}, Ptr{UInt32}), flags, num, C_NULL, sz
        )
        return rc == 0 ? nothing : Int(sz[])
    end

    "`GetUserPreferredUILanguages(flags, &num, buf, &sz)`: the multi-string of `size` units, or `nothing`."
    function win32_ui_languages(flags::UInt32, size::Int)::Union{Nothing, Vector{UInt16}}
        num = Ref{UInt32}(0)
        sz = Ref{UInt32}(size)
        buf = zeros(UInt16, size)
        rc = ccall(
            (:GetUserPreferredUILanguages, "kernel32"), stdcall, WIN_BOOL,
            (UInt32, Ptr{UInt32}, Ptr{UInt16}, Ptr{UInt32}), flags, num, buf, sz
        )
        return rc == 0 ? nothing : buf
    end

    # ── the registry, the wide functions of pl-nt.c ────────────────────────

    "`RegOpenKeyExW(key, name, 0, KEY_READ, &tmp)`: the key, or `nothing`."
    function win32_reg_open_key_w(
        key::Ptr{Cvoid}, name::Vector{UInt16}
    )::Union{Nothing, Ptr{Cvoid}}
        tmp = Ref{Ptr{Cvoid}}(C_NULL)
        rval = ccall(
            (:RegOpenKeyExW, "advapi32"), stdcall, Int32,
            (Ptr{Cvoid}, Ptr{UInt16}, UInt32, UInt32, Ptr{Ptr{Cvoid}}), key, _win32_z(name),
            0,
            WIN32_KEY_READ, tmp
        )
        return rval == 0 ? tmp[] : nothing
    end

    "`RegCreateKeyExW(key, name, 0, L\"\", 0, KEY_ALL_ACCESS, NULL, &tmp, &disp)`: the key, or `nothing`."
    function win32_reg_create_key_w(
        key::Ptr{Cvoid}, name::Vector{UInt16}
    )::Union{Nothing, Ptr{Cvoid}}
        tmp = Ref{Ptr{Cvoid}}(C_NULL)
        disp = Ref{UInt32}(0)
        rval = ccall(
            (:RegCreateKeyExW, "advapi32"), stdcall, Int32,
            (
                Ptr{Cvoid}, Ptr{UInt16}, UInt32, Ptr{UInt16}, UInt32, UInt32, Ptr{Cvoid},
                Ptr{Ptr{Cvoid}}, Ptr{UInt32}
            ),
            key, _win32_z(name), 0, UInt16[0], 0, WIN32_KEY_ALL_ACCESS, C_NULL, tmp, disp
        )
        return rval == 0 ? tmp[] : nothing
    end

    "`RegQueryValueExW(key, name, NULL, &type, data, &len)` into `size` bytes: `(type, data, len)`, or `nothing`; `name` has its NUL."
    function win32_reg_query_value_w(
        key::Ptr{Cvoid}, name::Vector{UInt16}, size::Int
    )::Union{Nothing, Tuple{Int, Vector{UInt8}, Int}}
        data = zeros(UInt8, size)
        type = Ref{UInt32}(0)
        len = Ref{UInt32}(size)
        rval = ccall(
            (:RegQueryValueExW, "advapi32"), stdcall, Int32,
            (Ptr{Cvoid}, Ptr{UInt16}, Ptr{UInt32}, Ptr{UInt32}, Ptr{UInt8}, Ptr{UInt32}),
            key, name, C_NULL, type, data, len
        )
        rval == 0 || return nothing
        return (Int(type[]), data, Int(len[]))
    end

    # pl-prologflag.c setTZPrologFlag: `tzset(); ... timezone`, both the C runtime's (`_tzset`, which looks at the variable `TZ` first, and
    # the data `_timezone`, a 32-bit `long`; mingw-w64's msvcrt.def.in exports the two). A runtime without them: the system's own answer.
    "The C runtime's `_timezone` after `_tzset()`: the seconds west of Greenwich of standard time."
    function win32_timezone_seconds()::Int
        crt = Base.Libc.Libdl.dlopen("msvcrt")
        tzset = Base.Libc.Libdl.dlsym(crt, :_tzset; throw_error=false)
        timezone = Base.Libc.Libdl.dlsym(crt, :_timezone; throw_error=false)
        if tzset !== nothing && timezone !== nothing
            ccall(tzset, Cvoid, ())
            return Int(unsafe_load(Ptr{Int32}(timezone)))
        end
        tzi = zeros(UInt8, 172)                                     # sizeof(TIME_ZONE_INFORMATION)
        rc = @ccall "kernel32".GetTimeZoneInformation(tzi::Ptr{UInt8})::UInt32
        return rc == typemax(UInt32) ? 0 : _tzi_timezone(tzi)       # TIME_ZONE_ID_INVALID
    end

    # ── the C runtime ───────────────────────────────────────────

    "`_get_osfhandle(fd)`."
    crt_get_osfhandle(fd::Int)::Ptr{Cvoid} = ccall(:_get_osfhandle, Ptr{Cvoid}, (Cint,), fd)

    "`_open_osfhandle(h, flags)`: the descriptor, or -1."
    crt_open_osfhandle(h::Ptr{Cvoid}, flags::Int)::Int =
        Int(ccall(:_open_osfhandle, Cint, (Ptr{Cvoid}, Cint), h, flags))

    # Julia looks a name without a library up in `msvcrt.dll` (julia v1.13.5, src/dlload.c:63, :556). An old one has no `_chsize_s`; then this
    # does what mingw-w64's own replacement does, which upstream's build links (mingw-w64-crt/secapi/_chsize_s.c): `_chsize`, whose
    # length is a 32-bit `long`, and EACCES (13, <errno.h>) for a longer one.
    "`_chsize_s(fd, length)`: 0, or the error number."
    function crt_chsize_s(fd::Int, length::Int)::Int
        crt = Base.Libc.Libdl.dlopen("msvcrt")
        f = Base.Libc.Libdl.dlsym(crt, :_chsize_s; throw_error=false)
        f === nothing || return Int(ccall(f, Cint, (Cint, Int64), fd, length))
        length > 0x7fffffff && return 13
        ccall(:_chsize, Cint, (Cint, Int32), fd, length) == 0 && return 0
        return Int(Base.Libc.errno())
    end
end
