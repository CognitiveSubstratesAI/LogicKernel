# UPSTREAM: swipl-devel src/os/windows/uxnt.c @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  2011-2026, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# The Windows side of uxnt.c (S13WIN1): the Win32 and CRT calls src/os/windows/uxnt.jl takes as callables, gathered by `xos_win32()`,
# the process state `XOS`, and the five functions that are one CRT call (`_xos_close`, `_xos_read`, `_xos_write`, `_xos_lseek`,
# `_xos_tell`). All but the numbers and the readers of a filled buffer is behind `Sys.iswindows()`. uxnt.c is compiled with
# `UNICODE` (uxnt.c:37-38), so a name without a suffix is the `W` function.
# A CRT function is named without a library, as in src/os/windows/win32_nt.jl. A path or name argument has no NUL (the convention of
# uxnt.jl); it is added here.
# UNVERIFIED: written without a Windows machine; layouts and numbers are those of the Windows SDK headers, which are not in the pin.

# ORIGINAL (S13WIN1): the numbers of <winnt.h>, <winbase.h> and <fileapi.h> the calls of uxnt.c are given.
"`FILE_SHARE_READ | FILE_SHARE_WRITE` of <winnt.h>."
const XOS_FILE_SHARE_RW = UInt32(0x00000001 | 0x00000002)
"`FILE_SHARE_DELETE` of <winnt.h>."
const XOS_FILE_SHARE_DELETE = UInt32(0x00000004)
"`OPEN_EXISTING` of <fileapi.h>."
const XOS_OPEN_EXISTING = UInt32(3)
"`FILE_FLAG_BACKUP_SEMANTICS` of <winbase.h>."
const XOS_FILE_FLAG_BACKUP_SEMANTICS = UInt32(0x02000000)
"`DACL_SECURITY_INFORMATION | OWNER_SECURITY_INFORMATION | GROUP_SECURITY_INFORMATION` of <winnt.h>."
const XOS_SEC_INFO = UInt32(0x00000004 | 0x00000001 | 0x00000002)
"`TOKEN_DUPLICATE | TOKEN_READ` of <winnt.h>."
const XOS_TOKEN_DUPLICATE_READ = UInt32(0x0002 | 0x00020008)
"`SecurityImpersonation` of <winnt.h>."
const XOS_SECURITY_IMPERSONATION = Cint(2)
"`GENERIC_MAPPING` of <winnt.h> with `FILE_GENERIC_READ`, `FILE_GENERIC_WRITE`, `FILE_GENERIC_EXECUTE` and `FILE_ALL_ACCESS`."
const XOS_GENERIC_MAPPING = (
    UInt32(0x00120089), UInt32(0x00120116), UInt32(0x001200a0), UInt32(0x001f01ff)
)
"`sizeof(PRIVILEGE_SET)`: two `DWORD`s, a `LUID` and its attributes."
const XOS_SIZEOF_PRIVILEGE_SET = 20
"`sizeof(WIN32_FIND_DATAW)`."
const XOS_SIZEOF_FIND_DATA = 592
"The offset of `cFileName` in `WIN32_FIND_DATAW`: the attributes, three `FILETIME`s and four `DWORD`s before it."
const XOS_FIND_DATA_NAME = 44
"The units of `cFileName` (`MAX_PATH`)."
const XOS_FIND_DATA_NAME_UNITS = 260

# ORIGINAL (S13WIN1): `data->cFileName`.
"The name in a filled `WIN32_FIND_DATAW`, without its NUL."
function _xos_find_data_name(data::Vector{UInt8})::Vector{UInt16}
    from = XOS_FIND_DATA_NAME
    b = data[(from + 1):(from + 2 * XOS_FIND_DATA_NAME_UNITS)]
    return _win32_text(_win32_units(b, length(b)), XOS_FIND_DATA_NAME_UNITS)
end

# ORIGINAL (S13WIN1): `info.dwVolumeSerialNumber`, `info.nFileIndexHigh` and `info.nFileIndexLow` of the 13 DWORDs of the struct.
"The three members of a filled `BY_HANDLE_FILE_INFORMATION` that name a file."
_xos_file_identity(info::Vector{UInt32})::NTuple{3, UInt32} = (info[8], info[12], info[13])

# ORIGINAL (S13WIN1): `info.nFileSizeHigh` and `info.nFileSizeLow` of the 9 DWORDs of the struct.
"The size members `(high, low)` of a filled `WIN32_FILE_ATTRIBUTE_DATA`."
_xos_attribute_size(info::Vector{UInt32})::NTuple{2, UInt32} = (info[8], info[9])

@static if Sys.iswindows()
    # ORIGINAL (S13WIN1): the statics of uxnt.c and its `errno`, one per process as upstream's are.
    "The state of uxnt.c of this process."
    const XOS = XosState()

    # ORIGINAL (S13WIN1): the answer `(rc, errno)` of a CRT call.
    _xos_rc(rc::Integer)::Tuple{Int, Int} = (Int(rc), Int(Base.Libc.errno()))

    # ── files (<fileapi.h>, <winbase.h>) ─────────────────────────────────

    "`GetFileAttributesW(name)`: the attributes, or `nothing` for INVALID_FILE_ATTRIBUTES."
    function xos_get_file_attributes(name::Vector{UInt16})::Union{Nothing, UInt32}
        a = ccall(
            (:GetFileAttributesW, "kernel32"), stdcall, UInt32, (Ptr{UInt16},),
            _win32_z(name)
        )
        return a == XOS_INVALID_FILE_ATTRIBUTES ? nothing : a
    end

    "`SetFileAttributesW(name, atts)`."
    xos_set_file_attributes(name::Vector{UInt16}, atts::UInt32)::Bool =
        ccall(
            (:SetFileAttributesW, "kernel32"), stdcall, WIN_BOOL, (Ptr{UInt16}, UInt32),
            _win32_z(name), atts
        ) != 0

    "`GetFileAttributesExW(name, GetFileExInfoStandard, &info)`: `(nFileSizeHigh, nFileSizeLow)`, or `nothing`."
    function xos_get_file_attributes_ex(
        name::Vector{UInt16}
    )::Union{Nothing, NTuple{2, UInt32}}
        info = zeros(UInt32, 9)
        rc = ccall(
            (:GetFileAttributesExW, "kernel32"), stdcall, WIN_BOOL,
            (Ptr{UInt16}, Cint, Ptr{UInt32}), _win32_z(name), 0, info
        )
        return rc == 0 ? nothing : _xos_attribute_size(info)
    end

    "`CreateFileW(name, access, share, NULL, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, NULL)`: the handle, or `nothing`."
    function xos_create_file(
        name::Vector{UInt16}, access::UInt32, share::UInt32
    )::Union{Nothing, Ptr{Cvoid}}
        h = ccall(
            (:CreateFileW, "kernel32"), stdcall, Ptr{Cvoid},
            (Ptr{UInt16}, UInt32, UInt32, Ptr{Cvoid}, UInt32, UInt32, Ptr{Cvoid}),
            _win32_z(name), access, share, C_NULL, XOS_OPEN_EXISTING,
            XOS_FILE_FLAG_BACKUP_SEMANTICS, C_NULL
        )
        return h == XOS_INVALID_HANDLE_VALUE ? nothing : h
    end

    "`GetFileInformationByHandle(h, &info)`: the members that name the file, or `nothing`."
    function xos_get_file_information(h::Ptr{Cvoid})::Union{Nothing, NTuple{3, UInt32}}
        info = zeros(UInt32, 13)
        rc = ccall(
            (:GetFileInformationByHandle, "kernel32"), stdcall, WIN_BOOL,
            (Ptr{Cvoid}, Ptr{UInt32}), h, info
        )
        return rc == 0 ? nothing : _xos_file_identity(info)
    end

    "`GetFileTime(h, &created, &accessed, &modified)`: `(dwHighDateTime, dwLowDateTime)` of the one `which` names, or `nothing`."
    function xos_get_file_time(
        h::Ptr{Cvoid}, which::Symbol
    )::Union{Nothing, NTuple{2, UInt32}}
        c, a, m = Ref{UInt64}(0), Ref{UInt64}(0), Ref{UInt64}(0)
        rc = ccall(
            (:GetFileTime, "kernel32"), stdcall, WIN_BOOL,
            (Ptr{Cvoid}, Ptr{UInt64}, Ptr{UInt64}, Ptr{UInt64}), h, c, a, m
        )
        rc == 0 && return nothing
        t = if which === :create
            c[]
        elseif which === :access
            a[]
        else
            m[]
        end
        return (_win32_hi(t), _win32_lo(t))
    end

    "`FindFirstFileW(path, &data)`: the `cFileName`, or `nothing`; the search is closed."
    function xos_find_first_file(path::Vector{UInt16})::Union{Nothing, Vector{UInt16}}
        data = zeros(UInt8, XOS_SIZEOF_FIND_DATA)
        h = ccall(
            (:FindFirstFileW, "kernel32"), stdcall, Ptr{Cvoid}, (Ptr{UInt16}, Ptr{UInt8}),
            _win32_z(path), data
        )
        h == XOS_INVALID_HANDLE_VALUE && return nothing
        xos_find_close(h)
        return _xos_find_data_name(data)
    end

    "`FindFirstFileExW(path, FindExInfoBasic, data, FindExSearchNameMatch, NULL, FIND_FIRST_EX_LARGE_FETCH)`: `(handle, cFileName)`."
    function xos_find_first_file_ex(
        path::Vector{UInt16}
    )::Union{Nothing, Tuple{Ptr{Cvoid}, Vector{UInt16}}}
        data = zeros(UInt8, XOS_SIZEOF_FIND_DATA)
        h = ccall(
            (:FindFirstFileExW, "kernel32"), stdcall, Ptr{Cvoid},
            (Ptr{UInt16}, Cint, Ptr{UInt8}, Cint, Ptr{Cvoid}, UInt32), _win32_z(path), 1,
            data,
            0, C_NULL, 2
        )
        h == XOS_INVALID_HANDLE_VALUE && return nothing
        return (h, _xos_find_data_name(data))
    end

    "`FindNextFileW(h, data)`: the next `cFileName`, or `nothing`."
    function xos_find_next_file(h::Ptr{Cvoid})::Union{Nothing, Vector{UInt16}}
        data = zeros(UInt8, XOS_SIZEOF_FIND_DATA)
        rc = ccall(
            (:FindNextFileW, "kernel32"), stdcall, WIN_BOOL, (Ptr{Cvoid}, Ptr{UInt8}), h,
            data
        )
        return rc == 0 ? nothing : _xos_find_data_name(data)
    end

    "`FindClose(h)`."
    xos_find_close(h::Ptr{Cvoid})::Bool =
        ccall((:FindClose, "kernel32"), stdcall, WIN_BOOL, (Ptr{Cvoid},), h) != 0

    "`GetFullPathNameW(name, PATH_MAX, buf, NULL)`: the full name, or `nothing` for 0."
    function xos_get_full_path_name(name::Vector{UInt16})::Union{Nothing, Vector{UInt16}}
        n = Int(XOS_PATH_MAX)
        while true
            buf = zeros(UInt16, n)
            rc = Int(
                ccall(
                    (:GetFullPathNameW, "kernel32"), stdcall, UInt32,
                    (Ptr{UInt16}, UInt32, Ptr{UInt16}, Ptr{Ptr{UInt16}}), _win32_z(name), n,
                    buf,
                    C_NULL
                )
            )
            rc == 0 && return nothing
            rc < n && return buf[1:rc]
            n = rc                                                  # too small: rc is the size needed (uxnt.jl tests the C's `len`)
        end
    end

    "`DeleteFileW(name)`."
    xos_delete_file(name::Vector{UInt16})::Bool =
        ccall(
            (:DeleteFileW, "kernel32"), stdcall, WIN_BOOL, (Ptr{UInt16},), _win32_z(name)
        ) != 0

    "`MoveFileExW(old, new, MOVEFILE_REPLACE_EXISTING)`."
    xos_move_file_ex(old::Vector{UInt16}, new::Vector{UInt16})::Bool =
        ccall(
            (:MoveFileExW, "kernel32"), stdcall, WIN_BOOL,
            (Ptr{UInt16}, Ptr{UInt16}, UInt32),
            _win32_z(old), _win32_z(new), 1
        ) != 0

    "`SetCurrentDirectoryW(name)`."
    xos_set_current_directory(name::Vector{UInt16})::Bool =
        ccall(
            (:SetCurrentDirectoryW, "kernel32"), stdcall, WIN_BOOL, (Ptr{UInt16},),
            _win32_z(name)
        ) != 0

    "`GetWindowsDirectoryW(buf, PATH_MAX)`: the directory, or `nothing` for 0."
    function xos_get_windows_directory()::Union{Nothing, Vector{UInt16}}
        buf = zeros(UInt16, XOS_PATH_MAX)
        n = ccall(
            (:GetWindowsDirectoryW, "kernel32"), stdcall, UInt32, (Ptr{UInt16}, UInt32),
            buf,
            XOS_PATH_MAX
        )
        return n == 0 ? nothing : _win32_text(buf, Int(n))
    end

    # ── the environment ──────────────────────────────────────────

    "`GetEnvironmentVariableW(name, buf, size)`: the value, or `nothing` for an unset variable (`size` 0 answers 0 for it only)."
    function xos_get_environment_variable(
        name::Vector{UInt16}
    )::Union{Nothing, Vector{UInt16}}
        nm = _win32_z(name)
        buf = UInt16[]
        while true
            n = Int(
                ccall(
                    (:GetEnvironmentVariableW, "kernel32"), stdcall, UInt32,
                    (Ptr{UInt16}, Ptr{UInt16}, UInt32), nm, buf, length(buf)
                )
            )
            if n < length(buf)                                      # the value without its NUL; 0: empty (it was set a moment ago)
                return buf[1:n]
            end
            n == 0 && return nothing
            buf = zeros(UInt16, n + 1)
        end
    end

    "`SetEnvironmentVariableW(name, val)`; `val === nothing` is NULL: unset it."
    function xos_set_environment_variable(
        name::Vector{UInt16}, val::Union{Nothing, Vector{UInt16}}
    )::Bool
        rc = if val === nothing
            ccall(
                (:SetEnvironmentVariableW, "kernel32"), stdcall, WIN_BOOL,
                (Ptr{UInt16}, Ptr{UInt16}), _win32_z(name), C_NULL
            )
        else
            ccall(
                (:SetEnvironmentVariableW, "kernel32"), stdcall, WIN_BOOL,
                (Ptr{UInt16}, Ptr{UInt16}), _win32_z(name), _win32_z(val)
            )
        end
        return rc != 0
    end

    # ── access (<securitybaseapi.h>, <processthreadsapi.h>) ────────────────────

    "`GetFileSecurityW(name, sec_info, sd, length(sd), &size)`: `(ok, size)`, `sd` filled."
    function xos_get_file_security(
        name::Vector{UInt16}, sd::Vector{UInt8}
    )::Tuple{Bool, Int}
        size = Ref{UInt32}(0)
        rc = ccall(
            (:GetFileSecurityW, "advapi32"), stdcall, WIN_BOOL,
            (Ptr{UInt16}, UInt32, Ptr{UInt8}, UInt32, Ptr{UInt32}), _win32_z(name),
            XOS_SEC_INFO, sd, length(sd), size
        )
        return (rc != 0, Int(size[]))
    end

    "`OpenThreadToken(GetCurrentThread(), TOKEN_DUPLICATE|TOKEN_READ, true, &token)`: the token, or C_NULL."
    function xos_open_thread_token()::Ptr{Cvoid}
        token = Ref{Ptr{Cvoid}}(C_NULL)
        thread = ccall((:GetCurrentThread, "kernel32"), stdcall, Ptr{Cvoid}, ())
        rc = ccall(
            (:OpenThreadToken, "advapi32"), stdcall, WIN_BOOL,
            (Ptr{Cvoid}, UInt32, WIN_BOOL, Ptr{Ptr{Cvoid}}), thread,
            XOS_TOKEN_DUPLICATE_READ, 1,
            token
        )
        return rc == 0 ? C_NULL : token[]
    end

    "`OpenProcessToken(GetCurrentProcess(), TOKEN_DUPLICATE|TOKEN_READ, &token)`: the token, or C_NULL."
    function xos_open_process_token()::Ptr{Cvoid}
        token = Ref{Ptr{Cvoid}}(C_NULL)
        rc = ccall(
            (:OpenProcessToken, "advapi32"), stdcall, WIN_BOOL,
            (Ptr{Cvoid}, UInt32, Ptr{Ptr{Cvoid}}), win32_get_current_process(),
            XOS_TOKEN_DUPLICATE_READ, token
        )
        return rc == 0 ? C_NULL : token[]
    end

    "`DuplicateToken(token, SecurityImpersonation, &imp_token)`: the token, or C_NULL."
    function xos_duplicate_token(token::Ptr{Cvoid})::Ptr{Cvoid}
        imp_token = Ref{Ptr{Cvoid}}(C_NULL)
        rc = ccall(
            (:DuplicateToken, "advapi32"), stdcall, WIN_BOOL,
            (Ptr{Cvoid}, Cint, Ptr{Ptr{Cvoid}}), token, XOS_SECURITY_IMPERSONATION,
            imp_token
        )
        return rc == 0 ? C_NULL : imp_token[]
    end

    "`MapGenericMask(&desired, &generic_mapping)`: the mapped mask."
    function xos_map_generic_mask(desired::UInt32)::UInt32
        mask = Ref(desired)
        ccall(
            (:MapGenericMask, "advapi32"), stdcall, Cvoid,
            (Ptr{UInt32}, Ref{NTuple{4, UInt32}}), mask, Ref(XOS_GENERIC_MAPPING)
        )
        return mask[]
    end

    "`AccessCheck(sd, imp_token, desired, &generic_mapping, ...)`: the `access_status`, or `nothing` when the call fails."
    function xos_access_check(
        sd::Vector{UInt8}, imp_token::Ptr{Cvoid}, desired::UInt32
    )::Union{Nothing, Bool}
        privilege_set = zeros(UInt32, XOS_SIZEOF_PRIVILEGE_SET ÷ 4)
        priv_set_len = Ref{UInt32}(XOS_SIZEOF_PRIVILEGE_SET)
        granted_access = Ref{UInt32}(0)
        access_status = Ref{WIN_BOOL}(0)
        rc = ccall(
            (:AccessCheck, "advapi32"), stdcall, WIN_BOOL,
            (
                Ptr{UInt8}, Ptr{Cvoid}, UInt32, Ref{NTuple{4, UInt32}}, Ptr{UInt32},
                Ptr{UInt32},
                Ptr{UInt32}, Ptr{WIN_BOOL}
            ),
            sd, imp_token, desired, Ref(XOS_GENERIC_MAPPING), privilege_set, priv_set_len,
            granted_access, access_status
        )
        return rc == 0 ? nothing : access_status[] != 0
    end

    # ── the C runtime ───────────────────────────────────────────

    "`_waccess(name, mode)`: `(rc, errno)`."
    xos_waccess(name::Vector{UInt16}, mode::Int)::Tuple{Int, Int} =
        _xos_rc(ccall(:_waccess, Cint, (Ptr{UInt16}, Cint), _win32_z(name), mode))

    "`_wchmod(name, mode)`: `(rc, errno)`."
    xos_wchmod(name::Vector{UInt16}, mode::Int)::Tuple{Int, Int} =
        _xos_rc(ccall(:_wchmod, Cint, (Ptr{UInt16}, Cint), _win32_z(name), mode))

    "`_wremove(name)`: `(rc, errno)`."
    xos_wremove(name::Vector{UInt16})::Tuple{Int, Int} =
        _xos_rc(ccall(:_wremove, Cint, (Ptr{UInt16},), _win32_z(name)))

    "`_wmkdir(name)`: `(rc, errno)`."
    xos_wmkdir(name::Vector{UInt16})::Tuple{Int, Int} =
        _xos_rc(ccall(:_wmkdir, Cint, (Ptr{UInt16},), _win32_z(name)))

    "`_wrmdir(name)`: `(rc, errno)`."
    xos_wrmdir(name::Vector{UInt16})::Tuple{Int, Int} =
        _xos_rc(ccall(:_wrmdir, Cint, (Ptr{UInt16},), _win32_z(name)))

    "`_wopen(name, access, mode)`: `(fd, errno)`."
    xos_wopen(name::Vector{UInt16}, access::Int, mode::Int)::Tuple{Int, Int} =
        _xos_rc(
            ccall(:_wopen, Cint, (Ptr{UInt16}, Cint, Cint...), _win32_z(name), access, mode)
        )

    "`_wfopen(name, mode)`: `(FILE *, errno)`, `nothing` for NULL."
    function xos_wfopen(
        name::Vector{UInt16}, mode::Vector{UInt16}
    )::Tuple{Union{Nothing, Ptr{Cvoid}}, Int}
        f = ccall(
            :_wfopen, Ptr{Cvoid}, (Ptr{UInt16}, Ptr{UInt16}), _win32_z(name), _win32_z(mode)
        )
        err = Int(Base.Libc.errno())
        return (f == C_NULL ? nothing : f, err)
    end

    "`_wgetcwd(buf, PATH_MAX)`: the directory, or `nothing`."
    function xos_wgetcwd()::Union{Nothing, Vector{UInt16}}
        buf = zeros(UInt16, XOS_PATH_MAX)
        p = ccall(:_wgetcwd, Ptr{UInt16}, (Ptr{UInt16}, Cint), buf, XOS_PATH_MAX)
        return p == C_NULL ? nothing : _win32_text(buf, XOS_PATH_MAX)
    end

    "`_getdrive()`: the current drive, `A` is 1."
    xos_getdrive()::Int = Int(ccall(:_getdrive, Cint, ()))

    # PORT: uxnt.c _xos_close
    "`_close` of the CRT descriptor `handle` (uxnt.c)."
    _xos_close(handle::Int)::Int = Int(ccall(:_close, Cint, (Cint,), handle))

    # PORT: uxnt.c _xos_read
    # DIVERGES: the buffer is a `Ptr{UInt8}`.
    "`_read` into `buf` from the CRT descriptor `handle` (uxnt.c)."
    _xos_read(handle::Int, buf::Ptr{UInt8}, size::Int)::Int = Int(
        @ccall gc_safe = true _read(
            handle::Cint, buf::Ptr{UInt8}, (size % Cuint)::Cuint
        )::Cint
    )

    # PORT: uxnt.c _xos_write
    # DIVERGES: the buffer is a `Ptr{UInt8}`.
    "`_write` of `buf` to the CRT descriptor `handle` (uxnt.c)."
    _xos_write(handle::Int, buf::Ptr{UInt8}, size::Int)::Int = Int(
        @ccall gc_safe = true _write(
            handle::Cint, buf::Ptr{UInt8}, (size % Cuint)::Cuint
        )::Cint
    )

    # PORT: uxnt.c _xos_lseek
    "`_lseek` of the CRT descriptor `handle`; the offset is a C `long`, 32 bits on Windows (uxnt.c)."
    _xos_lseek(handle::Int, offset::Clong, whence::Int)::Clong =
        ccall(:_lseek, Clong, (Cint, Clong, Cint), handle, offset, whence)

    # PORT: uxnt.c _xos_tell
    "`_tell` of the CRT descriptor `handle` (uxnt.c)."
    _xos_tell(handle::Int)::Clong = ccall(:_tell, Clong, (Cint,), handle)

    # ORIGINAL (S13WIN1): the calls of uxnt.c by the names src/os/windows/uxnt.jl reads. The descriptor `sd` of `_xos_access` lives in the
    # seam (`get_file_security` fills it, `access_check` reads it), so each call of `xos_win32` has one of its own.
    "The Win32 and CRT calls of uxnt.c, for one call of an `_xos_*` function."
    function xos_win32()
        sd = Ref(UInt8[])
        return (
            get_last_error=win32_get_last_error,
            close_handle=win32_close_handle,
            get_file_attributes=xos_get_file_attributes,
            set_file_attributes=xos_set_file_attributes,
            get_file_attributes_ex=xos_get_file_attributes_ex,
            create_file_identity=p -> xos_create_file(
                p, UInt32(XOS_GENERIC_READ | XOS_GENERIC_WRITE), XOS_FILE_SHARE_RW
            ),
            create_file_for_time=p -> xos_create_file(
                p, UInt32(0), XOS_FILE_SHARE_DELETE | XOS_FILE_SHARE_RW
            ),
            get_file_information=xos_get_file_information,
            get_file_time=xos_get_file_time,
            find_first_file=xos_find_first_file,
            find_first_file_ex=xos_find_first_file_ex,
            find_next_file=xos_find_next_file,
            find_close=xos_find_close,
            get_full_path_name=xos_get_full_path_name,
            delete_file=xos_delete_file,
            move_file_ex=xos_move_file_ex,
            set_current_directory=xos_set_current_directory,
            get_windows_directory=xos_get_windows_directory,
            get_environment_variable=xos_get_environment_variable,
            set_environment_variable=xos_set_environment_variable,
            get_file_security=(name, size) -> begin
                sd[] = zeros(UInt8, size)
                xos_get_file_security(name, sd[])
            end,
            open_thread_token=xos_open_thread_token,
            open_process_token=xos_open_process_token,
            duplicate_token=xos_duplicate_token,
            map_generic_mask=xos_map_generic_mask,
            access_check=(imp_token, desired) -> xos_access_check(sd[], imp_token, desired),
            waccess=xos_waccess,
            wchmod=xos_wchmod,
            wremove=xos_wremove,
            wmkdir=xos_wmkdir,
            wrmdir=xos_wrmdir,
            wopen=xos_wopen,
            wfopen=xos_wfopen,
            wgetcwd=xos_wgetcwd,
            getdrive=xos_getdrive,
            close_fd=_xos_close
        )
    end
end
