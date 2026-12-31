# UPSTREAM: swipl-devel packages/xpce/src/unx/directory.c @ 5d3ebfc0075c
# UPSTREAM: swipl-devel packages/xpce/src/h/unix.h @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class directory, and the path functions of all of unx/. This is the first file of unx/, so the C library calls its files
# share are at the top.

# ── the C library calls of unx/ (the last failure is in `Libc.errno()`, as in C) ─────────────────────────────────

# ORIGINAL (a definition of this file): <unistd.h>'s modes of access() and <sys/stat.h>'s file types.
const F_OK = 0
const X_OK = 1
const W_OK = 2
const R_OK = 4
const S_IFMT = 0o170000
const S_IFDIR = 0o040000
const S_IFREG = 0o100000

# PORT: directory.c PATH_MAX
const PATH_MAX = if Sys.islinux()
    4096
elseif Sys.iswindows()
    260
else
    1024
end

# PORT: unix.h STAT_TYPE
"The fields of C's `struct stat` that unx/ reads; the times are whole seconds."
mutable struct STAT_TYPE
    st_dev::UInt64
    st_mode::Int
    st_ino::UInt64
    st_size::Int
    st_atime::Int
    st_mtime::Int
    STAT_TYPE() = new(0, 0, 0, 0, 0, 0)
end

# ORIGINAL: the answer of libuv's stat (`uv_stat_t`, one layout on every platform: twelve words, then the times as pairs of
# seconds and nanoseconds); Julia's own `StatStruct` has no access time.
function fill_stat_unx(buf::STAT_TYPE, rc::Int32, st::Vector{UInt64})::Int
    if rc < 0
        Libc.errno(-rc)
        return -1
    end
    buf.st_dev = st[1]
    buf.st_mode = Int(st[2])
    buf.st_ino = st[7]
    buf.st_size = Int(st[8])
    buf.st_atime = st[13] % Int
    buf.st_mtime = st[15] % Int
    return 0
end

stat_words_unx()::Vector{UInt64} =
    zeros(UInt64, cld(Int(@ccall jl_sizeof_stat()::Int32), 8))

# ORIGINAL: nameToFN() is NULL for a name the locale cannot write. The C hands that NULL to the system call, which
# answers -1 with EFAULT ("Bad address"); a Cstring cannot be made of `nothing`.
function _efault()::Int
    Libc.errno(Libc.EFAULT)
    return -1
end

# PORT: unix.h STAT_FUNC
function STAT_FUNC(fn::Union{Nothing, String}, buf::STAT_TYPE)::Int
    fn === nothing && return _efault()
    st = stat_words_unx()
    rc = @ccall jl_stat(fn::Cstring, st::Ptr{UInt64})::Int32
    return fill_stat_unx(buf, rc, st)
end

# PORT: unix.h FSTAT_FUNC
function FSTAT_FUNC(fd::Int, buf::STAT_TYPE)::Int
    st = stat_words_unx()
    rc = @ccall jl_fstat(RawFD(fd)::RawFD, st::Ptr{UInt64})::Int32
    return fill_stat_unx(buf, rc, st)
end

# ORIGINAL: access(), chdir(), mkdir(), rmdir() and getcwd() (on Windows the functions uxnt.h puts in their place).
@static if Sys.iswindows()
    access_unx(fn::Union{Nothing, String}, m::Int)::Int =
        fn === nothing ? _efault() : _xos_access(fn, m)
    chdir_unx(fn::Union{Nothing, String})::Int =
        fn === nothing ? _efault() : _xos_chdir(fn)
    mkdir_unx(fn::Union{Nothing, String}, mode::Int)::Int =
        fn === nothing ? _efault() : _xos_mkdir(fn, mode)
    rmdir_unx(fn::Union{Nothing, String})::Int =
        fn === nothing ? _efault() : _xos_rmdir(fn)
    getcwd_unx(size::Int)::Union{Nothing, String} = _xos_getcwd(size)
else
    access_unx(fn::Union{Nothing, String}, m::Int)::Int =
        fn === nothing ? _efault() : Int(@ccall access(fn::Cstring, m::Cint)::Cint)
    chdir_unx(fn::Union{Nothing, String})::Int =
        fn === nothing ? _efault() : Int(@ccall chdir(fn::Cstring)::Cint)
    mkdir_unx(fn::Union{Nothing, String}, mode::Int)::Int =
        if fn === nothing
            _efault()
        else
            Int(@ccall mkdir(fn::Cstring, mode::Base.Cmode_t)::Cint)
        end
    rmdir_unx(fn::Union{Nothing, String})::Int =
        fn === nothing ? _efault() : Int(@ccall rmdir(fn::Cstring)::Cint)
    function getcwd_unx(size::Int)::Union{Nothing, String}
        buf = zeros(UInt8, size)
        rc = @ccall getcwd(buf::Ptr{UInt8}, size::Csize_t)::Ptr{UInt8}
        return rc == C_NULL ? nothing : GC.@preserve buf unsafe_string(pointer(buf))
    end
end

# ORIGINAL: opendir(), readdir() and closedir() in one: the names of the directory with `.` and `..`, which Julia leaves out;
# `nothing` and the errno when it cannot be opened. (Every caller sorts the names.)
function opendir_unx(fn::String)::Union{Nothing, Vector{String}}
    return try
        String[".", "..", readdir(fn; sort=false)...]
    catch e
        e isa Base.IOError || rethrow()
        Libc.errno(-e.code)
        nothing
    end
end

# ORIGINAL: a `wchar_t *` is a Vector and a position from 1; the text ends at a 0 or at the end of the vector.
@inline wc_at_unx(s::Vector{Cwchar_t}, i::Int)::Int = i <= length(s) ? Int(s[i]) : EOS
function wcslen_unx(s::Vector{Cwchar_t})::Int
    n = 0
    while wc_at_unx(s, n + 1) != EOS
        n += 1
    end
    return n
end

# ── class directory ─────────────────────────────────────────────────────────────────────────────────────

"The changing statics of directory.c and of its functions."
mutable struct directory_state
    DirectoryStack::Union{Nothing, Chain}
    CWDdir::String                  # getWorkingDirectoryPce(): the last answer
    device::UInt64                  # ... and the directory it is of
    inode::UInt64
    fred::Union{Nothing, Name}      # expandFileNameW(): the last user
    fredLogin::Union{Nothing, Name} # ... and the home directory
    myhome::Union{Nothing, Name}
    directory_state() = new(nothing, "", 0, 0, nothing, nothing, nothing)
end
const S_directory = directory_state()

# PORT: directory.c MODIFIED_NOT_SET
const MODIFIED_NOT_SET = -1

# PORT: directory.c initialiseDirectory
@pce function initialiseDirectory(d::Directory, name::Name)::status
    path = Ref("")

    expanded = expandFileName(name)
    expanded === nothing && return FAIL

    ufn = nameToUTF8(expanded)
    if absolutePath(ufn, path, PATH_MAX) < 0
        return errorPce(d, NAME_representation, NAME_nameTooLong)
    end

    @assign d path UTF8ToName(path[])
    @assign d name UTF8ToName(baseName(ufn))
    d.modified = MODIFIED_NOT_SET

    return SUCCEED
end

# PORT: directory.c getConvertDirectory
@pce function getConvertDirectory(class::Class, name::Name)::Union{Nothing, Directory}
    return answerObject(GD.ClassDirectory, name)
end

# PORT: directory.c storeDirectory
@pce function storeDirectory(d::Directory, file::FileObj)::status
    return storeSlotsObject(d, file)
end

# PORT: directory.c loadDirectory
@pce function loadDirectory(d::Directory, fd::IOSTREAM, def::ClassDef)::status
    @TRY loadSlotsObject(d, fd, def)

    d.modified = MODIFIED_NOT_SET
    return SUCCEED
end

# PORT: directory.c existsDirectory
@pce function existsDirectory(d::Directory)::status
    @static if Sys.iswindows()
        return _xos_exists(nameToFN(d.path), _XOS_DIR)
    else
        buf = STAT_TYPE()

        if STAT_FUNC(nameToFN(d.path), buf) == -1 || (buf.st_mode & S_IFMT) != S_IFDIR
            return FAIL
        end

        return SUCCEED
    end
end

# PORT: directory.c makeDirectory
@pce function makeDirectory(d::Directory)::status
    if !existsDirectory(d)
        if mkdir_unx(nameToFN(d.path), Int(0o777)) != 0
            return errorPce(d, NAME_mkdir, getOsErrorPce(GD.PCE))
        end
    end

    return SUCCEED
end

# PORT: directory.c removeDirectory
@pce function removeDirectory(d::Directory)::status
    if rmdir_unx(nameToFN(d.path)) != 0
        err = Libc.errno()
        if existsDirectory(d)
            Libc.errno(err)             # C: a stat() that succeeds leaves errno alone
            return errorPce(d, NAME_rmdir, getOsErrorPce(GD.PCE))
        end
    end

    return SUCCEED
end

# PORT: directory.c cdDirectory
@pce function cdDirectory(d::Directory)::status
    if chdir_unx(nameToFN(d.path)) != 0
        return errorPce(d, NAME_chdir, d.path, getOsErrorPce(GD.PCE))
    end

    return SUCCEED
end

# PORT: directory.c pushDirectory
@pce function pushDirectory(d::Directory)::status
    @pceassert S_directory.DirectoryStack !== nothing
    cwd = getWorkingDirectoryPce(GD.PCE)
    cwd === nothing && return FAIL
    if cdDirectory(d)
        return prependChain(S_directory.DirectoryStack, cwd)
    end

    return FAIL
end

# PORT: directory.c popDirectory
@pce function popDirectory(d::Directory)::status
    if emptyChain(S_directory.DirectoryStack)
        return errorPce(d, NAME_stackEmpty)
    end

    path::Name = getHeadChain(S_directory.DirectoryStack)
    deleteHeadChain(S_directory.DirectoryStack)

    if chdir_unx(nameToFN(path)) != 0
        return errorPce(d, NAME_chdir, path, getOsErrorPce(GD.PCE))
    end

    return SUCCEED
end

# PORT: directory.c scanDirectory
@pce function scanDirectory(
    d::Directory, files::Chain, dirs::Chain, pattern::PceRegex, all::BoolObj
)::status
    if notDefault(pattern)
        if getFeatureClass(GD.ClassFile, NAME_caseSensitive) == OFF
            ignoreCaseRegex(pattern, ON)
        end
    end

    if files != dirs
        @TRY pushDirectory(d)
        dirp = opendir_unx(".")
        if dirp === nothing
            errorPce(d, NAME_readDirectory, getOsErrorPce(GD.PCE))
            popDirectory(d)
            return FAIL
        end

        for name in dirp
            @static if Sys.iswindows()
                isfile = () -> _xos_exists(name, _XOS_FILE) == true
                isdir = () -> _xos_exists(name, _XOS_DIR) == true
            else
                buf = STAT_TYPE()

                STAT_FUNC(name, buf) != 0 && continue
                isfile = () -> (buf.st_mode & S_IFMT) == S_IFREG
                isdir = () -> (buf.st_mode & S_IFMT) == S_IFDIR
            end

            if notNil(files) && isfile()
                if notDefault(pattern)
                    ca = CtoScratchCharArray(name)
                    # TBD: UNICODE
                    if !searchRegex(pattern, ca, DEFAULT, DEFAULT)
                        doneScratchCharArray(ca)
                        continue
                    end
                    doneScratchCharArray(ca)
                end

                all != ON && startswith(name, '.') && continue

                appendChain(files, FNToName(name))
            elseif notNil(dirs) && isdir()
                all != ON && startswith(name, '.') && continue

                appendChain(dirs, FNToName(name))
            end
        end
        popDirectory(d)

        notNil(dirs) && sortNamesChain(dirs, OFF)
        notNil(files) && sortNamesChain(files, OFF)
    elseif notNil(files)
        dirp = opendir_unx(nameToFN(d.path))
        dirp === nothing &&
            return errorPce(d, NAME_readDirectory, getOsErrorPce(GD.PCE))
        for name in dirp
            if notDefault(pattern)
                ca = CtoScratchCharArray(name)
                # TBD: UNICODE
                if !searchRegex(pattern, ca, DEFAULT, DEFAULT)
                    doneScratchCharArray(ca)
                    continue
                end
                doneScratchCharArray(ca)
            elseif all != ON && startswith(name, '.')
                continue
            end

            appendChain(files, FNToName(name))
        end

        sortNamesChain(files, OFF)
    end

    return SUCCEED
end

# PORT: directory.c getDirectoriesDirectory
@pce function getDirectoriesDirectory(
    d::Directory, pattern::PceRegex, all::BoolObj
)::Union{Nothing, Chain}
    dirs::Chain = answerObject(GD.ClassChain)

    scanDirectory(d, NIL, dirs, pattern, all) || return nothing

    return dirs
end

# PORT: directory.c getFilesDirectory
@pce function getFilesDirectory(
    d::Directory, pattern::PceRegex, all::BoolObj
)::Union{Nothing, Chain}
    files::Chain = answerObject(GD.ClassChain)

    scanDirectory(d, files, NIL, pattern, all) || return nothing

    return files
end

# PORT: directory.c getParentDirectory
@pce function getParentDirectory(d::Directory)::Union{Nothing, Directory}
    parent = Ref("")
    here = nameToFN(d.path)
    h = codeunits(here)
    at(i::Int) = i < length(h) ? Int(h[i + 1]) : EOS

    if IsDirSep(at(0)) && at(1) == EOS          # the root
        return nothing
    end
    @static if Sys.iswindows()                  # DOS root: <Drive>:[\/]
        if isletter(Char(at(0))) &&
            at(1) == Int(':') &&
            (at(2) == EOS || (IsDirSep(at(2)) && at(3) == EOS))
            return nothing
        end
    end

    if dirName(here, parent, PATH_MAX) !== nothing
        return answerObject(GD.ClassDirectory, FNToName(parent[]))
    end

    return nothing
end

# PORT: directory.c getRootsDirectory
@pce function getRootsDirectory(dir::Directory)::Union{Nothing, Chain}
    ch::Chain = answerObject(GD.ClassChain)
    @static if Sys.iswindows()
        buf = zeros(UInt8, PATH_MAX)

        if get_logical_drive_strings(PATH_MAX - 1, buf) != 0
            for s in split(String(buf), '\0'; keepempty=false)
                cnfn = _xos_canonical_filename(String(s), PATH_MAX)
                cnfn !== nothing && appendChain(ch, FNToName(cnfn))
            end
        end
    else
        appendChain(ch, CtoName("/"))
    end

    return ch
end

# PORT: directory.c getBaseNameDirectory
@pce function getBaseNameDirectory(d::Directory)::Union{Nothing, Name}
    return d.name
end

# PORT: directory.c getTimeDirectory
@pce function getTimeDirectory(d::Directory, which::Name)::Union{Nothing, Date}
    name = d.path

    @static if Sys.iswindows()
        t = Ref(0.0)
        id = which == NAME_modified ? XOS_TIME_MODIFIED : XOS_TIME_ACCESS

        if _xos_get_file_time(nameToFN(name), id, t) == 0
            return CtoDate(trunc(Int, t[]))
        end
    else
        buf = STAT_TYPE()

        isDefault(which) && (which = NAME_modified)

        if STAT_FUNC(nameToFN(name), buf) == 0
            if which == NAME_modified
                return CtoDate(buf.st_mtime)
            else
                return CtoDate(buf.st_atime)
            end
        end
    end

    errorPce(d, NAME_cannotStat, getOsErrorPce(GD.PCE))
    return nothing
end

# PORT: directory.c getFileNameDirectory
@pce function getFileNameDirectory(d::Directory, name::Name)::Union{Nothing, Name}
    fn = nameToUTF8(name)

    if isAbsolutePath(fn)
        return name
    else
        dfn = nameToUTF8(d.path)

        if !isempty(dfn) && !endswith(dfn, '/')
            dfn = dfn * "/"
        end

        return UTF8ToName(dfn * fn)
    end
end

# PORT: directory.c getFileDirectory
@pce function getFileDirectory(d::Directory, name::Name)::Union{Nothing, FileObj}
    return answerObject(GD.ClassFile, getFileNameDirectory(d, name))
end

# PORT: directory.c getDirectoryDirectory
@pce function getDirectoryDirectory(d::Directory, name::Name)::Union{Nothing, Directory}
    return answerObject(GD.ClassDirectory, getFileNameDirectory(d, name))
end

# PORT: directory.c sameDirectory
@pce function sameDirectory(d1::Directory, d2::Directory)::status
    return sameOsPath(strName(d1.path), strName(d2.path))
end

# PORT: directory.c accessDirectory
@pce function accessDirectory(d::Directory, mode::Name)::status
    if mode == NAME_read
        m = R_OK
    else # if mode == NAME_write
        m = W_OK
    end

    access_unx(nameToFN(d.path), m) == 0 && return SUCCEED

    return FAIL
end

# PORT: directory.c changedDirectory
@pce function changedDirectory(d::Directory)::status
    @static if Sys.iswindows()
        time = Ref(0.0)

        if _xos_get_file_time(nameToFN(d.path), XOS_TIME_MODIFIED, time) == 0
            t = trunc(Int, time[])
        else
            return SUCCEED
        end
    else
        buf = STAT_TYPE()

        if STAT_FUNC(nameToFN(d.path), buf) < 0
            return SUCCEED              # we signal non-extistence as changed
        end
        t = buf.st_mtime
    end

    if d.modified == MODIFIED_NOT_SET
        d.modified = t
        return FAIL
    end
    if t > d.modified
        d.modified = t
        return SUCCEED
    end

    return FAIL
end

# PORT: directory.c getPrintNameDirectory
@pce function getPrintNameDirectory(dir::Directory)::Union{Nothing, Name}
    return isName(dir.path) ? dir.path : dir.name
end

# ── class declaration ───────────────────────────────────────────────────────────────────────────────────

# PORT: directory.c T_scan as T_scan_directory
const T_scan_directory = [
    "files=chain*", "directories=chain*", "pattern=[regex]", "hidden_too=[bool]"
]
# PORT: directory.c T_patternADregexD_hidden_tooADboolD as T_patternADregexD_hidden_tooADboolD_directory
const T_patternADregexD_hidden_tooADboolD_directory = [
    "pattern=[regex]", "hidden_too=[bool]"
]

# PORT: directory.c var_directory
const var_directory = vardecl[
    IV(NAME_name, "name", IV_GET, NAME_name, "Name of the directory"),
    IV(NAME_path, "name", IV_GET, NAME_name, "Full path name"),
    IV(NAME_modified, "alien:long", IV_NONE, NAME_time, "Time stamp for ->changed")
]

# PORT: directory.c send_directory
const send_directory = senddecl[
    SM(NAME_initialise, 1, "path=name", initialiseDirectory, DEFAULT, "Create from name"),
    SM(
        NAME_scan, 4, T_scan_directory, scanDirectory,
        NAME_contents, "Get member files and directories"
    ),
    SM(NAME_make, 0, nothing, makeDirectory, NAME_edit, "Create the OS counterpart"),
    SM(NAME_remove, 0, nothing, removeDirectory, NAME_edit, "Delete the OS counterpart"),
    SM(
        NAME_access, 1, "{read,write}", accessDirectory,
        NAME_test, "Test if directory has access {read, write}"
    ),
    SM(NAME_exists, 0, nothing, existsDirectory, NAME_test, "Test if directory exists"),
    SM(
        NAME_same, 1, "directory=directory", sameDirectory,
        NAME_test, "Test if two paths refer to the same physical directory"
    ),
    SM(
        NAME_modified, 0, nothing, changedDirectory,
        NAME_time, "Succeed if directory has changed since last test"
    ),
    SM(
        NAME_cd, 0, nothing, cdDirectory,
        NAME_workingDirectory, "Change to this directory"
    ),
    SM(
        NAME_pop, 0, nothing, popDirectory,
        NAME_workingDirectory, "->cd back to old directory"
    ),
    SM(NAME_push, 0, nothing, pushDirectory, NAME_workingDirectory, "->cd until ->pop")
]

# PORT: directory.c get_directory
const get_directory = getdecl[
    GM(
        NAME_printName, 0, "text=char_array", nothing, getPrintNameDirectory,
        DEFAULT, "Equivalent to <-path"
    ),
    GM(
        NAME_directories, 2, "names=chain", T_patternADregexD_hidden_tooADboolD_directory,
        getDirectoriesDirectory,
        NAME_contents, "New chain with names of member directories"
    ),
    GM(
        NAME_directory, 1, "directory", "name", getDirectoryDirectory,
        NAME_contents, "New directory object with name in directory"
    ),
    GM(
        NAME_fileName, 1, "name", "name", getFileNameDirectory,
        NAME_contents, "Create path relative to directory"
    ),
    GM(
        NAME_file, 1, "file", "name", getFileDirectory,
        NAME_contents, "New file object with name in directory"
    ),
    GM(
        NAME_files, 2, "names=chain", T_patternADregexD_hidden_tooADboolD_directory,
        getFilesDirectory,
        NAME_contents, "New chain with names of member files"
    ),
    GM(
        NAME_convert, 1, "directory", "name", getConvertDirectory,
        NAME_conversion, "Convert directory name"
    ),
    GM(
        NAME_parent, 0, "directory", nothing, getParentDirectory,
        NAME_hierarchy, "New directory for parent directory"
    ),
    GM(
        NAME_baseName, 0, "name", nothing, getBaseNameDirectory,
        NAME_name, "Same as <-name, cf. `file <-base_name'"
    ),
    GM(
        NAME_roots, 0, "chain", nothing, getRootsDirectory,
        NAME_name, "Unix: chain(/), Win32: GetLogicalDriveNames()"
    ),
    GM(
        NAME_time, 1, "date=date", "which_time=[{modified,access}]", getTimeDirectory,
        NAME_time, "New date holding modification/access time"
    )
]

# PORT: directory.c rc_directory
const rc_directory = nothing

# PORT: directory.c directory_termnames
const directory_termnames = Name[NAME_name]

# PORT: directory.c directory_decls
const directory_decls = ClassDecl(
    var_directory, send_directory, get_directory, rc_directory, 1, directory_termnames
)

# PORT: directory.c makeClassDirectory
@pce function makeClassDirectory(class::Class)::status
    declareClass(class, directory_decls)
    setLoadStoreFunctionClass(class, SendFunc(loadDirectory), SendFunc(storeDirectory))

    S_directory.DirectoryStack = globalObject(NAME_directoryStack, GD.ClassChain)
    @DEBUG NAME_directory Cprintf(
        "DirectoryStack = %s\n", pp(S_directory.DirectoryStack)
    )

    return SUCCEED
end

# ── primitives ──────────────────────────────────────────────────────────────────────────────────────────

# PORT: directory.c canonicalisePath
"""
Removes `//`, `/./`, `/foo/../` and a last `/.` from the path, in place; the text ends at its 0. (Upstream: copied from
SWI-Prolog pl-os.c. It works on 8-bit characters, which is right for UTF-8: the bytes of `.` and `/` are unique there.)
"""
@pce function canonicalisePath(path::Vector{UInt8})::Vector{UInt8}
    out = 1
    in_ = 1
    osave = Int[]
    dot = UInt8('.')

    while IsDirSep(path[in_]) &&
          path[in_ + 1] == dot &&
          path[in_ + 2] == dot &&
          IsDirSep(path[in_ + 3])
        in_ += 3
    end
    while path[in_] == dot && path[in_ + 1] == UInt8('/')
        in_ += 2
    end
    if IsDirSep(path[in_])
        path[out] = UInt8('/')
        out += 1
    end
    @static if Sys.iswindows()          # O_HASSHARES
        if path[in_ + 1] == UInt8('/')
            in_ += 1
            path[out] = UInt8('/')
            out += 1
        end
    end
    push!(osave, out)

    while path[in_] != EOS
        if IsDirSep(path[in_])
            @label again
            if path[in_] != EOS
                while IsDirSep(path[in_ + 1])           # delete multiple /
                    in_ += 1
                end
                if path[in_ + 1] == dot
                    if IsDirSep(path[in_ + 2])          # delete /./
                        in_ += 2
                        @goto again
                    end
                    if path[in_ + 2] == EOS             # delete trailing /.
                        path[out] = EOS
                        return path
                    end
                    if path[in_ + 2] == dot &&          # delete /foo/../
                        (IsDirSep(path[in_ + 3]) || path[in_ + 3] == EOS) &&
                        !isempty(osave)
                        out = pop!(osave)
                        in_ += 3
                        @goto again
                    end
                end
            end
            path[in_] != EOS && (in_ += 1)
            if out > 1 && !IsDirSep(path[out - 1])
                path[out] = UInt8('/')
                out += 1
            end
            push!(osave, out)
        else
            path[out] = path[in_]
            out += 1
            in_ += 1
        end
    end
    path[out] = path[in_]

    return path
end

# PORT: directory.c dirName
"The directory part of `f`, stored in `dir` (C: `char *dir`, `dirlen` bytes) and returned; `nothing` for NULL."
@pce function dirName(
    f::Union{Nothing, String}, dir::Ref{String}, dirlen::Int
)::Union{Nothing, String}
    if f !== nothing
        s = codeunits(f)
        base = 0
        for p in 0:(length(s) - 1)
            if s[p + 1] == UInt8('/') && p + 1 < length(s)
                base = p
            end
        end
        if base == 0
            dir[] = startswith(f, '/') ? "/" : "."
        else
            dir[] = String(s[1:base])
        end

        @static if Sys.iswindows()
            if ncodeunits(dir[]) == 2 && isletter(dir[][1]) && dir[][2] == ':'
                dir[] = dir[] * "/"
            end
        end

        return dir[]
    end

    return nothing
end

# PORT: directory.c baseName
"The last part of `f`, without the `/` at its end; `nothing` for NULL."
@pce function baseName(f::Union{Nothing, String})::Union{Nothing, String}
    if f !== nothing
        s = codeunits(f)
        at(i::Int) = i < length(s) ? Int(s[i + 1]) : EOS
        base = 0
        for i in 0:(length(s) - 1)
            if IsDirSep(at(i)) && !IsDirSep(at(i + 1)) && at(i + 1) != EOS
                base = i + 1
            end
        end

        len = length(s) - base
        while len > 0 && at(base + len - 1) == Int('/')
            len -= 1
        end

        return String(s[(base + 1):(base + len)])
    end

    return nothing
end

# PORT: directory.c getWorkingDirectoryPce
@pce function getWorkingDirectoryPce(pce::Pce)::Union{Nothing, Name}
    S = S_directory
    @static if Sys.isunix()
        buf = STAT_TYPE()

        if STAT_FUNC(".", buf) != 0
            errorPce(CtoName("."), NAME_cannotStat)
            return nothing
        end
        known = !isempty(S.CWDdir) && buf.st_ino == S.inode && buf.st_dev == S.device
    else
        known = false
    end

    if !known
        cwd = getcwd_unx(PATH_MAX)
        if cwd === nothing
            errorPce(CtoName("."), NAME_ioError, getOsErrorPce(GD.PCE))
            return nothing
        end
        S.CWDdir = cwd

        @static if Sys.isunix()
            S.inode = buf.st_ino
            S.device = buf.st_dev
        end
    end

    return FNToName(S.CWDdir)
end

# PORT: directory.c isAbsolutePath
"Whether the path `p` (UTF-8) is absolute."
@pce function isAbsolutePath(p::String)::Bool
    @static if Sys.iswindows()
        return _xos_is_absolute_filename(p)
    else
        return !isempty(p) && (IsDirSep(codeunit(p, 1)) || codeunit(p, 1) == UInt8('~'))
    end
end

# PORT: directory.c isRelativePath
isRelativePath(p::String)::Bool = startswith(p, '.')

# PORT: directory.c absolutePath
"""
Convert a filename in UTF-8 to an absolute and canonical path in UTF-8 notation: stored in `path` (C: `char *path`, `buflen`
bytes), its length returned, or -1.
"""
@pce function absolutePath(
    file::Union{Nothing, String}, path::Ref{String}, buflen::Int
)::Int
    file === nothing && return -1               # propagate error

    if !isAbsolutePath(file)
        cwd = getWorkingDirectoryPce(GD.PCE)
        cwd === nothing && return -1
        ucwd = charArrayToUTF8(cwd)

        if sizeof(ucwd) + sizeof(file) + 2 >= buflen
            Libc.errno(Libc.ENAMETOOLONG)
            return -1
        end
        s = ucwd * "/" * file
    elseif sizeof(file) + 1 > buflen
        Libc.errno(Libc.ENAMETOOLONG)
        return -1
    else
        s = file
    end

    buf = canonicalisePath(UInt8[codeunits(s); 0x00])
    path[] = String(buf[1:(findfirst(==(0x00), buf)::Int - 1)])

    return sizeof(path[])
end

# ── ~ and $ expansion ───────────────────────────────────────────────────────────────────────────────────

# PORT: directory.c USERNAME_MAX
const USERNAME_MAX = 20

# ORIGINAL: C's `wint_t`.
const Cwint_t = if Sys.iswindows()
    Cushort
elseif Sys.isapple()
    Cint
else
    Cuint
end

# PORT: directory.c takeWord
"The length of the word (letters, digits and `_`) at position `i` of `s`."
@pce function takeWord(s::Vector{Cwchar_t}, i::Int)::Int
    n = 0

    while true
        c = wc_at_unx(s, i + n)
        c != EOS && ((@ccall iswalnum(c::Cwint_t)::Cint) != 0 || c == Int('_')) || break
        n += 1
    end

    return n
end

# PORT: directory.c GETENV
@pce function GETENV(var::Vector{Cwchar_t}, len::Int)::Union{Nothing, Vector{Cwchar_t}}
    val = getEnvironmentVariablePce(GD.PCE, WCToName(var, len))

    return val !== nothing ? charArrayToWC(val, nothing) : nothing
end

# ORIGINAL: `getpwnam(user)->pw_dir`: the word after pw_name, pw_passwd, pw_uid, pw_gid (on the BSDs also pw_change and pw_class)
# and pw_gecos. `nothing`: no such user.
function getpwnam_dir_unx(user::String)::Union{Nothing, String}
    @static if Sys.iswindows()
        return nothing
    else
        pwent = @ccall getpwnam(user::Cstring)::Ptr{Cvoid}
        pwent == C_NULL && return nothing
        return unsafe_string(unsafe_load(Ptr{Cstring}(pwent + (Sys.isbsd() ? 48 : 32))))
    end
end

# PORT: directory.c EXPAND_FAIL as expand_fail
# SYNC 11.0.4: 9bb732d86
"`return expand_fail(problem, msg)` is C's EXPAND_FAIL(msg)."
function expand_fail(problem::Union{Nothing, Ref{Union{Nothing, Name}}}, msg::String)::Int
    problem !== nothing && (problem[] = CtoName(msg))
    return -1
end

# PORT: directory.c expandFileNameW
"""
Expands `~`, `~user` and `\$variable` of `pattern` into `bin`, which has room for `binlen` characters, and returns the
length, or -1, after which `problem[]`, if `problem` is not `nothing`, holds the reason.
"""
# SYNC 11.0.4: 9bb732d86
@pce function expandFileNameW(
    pattern::Vector{Cwchar_t}, bin::Vector{Cwchar_t}, binlen::Int,
    problem::Union{Nothing, Ref{Union{Nothing, Name}}}
)::Int
    expanded = 0                                # characters in bin
    size = 0
    p = 1                                       # position in pattern

    binlen -= 1                                 # space for EOS

    if wc_at_unx(pattern, p) == Int('~')
        p += 1
        s = p                                   # after ~

        l = takeWord(pattern, s)
        if l > USERNAME_MAX
            return expand_fail(problem, "User name too long")
        end
        if wc_at_unx(pattern, s + l) != EOS && !IsDirSep(wc_at_unx(pattern, s + l))
            @goto nouser                        # ~shhs[^/]
        end
        p = s + l

        if l == 0                               # ~/bla
            if S_directory.myhome === nothing
                @static if Sys.iswindows()
                    S_directory.myhome = UTF8ToName(_xos_home())
                else
                    S_directory.myhome = getEnvironmentVariablePce(GD.PCE, CtoName("HOME"))
                end
                if S_directory.myhome === nothing
                    S_directory.myhome = CtoName("/")
                end
            end

            value = charArrayToWC(S_directory.myhome, nothing)
        else                                    # ~fred
            user::Name = WCToName(pattern[s:(s + l - 1)], l)

            if S_directory.fred != user
                pw_dir = getpwnam_dir_unx(charArrayToMB(user))
                if pw_dir === nothing
                    return expand_fail(problem, "Unknown user")
                end
                S_directory.fred = user
                S_directory.fredLogin = MBToName(pw_dir)
            end
            value = charArrayToWC(S_directory.fredLogin, nothing)
        end

        l = wcslen_unx(value)
        size += l
        if size >= binlen
            return expand_fail(problem, "Name too long")
        end
        copyto!(bin, expanded + 1, value, 1, l)
        expanded += l

        # avoid ~/ --> //
        if expanded > 0 && IsDirSep(bin[expanded]) && IsDirSep(wc_at_unx(pattern, p))
            p += 1
        end
    end

    @label nouser
    while true
        c = wc_at_unx(pattern, p)
        p += 1
        c == EOS && break
        if c == Int('$')
            varlen = takeWord(pattern, p)

            if varlen > 0
                val = GETENV(pattern[p:(p + varlen - 1)], varlen)

                if val === nothing
                    return expand_fail(problem, "Unknown variable")
                end
                l = wcslen_unx(val)
                size += l
                if size >= binlen
                    Libc.errno(Libc.ENAMETOOLONG)
                    return expand_fail(problem, "Name too long")
                end
                copyto!(bin, expanded + 1, val, 1, l)
                expanded += l

                p += varlen
                continue
            end
        end
        size += 1
        if size >= binlen
            Libc.errno(Libc.ENAMETOOLONG)
            return expand_fail(problem, "Name too long")
        end
        expanded += 1
        bin[expanded] = c
    end

    bin[expanded + 1] = EOS

    return expanded
end
