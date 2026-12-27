# UPSTREAM: swipl-devel src/os/pl-os.c @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2026, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# The branches of os/pl-os.c a Windows build has (`O_XOS`, `O_HASDRIVES`, `O_HASSHARES`: 709-774, 926-932, 1690-1755; S13WIN1), beside
# their Unix twins in src/os/pl-os.jl. A Win32 or CRT call is a callable of `w` (that of src/os/windows/uxnt.jl), so the logic runs on
# any system (test/core_lang/test_s13win_nt.jl); the methods that make the calls are behind `Sys.iswindows()`.

# PORT: pl-os.c PrologPath as PrologPath_xos
# DIVERGES: returns the name, or `nothing`; `len` is PATH_MAX, which every caller hands it.
"The Prolog form of the Windows file name `p`: the canonical syntax, `/` between components; `nothing` when it is too long (pl-os.c)."
function PrologPath_xos(xs::XosState, p::String)::Union{Nothing, String}
    b = _xos_canonical_filename(xs, Vector{UInt8}(codeunits(p)), XOS_PATH_MAX)
    return b === nothing ? nothing : String(b)
end

# PORT: pl-os.c xos_plain_name
# DIVERGES: the result is a new vector (`buf` and the pointer into it), `nothing` for NULL; `len` is the size of `buf`.
"The Windows name of `from` without the `\\\\?\\` prefix (pl-os.c)."
function xos_plain_name(
    xs::XosState, w::NamedTuple, from::Vector{UInt8}, len::Int
)::Union{Nothing, Vector{UInt16}}
    rc = _xos_os_filenameW(xs, w, from, len)

    if rc !== nothing
        rc = rc[(_xos_win_prefix_length(rc) + 1):end]
    end

    return rc
end

# ORIGINAL (S13WIN1): the constant is defined inside `TemporaryFile` (pl-os.c:748).
"The longest name `TemporaryFile` hands to `_wtempnam` (pl-os.c)."
const SAFE_PATH_MAX = 260

# PORT: pl-os.c TemporaryFile as TemporaryFile_xos_name
# DIVERGES: the `#ifdef O_XOS` block only (pl-os.c:747-774), which makes the name; the rest of the function is src/os/pl-os.jl's.
# `_wtempnam(dir, prefix)` is `w.wtempnam(dir, prefix)`, answering the wide name or `nothing` (it frees upstream's `wtmp`);
# `temp` is the answer, `nothing` where upstream returns NULL_ATOM.
"The name of a new temporary file in `tmpdir`: `_wtempnam`'s, else `<tmpdir>/swipl_<id>_<tmpid>.<ext>` (pl-os.c)."
function TemporaryFile_xos_name(
    xs::XosState, w::NamedTuple, tmpdir::String, id::String, ext::String, tmpid::Int
)::Union{Nothing, String}
    tmp = nothing
    wtmpdir = xos_plain_name(xs, w, Vector{UInt8}(codeunits(tmpdir)), SAFE_PATH_MAX)
    if wtmpdir !== nothing
        wid = _xos_utf8towcs(xs, Vector{UInt8}(codeunits(id)), SAFE_PATH_MAX)
        if wid !== nothing
            wtmp = w.wtempnam(wtmpdir, wid)
            if wtmp !== nothing
                tmp = _xos_canonical_filenameW(xs, wtmp, XOS_PATH_MAX)
            end
        end
    end

    if tmp !== nothing
        return PrologPath_xos(xs, String(tmp))
    else
        sep = isempty(id) ? "" : "_"
        esep = isempty(ext) ? "" : "."
        temp = string(tmpdir, "/swipl_", id, sep, tmpid, esep, ext)
        if ncodeunits(temp) >= XOS_PATH_MAX
            xs.errno = XOS_ENAMETOOLONG
            return nothing
        end
        return temp
    end
end

# ORIGINAL (S13WIN1): `p[i]` of a C string (0-based), 0 at and beyond its end; `isLetter` of a byte is that of an ASCII letter here (a byte
# of a longer UTF-8 sequence is no drive letter on Windows, where upstream's table answers for Latin-1).
_drv_at(p::String, i::Int)::UInt8 = i < ncodeunits(p) ? codeunit(p, i + 1) : 0x00
_drv_letter(c::UInt8)::Bool = UInt8('a') <= (c | 0x20) <= UInt8('z')

# PORT: pl-os.c IS_DIR_SEPARATOR as IS_DIR_SEPARATOR_drives
"Whether the byte `c` separates directories on a system with drives (pl-os.c)."
IS_DIR_SEPARATOR_drives(c::UInt8)::Bool = c == UInt8('/') || c == UInt8('\\')

# PORT: pl-os.c IsAbsolutePath as IsAbsolutePath_drives
# DIVERGES: the `O_HASDRIVES` branch; the `__MINGW32__` case (`/c/`) is the keyword `mingw` (a property of the build).
"Is `p` an absolute file name on a system with drives: `d:`, `/d:/`, `//host/share` or an IRI (pl-os.c)."
function IsAbsolutePath_drives(p::String; mingw::Bool=false)::Bool
    p0, p1, p2, p3 = _drv_at(p, 0), _drv_at(p, 1), _drv_at(p, 2), _drv_at(p, 3)
    if p0 == UInt8('/') && p2 == UInt8(':') && _drv_letter(p1) &&
        (p3 == UInt8('/') || p3 == 0x00)                    # /d:/
        return true
    end

    if mingw && p0 == UInt8('/') && _drv_letter(p1) &&
        (p2 == UInt8('/') || p2 == 0x00)                    # /c/ in MINGW is the same as c:
        return true
    end

    if p1 == UInt8(':') && _drv_letter(p0)                  # d:
        return true
    end

    if (p0 == UInt8('/') && p1 == UInt8('/')) ||            # //host/share
        (p0 == UInt8('\\') && p1 == UInt8('\\'))            # \\host\share
        return true
    end
    if file_name_is_iri(p) != 0
        return true
    end

    return false
end

# PORT: pl-os.c isDriveRelativePath as isDriveRelativePath_drives
"Is `p` a name without a drive that starts at a root: `/...` (pl-os.c)."
isDriveRelativePath_drives(p::String)::Bool =
    IS_DIR_SEPARATOR_drives(_drv_at(p, 0)) && !IsAbsolutePath_drives(p)

# PORT: pl-os.c GetCurrentDriveLetter
# DIVERGES: `_getdrive()` is `getdrive()`; the OS/2 and Watcom branches are of other builds.
"The letter of the current drive, lower case (pl-os.c)."
GetCurrentDriveLetter(getdrive::F) where {F} = Char(getdrive() + Int('a') - 1)::Char

@static if Sys.iswindows()
    # ORIGINAL (S13WIN1): the wide name is copied and freed (`free(wtmp)` upstream).
    "`_wtempnam(dir, prefix)`: the name, or `nothing`."
    function xos_wtempnam(
        dir::Vector{UInt16}, prefix::Vector{UInt16}
    )::Union{Nothing, Vector{UInt16}}
        p = ccall(
            :_wtempnam, Ptr{UInt16}, (Ptr{UInt16}, Ptr{UInt16}), _win32_z(dir),
            _win32_z(prefix)
        )
        p == C_NULL && return nothing
        n = Int(ccall(:wcslen, Csize_t, (Ptr{UInt16},), p))
        name = copy(unsafe_wrap(Vector{UInt16}, p, n))
        Base.Libc.free(p)
        return name
    end

    "The Prolog form of the Windows file name `p` (pl-os.c)."
    PrologPath_xos(p::String)::Union{Nothing, String} = PrologPath_xos(XOS, p)

    "The name of a new temporary file in `tmpdir` (pl-os.c)."
    TemporaryFile_xos_name(
        tmpdir::String, id::String, ext::String, tmpid::Int
    )::Union{Nothing, String} = TemporaryFile_xos_name(
        XOS, merge(xos_win32(), (wtempnam=xos_wtempnam,)), tmpdir, id, ext, tmpid
    )

    "The letter of the current drive, lower case (pl-os.c)."
    GetCurrentDriveLetter()::Char = GetCurrentDriveLetter(xos_getdrive)
end
