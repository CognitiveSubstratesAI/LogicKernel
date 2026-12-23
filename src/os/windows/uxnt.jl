# UPSTREAM: swipl-devel src/os/windows/uxnt.c @ 18168e629eab
# UPSTREAM: swipl-devel src/os/windows/utf8.c @ 18168e629eab
# UPSTREAM: swipl-devel src/os/windows/ssl_applink.c @ 18168e629eab
# UPSTREAM: swipl-devel src/os/windows/uxnt.h @ 18168e629eab
# UPSTREAM: swipl-devel src/os/windows/utf8.h @ 18168e629eab
# UPSTREAM: swipl-devel src/os/windows/dirent.h @ 18168e629eab
# UPSTREAM: swipl-devel src/os/pl-prologflag.c @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  2011-2026, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# THE UNIX-ON-NT LAYER (os/windows/uxnt.c, utf8.c, ssl_applink.c), PLAT5. The kernel runs on Linux, so no Win32 or CRT call is
# made: each is an INJECTED CALLABLE, a field of the argument `w` (a `NamedTuple`; the comment above a function names the fields
# it reads), and the logic around the call (UTF-8 <-> UTF-16 conversion, drive-letter, slash, `\\?\` and UNC handling, the flag
# mapping and errno of the `_xos_*` wrappers, the component-wise on-disk case resolution with its directory cache, the
# `_xos_access` ladder, the `opendir`/`readdir` emulation) is the C's, run on Linux against a stand-in the test supplies.
#
# Conventions, the same as src/pl-nt.jl (PLAT2): a `wchar_t` is 16 bits on Windows and a wide text is a `Vector{UInt16}` of UTF-16
# units; a `char *` is a `Vector{UInt8}` of UTF-8 bytes. Neither carries its terminating 0 (a read past the end answers 0: `_xos_b`,
# `_xos_w`), so a result is the string itself. A C buffer plus its `len` is kept as the argument `len` (the too-long tests are the
# C's) with the result returned (`nothing` for NULL, with `st.errno` set where the C sets `errno`). A C static is a field of
# the caller-owned `XosState` (tools/lint_globals.jl refuses module-level mutable state). A CRT seam that sets `errno` answers
# `(rc, errno)`. A Win32 error code is reached by `w.get_last_error()`.
# Left as PLATFORM (the CRT call and nothing around it): `_xos_close`, `_xos_read`, `_xos_write`, `_xos_lseek`, `_xos_tell`, and
# the attribute `__declspec` of ssl_applink.c (listed in evidence/PLAT5/handoff.md). UNVERIFIED on the kernel: written without
# a compile (PLAT5 is edit-only); the numbers of Windows SDK headers (not in the pin) are marked UNVERIFIED below.

# ORIGINAL (PLAT5): uxnt.h:128-130 / uxnt.c:75-78's `PATH_MAX` for the Windows build, the size of every wide buffer here.
"`PATH_MAX` of the Windows build (src/os/windows/uxnt.h): 32768."
const XOS_PATH_MAX = 32768
# ORIGINAL (PLAT5): dirent.h's `DIRENT_MAX` (256*4); `d_name` is `DIRENT_MAX+1` bytes.
const XOS_DIRENT_MAX = 256 * 4

# ORIGINAL (PLAT5): the `access()` fields (uxnt.h:99-106) and the access, time and exists constants (uxnt.h:111-117, 194-195).
const XOS_F_OK = 0
const XOS_X_OK = 1
const XOS_W_OK = 2
const XOS_R_OK = 4
const XOS_ACCESS_ACCESS = 0
const XOS_ACCESS_GETFILESECURITY = 1
const XOS_ACCESS_OPENCLOSE = 2
const XOS_TIME_CREATE = 1
const XOS_TIME_ACCESS = 2
const XOS_TIME_MODIFIED = 3
const _XOS_FILE = 1                                 # uxnt.h:194 (an Int: `exists_file_or_dir` takes `flags::Int`)
const _XOS_DIR = 2                                  # uxnt.h:195

# ORIGINAL (PLAT5): uxnt.c:80-81's `WIN_PATH_PREFIX` and `WIN_UNC_PREFIX`.
const XOS_WIN_PATH_PREFIX = "\\\\?\\"
const XOS_WIN_UNC_PREFIX = "\\\\?\\UNC"
# ORIGINAL (PLAT5): uxnt.c:314-324's `reserved_file_names` (the table without its NULL end).
const XOS_RESERVED_FILE_NAMES = (
    "CON", "PRN", "AUX", "NUL",
    "COM1", "COM2", "COM3", "COM4", "COM5", "COM6", "COM7", "COM8", "COM9",
    "LPT1", "LPT2", "LPT3", "LPT4", "LPT5", "LPT6", "LPT7", "LPT8", "LPT9"
)

# ORIGINAL (PLAT5): numbers of <errno.h> (MSVC CRT), <winerror.h>, <winnt.h>, <fcntl.h>: UNVERIFIED, none is in the pin.
const XOS_EPERM = 1
const XOS_ENOENT = 2
const XOS_EAGAIN = 11
const XOS_ENOMEM = 12
const XOS_EACCES = 13
const XOS_EEXIST = 17
const XOS_ENAMETOOLONG = 38
const XOS_ERROR_INVALID_FUNCTION = 1
const XOS_ERROR_FILE_NOT_FOUND = 2
const XOS_ERROR_ACCESS_DENIED = 5
const XOS_ERROR_SHARING_VIOLATION = 32
const XOS_ERROR_ALREADY_EXISTS = 183
const XOS_ERROR_INSUFFICIENT_BUFFER = 122
const XOS_ERROR_NO_TOKEN = 1008
const XOS_ERROR_ENVVAR_NOT_FOUND = 203
const XOS_FILE_ATTRIBUTE_READONLY = 0x00000001
const XOS_FILE_ATTRIBUTE_DIRECTORY = 0x00000010
const XOS_INVALID_FILE_ATTRIBUTES = 0xffffffff
const XOS_GENERIC_READ = 0x80000000
const XOS_GENERIC_WRITE = 0x40000000
const XOS_GENERIC_EXECUTE = 0x20000000
const XOS_O_RDONLY = 0
const XOS_O_WRONLY = 1
const XOS_O_RDWR = 2
const XOS_DIRCACHE_SIZE = 128                       # uxnt.c:707, a power of 2
const XOS_MAX_FOPEN_FLAGS = 10                      # uxnt.c:1096
const XOS_SEC_TO_UNIX_EPOCH = 11644473600.0         # uxnt.c:1352

# ORIGINAL (PLAT5): the statics of uxnt.c (`home`/`done` of `_xos_home`, `win_file_access_check`, `dircache` and its lock) and
# the global `errno`, owned by the caller.
"The state of uxnt.c: `errno`, the `_xos_home` cache, the access-check mode and the directory-case cache (key and value per slot)."
mutable struct XosState
    errno::Int
    home::Vector{UInt8}
    home_done::Bool
    win_file_access_check::Int
    dircache_key::Vector{Union{Nothing, Vector{UInt16}}}
    dircache_value::Vector{Union{Nothing, Vector{UInt16}}}
    dircache_lock::ReentrantLock
    function XosState()
        return new(
            0, UInt8[], false, XOS_ACCESS_OPENCLOSE,
            Union{Nothing, Vector{UInt16}}[nothing for _ in 1:XOS_DIRCACHE_SIZE],
            Union{Nothing, Vector{UInt16}}[nothing for _ in 1:XOS_DIRCACHE_SIZE],
            ReentrantLock()
        )
    end
end

# ORIGINAL (PLAT5): winbase.h's INVALID_HANDLE_VALUE, `(HANDLE)-1`.
const XOS_INVALID_HANDLE_VALUE = Ptr{Cvoid}(typemax(UInt))

# ORIGINAL (PLAT5): dirent.h's `DIR` (`struct dirent`): the find-data (`cFileName`), `first`, the find handle (`HANDLE`,
# XOS_INVALID_HANDLE_VALUE without one) and `d_name`.
"The directory stream of `xos_opendir` (dirent.h `DIR`)."
mutable struct XosDir
    data::Vector{UInt16}
    first::Bool
    handle::Ptr{Cvoid}
    d_name::Vector{UInt8}
    XosDir() = new(UInt16[], true, XOS_INVALID_HANDLE_VALUE, UInt8[])
end

# ORIGINAL (PLAT5): the two statics of `OPENSSL_Applink` (`applink_done`, `f`), owned by the caller.
"The state of `OPENSSL_Applink`: whether the lookup was done and the function found in `ssl4pl` (C_NULL without it)."
mutable struct ApplinkState
    applink_done::Bool
    f::Ptr{Cvoid}
    ApplinkState() = new(false, C_NULL)
end

# ORIGINAL (PLAT5): the reads past the end of a `char *` / `wchar_t *` answer 0 (the C reads the terminating 0).
@inline _xos_b(b::AbstractVector{UInt8}, i::Int)::Int =
    (1 <= i <= length(b)) ? Int(b[i]) : 0
@inline _xos_w(s::AbstractVector{UInt16}, i::Int)::Int =
    (1 <= i <= length(s)) ? Int(s[i]) : 0
# ORIGINAL (PLAT5): UTF-16 units of an ASCII string (the `_T("...")` literals).
_xos_u16(s::String)::Vector{UInt16} = UInt16.(codeunits(s))
# ORIGINAL (PLAT5): the bytes of a `char *` up to its first 0 (what `strcmp`/`strlen` see).
function _xos_cstrbytes(b::Vector{UInt8})::Vector{UInt8}
    n = findfirst(==(0x00), b)
    return n === nothing ? b : b[1:(n - 1)]
end
# ORIGINAL (PLAT5): the units of a wide string up to its first 0 (what `wcslen`/`wcscpy` see).
function _xos_wcsbytes(s::Vector{UInt16})::Vector{UInt16}
    n = findfirst(==(0x0000), s)
    return n === nothing ? s : s[1:(n - 1)]
end
# ORIGINAL (PLAT5): `towlower` for a 16-bit unit: Julia's simple lower-casing; a lone surrogate is its own lower case.
function _xos_towlower(c::Int)::Int
    (c < 0 || c > 0x10ffff || (c >= 0xd800 && c <= 0xdfff)) && return c
    return Int(lowercase(Char(c)))
end
# ORIGINAL (PLAT5): `_wcsicmp`/`_tcsicmp` of two wide strings: the sign of the first difference of the lower-cased units.
function _xos_wcsicmp(a::Vector{UInt16}, b::Vector{UInt16})::Int
    x = _xos_wcsbytes(a)
    y = _xos_wcsbytes(b)
    n = max(length(x), length(y))
    for i in 1:n
        c = _xos_towlower(_xos_w(x, i))
        d = _xos_towlower(_xos_w(y, i))
        c != d && return c < d ? -1 : 1
    end
    return 0
end
# ORIGINAL (PLAT5): the `errno` of a CRT seam's `(rc, errno)`; the result is `rc`.
function _xos_crt(st::XosState, r::Tuple{Int, Int})::Int
    st.errno = r[2]
    return r[1]
end

# ORIGINAL (PLAT5): utf8.h:127-148's `put_wchar` and `get_wchar` for a 2-byte `wchar_t` (UTF-16, `utf16_put_char`).
function _xos_put_wchar!(out::Vector{UInt16}, chr::Int)::Nothing
    if chr <= 0xffff
        push!(out, chr % UInt16)
    else
        l, t = utf16_encode(chr)
        push!(out, l % UInt16)
        push!(out, t % UInt16)
    end
    return nothing
end
function _xos_get_wchar(s::Vector{UInt16}, i::Int)::Tuple{Int, Int}
    c = _xos_w(s, i)
    i += 1
    if IS_UTF16_LEAD(c) && IS_UTF16_TRAIL(_xos_w(s, i))
        chr = utf16_decode(c, _xos_w(s, i))
        i += 1
    else
        chr = c
    end
    return (i, chr)
end
# ORIGINAL (PLAT5): uxnt.c:114-115's `FITS_UTF8(c, o, e)` (`o` is the number of bytes written, `e` the limit).
@inline _xos_fits_utf8(c::Int, o::Int, e::Int)::Bool =
    (o + 6 < e) || (o + utf8_code_bytes(c) <= e)

# ---- utf8.c ------------------------------------------------------------------------------------------------------------------

# ORIGINAL (PLAT5): utf8.c:46-57's `CONT(i)` and `VAL(i, s)` of the decoder: the continuation test and value of byte `k` after `i`.
@inline _xos_cont(b::Vector{UInt8}, i::Int, k::Int)::Bool =
    (_xos_b(b, i + k) & 0xc0) == 0x80
@inline _xos_val(b::Vector{UInt8}, i::Int, k::Int, s::Int)::Int =
    (_xos_b(b, i + k) & 0x3f) << s

# PORT: utf8.c _xos_utf8_get_char
# DIVERGES: the input is the vector `in` read from index `i` (`char *in`); the answer is `(next, chr)` (`char *` returned, `*chr`).
# The macro `utf8_get_char` of utf8.h:58-60 (a one-byte quick path) gives the same answer, as the last line of this function
# is `*chr = *in & 0xff`.
"Decode the UTF-8 character at index `i` of `in`: 2 to 6 byte forms (utf8.c); a byte that starts no valid form is its own value."
function _xos_utf8_get_char(in::Vector{UInt8}, i::Int)::Tuple{Int, Int}
    c0 = _xos_b(in, i)
    if (c0 & 0xe0) == 0xc0 && _xos_cont(in, i, 1)               # 2-byte, 0x80-0x7ff
        return (i + 2, ((c0 & 0x1f) << 6) | _xos_val(in, i, 1, 0))
    end
    if (c0 & 0xf0) == 0xe0 && _xos_cont(in, i, 1) && _xos_cont(in, i, 2)   # 3-byte, 0x800-0xffff
        return (i + 3, ((c0 & 0xf) << 12) | _xos_val(in, i, 1, 6) | _xos_val(in, i, 2, 0))
    end
    if (c0 & 0xf8) == 0xf0 && _xos_cont(in, i, 1) && _xos_cont(in, i, 2) &&
        _xos_cont(in, i, 3)   # 4-byte
        return (
            i + 4,
            ((c0 & 0x7) << 18) | _xos_val(in, i, 1, 12) | _xos_val(in, i, 2, 6) |
            _xos_val(in, i, 3, 0)
        )
    end
    if (c0 & 0xfc) == 0xf8 && _xos_cont(in, i, 1) && _xos_cont(in, i, 2) &&
        _xos_cont(in, i, 3) &&
        _xos_cont(in, i, 4)                                   # 5-byte, 0x200000-0x3FFFFFF
        return (
            i + 5,
            ((c0 & 0x3) << 24) | _xos_val(in, i, 1, 18) | _xos_val(in, i, 2, 12) |
            _xos_val(in, i, 3, 6) |
            _xos_val(in, i, 4, 0)
        )
    end
    if (c0 & 0xfe) == 0xfc && _xos_cont(in, i, 1) && _xos_cont(in, i, 2) &&
        _xos_cont(in, i, 3) &&
        _xos_cont(in, i, 4) && _xos_cont(in, i, 5)            # 6-byte, 0x400000-0x7FFFFFF
        return (
            i + 6,
            ((c0 & 0x1) << 30) | _xos_val(in, i, 1, 24) | _xos_val(in, i, 2, 18) |
            _xos_val(in, i, 3, 12) |
            _xos_val(in, i, 4, 6) | _xos_val(in, i, 5, 0)
        )
    end
    return (i + 1, c0 & 0xff)                                     # Error
end

# PORT: utf8.c _xos_utf8_put_char
# DIVERGES: the bytes are pushed onto `out` where the C writes at `out` and returns the moved pointer.
"Append the UTF-8 bytes of `chr` to `out`, up to six bytes (utf8.c)."
function _xos_utf8_put_char(out::Vector{UInt8}, chr::Int)::Nothing
    if chr < 0x80
        push!(out, chr % UInt8)
    elseif chr < 0x800
        push!(out, (0xc0 | ((chr >> 6) & 0x1f)) % UInt8)
        push!(out, (0x80 | (chr & 0x3f)) % UInt8)
    elseif chr < 0x10000
        push!(out, (0xe0 | ((chr >> 12) & 0x0f)) % UInt8)
        push!(out, (0x80 | ((chr >> 6) & 0x3f)) % UInt8)
        push!(out, (0x80 | (chr & 0x3f)) % UInt8)
    elseif chr < 0x200000
        push!(out, (0xf0 | ((chr >> 18) & 0x07)) % UInt8)
        push!(out, (0x80 | ((chr >> 12) & 0x3f)) % UInt8)
        push!(out, (0x80 | ((chr >> 6) & 0x3f)) % UInt8)
        push!(out, (0x80 | (chr & 0x3f)) % UInt8)
    elseif chr < 0x4000000
        push!(out, (0xf8 | ((chr >> 24) & 0x03)) % UInt8)
        push!(out, (0x80 | ((chr >> 18) & 0x3f)) % UInt8)
        push!(out, (0x80 | ((chr >> 12) & 0x3f)) % UInt8)
        push!(out, (0x80 | ((chr >> 6) & 0x3f)) % UInt8)
        push!(out, (0x80 | (chr & 0x3f)) % UInt8)
    elseif (chr % UInt32) < 0x80000000
        push!(out, (0xfc | ((chr >> 30) & 0x01)) % UInt8)
        push!(out, (0x80 | ((chr >> 24) & 0x3f)) % UInt8)
        push!(out, (0x80 | ((chr >> 18) & 0x3f)) % UInt8)
        push!(out, (0x80 | ((chr >> 12) & 0x3f)) % UInt8)
        push!(out, (0x80 | ((chr >> 6) & 0x3f)) % UInt8)
        push!(out, (0x80 | (chr & 0x3f)) % UInt8)
    end
    return nothing
end

# ---- ssl_applink.c -----------------------------------------------------------------------------------------------------------

# PORT: ssl_applink.c OPENSSL_Applink
# DIVERGES: the statics are `st`; `GetModuleHandle("ssl4pl")` is `get_module_handle("ssl4pl")` (`nothing` for NULL),
# `GetProcAddress(mod, name)` is `get_proc_address(mod, name)` (the entry point, C_NULL without it), `(*f)()` is
# `call_applink(f)` and `Sdprintf` is `debug_print(text)`. The C is compiled `#ifdef _MSC_VER` only; the result is what
# `f` answers (a `void **`) or `nothing` for NULL.
"Chain to the `OPENSSL_Applink` of `ssl4pl`: looked up once, a failed lookup reported once, then every call answers what the found function answers (ssl_applink.c)."
function OPENSSL_Applink(
    st::ApplinkState, get_module_handle::Function, get_proc_address::Function,
    call_applink::Function, debug_print::Function
)
    if !st.applink_done
        mod = get_module_handle("ssl4pl")
        mod !== nothing && (st.f = get_proc_address(mod, "OPENSSL_Applink"))
        if mod === nothing || st.f == C_NULL
            debug_print("Could not find OPENSSL_Applink() in ssl4pl.dll\n")
        end
        st.applink_done = true
    end
    st.f != C_NULL && return call_applink(st.f)
    return nothing
end

# ---- uxnt.c: errno, UTF-8 ----------------------------------------------------------------------------------------------------

# PORT: uxnt.c _xos_errno
"The `errno` of the last failed call of this file (uxnt.c)."
_xos_errno(st::XosState)::Int = st.errno

# PORT: uxnt.c set_posix_error
"Set `st.errno` from a Win32 error code: access denied, file not found, sharing violation, already exists; else 0 (uxnt.c)."
function set_posix_error(st::XosState, win_error::Int)::Nothing
    error = 0
    if win_error == XOS_ERROR_ACCESS_DENIED
        error = XOS_EACCES
    elseif win_error == XOS_ERROR_FILE_NOT_FOUND
        error = XOS_ENOENT
    elseif win_error == XOS_ERROR_SHARING_VIOLATION
        error = XOS_EAGAIN
    elseif win_error == XOS_ERROR_ALREADY_EXISTS
        error = XOS_EEXIST
    end
    st.errno = error
    return nothing
end

# PORT: uxnt.c wcstoutf8
# DIVERGES: the result is a new vector (`dest`), `nothing` for NULL; `len` is the size of `dest`; a 0 unit ends the text.
"UTF-8 bytes of the wide text `src`, at most `len-1` of them; `ENAMETOOLONG` when it does not fit (uxnt.c)."
function wcstoutf8(
    st::XosState, src::Vector{UInt16}, len::Int
)::Union{Nothing, Vector{UInt8}}
    out = UInt8[]
    e = len - 1
    i = 1
    while _xos_w(src, i) != 0
        i, c = _xos_get_wchar(src, i)
        if !_xos_fits_utf8(c, length(out), e)
            st.errno = XOS_ENAMETOOLONG
            return nothing
        end
        _xos_utf8_put_char(out, c)
    end
    return out
end

# PORT: uxnt.c wcutf8len
"The length in UTF-8 bytes of the wide text `src` without its terminating 0 (uxnt.c)."
function wcutf8len(src::Vector{UInt16})::Int
    len = 0
    i = 1
    while _xos_w(src, i) != 0
        i, c = _xos_get_wchar(src, i)
        if c < 0x80
            len += 1
        else
            o = UInt8[]
            _xos_utf8_put_char(o, c)
            len += length(o)
        end
    end
    return len
end

# PORT: uxnt.c _xos_utf8towcs
# DIVERGES: the result is a new vector (`dest`), `nothing` for NULL; `len` is the size of `dest` in units.
"The UTF-16 units of the UTF-8 text `src`; `ENAMETOOLONG` when `len` units do not hold it and the 0 (uxnt.c)."
function _xos_utf8towcs(
    st::XosState, src::Vector{UInt8}, len::Int
)::Union{Nothing, Vector{UInt16}}
    out = UInt16[]
    i = 1
    while _xos_b(src, i) != 0
        i, wc = _xos_utf8_get_char(src, i)
        wl = wc <= 0xffff ? 1 : 2
        if length(out) + wl >= len
            st.errno = XOS_ENAMETOOLONG
            return nothing
        end
        _xos_put_wchar!(out, wc)
    end
    return out
end

# PORT: uxnt.c utf8_wcslen
"The number of UTF-16 units that the first `len` bytes of the UTF-8 text `s` need (uxnt.c)."
function utf8_wcslen(s::Vector{UInt8}, len::Int)::Int
    i = 1
    l = 0
    while i < 1 + len
        i, chr = _xos_utf8_get_char(s, i)
        chr > 0xffff && (l += 1)
        l += 1
    end
    return l
end

# ---- uxnt.c: home ------------------------------------------------------------------------------------------------------------

# PORT: uxnt.c existsAndWriteableDir
# DIVERGES: `GetFileAttributes(name)` is `w.get_file_attributes(name)`, `nothing` for INVALID_FILE_ATTRIBUTES.
"Whether `name` is a directory without the read-only attribute (uxnt.c)."
function existsAndWriteableDir(w::NamedTuple, name::Vector{UInt16})::Bool
    a = w.get_file_attributes(name)
    if a !== nothing
        if (a & XOS_FILE_ATTRIBUTE_DIRECTORY) != 0
            if (a & XOS_FILE_ATTRIBUTE_READONLY) == 0
                return true
            end
        end
    end
    return false
end

# PORT: uxnt.c _xos_home
# DIVERGES: the statics `home`/`done` are `st`; `GetEnvironmentVariable(name, ...)` is `w.get_environment_variable(name)` (the
# value, `nothing` for an unset variable; a set empty one counts as 0, as the C's size), `GetWindowsDirectory` is
# `w.get_windows_directory()` (the text or `nothing` for 0) and `_getdrive()` is `w.getdrive()` (A=1). The result is the bytes
# of the canonical name (no terminating 0).
"The expansion of `~` in canonical UTF-8: `HOME`, else `USERPROFILE` (a writeable directory), else `HOMEDRIVE`+`HOMEPATH`, else the Windows directory, else the current drive's root; computed once (uxnt.c)."
function _xos_home(st::XosState, w::NamedTuple)::Vector{UInt8}
    if !st.home_done
        h = w.get_environment_variable(_xos_u16("HOME"))
        if h !== nothing && !isempty(h) && existsAndWriteableDir(w, h)    # Unix, set by user
            r = _xos_canonical_filenameW(st, h, XOS_PATH_MAX)
            r !== nothing && (st.home = r)
        else
            h = w.get_environment_variable(_xos_u16("USERPROFILE"))
            if h !== nothing && !isempty(h) && existsAndWriteableDir(w, h)
                r = _xos_canonical_filenameW(st, h, XOS_PATH_MAX)
                r !== nothing && (st.home = r)
            else
                d = w.get_environment_variable(_xos_u16("HOMEDRIVE"))
                p = w.get_environment_variable(_xos_u16("HOMEPATH"))
                haved = d !== nothing && !isempty(d)
                havep = p !== nothing && !isempty(p)
                tmp = UInt16[]
                if haved && havep                          # Windows-NT
                    tmp = vcat(d, p)
                elseif haved
                    tmp = vcat(d, _xos_u16("\\"))
                elseif havep
                    tmp = copy(p)
                else
                    wd = w.get_windows_directory()
                    if wd === nothing || isempty(wd)
                        drv = w.getdrive()                 # A=1
                        tmp = vcat(UInt16[(drv - 1 + Int('a')) % UInt16], _xos_u16(":\\"))
                    else
                        tmp = copy(wd)
                    end
                end
                r = _xos_canonical_filenameW(st, tmp, XOS_PATH_MAX)
                r !== nothing && (st.home = r)
            end
        end
        st.home_done = true
    end
    return st.home
end

# ---- uxnt.c: name conversion -------------------------------------------------------------------------------------------------

# ORIGINAL (PLAT5): uxnt.c:284's `ISSEP(c)`.
@inline _xos_issep(c::Int)::Bool = c == Int('/') || c == Int('\\')

# PORT: uxnt.c is_unc_char
"Whether `c` may be in the host part of a UNC path: ASCII letter, digit, `.` or `:` (uxnt.c)."
function is_unc_char(c::Int)::Bool
    isalnum =
        (c >= 0x30 && c <= 0x39) || (c >= 0x41 && c <= 0x5a) || (c >= 0x61 && c <= 0x7a)
    return c < 0x80 && (isalnum || c == Int('.') || c == Int(':'))
end

# PORT: uxnt.c is_unc_path
"Whether the UTF-8 name `q` is a UNC path: two separators, a host and a separator (uxnt.c)."
function is_unc_path(q::Vector{UInt8})::Bool
    if _xos_issep(_xos_b(q, 1)) && _xos_issep(_xos_b(q, 2))
        i = 3
        while is_unc_char(_xos_b(q, i) & 0xff)
            i += 1
        end
        if _xos_issep(_xos_b(q, i))
            return true
        end
    end
    return false
end

# ORIGINAL (PLAT5): whether the wide text `s` starts with the ASCII `prefix` (`wcsncmp(s, prefix, wcslen(prefix)) == 0`).
function _xos_wprefix(s::Vector{UInt16}, prefix::String)::Bool
    for k in 1:length(prefix)
        _xos_w(s, k) == Int(prefix[k]) || return false
    end
    return true
end

# PORT: uxnt.c _xos_win_prefix_length
"The length of the `\\\\?\\` or `\\\\?\\UNC` prefix of the wide text `s`, else 0 (uxnt.c)."
function _xos_win_prefix_length(s::Vector{UInt16})::Int
    _xos_wprefix(s, XOS_WIN_PATH_PREFIX) && return length(XOS_WIN_PATH_PREFIX)
    _xos_wprefix(s, XOS_WIN_UNC_PREFIX) && return length(XOS_WIN_UNC_PREFIX)
    return 0
end

# PORT: uxnt.c is_reserved_name
"Whether `name` is a reserved DOS device name (CON, PRN, AUX, NUL, COM1-9, LPT1-9), compared without regard to case (uxnt.c)."
function is_reserved_name(name::Vector{UInt16})::Bool
    for r in XOS_RESERVED_FILE_NAMES
        _xos_wcsicmp(name, _xos_u16(r)) == 0 && return true
    end
    return false
end

# PORT: uxnt.c remove_win_prefix
# DIVERGES: the text `s` is shortened in place (the C's `memmove` of the tail over the prefix).
"Delete a `\\\\?\\` or `\\\\?\\UNC` prefix from `s` (a workaround for GetFullPathNameW, uxnt.c)."
function remove_win_prefix(s::Vector{UInt16})::Nothing
    n = _xos_win_prefix_length(s)
    n != 0 && deleteat!(s, 1:n)
    return nothing
end

# ORIGINAL (PLAT5): the return code of `GetFullPathNameW(name, size, buf, NULL)` for a full name of `n` units: `n` when it and
# the terminating 0 fit in `size`, else the size needed with the 0.
@inline _xos_gfpn_rc(n::Int, size::Int)::Int = n < size ? n : n + 1

# PORT: uxnt.c _xos_os_filenameW
# DIVERGES: the result is a new vector (`osname`), `nothing` for NULL; `GetFullPathNameW(buf, ...)` is
# `w.get_full_path_name(buf)` (the full name, `nothing` for 0); the C's UNC branch builds the name in place at `osname+6`
# and its `\\?\UNC` over it: the result is the prefix, a backslash and the full name from its third unit.
"A Prolog UTF-8 name as the wide `\\\\?\\Drive:Path` or `\\\\?\\UNC\\server\\Path` name of the Windows API; a reserved device name unchanged; `ENAMETOOLONG` when it does not fit `len` (uxnt.c)."
function _xos_os_filenameW(
    st::XosState, w::NamedTuple, cname::Vector{UInt8}, len::Int
)::Union{Nothing, Vector{UInt16}}
    buf = _xos_utf8towcs(st, cname, XOS_PATH_MAX)
    buf === nothing && return nothing

    is_reserved_name(buf) && return buf

    if is_unc_path(cname)
        plen = length(XOS_WIN_UNC_PREFIX)
        len -= plen - 1
        full = w.get_full_path_name(buf)
        rc = full === nothing ? 0 : _xos_gfpn_rc(length(full), len)
        if rc <= len
            to = full === nothing ? UInt16[] : copy(full)
            remove_win_prefix(to)
            return vcat(
                _xos_u16(XOS_WIN_UNC_PREFIX),
                UInt16[0x005c],
                length(to) >= 2 ? to[3:end] : UInt16[]
            )
        end
    else
        full = w.get_full_path_name(buf)
        rc = full === nothing ? 0 : _xos_gfpn_rc(length(full), XOS_PATH_MAX)
        if rc > 0 && rc < XOS_PATH_MAX
            full = copy(full)
            remove_win_prefix(full)
            # GetFullPathNameW may resolve a relative name to a UNC path when the process CWD is a UNC path.
            if _xos_w(full, 1) == Int('\\') && _xos_w(full, 2) == Int('\\')
                plen = length(XOS_WIN_UNC_PREFIX)
                tlen = length(full) - 1                    # skip one leading '\'
                if plen + tlen + 1 <= len
                    return vcat(_xos_u16(XOS_WIN_UNC_PREFIX), full[2:end])
                end
            else
                plen = length(XOS_WIN_PATH_PREFIX)
                tlen = length(full)
                if plen + tlen + 1 <= len
                    return vcat(_xos_u16(XOS_WIN_PATH_PREFIX), full)
                end
            end
        end
    end

    st.errno = XOS_ENAMETOOLONG
    return nothing
end

# PORT: uxnt.c _xos_os_filename
# DIVERGES: the result is a new vector (`osname`), `nothing` for NULL; `len` is its size.
"The simple Prolog to Windows name conversion of prolog_to_os_filename/2: relative names, drive root and UNC kept, runs of separators one backslash (except the UNC lead), trailing backslashes removed except after the drive or the UNC host (uxnt.c)."
function _xos_os_filename(
    st::XosState, cname::Vector{UInt8}, len::Int
)::Union{Nothing, Vector{UInt8}}
    osname = UInt8[]
    e = len - 1
    s = 1
    unc = false
    eh = nothing                                            # end of host, as an offset into osname

    while _xos_b(cname, s) != 0
        s, c = _xos_utf8_get_char(cname, s)
        if _xos_issep(c)
            insert = false
            o = length(osname)
            unc && (eh = o)                                 # end of host
            if o == 0
                insert = true
            elseif o == 1 && osname[1] == UInt8('\\')
                unc = true
                insert = true
            elseif osname[o] != UInt8('\\')
                insert = true
            end
            if insert
                if !_xos_fits_utf8(c, o, e)
                    st.errno = XOS_ENAMETOOLONG
                    return nothing
                end
                push!(osname, UInt8('\\'))
            end
        else
            if !_xos_fits_utf8(c, length(osname), e)
                st.errno = XOS_ENAMETOOLONG
                return nothing
            end
            _xos_utf8_put_char(osname, c)
        end
    end
    o = length(osname)
    while o > 1 && osname[o] == UInt8('\\') && osname[o - 1] != UInt8(':') &&
          (eh === nothing || o - 1 != eh)
        o -= 1
    end
    resize!(osname, o)
    return osname
end

# PORT: uxnt.c _xos_canonical_filenameW
# DIVERGES: the result is a new vector (`xname`), `nothing` for NULL; `len` is its size.
"A wide Windows name as UTF-8 in Prolog canonical form: a lower case drive letter made upper case, `\\` made `/` (uxnt.c)."
function _xos_canonical_filenameW(
    st::XosState, spec::Vector{UInt16}, len::Int
)::Union{Nothing, Vector{UInt8}}
    s = 1
    xname = UInt8[]
    e = len

    if _xos_w(spec, 1) < 0x80 &&
        (_xos_w(spec, 1) >= Int('a') && _xos_w(spec, 1) <= Int('z')) &&
        _xos_w(spec, 2) == Int(':')
        push!(xname, (_xos_w(spec, 1) - 0x20) % UInt8)       # toupper
        push!(xname, _xos_w(spec, 2) % UInt8)
        s += 2
    end

    while _xos_w(spec, s) != 0
        s, c = _xos_get_wchar(spec, s)

        if c == Int('\\')
            c = Int('/')
        end

        if length(xname) + 6 >= e
            st.errno = XOS_ENAMETOOLONG
            return nothing
        end
        _xos_utf8_put_char(xname, c)
    end
    return xname
end

# PORT: uxnt.c _xos_canonical_filename
"`_xos_canonical_filenameW` of a UTF-8 name (uxnt.c)."
function _xos_canonical_filename(
    st::XosState, spec::Vector{UInt8}, len::Int
)::Union{Nothing, Vector{UInt8}}
    buf = _xos_utf8towcs(st, spec, XOS_PATH_MAX)
    buf === nothing && return nothing
    return _xos_canonical_filenameW(st, buf, len)
end

# PORT: uxnt.c _xos_is_absolute_filename
"Whether `spec` starts with `X:` (an ASCII letter) or two separators (uxnt.c)."
function _xos_is_absolute_filename(spec::Vector{UInt8})::Bool
    c0 = _xos_b(spec, 1)
    isalpha = (c0 >= 0x41 && c0 <= 0x5a) || (c0 >= 0x61 && c0 <= 0x7a)    # iswalpha of an ASCII unit
    if _xos_b(spec, 2) == Int(':') && (c0 & 0x80) == 0 && isalpha
        return true                                         # drive
    end
    if _xos_issep(c0) && _xos_issep(_xos_b(spec, 2))
        return true                                         # UNC
    end
    return false
end

# ---- uxnt.c: on-disk case ----------------------------------------------------------------------------------------------------

# PORT: uxnt.c is_dot_component
# DIVERGES: the component is the units `start` up to but not including `stop` of `v` (1-based indices; `TCHAR *start, *end`).
"Whether the component is `.` or `..` (uxnt.c)."
function is_dot_component(v::Vector{UInt16}, start::Int, stop::Int)::Bool
    return (stop - start == 1 && _xos_w(v, start) == Int('.')) ||
           (
        stop - start == 2 && _xos_w(v, start) == Int('.') &&
        _xos_w(v, start + 1) == Int('.')
    )
end

# PORT: uxnt.c last_component
# DIVERGES: the answer is the 1-based index of the component, `nothing` for NULL.
"The index of the last component of `path`, `nothing` when it has no directory part or ends in a separator (uxnt.c)."
function last_component(path::Vector{UInt16})::Union{Nothing, Int}
    last = nothing
    for s in 1:length(path)
        if path[s] == UInt16('\\') || path[s] == UInt16('/')
            last = s
        end
    end
    if last === nothing || _xos_w(path, last + 1) == 0
        return nothing
    end
    return last + 1
end

# PORT: uxnt.c resolve_component
# DIVERGES: `path` is the text (`TCHAR *path`) and is changed in place; `comp` and `e` are 0-based offsets into it (`comp - path`,
# `e - path`); `FindFirstFile(path, &data)` is `w.find_first_file(path)` answering the `cFileName` or `nothing` (the handle is
# closed by the seam); the answer is `(end offset or nothing, resolved)`.
"Replace the component of `path` at offset `comp` by its on-disk spelling; `resolved` is false when it does not exist (uxnt.c)."
function resolve_component(
    st::XosState, w::NamedTuple, path::Vector{UInt16}, comp::Int, e::Int
)::Tuple{Union{Nothing, Int}, Bool}
    o = length(path)
    resolved = true
    if o == comp || is_dot_component(path, comp + 1, o + 1)
        return (o, resolved)                                # nothing to resolve
    end

    data = w.find_first_file(path)
    if data !== nothing
        l = length(_xos_wcsbytes(data))
        if comp + l >= e
            st.errno = XOS_ENAMETOOLONG
            return (nothing, resolved)
        end
        resize!(path, comp)
        append!(path, _xos_wcsbytes(data))
        o = comp + l
    else
        resolved = false
    end
    return (o, resolved)
end

# PORT: uxnt.c walk_components
# DIVERGES: the result is a new vector (`longname`), `nothing` for NULL; the answer is `(longname, complete)`.
"Resolve every component of `file`; `complete` is true when all of them exist (uxnt.c)."
function walk_components(
    st::XosState, w::NamedTuple, file::Vector{UInt16}, len::Int
)::Tuple{Union{Nothing, Vector{UInt16}}, Bool}
    i = 1
    longname = UInt16[]
    e = len - 1
    pfx = _xos_win_prefix_length(file)
    complete = true

    for _ in 1:pfx                                          # copy \\?\ or \\?\UNC\ verbatim
        if length(longname) >= e
            st.errno = XOS_ENAMETOOLONG
            return (nothing, complete)
        end
        push!(longname, _xos_w(file, i) % UInt16)
        i += 1
    end
    if _xos_w(file, i) != 0 && _xos_w(file, i + 1) == Int(':')    # copy the drive ("c:") verbatim
        if length(longname) + 2 > e
            st.errno = XOS_ENAMETOOLONG
            return (nothing, complete)
        end
        push!(longname, file[i])
        push!(longname, file[i + 1])
        i += 2
    end

    while _xos_w(file, i) != 0
        while _xos_w(file, i) == Int('\\') || _xos_w(file, i) == Int('/')   # copy separator(s) verbatim
            if length(longname) >= e
                st.errno = XOS_ENAMETOOLONG
                return (nothing, complete)
            end
            push!(longname, file[i])
            i += 1
        end

        comp = length(longname)                             # the component starts here
        while _xos_w(file, i) != 0 && _xos_w(file, i) != Int('\\') &&
              _xos_w(file, i) != Int('/')
            if length(longname) >= e
                st.errno = XOS_ENAMETOOLONG
                return (nothing, complete)
            end
            push!(longname, file[i])
            i += 1
        end

        o, resolved = resolve_component(st, w, longname, comp, e)
        o === nothing && return (nothing, complete)
        resolved || (complete = false)
    end

    return (longname, complete)
end

# PORT: uxnt.c wcs_downcase
# DIVERGES: the result is a new vector (`dest`), `nothing` for NULL; `len` is its size.
"The wide text `src` with every unit down-cased (`towlower`); `ENAMETOOLONG` when it does not fit `len` (uxnt.c)."
function wcs_downcase(
    st::XosState, src::Vector{UInt16}, len::Int
)::Union{Nothing, Vector{UInt16}}
    dest = UInt16[]
    e = len - 1
    for c in _xos_wcsbytes(src)
        if length(dest) >= e
            st.errno = XOS_ENAMETOOLONG
            return nothing
        end
        push!(dest, _xos_towlower(Int(c)) % UInt16)
    end
    return dest
end

# PORT: uxnt.c dircache_hash
"The slot of the directory cache for the key `s`: `h = h*31 + unit` in 32 bits, masked to `DIRCACHE_SIZE` (uxnt.c); 0-based."
function dircache_hash(s::Vector{UInt16})::Int
    h = UInt32(0)
    for c in _xos_wcsbytes(s)
        h = h * UInt32(31) + UInt32(c)
    end
    return Int(h & UInt32(XOS_DIRCACHE_SIZE - 1))
end

# PORT: uxnt.c dircache_get
# DIVERGES: the value is returned (`wchar_t *out`), `nothing` for a miss; the shared SRWLOCK is the one `ReentrantLock`.
"The cached on-disk spelling of the down-cased directory `key` when its slot holds `key` and the value is shorter than `len` (uxnt.c)."
function dircache_get(
    st::XosState, key::Vector{UInt16}, len::Int
)::Union{Nothing, Vector{UInt16}}
    k = dircache_hash(key) + 1
    return lock(st.dircache_lock) do
        ck = st.dircache_key[k]
        cv = st.dircache_value[k]
        if ck !== nothing && cv !== nothing && _xos_wcsbytes(ck) == _xos_wcsbytes(key) &&
            length(_xos_wcsbytes(cv)) < len
            return copy(_xos_wcsbytes(cv))
        end
        return nothing
    end
end

# PORT: uxnt.c dircache_put
# DIVERGES: `_wcsdup` is a copy (it cannot fail); the exclusive SRWLOCK is the one `ReentrantLock`.
"Store `key` and `value` in the slot of `key`, replacing what was there (uxnt.c)."
function dircache_put(st::XosState, key::Vector{UInt16}, value::Vector{UInt16})::Nothing
    k = dircache_hash(key) + 1
    nkey = copy(_xos_wcsbytes(key))
    nvalue = copy(_xos_wcsbytes(value))
    lock(st.dircache_lock) do
        st.dircache_key[k] = nkey
        st.dircache_value[k] = nvalue
    end
    return nothing
end

# PORT: uxnt.c dircache_del
"Empty the slot of `key` when it holds `key` (uxnt.c)."
function dircache_del(st::XosState, key::Vector{UInt16})::Nothing
    k = dircache_hash(key) + 1
    lock(st.dircache_lock) do
        ck = st.dircache_key[k]
        if ck !== nothing && _xos_wcsbytes(ck) == _xos_wcsbytes(key)
            st.dircache_key[k] = nothing
            st.dircache_value[k] = nothing
        end
    end
    return nothing
end

# PORT: uxnt.c dir_case_current
"Whether the last component of `path` is still spelled the way `FindFirstFile` reports it (uxnt.c)."
function dir_case_current(w::NamedTuple, path::Vector{UInt16})::Bool
    base = last_component(path)
    ok = false

    base === nothing && return true                         # a root cannot change case

    data = w.find_first_file(path)
    if data !== nothing
        ok = _xos_wcsbytes(data) == _xos_wcsbytes(path[base:end])
    end
    return ok
end

# PORT: uxnt.c resolve_dir
# DIVERGES: the result is a new vector (`out`), `nothing` for NULL.
"The on-disk spelling of the directory `dir`: from the cache when still current, else resolved and cached when complete (uxnt.c)."
function resolve_dir(
    st::XosState, w::NamedTuple, dir::Vector{UInt16}, len::Int
)::Union{Nothing, Vector{UInt16}}
    key = wcs_downcase(st, dir, XOS_PATH_MAX)
    cacheable = key !== nothing

    if cacheable
        hit = dircache_get(st, key, len)
        if hit !== nothing
            dir_case_current(w, hit) && return hit
            dircache_del(st, key)
        end
    end

    out, complete = walk_components(st, w, dir, len)
    out === nothing && return nothing
    cacheable && complete && dircache_put(st, key, out)
    return out
end

# PORT: uxnt.c _xos_long_file_nameW
# DIVERGES: the result is a new vector (`longname`), `nothing` for NULL.
"The on-disk spelling of every component of `file`: 8+3 names expanded and the case restored; components that do not exist are kept as written (uxnt.c)."
function _xos_long_file_nameW(
    st::XosState, w::NamedTuple, file::Vector{UInt16}, len::Int
)::Union{Nothing, Vector{UInt16}}
    base = last_component(file)
    if base !== nothing && base - 1 > 1 && (base - 1) < XOS_PATH_MAX
        dlen = base - 1                                     # directory, including separator
        dir = file[1:(dlen - 1)]                            # without the separator

        cased = resolve_dir(st, w, dir, XOS_PATH_MAX)
        cased === nothing && return nothing

        clen = length(cased)
        blen = length(_xos_wcsbytes(file[base:end]))
        if clen + 1 + blen >= len
            st.errno = XOS_ENAMETOOLONG
            return nothing
        end

        longname = vcat(cased, UInt16[file[base - 1]], _xos_wcsbytes(file[base:end]))   # the original separator
        o, _ = resolve_component(st, w, longname, clen + 1, len - 1)
        o === nothing && return nothing
        return longname
    end

    longname, _ = walk_components(st, w, file, len)
    return longname
end

# PORT: uxnt.c _xos_case_canonical_filename
# DIVERGES: the result is a new vector (`out`), `nothing` for NULL (the C allows `in` and `out` to be one buffer).
"A Prolog file name with the case of each component as on disk (uxnt.c)."
function _xos_case_canonical_filename(
    st::XosState, w::NamedTuple, in::Vector{UInt8}, len::Int
)::Union{Nothing, Vector{UInt8}}
    wname = _xos_utf8towcs(st, in, XOS_PATH_MAX)
    wname === nothing && return nothing
    for k in eachindex(wname)                               # Prolog uses '/', Windows '\\'
        wname[k] == UInt16('/') && (wname[k] = UInt16('\\'))
    end

    longname = _xos_long_file_nameW(st, w, wname, XOS_PATH_MAX)
    longname !== nothing && return _xos_canonical_filenameW(st, longname, len)

    return nothing
end

# PORT: uxnt.c _xos_long_file_name_toA
"`_xos_long_file_nameW` of a wide name, as UTF-8 (uxnt.c)."
function _xos_long_file_name_toA(
    st::XosState, w::NamedTuple, file::Vector{UInt16}, len::Int
)::Union{Nothing, Vector{UInt8}}
    buf = _xos_long_file_nameW(st, w, file, XOS_PATH_MAX)
    buf === nothing && return nothing
    return wcstoutf8(st, buf, len)
end

# PORT: uxnt.c _xos_long_file_name
"`_xos_long_file_nameW` of a UTF-8 name, as UTF-8 (uxnt.c)."
function _xos_long_file_name(
    st::XosState, w::NamedTuple, file::Vector{UInt8}, len::Int
)::Union{Nothing, Vector{UInt8}}
    in = _xos_utf8towcs(st, file, XOS_PATH_MAX)
    in === nothing && return nothing
    out = _xos_long_file_nameW(st, w, in, XOS_PATH_MAX)
    out === nothing && return nothing
    return wcstoutf8(st, out, len)
end

# PORT: uxnt.c _xos_absolute_filename
# DIVERGES: `GetFullPathName(buf, PATH_MAX, abs, &filepart)` is `w.get_full_path_name(buf)` (the name or `nothing` for 0).
"The absolute canonical UTF-8 name of `local_name` (uxnt.c)."
function _xos_absolute_filename(
    st::XosState, w::NamedTuple, local_name::Vector{UInt8}, len::Int
)::Union{Nothing, Vector{UInt8}}
    buf = _xos_os_filenameW(st, w, local_name, XOS_PATH_MAX)
    buf === nothing && return nothing

    abs = w.get_full_path_name(buf)
    abs !== nothing && return _xos_canonical_filenameW(st, abs, len)

    return nothing
end

# PORT: uxnt.c delete_trailing_slash
# DIVERGES: `s` is shortened in place.
"Delete the trailing backslashes of `s` (uxnt.c)."
function delete_trailing_slash(s::Vector{UInt16})::Nothing
    while !isempty(s) && s[end] == UInt16('\\')
        pop!(s)
    end
    return nothing
end

# PORT: uxnt.c compare_file_identifiers
# DIVERGES: `CreateFileW(p, ...)` is `w.create_file_identity(p)` (the handle, `nothing` for INVALID_HANDLE_VALUE),
# `GetFileInformationByHandle(h, &info)` is `w.get_file_information(h)` (`(dwVolumeSerialNumber, nFileIndexHigh, nFileIndexLow)`
# or `nothing`) and `CloseHandle` is `w.close_handle(h)`.
"Whether two files have the same volume serial number and file index (uxnt.c)."
function compare_file_identifiers(
    w::NamedTuple, p1::Vector{UInt16}, p2::Vector{UInt16}
)::Bool
    h2 = nothing
    rc = false

    h1 = w.create_file_identity(p1)
    if h1 !== nothing
        h2 = w.create_file_identity(p2)
    end
    if h1 !== nothing && h2 !== nothing
        info1 = w.get_file_information(h1)
        info2 = info1 === nothing ? nothing : w.get_file_information(h2)
        if info1 !== nothing && info2 !== nothing
            rc = info1[1] == info2[1] && info1[2] == info2[2] && info1[3] == info2[3]
        end
    end

    h1 !== nothing && w.close_handle(h1)
    h2 !== nothing && w.close_handle(h2)

    return rc
end

# PORT: uxnt.c _xos_same_file
# DIVERGES: true is 1 and false 0.
"1 for the same UTF-8 name, or the same name without regard to case after conversion, or the same file identifier; -1 when a name cannot be converted (uxnt.c)."
function _xos_same_file(
    st::XosState, w::NamedTuple, p1::Vector{UInt8}, p2::Vector{UInt8}
)::Int
    if _xos_cstrbytes(p1) == _xos_cstrbytes(p2)
        return 1
    else
        osp1 = _xos_os_filenameW(st, w, p1, XOS_PATH_MAX)
        osp2 = osp1 === nothing ? nothing : _xos_os_filenameW(st, w, p2, XOS_PATH_MAX)
        (osp1 === nothing || osp2 === nothing) && return -1  # error

        delete_trailing_slash(osp1)
        delete_trailing_slash(osp2)

        _xos_wcsicmp(osp1, osp2) == 0 && return 1

        return compare_file_identifiers(w, osp1, osp2) ? 1 : 0
    end
end

# PORT: uxnt.c _xos_limited_os_filename
# DIVERGES: the result is a new vector (`limited`), `nothing` for NULL.
"The UTF-8 name `spec` with every character down-cased through `(wchar_t)` (uxnt.c)."
function _xos_limited_os_filename(
    st::XosState, spec::Vector{UInt8}, len::Int
)::Union{Nothing, Vector{UInt8}}
    i = 1
    limited = UInt8[]
    e = len - 1

    while _xos_b(spec, i) != 0
        i, wc = _xos_utf8_get_char(spec, i)
        wc = _xos_towlower(wc & 0xffff)                     # towlower((wchar_t)wc)
        if !_xos_fits_utf8(wc, length(limited), e)
            st.errno = XOS_ENAMETOOLONG
            return nothing
        end
        _xos_utf8_put_char(limited, wc)
    end
    return limited
end

# ---- uxnt.c: file read/write and manipulations -------------------------------------------------------------------------------

# PORT: uxnt.c _xos_open
# DIVERGES: `_wopen(buf, access, mode)` is `w.wopen(buf, access, mode)` answering `(fd, errno)`; the variable argument `mode` is
# an argument.
"`_wopen` of the converted name (uxnt.c)."
function _xos_open(
    st::XosState, w::NamedTuple, path::Vector{UInt8}, access::Int, mode::Int
)::Int
    buf = _xos_os_filenameW(st, w, path, XOS_PATH_MAX)
    buf === nothing && return -1
    return _xos_crt(st, w.wopen(buf, access, mode))
end

# PORT: uxnt.c _xos_fopen
# DIVERGES: `_wfopen(buf, m)` is `w.wfopen(buf, m)` answering `(handle or nothing, errno)`; the mode is the bytes of the C string.
"`_wfopen` of the converted name and the mode widened by `&0xff`, at most 9 characters of it (uxnt.c)."
function _xos_fopen(st::XosState, w::NamedTuple, path::Vector{UInt8}, mode::Vector{UInt8})
    buf = _xos_os_filenameW(st, w, path, XOS_PATH_MAX)
    buf === nothing && return nothing
    m = UInt16[]
    i = 1
    while _xos_b(mode, i) != 0 && length(m) < XOS_MAX_FOPEN_FLAGS - 1
        push!(m, UInt16(mode[i] & 0xff))
        i += 1
    end
    h, err = w.wfopen(buf, m)
    st.errno = err
    return h
end

# PORT: uxnt.c _xos_set_win_file_access_check
"Set the mode of `_xos_access` (`XOS_ACCESS_*`) and return the old one (uxnt.c)."
function _xos_set_win_file_access_check(st::XosState, new::Int)::Int
    old = st.win_file_access_check
    st.win_file_access_check = new
    return old
end

# PORT: uxnt.c _xos_get_win_file_access_check
"The mode of `_xos_access` (uxnt.c)."
_xos_get_win_file_access_check(st::XosState)::Int = st.win_file_access_check

# PORT: uxnt.c exists_file_or_dir
# DIVERGES: `GetFileAttributes(path)` is `w.get_file_attributes(path)` (`nothing` for INVALID_FILE_ATTRIBUTES); true is 1.
"Whether `path` exists as what `flags` (`_XOS_FILE`, `_XOS_DIR`) asks for (uxnt.c)."
function exists_file_or_dir(w::NamedTuple, path::Vector{UInt16}, flags::Int)::Int
    a = w.get_file_attributes(path)
    if a !== nothing
        if (flags & _XOS_DIR) != 0
            if (a & XOS_FILE_ATTRIBUTE_DIRECTORY) != 0
                return 1
            else
                return 0
            end
        end
        if (flags & _XOS_FILE) != 0
            if (a & XOS_FILE_ATTRIBUTE_DIRECTORY) != 0
                return 0
            end
        end

        return 1
    end

    return 0
end

# ORIGINAL: the labels `out:` and `simple:` of uxnt.c `_xos_access`, which its error paths jump to.
"Close the two token handles that are open and answer `retval` (`out:` of uxnt.c `_xos_access`)."
function _xos_access_out(
    w::NamedTuple, token::Ref{Ptr{Cvoid}}, imp_token::Ref{Ptr{Cvoid}}, retval::Int
)::Int
    imp_token[] != C_NULL && w.close_handle(imp_token[])
    token[] != C_NULL && w.close_handle(token[])
    return retval
end

"The answer of `_waccess`, then `out:` (`simple:` of uxnt.c `_xos_access`)."
function _xos_access_simple(
    st::XosState,
    w::NamedTuple,
    buf::Vector{UInt16},
    mode::Int,
    token::Ref{Ptr{Cvoid}},
    imp_token::Ref{Ptr{Cvoid}}
)::Int
    return _xos_access_out(w, token, imp_token, _xos_crt(st, w.waccess(buf, mode)))
end

# PORT: uxnt.c _xos_access
# DIVERGES: the seams are `w.waccess(buf, mode)` and `w.wopen(buf, flags, 0)` answering `(rc, errno)`, `w.close_fd(fd)`,
# `w.get_file_attributes`, `w.get_file_security(buf, size)` (`(ok, size needed)`), `w.get_last_error()`, `w.open_thread_token()`
# and `w.open_process_token()` (a `HANDLE` as `Ptr{Cvoid}`, C_NULL when it fails), `w.duplicate_token(token)` (likewise), `w.map_generic_mask(desired)`,
# `w.access_check(imp_token, desired)` (`nothing` when the call fails, else the `access_status` Bool) and `w.close_handle`.
# The `malloc` of the descriptor cannot fail in Julia: its ENOMEM branch has no code.
"`access()` of a UTF-8 name: through `_waccess` for `F_OK` or the mode `XOS_ACCESS_ACCESS`; by opening and closing the file for `XOS_ACCESS_OPENCLOSE`; else through the security descriptor and an access check, falling back to `_waccess` (uxnt.c)."
function _xos_access(st::XosState, w::NamedTuple, path::Vector{UInt8}, mode::Int)::Int
    buf = _xos_os_filenameW(st, w, path, XOS_PATH_MAX)
    buf === nothing && return -1

    if mode == XOS_F_OK || st.win_file_access_check == XOS_ACCESS_ACCESS
        return _xos_crt(st, w.waccess(buf, mode))
    end

    if st.win_file_access_check == XOS_ACCESS_OPENCLOSE
        if exists_file_or_dir(w, buf, _XOS_DIR) != 0
            return _xos_crt(st, w.waccess(buf, mode))
        end

        rmode = mode                                        # the C changes `mode`; the code below keeps the original
        if (rmode & XOS_X_OK) != 0
            rmode |= XOS_R_OK
        end

        if (rmode & (XOS_R_OK | XOS_W_OK)) == (XOS_R_OK | XOS_W_OK)
            m = XOS_O_RDWR
        elseif (rmode & XOS_R_OK) != 0
            m = XOS_O_RDONLY
        else
            m = XOS_O_WRONLY
        end

        fd = _xos_crt(st, w.wopen(buf, m, 0))
        if fd >= 0
            w.close_fd(fd)
            return 0
        end
        return -1
    end

    # `token` and `imp_token` are reassigned below and read at both labels: boxes of their own (`Ref`).
    token = Ref{Ptr{Cvoid}}(C_NULL)                      # HANDLE token = 0, imp_token = 0;
    imp_token = Ref{Ptr{Cvoid}}(C_NULL)

    ok, sd_size = w.get_file_security(buf, 512)
    if !ok
        err = w.get_last_error()
        if err == XOS_ERROR_INVALID_FUNCTION
            return _xos_access_simple(st, w, buf, mode, token, imp_token)
        elseif err != XOS_ERROR_INSUFFICIENT_BUFFER
            st.errno = XOS_ENOENT
            return -1
        end

        ok, _ = w.get_file_security(buf, sd_size)
        ok || return _xos_access_simple(st, w, buf, mode, token, imp_token)
    end

    if (mode & XOS_W_OK) != 0
        if _xos_crt(st, w.waccess(buf, XOS_W_OK)) < 0       # read-only bit set
            return _xos_access_out(w, token, imp_token, -1)
        end
    end

    token[] = w.open_thread_token()
    if token[] == C_NULL
        w.get_last_error() != XOS_ERROR_NO_TOKEN &&
            return _xos_access_simple(st, w, buf, mode, token, imp_token)

        token[] = w.open_process_token()
        token[] == C_NULL && return _xos_access_simple(st, w, buf, mode, token, imp_token)
    end

    imp_token[] = w.duplicate_token(token[])
    imp_token[] == C_NULL && return _xos_access_simple(st, w, buf, mode, token, imp_token)

    desired_access = UInt32(0)
    (mode & XOS_R_OK) != 0 && (desired_access |= XOS_GENERIC_READ)
    (mode & XOS_W_OK) != 0 && (desired_access |= XOS_GENERIC_WRITE)
    (mode & XOS_X_OK) != 0 && (desired_access |= XOS_GENERIC_EXECUTE)

    desired_access = w.map_generic_mask(desired_access)

    access_status = w.access_check(imp_token[], desired_access)
    access_status === nothing &&
        return _xos_access_simple(st, w, buf, mode, token, imp_token)

    return _xos_access_out(w, token, imp_token, access_status ? 0 : -1)
end

# PORT: uxnt.c _xos_access_dir
"`_waccess` of the converted name (uxnt.c)."
function _xos_access_dir(st::XosState, w::NamedTuple, path::Vector{UInt8}, mode::Int)::Int
    buf = _xos_os_filenameW(st, w, path, XOS_PATH_MAX)
    buf === nothing && return -1
    return _xos_crt(st, w.waccess(buf, mode))
end

# PORT: uxnt.c _xos_chmod
# DIVERGES: `_wchmod(buf, mode)` is `w.wchmod(buf, mode)` answering `(rc, errno)`.
"`_wchmod` of the converted name (uxnt.c)."
function _xos_chmod(st::XosState, w::NamedTuple, path::Vector{UInt8}, mode::Int)::Int
    buf = _xos_os_filenameW(st, w, path, XOS_PATH_MAX)
    buf === nothing && return -1
    return _xos_crt(st, w.wchmod(buf, mode))
end

# PORT: uxnt.c _xos_remove
# DIVERGES: `_wremove(buf)` is `w.wremove(buf)` answering `(rc, errno)`; `SetFileAttributes` is `w.set_file_attributes(buf, atts)`
# and `DeleteFile` is `w.delete_file(buf)` (Bool). An invalid attribute answer is the DWORD all ones, as the C's.
"Remove the file, retrying a read-only file with its read-only attribute cleared (uxnt.c)."
function _xos_remove(st::XosState, w::NamedTuple, path::Vector{UInt8})::Int
    buf = _xos_os_filenameW(st, w, path, XOS_PATH_MAX)
    buf === nothing && return -1

    if _xos_crt(st, w.wremove(buf)) == 0
        return 0
    end

    if st.errno == XOS_EACCES                               # try to remove read only file
        a = w.get_file_attributes(buf)
        atts = a === nothing ? UInt32(XOS_INVALID_FILE_ATTRIBUTES) : UInt32(a)

        if (atts & XOS_FILE_ATTRIBUTE_READONLY) != 0
            rwatts = atts & ~UInt32(XOS_FILE_ATTRIBUTE_READONLY)
            w.set_file_attributes(buf, rwatts)
            w.delete_file(buf) && return 0
            w.set_file_attributes(buf, atts)
        end
    end

    return -1
end

# PORT: uxnt.c _xos_rename
# DIVERGES: `MoveFileEx(osold, osnew, MOVEFILE_REPLACE_EXISTING)` is `w.move_file_ex(osold, osnew)` (Bool).
"Rename with replacement; `EPERM` when the move fails (uxnt.c)."
function _xos_rename(
    st::XosState, w::NamedTuple, old::Vector{UInt8}, new::Vector{UInt8}
)::Int
    osold = _xos_os_filenameW(st, w, old, XOS_PATH_MAX)
    osnew = osold === nothing ? nothing : _xos_os_filenameW(st, w, new, XOS_PATH_MAX)
    (osold === nothing || osnew === nothing) && return -1

    w.move_file_ex(osold, osnew) && return 0

    st.errno = XOS_EPERM
    return -1                                               # TBD: map error codes
end

# PORT: uxnt.c _xos_file_size
# DIVERGES: `GetFileAttributesExW(buf, GetFileExInfoStandard, &info)` is `w.get_file_attributes_ex(buf)` answering
# `(nFileSizeHigh, nFileSizeLow)` or `nothing`; the answer is `(rc, size)` (`*sizep`).
"The size of the file as `(0, size)`, or `(-1, 0)` with `ENOENT` (uxnt.c)."
function _xos_file_size(
    st::XosState, w::NamedTuple, path::Vector{UInt8}
)::Tuple{Int, UInt64}
    buf = _xos_os_filenameW(st, w, path, XOS_PATH_MAX)
    buf === nothing && return (-1, UInt64(0))

    info = w.get_file_attributes_ex(buf)
    if info !== nothing
        size = UInt64(info[1])
        size <<= sizeof(UInt32) * 8
        size += UInt64(info[2])
        return (0, size)
    end

    st.errno = XOS_ENOENT
    return (-1, UInt64(0))
end

# PORT: uxnt.c _xos_get_file_time
# DIVERGES: `CreateFileW(...)` is `w.create_file_for_time(wfile)` (the handle or `nothing`), `GetFileTime` is
# `w.get_file_time(h, which)` with `which` one of `:create`, `:access`, `:modified` (`(dwHighDateTime, dwLowDateTime)` or
# `nothing`), `CloseHandle` is `w.close_handle`, `GetLastError()` is `w.get_last_error()`; `assert(0)` for another `which` is an
# `ArgumentError`; the answer is `(rc, t)` (`*tp`).
"The creation, access or modification time of a file as seconds since the Unix epoch (FILETIME ticks of 100 ns less 11644473600 s); `(-1, 0.0)` with `errno` set from the Win32 error when it cannot be read (uxnt.c)."
function _xos_get_file_time(
    st::XosState, w::NamedTuple, name::Vector{UInt8}, which::Int
)::Tuple{Int, Float64}
    nano = 0.000000001
    ntick = 100.0

    wfile = _xos_os_filenameW(st, w, name, XOS_PATH_MAX)
    wfile === nothing && return (0, 0.0)                    # `return false`

    hFile = w.create_file_for_time(wfile)
    if hFile !== nothing
        if which == XOS_TIME_CREATE
            wt = w.get_file_time(hFile, :create)
        elseif which == XOS_TIME_ACCESS
            wt = w.get_file_time(hFile, :access)
        elseif which == XOS_TIME_MODIFIED
            wt = w.get_file_time(hFile, :modified)
        else
            throw(ArgumentError("_xos_get_file_time: unknown time $which"))      # assert(0)
        end
        w.close_handle(hFile)

        if wt !== nothing
            t = Float64(wt[1]) * (4294967296.0 * ntick * nano)
            t += Float64(wt[2]) * (ntick * nano)
            t -= XOS_SEC_TO_UNIX_EPOCH
            return (0, t)
        end
    end

    set_posix_error(st, w.get_last_error())

    return (-1, 0.0)
end

# PORT: uxnt.c _xos_exists
"`exists_file_or_dir` of the converted name; -1 when it cannot be converted (uxnt.c)."
function _xos_exists(st::XosState, w::NamedTuple, path::Vector{UInt8}, flags::Int)::Int
    buf = _xos_os_filenameW(st, w, path, XOS_PATH_MAX)
    buf === nothing && return -1
    return exists_file_or_dir(w, buf, flags)
end

# ---- uxnt.c: directories -----------------------------------------------------------------------------------------------------

# PORT: uxnt.c opendir as xos_opendir
# DIVERGES: the `DIR` is a `XosDir` (`nothing` for NULL); `FindFirstFileExW(buf, ...)` is `w.find_first_file_ex(buf)` answering
# `(handle, cFileName)` or `nothing` for INVALID_HANDLE_VALUE; `_waccess` is `w.waccess` answering `(rc, errno)`; the `malloc`
# failures cannot happen: their ENOMEM branches have no code. (The name `opendir` is kept off Julia's own `readdir` family.)
"Open the directory `path` for `xos_readdir`: the pattern `dir\\*`; an invalid first find handle is kept when the directory is readable (an empty or unlistable one), else `nothing` (uxnt.c)."
function xos_opendir(
    st::XosState, w::NamedTuple, path::Vector{UInt8}
)::Union{Nothing, XosDir}
    dp = XosDir()

    # -2: make sure there is space for the "\*"
    buf = _xos_os_filenameW(st, w, path, XOS_PATH_MAX - 2)
    if buf === nothing
        st.errno = XOS_ENAMETOOLONG
        return nothing
    end
    len = length(buf)
    if len > 0 && buf[len] == UInt16('\\')
        len -= 1
    end
    pattern = vcat(buf[1:len], _xos_u16("\\*"))

    dp.first = true
    r = w.find_first_file_ex(pattern)
    if r === nothing
        dp.handle = XOS_INVALID_HANDLE_VALUE

        if _xos_crt(st, w.waccess(buf[1:len], XOS_R_OK)) != 0    # Dir does not exist or is unreadable
            xos_closedir(w, dp)
            return nothing
        end
    else
        dp.handle = r[1]
        dp.data = r[2]
    end

    return dp
end

# PORT: uxnt.c closedir as xos_closedir
# DIVERGES: `FindClose(handle)` is `w.find_close(handle)`; `nothing` is the NULL stream.
"Close the directory stream; -1 for `nothing` (uxnt.c)."
function xos_closedir(w::NamedTuple, dp::Union{Nothing, XosDir})::Int
    if dp !== nothing
        if dp.handle != XOS_INVALID_HANDLE_VALUE
            w.find_close(dp.handle)
        end
        return 0
    end

    return -1
end

# PORT: uxnt.c readdir as xos_readdir
# DIVERGES: the answer is the stream itself (`d_name` holds the name) or `nothing` for NULL; `FindNextFile(handle, data)` is
# `w.find_next_file(handle)` answering the next `cFileName` or `nothing`; a name that does not fit `d_name` leaves it as it was.
"The next entry of the stream, its name as UTF-8 in `dp.d_name`; `nothing` at the end (uxnt.c)."
function xos_readdir(st::XosState, w::NamedTuple, dp::XosDir)::Union{Nothing, XosDir}
    if dp.first
        dp.first = false
        dp.handle == XOS_INVALID_HANDLE_VALUE && return nothing
    else
        nxt = w.find_next_file(dp.handle)
        nxt === nothing && return nothing
        dp.data = nxt
    end

    r = wcstoutf8(st, dp.data, XOS_DIRENT_MAX + 1)
    r !== nothing && (dp.d_name = r)

    return dp
end

# PORT: uxnt.c _xos_chdir
# DIVERGES: `SetCurrentDirectoryW(name)` is `w.set_current_directory(name)` (Bool).
"Change directory to the converted name without its `\\\\?\\` prefix; `ENOENT` when it fails (uxnt.c)."
function _xos_chdir(st::XosState, w::NamedTuple, path::Vector{UInt8})::Int
    buf = _xos_os_filenameW(st, w, path, XOS_PATH_MAX)
    buf === nothing && return -1

    w.set_current_directory(buf[(_xos_win_prefix_length(buf) + 1):end]) && return 0

    st.errno = XOS_ENOENT
    return -1
end

# PORT: uxnt.c _xos_mkdir
# DIVERGES: `_wmkdir(buf)` is `w.wmkdir(buf)` answering `(rc, errno)`; `mode` is not used, as the C's.
"`_wmkdir` of the converted name (uxnt.c)."
function _xos_mkdir(st::XosState, w::NamedTuple, path::Vector{UInt8}, mode::Int)::Int
    buf = _xos_os_filenameW(st, w, path, XOS_PATH_MAX)
    buf === nothing && return -1
    return _xos_crt(st, w.wmkdir(buf))
end

# PORT: uxnt.c _xos_rmdir
# DIVERGES: `_wrmdir(buf)` is `w.wrmdir(buf)` answering `(rc, errno)`.
"`_wrmdir` of the converted name (uxnt.c)."
function _xos_rmdir(st::XosState, w::NamedTuple, path::Vector{UInt8})::Int
    buf = _xos_os_filenameW(st, w, path, XOS_PATH_MAX)
    buf === nothing && return -1
    return _xos_crt(st, w.wrmdir(buf))
end

# PORT: uxnt.c _xos_getcwd
# DIVERGES: `_wgetcwd(buf0, n)` is `w.wgetcwd()` (the directory or `nothing`); the result is a new vector (`buf`).
"The current directory in canonical UTF-8 with the on-disk case of every component (uxnt.c)."
function _xos_getcwd(st::XosState, w::NamedTuple, len::Int)::Union{Nothing, Vector{UInt8}}
    buf0 = w.wgetcwd()
    if buf0 !== nothing
        buf1 = _xos_long_file_nameW(st, w, buf0, XOS_PATH_MAX)
        if buf1 !== nothing
            return _xos_canonical_filenameW(st, buf1, len)
        end
    end

    return nothing
end

# ---- uxnt.c: environment -----------------------------------------------------------------------------------------------------

# PORT: uxnt.c _xos_getenv
# DIVERGES: `GetEnvironmentVariable(nm, ...)` is `w.get_environment_variable(nm)` (the value or `nothing`); the C's `(size_t)-1`
# is -1; the answer is `(rc, buf)`; the `malloc` for a long value cannot fail.
"The value of an environment variable in UTF-8: `rc` its length in bytes (also when it does not fit `buflen`, then `buf` is empty), -1 when it is unset, empty or `name` cannot be converted (uxnt.c)."
function _xos_getenv(
    st::XosState, w::NamedTuple, name::Vector{UInt8}, buflen::Int
)::Tuple{Int, Vector{UInt8}}
    nm = _xos_utf8towcs(st, name, XOS_PATH_MAX)
    nm === nothing && return (-1, UInt8[])
    val = w.get_environment_variable(nm)

    if val !== nothing && !isempty(val)
        valp = _xos_wcsbytes(val)                           # return sometimes holds 0-bytes

        buf = wcstoutf8(st, valp, buflen)
        if buf !== nothing
            return (length(_xos_cstrbytes(buf)), buf)
        else
            return (wcutf8len(valp), UInt8[])
        end
    end

    return (-1, UInt8[])
end

# PORT: uxnt.c _xos_setenv
# DIVERGES: `SetEnvironmentVariable(nm, val)` is `w.set_environment_variable(nm, val)` (Bool) and the unset test is
# `w.get_environment_variable(nm) !== nothing`; `assert(s==val)` is an `AssertionError`; the `malloc` cannot fail.
"Set an environment variable from UTF-8 texts; 0 or -1 (uxnt.c)."
function _xos_setenv(
    st::XosState, w::NamedTuple, name::Vector{UInt8}, value::Vector{UInt8}, overwrite::Int
)::Int
    nm = _xos_utf8towcs(st, name, XOS_PATH_MAX)
    nm === nothing && return -1
    if overwrite == 0 && w.get_environment_variable(nm) !== nothing
        return 0
    end
    val = _xos_utf8towcs(st, value, XOS_PATH_MAX)
    if val === nothing
        wlen = utf8_wcslen(value, length(_xos_cstrbytes(value))) + 1
        val = _xos_utf8towcs(st, value, wlen)
        val === nothing && throw(AssertionError("s==val"))
    end

    rc = w.set_environment_variable(nm, val)

    rc && return 0

    return -1                                               # TBD: convert error
end

# PORT: uxnt.c _xos_unsetenv
# DIVERGES: `SetEnvironmentVariable(nm, NULL)` is `w.set_environment_variable(nm, nothing)` (Bool).
"Delete an environment variable; an unset one is success (uxnt.c)."
function _xos_unsetenv(st::XosState, w::NamedTuple, name::Vector{UInt8})::Int
    nm = _xos_utf8towcs(st, name, XOS_PATH_MAX)
    nm === nothing && return -1
    if w.set_environment_variable(nm, nothing) ||
        w.get_last_error() == XOS_ERROR_ENVVAR_NOT_FOUND
        return 0
    end

    return -1                                               # TBD: convert error
end

# ORIGINAL (PLAT5/PLAT6): pl-prologflag.c's two `win_file_access_check` handlers (pl-prologflag.c:1028-1062) live here, over the ONE
# `XosState` (the C static `win_file_access_check` of uxnt.c:1119 is its field): pl-prologflag.jl is included before this file.
# PORT: pl-prologflag.c access_id_list
# DIVERGES: a tuple of (name, value) pairs; the NULL terminator is the end of the tuple.
"The names `win_file_access_check` accepts and their `XOS_ACCESS_*` values (pl-prologflag.c:1028-1034)."
const access_id_list = (
    ("access", XOS_ACCESS_ACCESS),
    ("getfilesecurity", XOS_ACCESS_GETFILESECURITY),
    ("openclose", XOS_ACCESS_OPENCLOSE)
)

# PORT: pl-prologflag.c set_win_file_access_check
# DIVERGES: the O_XOS (Windows) branch over the caller-owned `XosState` of uxnt.c (os/windows/uxnt.jl): the C calls `_xos_set_win_file_access_check`, here the
# field is assigned (the old value it returns is unused by the caller).
"Set `win_file_access_check` from the atom `a` (`access`, `getfilesecurity` or `openclose`), else `domain_error(win_file_access_check, A)` (pl-prologflag.c)."
function set_win_file_access_check(
    ld::PL_local_data{T}, xs::XosState, a::term_t
)::Bool where {T}
    txt = PL_get_text(ld, a, CVT_ATOM)
    if txt !== nothing
        s = text_string(txt)
        for p in access_id_list
            if s == p[1]
                xs.win_file_access_check = p[2]
                return true
            end
        end
    end
    return PL_domain_error(ld, "win_file_access_check", a)
end

# PORT: pl-prologflag.c get_win_file_access_check
# DIVERGES: the O_XOS (Windows) branch over the caller-owned `XosState` of uxnt.c (os/windows/uxnt.jl).
"The name of the current `win_file_access_check` value, `\"unknown\"` for a value not in the list (pl-prologflag.c)."
function get_win_file_access_check(xs::XosState)::String
    id = xs.win_file_access_check
    for p in access_id_list
        if p[2] == id
            return p[1]
        end
    end
    return "unknown"
end
