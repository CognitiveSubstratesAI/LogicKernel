# ORIGINAL: S13WIN0 — the Win32 API of the Windows port, as typed foreign calls; no swipl-devel file of its own (upstream includes
# <windows.h>, <winreg.h>, <shlobj.h>, <shellapi.h>, <psapi.h>, <ddeml.h> and links the import libraries).
#
# src/pl-nt.jl, src/pl-ntconsole.jl, src/pl-dde.jl, src/os/windows/uxnt.jl and packages/windows hold the C's logic over INJECTED
# CALLABLES. This file has the callables that do call Windows. Everything that needs Windows is behind `Sys.iswindows()`: on another
# system the file defines the constants and the buffer readers only (test/core_lang/test_s13win32.jl runs those).
#
# Conventions: an `A` function takes and gives bytes of the ANSI code page (`Vector{UInt8}`), a `W` function UTF-16 units
# (`Vector{UInt16}`); a text handed to Windows is NUL ended here, a text from Windows has its NUL cut off; a `HANDLE`, `HKEY`,
# `HMODULE` or `HWND` is a `Ptr{Cvoid}`; a `DWORD`, `LONG` or `BOOL` is 32 bits on every Windows (`UInt32`, `Int32`, `Cint`), a
# C `long` is not used. The API calls are `stdcall`, which only a 32-bit x86 build tells from `ccall`.
# UNVERIFIED: written without a Windows machine; the numbers are those of the Windows SDK headers, which are not in the pin.

"`BOOL` of <windef.h>."
const WIN_BOOL = Cint
"`FORMAT_MESSAGE_IGNORE_INSERTS | FORMAT_MESSAGE_FROM_SYSTEM` of <winbase.h>."
const WIN32_FORMAT_MESSAGE_FLAGS = UInt32(0x00000200 | 0x00001000)
"`SHCNE_ASSOCCHANGED` of <shlobj.h>."
const SHCNE_ASSOCCHANGED = Int32(0x08000000)
"`SHCNF_FLUSHNOWAIT` of <shlobj.h>."
const SHCNF_FLUSHNOWAIT = UInt32(0x3000)

"The bytes `s` with a NUL after them: the C string an `A` function is handed."
_win32_z(s::AbstractVector{UInt8})::Vector{UInt8} = push!(Vector{UInt8}(s), 0x00)
"The units `s` with a NUL after them: the wide string a `W` function is handed."
_win32_z(s::AbstractVector{UInt16})::Vector{UInt16} = push!(Vector{UInt16}(s), 0x0000)

"The first `n` units of the buffer `buf` an API function filled, up to its first NUL."
function _win32_text(buf::Vector{C}, n::Int)::Vector{C} where {C <: Union{UInt8, UInt16}}
    n = min(n, length(buf))
    z = findnext(iszero, buf, 1)
    return buf[1:(z === nothing ? n : min(n, z - 1))]
end

"The UTF-16 units of the `String` `s`, no NUL."
_win32_w(s::AbstractString)::Vector{UInt16} = transcode(UInt16, String(s))

@static if Sys.iswindows()
    # ── the last error ────────────────────────────────────────────────────────

    "`GetLastError()`."
    win32_get_last_error()::Int = Int(Base.Libc.GetLastError())

    "`FormatMessageA(..., id, lang, ...)`: the message of the system for `id` in `lang`, or `nothing`."
    function win32_format_message_a(id::Int, lang::UInt16)::Union{Nothing, Vector{UInt8}}
        buf = Vector{UInt8}(undef, 65536)                           # the largest message the call makes: 64K bytes
        n = ccall(
            (:FormatMessageA, "kernel32"), stdcall, UInt32,
            (UInt32, Ptr{Cvoid}, UInt32, UInt32, Ptr{UInt8}, UInt32, Ptr{Cvoid}),
            WIN32_FORMAT_MESSAGE_FLAGS, C_NULL, id % UInt32, lang, buf, length(buf), C_NULL
        )
        n == 0 && return nothing
        return _win32_text(buf, Int(n))
    end

    # ── the registry (<winreg.h>), the ANSI functions of plregtry.c ───────────

    "`RegEnumKeyExA(k, i, name, ...)` into a buffer of `size` bytes: `(rval, name)`."
    function win32_reg_enum_key_a(
        k::Ptr{Cvoid}, i::Int, size::Int
    )::Tuple{Int, Vector{UInt8}}
        kname = zeros(UInt8, size)
        cname = zeros(UInt8, size)
        sk = Ref{UInt32}(size)
        sc = Ref{UInt32}(size)
        t = zeros(UInt32, 2)                                        # FILETIME
        rval = ccall(
            (:RegEnumKeyExA, "advapi32"), stdcall, Int32,
            (
                Ptr{Cvoid}, UInt32, Ptr{UInt8}, Ptr{UInt32}, Ptr{UInt32}, Ptr{UInt8},
                Ptr{UInt32}, Ptr{UInt32}
            ),
            k, i, kname, sk, C_NULL, cname, sc, t
        )
        return Int(rval), _win32_text(kname, size)
    end

    "`RegOpenKeyExA(kp, name, 0, mode, &rk)`: `(rval, rk)`."
    function win32_reg_open_key_a(
        kp::Ptr{Cvoid}, name::Vector{UInt8}, mode::UInt32
    )::Tuple{Int, Ptr{Cvoid}}
        rk = Ref{Ptr{Cvoid}}(C_NULL)
        rval = ccall(
            (:RegOpenKeyExA, "advapi32"), stdcall, Int32,
            (Ptr{Cvoid}, Ptr{UInt8}, UInt32, UInt32, Ptr{Ptr{Cvoid}}),
            kp, _win32_z(name), 0, mode, rk
        )
        return Int(rval), rk[]
    end

    "`RegCloseKey(k)`."
    function win32_reg_close_key(k::Ptr{Cvoid})::Int
        return Int(ccall((:RegCloseKey, "advapi32"), stdcall, Int32, (Ptr{Cvoid},), k))
    end

    "`RegDeleteKeyA(k, name)`."
    function win32_reg_delete_key_a(k::Ptr{Cvoid}, name::Vector{UInt8})::Int
        rval = ccall(
            (:RegDeleteKeyA, "advapi32"), stdcall, Int32, (Ptr{Cvoid}, Ptr{UInt8}),
            k, _win32_z(name)
        )
        return Int(rval)
    end

    "`RegEnumValueA(k, i, name, ...)` into a buffer of `size` bytes: `(rval, name)`."
    function win32_reg_enum_value_a(
        k::Ptr{Cvoid}, i::Int, size::Int
    )::Tuple{Int, Vector{UInt8}}
        name = zeros(UInt8, size)
        sizen = Ref{UInt32}(size)
        rval = ccall(
            (:RegEnumValueA, "advapi32"), stdcall, Int32,
            (
                Ptr{Cvoid}, UInt32, Ptr{UInt8}, Ptr{UInt32}, Ptr{UInt32}, Ptr{UInt32},
                Ptr{UInt8}, Ptr{UInt32}
            ),
            k, i, name, sizen, C_NULL, C_NULL, C_NULL, C_NULL
        )
        return Int(rval), _win32_text(name, size)
    end

    "`RegQueryValueExA(k, name, NULL, &type, data, &size)` into a buffer of `size` bytes: `(rval, type, data, size)`."
    function win32_reg_query_value_a(
        k::Ptr{Cvoid}, name::Vector{UInt8}, size::Int
    )::Tuple{Int, Int, Vector{UInt8}, Int}
        data = zeros(UInt8, size)
        type = Ref{UInt32}(0)
        sizedata = Ref{UInt32}(size)
        rval = ccall(
            (:RegQueryValueExA, "advapi32"), stdcall, Int32,
            (Ptr{Cvoid}, Ptr{UInt8}, Ptr{UInt32}, Ptr{UInt32}, Ptr{UInt8}, Ptr{UInt32}),
            k, _win32_z(name), C_NULL, type, data, sizedata
        )
        return Int(rval), Int(type[]), data, Int(sizedata[])
    end

    "`RegSetValueExA(k, name, 0, type, data, length(data))`."
    function win32_reg_set_value_a(
        k::Ptr{Cvoid}, name::Vector{UInt8}, type::Int, data::Vector{UInt8}
    )::Int
        rval = ccall(
            (:RegSetValueExA, "advapi32"), stdcall, Int32,
            (Ptr{Cvoid}, Ptr{UInt8}, UInt32, UInt32, Ptr{UInt8}, UInt32),
            k, _win32_z(name), 0, type, data, length(data)
        )
        return Int(rval)
    end

    "`RegDeleteValueA(k, name)`."
    function win32_reg_delete_value_a(k::Ptr{Cvoid}, name::Vector{UInt8})::Int
        rval = ccall(
            (:RegDeleteValueA, "advapi32"), stdcall, Int32, (Ptr{Cvoid}, Ptr{UInt8}),
            k, _win32_z(name)
        )
        return Int(rval)
    end

    "`RegFlushKey(k)`."
    function win32_reg_flush_key(k::Ptr{Cvoid})::Int
        return Int(ccall((:RegFlushKey, "advapi32"), stdcall, Int32, (Ptr{Cvoid},), k))
    end

    "`RegCreateKeyExA(k, name, 0, class, ops, mode, NULL, &skey, &disp)`: `(rval, skey)`."
    function win32_reg_create_key_a(
        k::Ptr{Cvoid}, name::Vector{UInt8}, class::Vector{UInt8}, ops::UInt32, mode::UInt32
    )::Tuple{Int, Ptr{Cvoid}}
        skey = Ref{Ptr{Cvoid}}(C_NULL)
        disp = Ref{UInt32}(0)
        rval = ccall(
            (:RegCreateKeyExA, "advapi32"), stdcall, Int32,
            (
                Ptr{Cvoid}, Ptr{UInt8}, UInt32, Ptr{UInt8}, UInt32, UInt32, Ptr{Cvoid},
                Ptr{Ptr{Cvoid}}, Ptr{UInt32}
            ),
            k, _win32_z(name), 0, _win32_z(class), ops, mode, C_NULL, skey, disp
        )
        return Int(rval), skey[]
    end

    "`SHChangeNotify(SHCNE_ASSOCCHANGED, SHCNF_FLUSHNOWAIT, NULL, NULL)`."
    function win32_sh_change_notify_assoc()::Nothing
        ccall(
            (:SHChangeNotify, "shell32"), stdcall, Cvoid,
            (Int32, UInt32, Ptr{Cvoid}, Ptr{Cvoid}),
            SHCNE_ASSOCCHANGED, SHCNF_FLUSHNOWAIT, C_NULL, C_NULL
        )
        return nothing
    end
end
