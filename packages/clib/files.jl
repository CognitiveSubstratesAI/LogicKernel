# UPSTREAM: swipl-devel packages/clib/files.c @ ed3593ebb246
# CLASS: code
# COPYRIGHT: Copyright (c)  2002-2012, University of Amsterdam
# COPYRIGHT: Vu University Amsterdam
#
# FILESEX-1 (packages/clib/files.c): the foreign half of library(filesex): set_time_file/3, link_file/3,
# file_mode_/2 and chmod_/2, registered by `install_files` when `use_foreign_library(foreign(files))` runs
# through `call_shared_object_function/2` (src/pl-load.jl).
#
# DIVERGES (named once here, cited by the functions):
#   (1) utime(2) and chmod(2) exist on every system the kernel runs on (Windows: the C runtime's `_wutime` and
#       `_wchmod`), so the arm of `pl_set_time_file` with `SetFileTime` and the one with `ERR_NOTIMPLEMENTED`, which a
#       build without HAVE_UTIME takes, have no code;
#   (2) the predicates use the `PL_FA_VARARGS` convention (`t0, ac, ctx`) where upstream registers flags 0
#       (the kernel's dispatch is a static branch tree, src/pl-ext.jl, no function pointers); the predicate
#       property `foreign` shows the varargs flag the other ported built-ins show;
#   (3) `statx(2)` where upstream calls `stat(2)`: `Base.stat` carries no access time; the offsets of
#       `struct statx` (stx_mode 28, stx_atime 64, stx_ctime 96, stx_mtime 112) were checked with offsetof.
#       macOS has no `statx`: there it is libuv's `uv_fs_stat`, through Julia's `jl_stat`; on Windows
#       upstream's `_wstati64`;
#   (4) `FUNCTOR_access1`, `FUNCTOR_modified1`, `FUNCTOR_changed1`, `ATOM_now`, `ATOM_hard` and `ATOM_symbolic`
#       are made where they are used, not cached in statics by `install_files`;
#   (5) the library is reached by the static-extension route, not by a shared object (the kernel does not
#       offer `open_shared_object`); the path to a loader that runs a registered function pointer is the
#       LOADER1 step (`PL_register_foreign` with function-pointer dispatch);
#   (6) `(long)f` of a float outside the range of `long` (and NaN) is undefined in C: here it is
#       `typemin(Int64)`, what x86-64's `cvttsd2si` yields.

# ORIGINAL (FILESEX-1): `statx(2)` of <sys/stat.h> as `statfunc` of files.c needs it: the flags and the
# buffer layout of the Linux kernel's `struct statx` (256 bytes).
"`AT_FDCWD` of <fcntl.h>: the working directory."
const _AT_FDCWD = Cint(-100)
"`STATX_BASIC_STATS` of <linux/stat.h>: every field `struct stat` carries."
const _STATX_BASIC_STATS = Cuint(0x7ff)
"The offsets, in bytes, of the fields of `struct statx` files.c reads (checked with `offsetof`)."
const _STATX_MODE = 28
const _STATX_ATIME = 64
const _STATX_CTIME = 96
const _STATX_MTIME = 112
# `uv_stat_t` (<uv.h>): twelve `uint64_t`, of which `st_mode` is the second, then `st_atim`, `st_mtim`, `st_ctim` of 16 bytes each
"The offsets of the mode, the access, the modification and the change time in `uv_stat_t` on a 64-bit system."
const _UVSTAT_OFFSETS = (8, 96, 112, 128)
# mingw-w64 crt/sys/stat.h:66-78, `_wstati64` is `_wstat64` in 64 bits (:102): `unsigned st_dev`, five of 16 bits after `st_ino`,
# `unsigned st_rdev` at 16, `st_size` at 24
"The offsets of the mode, the access, the modification and the change time in Windows' `struct _stat64`."
const _STAT64_OFFSETS = (6, 32, 40, 48)

# ORIGINAL (S13PLAT4): the members of a filled stat record. The mode is read in 16 bits: `mode_t` and `st_mode` have no more.
"`(st_mode, st_atime, st_mtime, st_ctime)` of the record `buf`, whose members lie at the offsets `at`."
function _stat_members(buf::Vector{UInt8}, at::NTuple{4, Int})::NTuple{4, Int}
    seconds = o -> Int(reinterpret(Int64, buf[(o + 1):(o + 8)])[1])
    mode = Int(buf[at[1] + 1]) | (Int(buf[at[1] + 2]) << 8)
    return (mode, seconds(at[2]), seconds(at[3]), seconds(at[4]))
end

# PORT: files.c statfunc as _file_statx
# DIVERGES: (3) `statx(2)`, following symbolic links as `stat(2)` does; returns `(st_mode, st_atime,
# st_mtime, st_ctime)`, or the `errno` of the failure as an `Int`.
if Sys.iswindows()
    "The mode and the times of `name` (seconds) by the C runtime's `_wstat64`, or the `errno` of the failure."
    function _file_statx(name::String)::Union{NTuple{4, Int}, Int}
        buf = zeros(UInt8, 56)                          # sizeof(struct _stat64)
        rc = ccall(
            :_wstat64, Cint, (Ptr{UInt16}, Ptr{UInt8}), _win32_z(_win32_w(name)), buf
        )
        return rc == 0 ? _stat_members(buf, _STAT64_OFFSETS) : Int(Libc.errno())
    end
elseif Sys.isapple()
    "The mode and the times of `name` (seconds) by libuv, or the `errno` of the failure."
    function _file_statx(name::String)::Union{NTuple{4, Int}, Int}
        buf = zeros(UInt8, ccall(:jl_sizeof_stat, Cint, ()))
        rc = ccall(:jl_stat, Int32, (Cstring, Ptr{UInt8}), name, buf)
        return rc == 0 ? _stat_members(buf, _UVSTAT_OFFSETS) : -Int(rc)     # UV_* is the negated errno
    end
else
    "The mode and the access, modification and status-change times of `name` (seconds), or the `errno` of the failure."
    function _file_statx(name::String)::Union{NTuple{4, Int}, Int}
        buf = zeros(UInt8, 256)
        rc = ccall(
            (:statx, LIBC), Cint, (Cint, Cstring, Cint, Cuint, Ptr{UInt8}), _AT_FDCWD, name,
            0,
            _STATX_BASIC_STATS, buf
        )
        rc == 0 || return Int(Libc.errno())
        return GC.@preserve buf (
            Int(unsafe_load(Ptr{UInt16}(pointer(buf) + _STATX_MODE))),
            Int(unsafe_load(Ptr{Int64}(pointer(buf) + _STATX_ATIME))),
            Int(unsafe_load(Ptr{Int64}(pointer(buf) + _STATX_MTIME))),
            Int(unsafe_load(Ptr{Int64}(pointer(buf) + _STATX_CTIME)))
        )
    end
end

# ORIGINAL (FILESEX-1): C's `(long)f` and `time(NULL)`.
# DIVERGES: (6) a float out of the range of `Int64`, and NaN, give `typemin(Int64)`.
"C's conversion `(long)f` of a double: truncation toward zero (x86-64's result for an unrepresentable `f`)."
function _c_long(f::Float64)::Int
    (isfinite(f) && -9.223372036854775808e18 <= f < 9.223372036854775808e18) ||
        return typemin(Int)
    return Int(trunc(f))
end

"`time(NULL)`: the seconds since the epoch."
function _c_time()::Int
    @static if Sys.iswindows()
        return Int(ccall(:_time64, Int64, (Ptr{Cvoid},), C_NULL))
    end
    return Int(ccall((:time, LIBC), Int64, (Ptr{Cvoid},), C_NULL))
end

# PORT: files.c add_time_option
# DIVERGES: (4) `f` is the functor's name (arity 1); the result is a Bool as upstream's `bool`.
"""
Unify the `f(Time)` element of the option list `list` with the float `time`, appending it when absent
(files.c); false if the list is not open enough.
"""
function add_time_option(
    ld::PL_local_data{T}, list::term_t, f::Symbol, time::Int
)::Bool where {T}
    tail = PL_copy_term_ref(ld, list)
    head = PL_new_term_ref(ld)

    while PL_get_list(ld, tail, head, tail)
        if PL_unify_functor(ld, head, mk_sym(T, f), 1)
            a = PL_new_term_ref(ld)
            return _PL_get_arg(ld, 1, head, a) && PL_unify_float(ld, a, Float64(time))
        end
    end

    if PL_unify_list(ld, tail, head, tail)
        # PL_unify_term(head, PL_FUNCTOR, f, PL_FLOAT, (double)time)
        a = PL_new_term_ref(ld)
        return PL_unify_functor(ld, head, mk_sym(T, f), 1) && _PL_get_arg(ld, 1, head, a) &&
               PL_unify_float(ld, a, Float64(time))
    end

    return false
end

# PORT: files.c close_list
"Close the open list `list` with `[]` (files.c)."
function close_list(ld::PL_local_data{T}, list::term_t)::Bool where {T}
    tail = PL_copy_term_ref(ld, list)
    head = PL_new_term_ref(ld)

    while PL_get_list(ld, tail, head, tail)
    end

    return PL_unify_nil(ld, tail)
end

# PORT: files.c get_time_option
# DIVERGES: (4) `f` is the functor's name (arity 1); returns the time, or `nothing` after raising
# `type_error(time, A)` (upstream: false); (6) the truncation `(long)f`. The first element `f(A)` decides:
# `A` a number is truncated (1000000000.7 gives 1000000000), the atom `now` is `time(NULL)`.
"The time the option `f(Time)` of the list `list` gives, `def` when there is none (files.c)."
function get_time_option(
    ld::PL_local_data{T}, list::term_t, f::Symbol, def::Int
)::Union{Nothing, Int} where {T}
    tail = PL_copy_term_ref(ld, list)
    head = PL_new_term_ref(ld)

    while PL_get_list(ld, tail, head, tail)
        if PL_is_functor(ld, head, mk_sym(T, f), 1)
            a = PL_new_term_ref(ld)

            _PL_get_arg(ld, 1, head, a)
            v = PL_get_float(ld, a)
            if v === nothing
                now = PL_get_atom(ld, a)
                if now !== nothing && sym_key(now) == sym_key(mk_sym(T, :now))
                    return _c_time()
                else
                    PL_type_error(ld, "time", a)
                    return nothing
                end
            end
            return _c_long(v)
        end
    end

    return def
end

# ORIGINAL (S13PLAT4): the `utimefunc` and `chmod` of files.c: on Windows `_wutime` (`_wutime64` in 64 bits) and `_wchmod`. A
# `struct utimbuf` is the access and the modification time, 64 bits each on the three systems.
"`utimefunc(name, &tbuf)`: 0, or -1 with `errno` set."
function _file_utime(name::String, actime::Int, modtime::Int)::Int
    tbuf = Int64[actime, modtime]
    @static if Sys.iswindows()
        return Int(
            ccall(
                :_wutime64, Cint, (Ptr{UInt16}, Ptr{Int64}), _win32_z(_win32_w(name)), tbuf
            )
        )
    end
    return Int(ccall((:utime, LIBC), Cint, (Cstring, Ptr{Int64}), name, tbuf))
end
"`chmod(name, mode)`: 0, or -1 with `errno` set."
function _file_chmod(name::String, mode::Int)::Int
    @static if Sys.iswindows()
        return Int(
            ccall(:_wchmod, Cint, (Ptr{UInt16}, Cint), _win32_z(_win32_w(name)), mode)
        )
    end
    return Int(ccall((:chmod, LIBC), Cint, (Cstring, Cuint), name, mode % Cuint))
end

# PORT: files.c pl_set_time_file as pl_set_time_file3_va
# (PL_register_foreign("set_time_file", 3, pl_set_time_file, 0))
# DIVERGES: (1) `utimefunc` is the setter, as upstream's HAVE_UTIME branch; (2) varargs; (3) `statx(2)`.
"`set_time_file(+File, -OldTimes, +NewTimes)`: query and set the access, modification and status-change times (files.c)."
function pl_set_time_file3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    spec, old, new = PL__t0, PL__t0 + 1, PL__t0 + 2
    name = PL_get_file_name(ld, spec, 0)
    name === nothing && return FFALSE

    sb = _file_statx(name)
    if sb isa Int
        return pl_error(ld, CLIB_ERR_ERRNO, sb, "stat", "file", spec) ? FTRUE : FFALSE
    end
    _, st_atime, st_mtime, st_ctime = sb

    add_time_option(ld, old, :access, st_atime)
    add_time_option(ld, old, :modified, st_mtime)
    add_time_option(ld, old, :changed, st_ctime)
    close_list(ld, old)

    if !PL_get_nil(ld, new)
        actime = get_time_option(ld, new, :access, st_atime)
        actime === nothing && return FFALSE
        modtime = get_time_option(ld, new, :modified, st_mtime)
        modtime === nothing && return FFALSE

        if _file_utime(name, actime, modtime) != 0
            return if pl_error(
                ld, CLIB_ERR_ERRNO, Int(Libc.errno()), "set_time", "file", spec
            )
                FTRUE
            else
                FFALSE
            end
        end
    end

    return FTRUE
end

# PORT: files.c pl_file_mode as pl_file_mode2_va
# (PL_register_foreign("file_mode_", 2, pl_file_mode, 0))
# DIVERGES: (2) varargs; (3) `statx(2)`.
"`file_mode_(+File, -Mode)`: the `st_mode` of `File` (files.c)."
function pl_file_mode2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    spec, mode = PL__t0, PL__t0 + 1
    name = PL_get_file_name(ld, spec, 0)
    name === nothing && return FFALSE

    sb = _file_statx(name)
    if sb isa Int
        return pl_error(ld, CLIB_ERR_ERRNO, sb, "stat", "file", spec) ? FTRUE : FFALSE
    end

    return PL_unify_integer(ld, mode, sb[1]) ? FTRUE : FFALSE
end

# PORT: files.c pl_chmod as pl_chmod2_va
# (PL_register_foreign("chmod_", 2, pl_chmod, 0), under HAVE_CHMOD)
# DIVERGES: (2) varargs. The object of the permission and existence errors is the MODE
# term, as upstream passes it (`ERR_ERRNO, errno, "chmod", "file", mode`): kept.
"`chmod_(+File, +Mode)`: set the permission bits of `File` (files.c)."
function pl_chmod2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    spec, mode = PL__t0, PL__t0 + 1
    name = PL_get_file_name(ld, spec, 0)
    name === nothing && return FFALSE
    imode = PL_get_integer_ex(ld, mode)
    imode === nothing && return FFALSE

    if _file_chmod(name, imode) != 0
        return if pl_error(ld, CLIB_ERR_ERRNO, Int(Libc.errno()), "chmod", "file", mode)
            FTRUE
        else
            FFALSE
        end
    end

    return FTRUE
end

@static if Sys.iswindows()
    # the `__WINDOWS__` arm of pl_link_file (files.c:293-318). DIVERGES: the static `symlink` is not kept, the name is looked up each time.
    "Make `tname` a link of the kind `hname` to `fname` (files.c `pl_link_file`)."
    function _link_file_nt(
        ld::PL_local_data{T}, fname::String, tname::String, how::term_t, hname::T
    )::Bool where {T}
        new, existing = _win32_z(_win32_w(tname)), _win32_z(_win32_w(fname))
        if sym_key(hname) == sym_key(mk_sym(T, :hard))
            rc = ccall(
                (:CreateHardLinkW, "kernel32"), stdcall, Cint,
                (Ptr{UInt16}, Ptr{UInt16}, Ptr{Cvoid}), new, existing, C_NULL
            )
            rc == 0 && return win_error(ld, "CreateHardLink")
        elseif sym_key(hname) == sym_key(mk_sym(T, :symbolic))
            hmod = Libc.Libdl.dlopen("kernel32")
            symlink = Libc.Libdl.dlsym(hmod, :CreateSymbolicLink; throw_error=false)
            symlink === nothing && return PL_domain_error(ld, "link_type", how)
            rc = ccall(
                symlink, stdcall, Cint, (Ptr{UInt16}, Ptr{UInt16}, UInt32), new, existing, 0
            )
            rc == 0 && return win_error(ld, "CreateSymbolicLink")
        else
            return PL_domain_error(ld, "link_type", how)
        end
        return true
    end
end

# PORT: files.c pl_link_file as pl_link_file3_va
# (PL_register_foreign("link_file", 3, pl_link_file, 0))
# DIVERGES: the `__WINDOWS__` arm is `_link_file_nt`; (2) varargs; (4) `hard` and `symbolic` compared by name.
# `how` that is no atom is `type_error(atom, How)`; an atom other than `hard` and `symbolic` is
# `domain_error(link_type, How)`; a failed call's error is on the TO name (`pl_error(…, "link", "file", to)`).
"`link_file(+From, +To, +Type)`: make `To` a `hard` or `symbolic` link to `From` (files.c)."
function pl_link_file3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    from, to, how = PL__t0, PL__t0 + 1, PL__t0 + 2
    fname = PL_get_file_name(ld, from, Int(PL_FILE_OSPATH))
    fname === nothing && return FFALSE
    tname = PL_get_file_name(ld, to, Int(PL_FILE_OSPATH))
    tname === nothing && return FFALSE

    hname = PL_get_atom(ld, how)
    if hname === nothing
        return PL_type_error(ld, "atom", how) ? FTRUE : FFALSE
    end

    @static if Sys.iswindows()
        return _link_file_nt(ld, fname, tname, how, hname) ? FTRUE : FFALSE
    end

    if sym_key(hname) == sym_key(mk_sym(T, :hard))
        if ccall((:link, LIBC), Cint, (Cstring, Cstring), fname, tname) != 0
            return if pl_error(ld, CLIB_ERR_ERRNO, Int(Libc.errno()), "link", "file", to)
                FTRUE
            else
                FFALSE
            end
        end
    elseif sym_key(hname) == sym_key(mk_sym(T, :symbolic))
        if ccall((:symlink, LIBC), Cint, (Cstring, Cstring), fname, tname) != 0
            return if pl_error(ld, CLIB_ERR_ERRNO, Int(Libc.errno()), "link", "file", to)
                FTRUE
            else
                FFALSE
            end
        end
    else
        return PL_domain_error(ld, "link_type", how) ? FTRUE : FFALSE
    end

    return FTRUE
end

# PORT: files.c install_files as clib_files_extension
# (the registration table, in upstream's order: set_time_file/3, link_file/3, file_mode_/2, chmod_/2)
# DIVERGES: (2) varargs; (5) a table of the static-extension route: its entries sit in `_FOREIGN_VA` after the
# built-ins (src/pl-ext.jl), not in `_PRED_TABLES`, so `initBuildIns!` does not register them.
"files.c's registration table (`install_files`'s `PL_register_foreign` calls)."
const clib_files_extension = (
    PL_extension("set_time_file", 3, pl_set_time_file3_va, PL_FA_VARARGS),
    PL_extension("link_file", 3, pl_link_file3_va, PL_FA_VARARGS),
    PL_extension("file_mode_", 2, pl_file_mode2_va, PL_FA_VARARGS),
    PL_extension("chmod_", 2, pl_chmod2_va, PL_FA_VARARGS)
)

# PORT: files.c install_files
# DIVERGES: (4) no statics to set; (5) each predicate is bound into `m` with the dispatch index its entry has
# in `_FOREIGN_VA` (`_EXT_FILES_FIRST + k`), by `bindForeign!` (src/pl-fli.jl), where upstream calls
# `PL_register_foreign` (the caller's context module).
"Register the predicates of library(files) in the module `m` (files.c `install_files`)."
function install_files(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(clib_files_extension)
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, _EXT_FILES_FIRST + k, e.flags)
    end
    return nothing
end
