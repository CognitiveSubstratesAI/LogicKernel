# UPSTREAM: swipl-devel src/os/pl-files.c @ b610936f1d70
# UPSTREAM: swipl-devel src/os/pl-os.c @ b610936f1d70
# CLASS: code
# COPYRIGHT: Copyright (c)  2011-2023, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13PLAT7: the `O_XOS` branches of os/pl-files.c, the `EXEC_EXTENSIONS` branch of pl-os.c's okToExec, and the POSIX names uxnt.h gives to
# uxnt.c (`#define access _xos_access` and the like, uxnt.h:80-98), for their Unix twins in src/os/pl-files.jl, pl-glob.jl and pl-os.jl.
# `xs` and `w` are the state and the Win32 calls of src/os/windows/uxnt.jl, so the logic runs on any system
# (test/core_lang/test_s13plat7_wb.jl); the methods of the running system are behind `Sys.iswindows()`. NOT RUN on Windows.

# ORIGINAL (S13PLAT7): a file name of the kernel for uxnt.c; the `errno` of a call that failed, 0 for one that did not.
_xos_name(s::String)::Vector{UInt8} = Vector{UInt8}(codeunits(s))
_xos_failed(xs::XosState, rc::Int)::Int = rc == 0 ? 0 : _xos_errno(xs)

# PORT: pl-files.c prolog_to_os_filename as prolog_to_os_filename_xos
# DIVERGES: `ld`, `xs` and `w` are arguments. `_xos_long_file_nameW` answering NULL (a name that does not fit) is `representation_error`,
# where the C reads the buffer it did not fill.
"`prolog_to_os_filename(?Prolog, ?OS)`: a name with `/` and one with backslashes (pl-files.c)."
function prolog_to_os_filename_xos(
    ld::PL_local_data{T}, xs::XosState, w::NamedTuple, pl::term_t, os::term_t
)::Bool where {T}
    if !PL_is_variable(ld, pl)
        n = PL_get_chars(ld, pl, UInt32(CVT_ALL | REP_UTF8 | CVT_EXCEPTION))
        n === nothing && return false
        buf = _xos_os_filename(xs, copy(n), XOS_PATH_MAX)
        buf === nothing && return name_too_long(ld)
        return PL_unify_chars(ld, os, PL_ATOM | Int(REP_UTF8), length(buf), buf)
    end

    wn = PL_get_wchars(ld, os, UInt32(CVT_ALL), false)
    if wn !== nothing
        units = UInt16[]
        for c in wn
            _xos_put_wchar!(units, Int(c))
        end
        lbuf = _xos_long_file_nameW(xs, w, units, XOS_PATH_MAX)
        buf = lbuf === nothing ? nothing : _xos_canonical_filenameW(xs, lbuf, XOS_PATH_MAX)
        buf === nothing && return name_too_long(ld)
        return PL_unify_chars(ld, pl, PL_ATOM | Int(REP_UTF8), length(buf), buf)
    end

    return PL_error(ld, "", 0, "", ERR_TYPE, mk_sym(T, :atom), pl)
end

# PORT: pl-os.c okToExec as okToExec_extensions
# DIVERGES: `ExistsFile` is `exists`; the answer is the name or `nothing` (NULL).
"`s`, or `s` with `.exe`, `.com`, `.bat` or `.cmd` after it: the first that is a file (pl-os.c, `EXEC_EXTENSIONS`)."
function okToExec_extensions(exists::F, s::String)::Union{Nothing, String} where {F}
    extensions = (".exe", ".com", ".bat", ".cmd")
    for ext in extensions
        stripostfix(codeunits(s), codeunits(ext)) && return exists(s)::Bool ? s : nothing
    end
    for ext in extensions
        path = s * ext
        exists(path)::Bool && return path
    end
    return nothing
end

# ORIGINAL (S13PLAT7): `opendir`, the `readdir` loop and `closedir` of uxnt.c, as `_readdir_names` (src/os/pl-glob.jl) has them.
"The names in the directory `name`, as UTF-8 and in the order of the directory, or the `errno` of a failed `opendir` (uxnt.c)."
function _xos_readdir_names(
    xs::XosState, w::NamedTuple, name::String
)::Union{Int, Vector{String}}
    dp = xos_opendir(xs, w, _xos_name(name))
    dp === nothing && return _xos_errno(xs)
    names = String[]
    while xos_readdir(xs, w, dp) !== nothing
        push!(names, String(copy(_xos_cstrbytes(dp.d_name))))
    end
    xos_closedir(w, dp)
    return names
end

@static if Sys.iswindows()
    # the names of uxnt.h on the state of this process; a call that can fail answers 0 or its `errno`
    _nt_access(path::String, mode::Int)::Int =
        _xos_access(XOS, xos_win32(), _xos_name(path), mode)
    _nt_access_dir(path::String, mode::Int)::Int =
        _xos_access_dir(XOS, xos_win32(), _xos_name(path), mode)
    _nt_exists(path::String, flags::Int)::Bool =
        _xos_exists(XOS, xos_win32(), _xos_name(path), flags) == 1
    _nt_same_file(f1::String, f2::String)::Bool =
        _xos_same_file(XOS, xos_win32(), _xos_name(f1), _xos_name(f2)) == 1
    _nt_remove(path::String)::Int =
        _xos_failed(XOS, _xos_remove(XOS, xos_win32(), _xos_name(path)))
    _nt_rename(old::String, new::String)::Int =
        _xos_failed(XOS, _xos_rename(XOS, xos_win32(), _xos_name(old), _xos_name(new)))
    _nt_mkdir(path::String, mode::Integer)::Int =
        _xos_failed(XOS, _xos_mkdir(XOS, xos_win32(), _xos_name(path), Int(mode)))
    _nt_rmdir(path::String)::Int =
        _xos_failed(XOS, _xos_rmdir(XOS, xos_win32(), _xos_name(path)))
    _nt_chdir(path::String)::Int =
        _xos_failed(XOS, _xos_chdir(XOS, xos_win32(), _xos_name(path)))
    _nt_readdir_names(name::String)::Union{Int, Vector{String}} =
        _xos_readdir_names(XOS, xos_win32(), name)

    "The modification time of `name` and 0, or 0.0 and the `errno` (pl-files.c `LastModifiedFile`)."
    function _nt_modified(name::String)::Tuple{Float64, Int}
        rc, t = _xos_get_file_time(XOS, xos_win32(), _xos_name(name), XOS_TIME_MODIFIED)
        return rc == 0 ? (t, 0) : (0.0, _xos_errno(XOS))
    end

    "The size of `path` and 0, or -1 and the `errno` (pl-files.c `SizeFile`)."
    function _nt_size(path::String)::Tuple{Int64, Int}
        rc, size = _xos_file_size(XOS, xos_win32(), _xos_name(path))
        return rc == 0 ? (size % Int64, 0) : (Int64(-1), _xos_errno(XOS))
    end

    _nt_setenv(name::String, value::String)::Int =
        _xos_setenv(XOS, xos_win32(), _xos_name(name), _xos_name(value), 1)
    _nt_unsetenv(name::String)::Int = _xos_unsetenv(XOS, xos_win32(), _xos_name(name))
    _nt_home()::String = String(copy(_xos_home(XOS, xos_win32())))

    "The working directory, or the `errno` (uxnt.c `getcwd`)."
    function _nt_getcwd()::Union{Int, String}
        b = _xos_getcwd(XOS, xos_win32(), XOS_PATH_MAX)
        return b === nothing ? _xos_errno(XOS) : String(b)
    end
end
