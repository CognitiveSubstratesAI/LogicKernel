# UPSTREAM: swipl-devel packages/xpce/src/unx/file.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class file. The streams are LogicKernel's (h/stream.jl): its Sopen_iri_or_file, Sopen_pipe and Sfdopen answer
# `(stream, errno)`, and the errno is put back where C leaves it.

# ORIGINAL (a definition of this file): open(), read(), write(), close(), remove() and rename(), which file.c, process.c and socket.c share. The last
# failure is in `Libc.errno()`.
const O_RDONLY = Int(Base.Filesystem.JL_O_RDONLY)
const O_WRONLY = Int(Base.Filesystem.JL_O_WRONLY)
const O_RDWR = Int(Base.Filesystem.JL_O_RDWR)
const O_CREAT = Int(Base.Filesystem.JL_O_CREAT)
const O_TRUNC = Int(Base.Filesystem.JL_O_TRUNC)
@static if Sys.iswindows()
    const O_BINARY = 0x8000 % Int
    open_unx(fn::Union{Nothing, String}, access::Int, mode::Int)::Int =
        fn === nothing ? _efault() : _xos_open(fn, access, mode)
    read_unx(fd::Int, buf::Vector{UInt8}, n::Int)::Int =
        Int(@ccall _read(fd::Cint, buf::Ptr{UInt8}, n::Cuint)::Cint)
    write_unx(fd::Int, buf::Vector{UInt8}, from::Int, n::Int)::Int =
        Int(@ccall _write(fd::Cint, pointer(buf, from)::Ptr{UInt8}, n::Cuint)::Cint)
    close_unx(fd::Int)::Int = Int(@ccall _close(fd::Cint)::Cint)
    remove_unx(fn::Union{Nothing, String})::Int =
        fn === nothing ? _efault() : _xos_remove(fn)
    rename_unx(old::Union{Nothing, String}, new::Union{Nothing, String})::Int =
        old === nothing || new === nothing ? _efault() : _xos_rename(old, new)
else
    # PORT: file.c O_BINARY
    const O_BINARY = 0
    open_unx(fn::Union{Nothing, String}, access::Int, mode::Int)::Int =
        if fn === nothing
            _efault()
        else
            Int(@ccall open(fn::Cstring, access::Cint; mode::Cuint)::Cint)
        end
    read_unx(fd::Int, buf::Vector{UInt8}, n::Int)::Int =
        Int(@ccall read(fd::Cint, buf::Ptr{UInt8}, n::Csize_t)::Cssize_t)
    write_unx(fd::Int, buf::Vector{UInt8}, from::Int, n::Int)::Int = GC.@preserve buf Int(
        @ccall write(fd::Cint, pointer(buf, from)::Ptr{UInt8}, n::Csize_t)::Cssize_t
    )
    close_unx(fd::Int)::Int = Int(@ccall close(fd::Cint)::Cint)
    remove_unx(fn::Union{Nothing, String})::Int =
        fn === nothing ? _efault() : Int(@ccall remove(fn::Cstring)::Cint)
    rename_unx(old::Union{Nothing, String}, new::Union{Nothing, String})::Int =
        if old === nothing || new === nothing
            _efault()
        else
            Int(@ccall rename(old::Cstring, new::Cstring)::Cint)
        end
end

"The changing statics of file.c."
mutable struct file_state
    FileFilters::Union{Nothing, Sheet}
    file_state() = new(nothing)
end
const S_file = file_state()

# PORT: file.c initialiseFile
@pce function initialiseFile(f::FileObj, name::Name, encoding::Name)::status
    initialiseSourceSink(f)

    isDefault(encoding) && (encoding = NAME_text)

    @assign f status NAME_closed
    @assign f bom DEFAULT
    @assign f path DEFAULT
    @static if Sys.iswindows()
        @assign f newline_mode NAME_dos
    else
        @assign f newline_mode NAME_posix
    end
    f.fd = nothing

    kindFile(f, encoding)

    if isDefault(name)                          # HAVE_MKSTEMP
        s = get(ENV, "TMPDIR", nothing)
        if s !== nothing && sizeof(s) < 100 - 13
            namebuf = s * "/xpce-XXXXXX"
        else
            namebuf = "/tmp/xpce-XXXXXX"
        end

        buf = UInt8[codeunits(namebuf); 0x00]
        fileno = Int(@ccall mkstemp(buf::Ptr{UInt8})::Cint)
        if fileno < 0
            return errorPce(f, NAME_openFile, NAME_write, getOsErrorPce(GD.PCE))
        end
        fd, err = Sfdopen(fileno, "w")
        f.fd = fd
        if fd === nothing
            close_unx(fileno)
            Libc.errno(err)
            return errorPce(f, NAME_openFile, NAME_write, getOsErrorPce(GD.PCE))
        end

        name = CtoName(String(buf[1:(end - 1)]))
        @assign f status NAME_tmpWrite
    end

    fn = expandFileName(name)
    if fn !== nothing
        @assign f name fn
        return SUCCEED
    else
        return FAIL
    end
end

# PORT: file.c expandFileName
# SYNC 11.0.4: 9bb732d86
@pce function expandFileName(in_::Name)::Union{Nothing, Name}
    expanded = zeros(Cwchar_t, PATH_MAX)

    problem = Ref{Union{Nothing, Name}}(nothing)

    len = expandFileNameW(nameToWC(in_, nothing), expanded, PATH_MAX, problem)
    if len > 0
        @static if Sys.iswindows()
            lng = _xos_long_file_nameW(expanded[1:len], PATH_MAX)
            buf = lng === nothing ? nothing : _xos_canonical_filenameW(lng, PATH_MAX)
            if buf !== nothing
                return UTF8ToName(buf)
            else
                errorPce(in_, NAME_representation, NAME_nameTooLong)
                return nothing
            end
        else
            return WCToName(expanded[1:len], len)
        end
    end

    problem[] !== nothing && errorPce(in_, NAME_cannotExpand, problem[])
    return nothing
end

# PORT: file.c kindFile
@pce function kindFile(f::FileObj, encoding::Name)::status
    f.status != NAME_closed && return errorPce(f, NAME_noChangeAfterOpen)

    if encoding == NAME_text
        if !isName(f.encoding)
            @assign f encoding getClassVariableValueObject(f, NAME_encoding)
        end
        @assign f kind NAME_text
    elseif encoding == NAME_binary || encoding == NAME_octet
        @assign f kind NAME_binary
        @assign f encoding NAME_octet
    else
        @assign f encoding encoding
        @assign f kind NAME_text
    end

    return SUCCEED
end

# PORT: file.c getOsNameFile
@pce function getOsNameFile(f::FileObj)::Union{Nothing, Name}
    notDefault(f.path) && return f.path

    return f.name
end

# PORT: file.c unlinkFile
@pce function unlinkFile(f::FileObj)::status
    return closeFile(f)
end

# PORT: file.c storeFile
@pce function storeFile(f::FileObj, file::FileObj)::status
    return storeSlotsObject(f, file)
end

# PORT: file.c loadFile
@pce function loadFile(f::FileObj, fd::IOSTREAM, def::ClassDef)::status
    @TRY loadSlotsObject(f, fd, def)            # reopen?

    isNil(f.path) && @assign f path DEFAULT     # backward compatibility load
    isName(f.kind) || @assign f kind NAME_binary # same
    if !isName(f.encoding)
        @assign f encoding (f.kind == NAME_binary ? NAME_octet : NAME_text)
    end
    if !isDefault(f.bom) && !isBoolean(f.bom)
        @assign f bom DEFAULT
    end
    if !isName(f.newline_mode)
        @static if Sys.iswindows()
            @assign f newline_mode NAME_dos
        else
            @assign f newline_mode NAME_posix
        end
    end
    @assign f status NAME_closed
    f.fd = nothing

    return SUCCEED
end

# PORT: file.c getConvertFile
@pce function getConvertFile(class::Class, name::Name)::Union{Nothing, FileObj}
    return answerObject(GD.ClassFile, name)
end

# PORT: file.c closeFile
@pce function closeFile(f::FileObj)::status
    if f.fd !== nothing                         # <-status may not be initialised
        rval = checkErrorFile(f)                # if ->initialise failed

        Sclose(f.fd)
        f.fd = nothing
        @assign f status NAME_closed

        return rval
    end

    return SUCCEED
end

# PORT: file.c existsFile
@pce function existsFile(f::FileObj, mustbefile::BoolObj)::status
    fn = nameToFN(f.name)

    @static if Sys.iswindows()
        flag = mustbefile == OFF ? 0 : _XOS_FILE
        return _xos_exists(fn, flag)
    else
        buf = STAT_TYPE()
        # only md/md-windows.h defines HAVE_ACCESS, and Windows takes the branch above: C asks access() for OFF nowhere
        STAT_FUNC(fn, buf) == -1 && return FAIL
        if mustbefile != OFF && (buf.st_mode & S_IFMT) != S_IFREG
            return FAIL
        end
        return SUCCEED
    end
end

# PORT: file.c sameOsPath
@pce function sameOsPath(s1::String, s2::String)::status
    s1 == s2 && return SUCCEED

    @static if Sys.iswindows()
        return _xos_same_file(s1, s2)
    else
        buf1 = STAT_TYPE()
        buf2 = STAT_TYPE()

        if STAT_FUNC(s1, buf1) == 0 &&
            STAT_FUNC(s2, buf2) == 0 &&
            buf1.st_ino == buf2.st_ino &&
            buf1.st_dev == buf2.st_dev
            return SUCCEED
        end

        return FAIL
    end
end

# PORT: file.c sameFile
@pce function sameFile(f1::FileObj, f2::FileObj)::status
    n1 = getOsNameFile(f1)
    n2 = getOsNameFile(f2)

    if n1 === nothing || n2 === nothing
        return FAIL
    end

    return sameOsPath(nameToFN(n1), nameToFN(n2))
end

# PORT: file.c absolutePathFile
@pce function absolutePathFile(f::FileObj)::status
    path = Ref("")

    if absolutePath(charArrayToUTF8(f.name), path, PATH_MAX) > 0
        @assign f path UTF8ToName(path[])
        return SUCCEED
    end

    return errorPce(f, NAME_representation, NAME_nameTooLong)
end

# PORT: file.c getAbsolutePathFile
@pce function getAbsolutePathFile(f::FileObj)::Union{Nothing, Name}
    path = Ref("")

    notDefault(f.path) && return f.path

    if absolutePath(charArrayToUTF8(f.name), path, PATH_MAX) > 0
        return UTF8ToName(path[])
    end

    errorPce(f, NAME_representation, NAME_nameTooLong)
    return nothing
end

# PORT: file.c isAbsoluteFile
@pce function isAbsoluteFile(f::FileObj)::status
    return isAbsolutePath(charArrayToUTF8(f.name))
end

# PORT: file.c CPBUFSIZE
const CPBUFSIZE = 4096

# PORT: file.c open_file
"The descriptor, or -1. (C: `mode` is a variable argument, given with O_CREAT.)"
function open_file(f::FileObj, access::Int, mode::Int=0)::Int
    fd = open_unx(nameToFN(f.name), access, mode)

    if fd < 0
        errorPce(
            f, NAME_openFile,
            (access & O_RDONLY) != 0 ? NAME_read : NAME_write,
            getOsErrorPce(GD.PCE)
        )
    end

    return fd
end

# PORT: file.c copyFile
@pce function copyFile(to::FileObj, from::FileObj)::status
    buf = Vector{UInt8}(undef, CPBUFSIZE)

    fdfrom = open_file(from, O_RDONLY | O_BINARY)
    fdfrom < 0 && return FAIL
    fdto = open_file(to, O_WRONLY | O_BINARY | O_CREAT | O_TRUNC, Int(0o666))
    if fdto < 0
        close_unx(fdfrom)
        return FAIL
    end

    rval = SUCCEED
    n = 0
    while (n = read_unx(fdfrom, buf, CPBUFSIZE)) > 0
        b = 1

        while n > 0
            n2 = write_unx(fdto, buf, b, n)
            if n2 < 0
                errorPce(to, NAME_ioError, getOsErrorPce(GD.PCE))
                rval = FAIL
                @goto out
            end
            b += n2
            n -= n2
        end
    end
    if n < 0
        errorPce(from, NAME_ioError, getOsErrorPce(GD.PCE))
        rval = FAIL
    else
        rval = SUCCEED
    end

    @label out
    close_unx(fdfrom)
    close_unx(fdto)

    return rval
end

# PORT: file.c backup_name
"`old` and `ext` in `bak` (C: `char *bak`, `len` bytes)."
@pce function backup_name(old::String, ext::String, bak::Ref{String}, len::Int)::status
    if sizeof(old) + sizeof(ext) + 1 < len
        bak[] = old * ext
        return SUCCEED
    else
        Libc.errno(Libc.ENAMETOOLONG)
        return FAIL
    end
end

# PORT: file.c getBackupFileNameFile
@pce function getBackupFileNameFile(f::FileObj, ext::Name)::Union{Nothing, Name}
    bak = Ref("")

    if backup_name(
        nameToUTF8(f.name), isDefault(ext) ? "~" : nameToUTF8(ext), bak, PATH_MAX * 2
    )
        return UTF8ToName(bak[])
    end

    errorPce(f, NAME_representation, NAME_nameTooLong)
    return nothing
end

# PORT: file.c backupFile
@pce function backupFile(f::FileObj, ext::Name)::status
    if existsFile(f, ON)
        newname::Union{Nothing, Name} = getPCE(f, NAME_backupFileName, ext)
        old = nameToFN(getOsNameFile(f))
        fdfrom = -1
        fdto = -1
        rval = FAIL

        newname === nothing && return FAIL      # or succeed?
        new_ = nameToFN(newname)

        if (fdfrom = open_unx(old, O_RDONLY, 0)) >= 0 &&
            (fdto = open_unx(new_, O_WRONLY | O_CREAT | O_TRUNC, Int(0o666))) >= 0
            buf = Vector{UInt8}(undef, CPBUFSIZE)
            n = 0

            while (n = read_unx(fdfrom, buf, CPBUFSIZE)) > 0
                if write_unx(fdto, buf, 1, n) != n
                    rval = FAIL
                    @goto out
                end
            end
            rval = n == 0 ? SUCCEED : FAIL
        end

        @label out
        if rval == FAIL
            errorPce(f, NAME_backupFile, newname, getOsErrorPce(GD.PCE))
        end

        fdfrom >= 0 && close_unx(fdfrom)
        fdto >= 0 && close_unx(fdto)

        return rval
    end

    return SUCCEED
end

# PORT: file.c accessFile
@pce function accessFile(f::FileObj, mode::Name)::status
    name = getOsNameFile(f)

    if name !== nothing
        if mode == NAME_read
            m = R_OK
        elseif mode == NAME_write || mode == NAME_append
            m = W_OK
        else # if mode == NAME_execute
            m = X_OK
        end

        access_unx(nameToFN(name), m) == 0 && return SUCCEED
    end

    return FAIL
end

# PORT: file.c getFilterFile
@pce function getFilterFile(f::FileObj)::Union{Nothing, Attribute}
    closeFile(f)

    @for_cell c S_file.FileFilters.attributes begin
        a = Attribute(c.value)
        extension = a.name

        if !isName(extension)
            errorPce(extension, NAME_unexpectedType, GD.TypeName)
            return nothing
        end

        fname = nameToFN(f.name)
        ext = nameToFN(extension)

        if sizeof(fname) + sizeof(ext) + 1 >= PATH_MAX
            errorPce(f, NAME_representation, NAME_nameTooLong)
            return nothing
        end

        path = fname * ext

        @static if Sys.iswindows()
            there = _xos_exists(path, _XOS_FILE)
        else
            buf = STAT_TYPE()
            there = STAT_FUNC(path, buf) == 0 && (buf.st_mode & S_IFMT) == S_IFREG
        end
        if there
            if !isName(a.value)
                errorPce(a.value, NAME_unexpectedType, GD.TypeName)
                return nothing
            end

            return a
        end
    end

    return nothing
end

# PORT: file.c doBOMFile
@pce function doBOMFile(f::FileObj)::status
    @pceassert f.fd !== nothing                 # must be open

    if f.kind == NAME_text
        if f.status == NAME_read
            if f.bom != OFF
                ScheckBOM(f.fd) < 0 && @goto error

                @assign f bom ((f.fd.flags & SIO_BOM) != 0 ? ON : OFF)
                if f.bom == ON
                    @assign f encoding encoding_to_name(f.fd.encoding)
                end
            end
        else                                    # write
            if f.bom == ON
                SwriteBOM(f.fd) < 0 && @goto error
            end
        end
    end

    return SUCCEED

    @label error
    reportErrorFile(f)
    closeFile(f)

    return FAIL
end

# PORT: file.c openFile
@pce function openFile(
    f::FileObj, mode::Name, filter::Name, extension::CharArray
)::status
    name = getOsNameFile(f)

    if f.status == NAME_tmpWrite
        if mode == NAME_write || mode == NAME_append
            @assign f status NAME_write
            return SUCCEED
        end
    end

    closeFile(f)

    name === nothing && return FAIL

    isDefault(filter) && (filter = f.filter)

    if isDefault(extension)
        path = CharArray(name)
    else
        path = CharArray(getAppendCharArray(name, extension))
    end

    if mode == NAME_write
        how = 'w'
    elseif mode == NAME_append
        how = 'a'
    else # read
        how = 'r'
    end
    b = f.kind == NAME_text ? "" : "b"

    if isNil(filter)
        fdmode = how * b
        @DEBUG NAME_file Cprintf(
            "Opening %s (%s) using mode %s\n", pp(f.name), pp(f), fdmode
        )
        fd, err = Sopen_iri_or_file(charArrayToFN(path), fdmode)
    else                                        # HAVE_POPEN
        fn = nameToFN(filter)
        pn = charArrayToFN(path)
        rn = if mode == NAME_read
            "<"
        elseif mode == NAME_write
            ">"
        else
            ">>"
        end

        how == 'a' && (how = 'w')

        cmd = "$fn $rn \"$pn\""
        if sizeof(cmd) < LINESIZE
            fd, err = Sopen_pipe(cmd, how * b)
        else
            return errorPce(f, NAME_representation, NAME_nameTooLong)
        end
    end
    f.fd = fd

    if fd === nothing
        Libc.errno(err)
        if isNil(filter) && mode == NAME_read && err == Libc.ENOENT
            a = getPCE(f, NAME_filter)
            if a !== nothing
                at = Attribute(a)
                if !isName(at.value) || !isName(at.name)
                    return FAIL
                end
                return openFile(f, mode, at.value, at.name)
            end
        end

        return errorPce(f, NAME_openFile, mode, getOsErrorPce(GD.PCE))
    end

    mode == NAME_append && (mode = NAME_write)
    @assign f status mode
    @assign f filter filter

    if mode == NAME_read
        doBOMFile(f) || return FAIL
        if !setStreamEncodingSourceSink(f, f.fd)
            closeFile(f)
            return FAIL
        end
    else
        if !setStreamEncodingSourceSink(f, f.fd)
            closeFile(f)
            return FAIL
        end

        if mode != NAME_append && !doBOMFile(f)
            return FAIL
        end
    end

    return SUCCEED
end

# PORT: file.c removeFile
@pce function removeFile(f::FileObj)::status
    name = getOsNameFile(f)

    closeFile(f)                                # Ok?

    remove_unx(nameToFN(name)) == 0 && return SUCCEED
    err = Libc.errno()
    if existsFile(f, OFF)
        Libc.errno(err)                         # C: a stat() that succeeds leaves errno alone
        return errorPce(f, NAME_removeFile, getOsErrorPce(GD.PCE))
    end

    return FAIL
end

# PORT: file.c nameFile
@pce function nameFile(f::FileObj, name::Name)::status
    ofn = getOsNameFile(f)
    nfn = expandFileName(name)

    nfn === nothing && return FAIL

    if existsFile(f, OFF)
        ofns = nameToFN(ofn)
        nfns = nameToFN(nfn)

        remove_unx(nfns)                        # HAVE_RENAME
        rval = rename_unx(ofns, nfns)

        if rval == 0
            @assign f name nfn
            return SUCCEED
        end

        return errorPce(f, NAME_renameFile, name, getOsErrorPce(GD.PCE))
    else
        @assign f name name
        return SUCCEED
    end
end

# PORT: file.c check_file
@pce function check_file(f::FileObj, mode::Name)::status
    if mode == f.status ||
        (mode == NAME_write && f.status == NAME_append) ||
        (mode == NAME_open && f.status != NAME_closed)
        return SUCCEED
    end

    return errorPce(f, NAME_notOpenFile, mode)
end

# PORT: file.c getIndexFile
@pce function getIndexFile(f::FileObj)::PceInt
    check_file(f, NAME_open) || return nothing

    return toInt(Stell(f.fd))
end

# PORT: file.c seekFile
@pce function seekFile(f::FileObj, index::PceInt, whence::Name)::status
    @TRY check_file(f, NAME_open)
    notNil(f.filter) && return errorPce(f, NAME_cannotSeekNonFile)

    isDefault(whence) && (whence = NAME_start)

    if Sseek(
        f.fd, valInt(index), if whence == NAME_start
            0
        elseif whence == NAME_here
            1
        else
            2
        end
    ) == -1
        return errorPce(f, NAME_seekFile, index, whence, getOsErrorPce(GD.PCE))
    end

    return SUCCEED
end

# PORT: file.c append_file
@pce function append_file(f::FileObj, str::PceString)::status
    @TRY check_file(f, NAME_write)

    if f.encoding == NAME_octet
        if isstrA(str)
            done = Sfwrite(str.s_textA, str.offset + 1, sizeof(charA), str.s_size, f.fd)
        else
            text = str.s_textW[(str.offset + 1):(str.offset + str.s_size)]
            done = Sfwrite(
                collect(reinterpret(UInt8, text)), 1, sizeof(charW), str.s_size, f.fd
            )
        end
        done != str.s_size && return reportErrorFile(f)
    else
        if isstrA(str)
            for i in 0:(str.s_size - 1)
                Sputcode(str_fetchA(str, i), f.fd) < 0 && return reportErrorFile(f)
            end
        else
            for i in 0:(str.s_size - 1)
                Sputcode(str_fetchW(str, i), f.fd) < 0 && return reportErrorFile(f)
            end
        end
    end

    return SUCCEED
end

# PORT: file.c newlineFile
@pce function newlineFile(f::FileObj)::status
    return append_file(f, str_nl(nothing))      # only ASCII
end

# PORT: file.c appendFile
@pce function appendFile(f::FileObj, str::CharArray)::status
    return append_file(f, str.data)
end

# PORT: file.c formatFile
@pce function formatFile(
    f::FileObj, fmt::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::status
    s = PceString()

    @TRY str_writefv(s, fmt, argc, argv)
    append_file(f, s)
    str_unalloc(s)

    return SUCCEED
end

# PORT: file.c flushFile
@pce function flushFile(f::FileObj)::status
    f.fd !== nothing && Sflush(f.fd)

    return SUCCEED
end

# PORT: file.c statFile
@pce function statFile(f::FileObj, buf::STAT_TYPE)::Int
    if f.fd !== nothing && (fno = Sfileno(f.fd)) >= 0
        return FSTAT_FUNC(fno, buf)
    else
        name = getOsNameFile(f)

        return STAT_FUNC(nameToFN(name), buf)
    end
end

# PORT: file.c getSizeFile
@pce function getSizeFile(f::FileObj)::PceInt
    if f.fd !== nothing
        size = Ssize(f.fd)
        size != -1 && return toInt(size)
    else
        @static if Sys.iswindows()
            usize = Ref(UInt64(0))
            name = getOsNameFile(f)

            _xos_file_size(nameToFN(name), usize) == 0 && return toInt(usize[])
        else
            buf = STAT_TYPE()

            statFile(f, buf) == 0 && return toInt(buf.st_size)
        end
    end

    errorPce(f, NAME_cannotStat, getOsErrorPce(GD.PCE))
    return nothing
end

# PORT: file.c getTimeFile
@pce function getTimeFile(f::FileObj, which::Name)::Union{Nothing, Date}
    isDefault(which) && (which = NAME_modified)

    @static if Sys.iswindows()
        name = getOsNameFile(f)
        t = Ref(0.0)
        id = which == NAME_modified ? XOS_TIME_MODIFIED : XOS_TIME_ACCESS

        if _xos_get_file_time(nameToFN(name), id, t) == 0
            return CtoDate(trunc(Int, t[]))
        end
    else
        buf = STAT_TYPE()

        if statFile(f, buf) == 0
            if which == NAME_modified
                return CtoDate(buf.st_mtime)
            else
                return CtoDate(buf.st_atime)
            end
        end
    end
    errorPce(f, NAME_cannotStat, getOsErrorPce(GD.PCE))
    return nothing
end

# PORT: file.c getBaseNameFile
@pce function getBaseNameFile(f::FileObj)::Union{Nothing, Name}
    ufn = nameToUTF8(f.name)

    return UTF8ToName(baseName(ufn))
end

# PORT: file.c getDirectoryNameFile
@pce function getDirectoryNameFile(f::FileObj)::Union{Nothing, Name}
    dir = Ref("")

    dirName(nameToUTF8(getOsNameFile(f)), dir, PATH_MAX)

    return UTF8ToName(dir[])
end

# PORT: file.c getReadLineFile
@pce function getReadLineFile(f::FileObj)::Union{Nothing, StringObj}
    tmp = tmp_string()

    check_file(f, NAME_read) || return nothing

    str_tmp_init(tmp)

    while true
        c = Sgetcode(f.fd)

        if c == -1                              # EOF
            tmp.s.s_size == 0 && return nothing
            break
        end

        str_tmp_put(tmp, c)
        c == Int('\n') && break
    end

    rval = StringToString(tmp.s)
    str_tmp_done(tmp)

    return rval
end

# PORT: file.c getReadFile
@pce function getReadFile(f::FileObj, n::PceInt)::Union{Nothing, StringObj}
    check_file(f, NAME_read) || return nothing
    if isDefault(n)
        here = getIndexFile(f)
        len = getSizeFile(f)

        if here === nothing || len === nothing
            return nothing
        end
        n = sub(len, here)
    end

    usize = valInt(n) % UInt                    # size_t
    if usize > STR_MAX_SIZE
        errorPce(f, NAME_stringTooLong, toInt(usize))
        return nothing
    end
    size = Int(usize)

    if f.encoding == NAME_octet
        s::StringObj = answerObject(GD.ClassString)
        str_unalloc(s.data)
        str_inithdr(s.data, false)
        s.data.s_size = size
        str_alloc(s.data)

        m = Sfread(s.data.s_textA, 1, size, f.fd)
        if m != size
            deleteString(s, toInt(m), DEFAULT)  # TBD: error?
        end
        return s
    else
        tmp = tmp_string()

        str_tmp_init(tmp)
        while tmp.s.s_size < size
            c = Sgetcode(f.fd)
            c == -1 && break                    # EOF
            str_tmp_put(tmp, c)
        end
        if !checkErrorFile(f)
            str_tmp_done(tmp)
            return nothing
        end
        rval = StringToString(tmp.s)
        str_tmp_done(tmp)
        return rval
    end
end

# PORT: file.c getCharacterFile
@pce function getCharacterFile(f::FileObj)::PceInt
    check_file(f, NAME_read) || return nothing
    Sfeof(f.fd) != 0 && return nothing
    chr = Sgetcode(f.fd)

    return toInt(chr)
end

# ── save/load support ───────────────────────────────────────────────────────────────────────────────────

# PORT: file.c reportErrorFile
@pce function reportErrorFile(f::FileObj)::status
    errorPce(f, NAME_ioError, getOsErrorPce(GD.PCE))
    return FAIL
end

# PORT: file.c checkErrorFile
@pce function checkErrorFile(f::FileObj)::status
    f.fd === nothing && return SUCCEED

    Sferror(f.fd) != 0 && return reportErrorFile(f)

    return SUCCEED
end

# PORT: file.c storeCharFile
@pce function storeCharFile(f::FileObj, c::Int)::status
    if f.encoding == NAME_octet
        Sputc(c, f.fd)
    else
        Sputcode(c, f.fd)
    end

    return checkErrorFile(f)
end

# PORT: file.c putstdw
"Writes `w`, the most significant byte first."
@pce function putstdw(w::UInt32, fd::IOSTREAM)::Nothing
    Sputw(hton(w) % Int32, fd)
end

# PORT: file.c storeWordFile
"""
Stores the 32 bits of `w` (C: an integer passed as `Any`). TODO (upstream's): using (eventually) Sputw(), this can only deal
with 32 bits. A real solution would be to change the save/load version and adjust the save format.
"""
@pce function storeWordFile(f::FileObj, w::Int)::status
    iw = w % UInt32
    @pceassert Int(iw % Int32) == w

    putstdw(iw, f.fd)

    return checkErrorFile(f)
end

# PORT: file.c double_byte_order as double_byte_order_file
const double_byte_order_file =
    ENDIAN_BOM == 0x04030201 ? (0, 1, 2, 3, 4, 5, 6, 7) : (7, 6, 5, 4, 3, 2, 1, 0)

# PORT: file.c BYTES_PER_DOUBLE as BYTES_PER_DOUBLE_file
const BYTES_PER_DOUBLE_file = length(double_byte_order_file)

# PORT: file.c storeDoubleFile
@pce function storeDoubleFile(file::FileObj, f::Float64)::status
    cl = reinterpret(NTuple{8, UInt8}, f)

    for i in 1:BYTES_PER_DOUBLE_file
        Sputc(Int(cl[double_byte_order_file[i] + 1]), file.fd)
    end

    return checkErrorFile(file)
end

# PORT: file.c storeStringFile
"""
Stores a string to a file. For compatibility reasons the format is somewhat strange. If the string is 8-bit, it is stored as
length followed by the character data. Otherwise it is stored as NEGATIVE length followed by a sequence of UTF-8 character
codes. A string that is wide but need not be is saved as if it is an ISO Latin-1 string.
"""
@pce function storeStringFile(f::FileObj, s::PceString)::status
    if isstrA(s)
        @TRY storeWordFile(f, s.s_size)
        Sfwrite(s.s_textA, s.offset + 1, 1, s.s_size, f.fd)

        @DEBUG NAME_save Cprintf("Saved ISO string, %ld chars\n", s.s_size)
    elseif !str_iswide(s)
        @TRY storeWordFile(f, s.s_size)
        for i in 0:(s.s_size - 1)
            Sputc(str_fetchW(s, i), f.fd) < 0 && return checkErrorFile(f)
        end

        @DEBUG NAME_save Cprintf("Saved converted ISO string, %ld chars\n", s.s_size)
    else
        @TRY storeWordFile(f, -s.s_size)
        oenc = f.fd.encoding
        f.fd.encoding = ENC_UTF8
        for i in 0:(s.s_size - 1)
            if Sputcode(str_fetchW(s, i), f.fd) < 0
                f.fd.encoding = oenc
                return checkErrorFile(f)
            end
        end
        f.fd.encoding = oenc

        @DEBUG NAME_save Cprintf("Saved wide string, %ld chars\n", s.s_size)
    end

    return checkErrorFile(f)
end

# PORT: file.c storeNameFile
@pce function storeNameFile(f::FileObj, n::Name)::status
    return storeStringFile(f, n.data)
end

# PORT: file.c storeIntFile
@pce function storeIntFile(f::FileObj, i::PceInt)::status
    return storeWordFile(f, valInt(i))
end

# ── paths ───────────────────────────────────────────────────────────────────────────────────────────────

# PORT: file.c waccess
@pce function waccess(name::Vector{Cwchar_t}, m::Int)::Int
    s = PceString()

    str_set_n_wchar(s, wcslen_unx(name), name)
    ufn = stringToFN(s)

    @DEBUG NAME_find Cprintf("find: trying \"%s\"\n", ufn)

    return access_unx(ufn, m)
end

# PORT: file.c findFile
@pce function findFile(f::FileObj, path::CharArray, mode::Name)::status
    bl = Ref(0)

    isAbsolutePath(nameToUTF8(f.name)) && return SUCCEED

    base = charArrayToWC(f.name, bl)
    wc_at_unx(base, 1) == Int('.') && return SUCCEED

    if isDefault(mode) || mode == NAME_read
        m = R_OK
    elseif mode == NAME_write || mode == NAME_append
        m = W_OK
    else # if mode == NAME_execute
        m = X_OK
    end

    if notDefault(f.path) && access_unx(nameToFN(f.path), m) == 0
        return SUCCEED
    end

    bl[] + 1 > PATH_MAX && return errorPce(f, NAME_representation, NAME_nameTooLong)
    base = base[1:wcslen_unx(base)]

    if isDefault(path)
        pathstr = Cwchar_t['.']
    else
        pathstr = charArrayToWC(path, nothing)
    end

    p = 1                                       # position in pathstr; 0 is C's NULL
    while p != 0 && wc_at_unx(pathstr, p) != EOS
        end_ = p

        @static if Sys.iswindows()
            c = wc_at_unx(pathstr, p)
            if c < 0x80 && isletter(Char(c)) && wc_at_unx(pathstr, p + 1) == Int(':')
                end_ += 2
            end
        end

        while !(wc_at_unx(pathstr, end_) in (EOS, Int(':')))
            end_ += 1
        end
        name = pathstr[p:(end_ - 1)]
        p = wc_at_unx(pathstr, end_) == EOS ? 0 : end_ + 1

        if Cwchar_t('$') in name || wc_at_unx(name, 1) == Int('~')
            bin = zeros(Cwchar_t, PATH_MAX)
            # DIVERGES: a directory that cannot be expanded (-1) is passed over; C's `l` has no sign and takes it.
            l = expandFileNameW(name, bin, PATH_MAX, nothing)
            l > 0 || continue
            name = bin[1:l]
        end

        name = Cwchar_t[name; Cwchar_t('/'); base]

        if waccess(name, m) == 0
            @assign f path WCToName(name, wcslen_unx(name))
            return SUCCEED
        end
    end

    return errorPce(f, NAME_cannotFindFile, path)
end

# ── class declaration ───────────────────────────────────────────────────────────────────────────────────

# PORT: file.c T_seek as T_seek_file
const T_seek_file = ["byte=int", "from=[{start,here,end}]"]
# PORT: file.c T_format as T_format_file
const T_format_file = ["format=char_array", "argument=any ..."]
# PORT: file.c T_open as T_open_file
const T_open_file = ["mode={read,write,append}", "filter=[name]", "extension=[char_array]"]
# PORT: file.c T_find as T_find_file
const T_find_file = ["path=[char_array]", "access=[{read,write,append,execute}]"]
# PORT: file.c T_initialise as T_initialise_file
const T_initialise_file = [
    "path=[name]", "encoding=[{text,binary,iso_latin_1,utf8,unicode_be,unicode_le}]"
]

# PORT: file.c var_file
const var_file = vardecl[
    SV(
        NAME_name, "name=name", IV_GET | IV_STORE, nameFile,
        NAME_path, "Name of the file"
    ),
    IV(NAME_path, "path=[name]", IV_BOTH, NAME_path, "Full path-name of the file"),
    SV(
        NAME_kind, "{text,binary}", IV_GET | IV_STORE, kindFile,
        NAME_fileType, "Text or binary file"
    ),
    IV(
        NAME_status, "{closed,read,write,tmp_write}", IV_GET,
        NAME_open, "(How) opened or closed?"
    ),
    IV(
        NAME_filter, "command=name*", IV_BOTH,
        NAME_filter, "Name of input/output filter used"
    ),
    IV(NAME_bom, "[bool]", IV_BOTH, NAME_encoding, "Byte Order Mark"),
    IV(
        NAME_newlineMode, "{posix,dos,detect}", IV_BOTH,
        NAME_encoding, "Newline representation"
    ),
    IV(NAME_fd, "alien:FILE *", IV_NONE, NAME_internal, "Unix file (stream) handle")
]

# PORT: file.c send_file
const send_file = senddecl[
    SM(
        NAME_initialise, 2, T_initialise_file, initialiseFile,
        DEFAULT, "Create from name and kind"
    ),
    SM(NAME_unlink, 0, nothing, unlinkFile, DEFAULT, "Close file"),
    SM(
        NAME_encoding, 1, "{text,binary,iso_latin_1,utf8,unicode_be,unicode_le}",
        kindFile, NAME_fileType, "Specify text or binary encoding type"
    ),
    SM(
        NAME_backup, 1, "extension=[name]", backupFile,
        NAME_copy, "Make a backup by adding extension (~)"
    ),
    SM(NAME_copy, 1, "from=file", copyFile, NAME_copy, "Copy to destination file"),
    SM(NAME_remove, 0, nothing, removeFile, NAME_delete, "Unlink from Unix file system"),
    SM(NAME_find, 2, T_find_file, findFile, NAME_location, "Find file in search-path"),
    SM(
        NAME_seek, 2, T_seek_file, seekFile,
        NAME_location, "Seek to index from {start,here,end}"
    ),
    SM(NAME_close, 0, nothing, closeFile, NAME_open, "Close file"),
    SM(
        NAME_open, 3, T_open_file, openFile,
        NAME_open, "Open file in mode, read/write through filter"
    ),
    SM(
        NAME_absolutePath, 0, nothing, absolutePathFile,
        NAME_path, "Convert <-name to an absolute path"
    ),
    SM(
        NAME_isAbsolute, 0, nothing, isAbsoluteFile,
        NAME_path, "Test if <-name specifies an absolute path"
    ),
    SM(
        NAME_access, 1, "mode={read,write,append,execute}", accessFile,
        NAME_test, "Test if file has access"
    ),
    SM(NAME_exists, 1, "must_be_file=[bool]", existsFile, NAME_test, "Test if file exists"),
    SM(
        NAME_same, 1, "file=file", sameFile,
        NAME_test, "Test if two paths refer to the same physical file"
    ),
    SM(NAME_append, 1, "text=char_array", appendFile, NAME_write, "Append string to file"),
    SM(NAME_flush, 0, nothing, flushFile, NAME_write, "Flush pending output"),
    SM(
        NAME_format, 2, T_format_file, formatFile,
        NAME_write, "Format arguments and ->append"
    ),
    SM(NAME_newline, 0, nothing, newlineFile, NAME_write, "Append newline to file")
]

# PORT: file.c get_file
const get_file = getdecl[
    GM(
        NAME_convert, 1, "file", "path=name", getConvertFile,
        DEFAULT, "Convert name to file"
    ),
    GM(
        NAME_backupFileName, 1, "char_array", "extension=[char_array]",
        getBackupFileNameFile,
        NAME_copy, "Name for storing ->backup data"
    ),
    GM(
        NAME_size, 0, "bytes=int", nothing, getSizeFile,
        NAME_dimension, "Size in characters"
    ),
    GM(
        NAME_filter, 0, "extension_and_filter=attribute", nothing, getFilterFile,
        NAME_filter, "Determine input filter from extension"
    ),
    GM(
        NAME_index, 0, "byte=int", nothing, getIndexFile,
        NAME_location, "Current index (Unix tell())"
    ),
    GM(
        NAME_absolutePath, 0, "path=name", nothing, getAbsolutePathFile,
        NAME_path, "Convert <-name to an absolute path"
    ),
    GM(
        NAME_baseName, 0, "name", nothing, getBaseNameFile,
        NAME_path, "Base name of file in directory"
    ),
    GM(
        NAME_directoryName, 0, "name", nothing, getDirectoryNameFile,
        NAME_path, "Directory name of file"
    ),
    GM(
        NAME_character, 0, "char", nothing, getCharacterFile,
        NAME_read, "Read next character as ASCII value"
    ),
    GM(
        NAME_read, 1, "string", "count=[int]", getReadFile,
        NAME_read, "New string width next n characters"
    ),
    GM(
        NAME_readLine, 0, "string", nothing, getReadLineFile,
        NAME_read, "New string with next line"
    ),
    GM(
        NAME_time, 1, "date=date", "which_time=[{modified,access}]", getTimeFile,
        NAME_time, "New date holding modification/access time"
    )
]

# PORT: file.c rc_file
const rc_file = nothing

# PORT: file.c file_termnames
const file_termnames = Name[NAME_name]

# PORT: file.c file_decls
const file_decls = ClassDecl(var_file, send_file, get_file, rc_file, 1, file_termnames)

# PORT: file.c makeClassFile
@pce function makeClassFile(class::Class)::status
    declareClass(class, file_decls)
    setLoadStoreFunctionClass(class, SendFunc(loadFile), SendFunc(storeFile))

    @static if Sys.iswindows()
        featureClass(class, NAME_caseSensitive, OFF)
        featureClass(class, NAME_casePreserving, ON)
        featureClass(class, NAME_8plus3names, OFF)
    else
        featureClass(class, NAME_caseSensitive, ON)
        featureClass(class, NAME_casePreserving, ON)
        featureClass(class, NAME_8plus3names, OFF)
    end

    S_file.FileFilters = globalObject(
        NAME_compressionFilters,
        GD.ClassSheet,
        newObject(GD.ClassAttribute, CtoName(".Z"), CtoName("uncompress")),
        newObject(GD.ClassAttribute, CtoName(".gz"), CtoName("gunzip"))
    )

    return SUCCEED
end
