# UPSTREAM: swipl-devel src/minizip/unzip.c @ 18168e629eab
# UPSTREAM: swipl-devel src/minizip/unzip.h @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (C) 1998-2010 Gilles Vollant, Even Rouault, Mathias Svensson
# allow-new-artifact: a hand port of the reached subset of the pin's minizip (D-1006 (5): inside the D-1002 (5) fence), ZIP1-1
#
# ZIP1-1 (evidence/R2/zip1_plan.md section 4): PART 1 OF THE READER. unzip.c at the pin, the parts pl-zip.c reaches: the structs (`tm_unz`,
# `unz_global_info64`, `unz_file_info64`, `unz_file_info64_internal`, `file_in_zip64_read_info_s`, `unz64_s`), `unzClone` (SWI's addition), the three
# little-endian readers, `unzStringFileNameCompare`, `unz64local_SearchCentralDir`/`64`, `unzOpenInternal`, `unzOpen2_64`, `unzClose`, and
# `unzGoToFirstFile` (which `unzOpenInternal` calls). ZIP1-2 adds the rest (entry info, the walk, `unzLocateFile`, the offsets, the entry reader).
# No code yet, by design (never reached, plan section 0 finding 2): the 32-bit API (`unzOpen`, `unzOpen64`, `unzOpen2`, `unzGetGlobalInfo*`...), crypt
# (`NOUNCRYPT` is defined at the top of unzip.c, so `keys`/`pcrc_32_tab` do not exist), bzip2 (`HAVE_BZIP2` is unset in the SWI build: `bstream` does
# not exist). Nothing here has run (no Julia process was started when this file was written).
#
# DIVERGES (file-wide):
#   1. `unzFile` (a `void *` to an `unz64_s`) is the `unz64_s` object itself, `NULL` is `nothing`: `unzOpen2_64` and `unzClone` answer
#      `Union{Nothing, unz64_s}`, `unzClose(::Nothing)` is the `file==NULL` test. The struct `unz64_s{H,S}` is parametrised by the handle type `H` and the
#      source `S` of src/minizip/ioapi.jl (its DIVERGES 1); a struct copy (`*c = *s`, `*s = us`) is `_unz64_copy`, which copies the value structs
#      it embeds (`gi`, `cur_file_info`, `cur_file_info_internal`) and shares the rest, as the C's does.
#   2. OUT-PARAMETERS. `unz64local_getShort/Long/Long64` (`uLong *pX`) answer the pair `(err, value)`; the value is 0 on an error, as the C's `*pX = 0`.
#   3. `unzOpenInternal` opens the handle before it builds `us` (the C builds `us`, then opens into `us.filestream`): the handle is a field that
#      cannot be NULL in the Julia struct, and nothing between the two reads it. A NULL table (`pzlib_filefunc64_32_def==NULL`, the stdio default) is
#      has no code yet (ioapi.jl DIVERGES 5), nor are the `zseek32_file`/`ztell32_file` assignments.
#   4. `unzGoToFirstFile` calls `unz64local_GetCurrentFileInfoInternal`, which is a PLACEHOLDER in this piece (it answers `UNZ_INTERNALERROR`, so
#      `current_file_ok` is false after an open) and `unzCloseCurrentFile` is a PLACEHOLDER too (it is only reached when an entry is open, which
#      nothing can open yet): ZIP1-2 REPLACES BOTH definitions (same signatures) with the C's.
#   5. A C `int` conversion of a count (`(int)ZREAD64(...)`) is `% Cint` (the wrap of the C cast); `ALLOC` failures (a NULL return) are not modelled.

# unzip.h and zlib.h: the return codes.
const Z_ERRNO = Cint(-1)                          # zlib.h
const UNZ_OK = Cint(0)
const UNZ_END_OF_LIST_OF_FILE = Cint(-100)
const UNZ_ERRNO = Z_ERRNO
const UNZ_EOF = Cint(0)
const UNZ_PARAMERROR = Cint(-102)
const UNZ_BADZIPFILE = Cint(-103)
const UNZ_INTERNALERROR = Cint(-104)
const UNZ_CRCERROR = Cint(-105)
const Z_BZIP2ED = 12

const UNZ_BUFSIZE = 16384
const UNZ_MAXFILENAMEINZIP = 256
const SIZECENTRALDIRITEM = 0x2e
const SIZEZIPLOCALHEADER = 0x1e
# unzip.c CASESENSITIVITYDEFAULTVALUE: `unix` is defined, CASESENSITIVITYDEFAULT_NO stays undefined
const CASESENSITIVITYDEFAULTVALUE = 1
const BUFREADCOMMENT = UInt64(0x400)
const CENTRALDIRINVALID = typemax(UInt64)         # ((ZPOS64_T)(-1))

const unz_copyright = " unzip 1.01 Copyright 1998-2004 Gilles Vollant - http://www.winimage.com/zLibDll"

# unzip.h `tm_unz`: date and time info
mutable struct tm_unz
    tm_sec::Cint
    tm_min::Cint
    tm_hour::Cint
    tm_mday::Cint
    tm_mon::Cint
    tm_year::Cint
end
tm_unz() = tm_unz(0, 0, 0, 0, 0, 0)
Base.copy(t::tm_unz) = tm_unz(t.tm_sec, t.tm_min, t.tm_hour, t.tm_mday, t.tm_mon, t.tm_year)

# unzip.h `unz_global_info64`: global data from the end of the central directory
mutable struct unz_global_info64
    number_entry::UInt64
    size_comment::UInt
end
unz_global_info64() = unz_global_info64(0, 0)
Base.copy(g::unz_global_info64) = unz_global_info64(g.number_entry, g.size_comment)

# unzip.h `unz_file_info64`: information about one file in the archive
mutable struct unz_file_info64
    version::UInt
    version_needed::UInt
    flag::UInt
    compression_method::UInt
    dosDate::UInt
    crc::UInt
    compressed_size::UInt64
    uncompressed_size::UInt64
    size_filename::UInt
    size_file_extra::UInt
    size_file_comment::UInt
    disk_num_start::UInt
    internal_fa::UInt
    external_fa::UInt
    tmu_date::tm_unz
end
unz_file_info64() = unz_file_info64(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, tm_unz())
Base.copy(f::unz_file_info64) = unz_file_info64(
    f.version, f.version_needed, f.flag, f.compression_method, f.dosDate, f.crc,
    f.compressed_size, f.uncompressed_size, f.size_filename, f.size_file_extra,
    f.size_file_comment, f.disk_num_start, f.internal_fa, f.external_fa,
    copy(f.tmu_date)
)

# unzip.c 132-135 `unz_file_info64_internal`: internal info about a file in the archive
mutable struct unz_file_info64_internal
    offset_curfile::UInt64                        # relative offset of local header, 8 bytes
end
unz_file_info64_internal() = unz_file_info64_internal(0)
Base.copy(f::unz_file_info64_internal) = unz_file_info64_internal(f.offset_curfile)

# unzip.c 140-166 `file_in_zip64_read_info_s`: the entry being read and decompressed. `stream` is the `z_stream` record of src/pl-zlib.jl
# (`z_stream_alloc`, a null pointer while no inflater runs; the C embeds it), `read_buffer` the compressed-data buffer (`char *`).
# `HAVE_BZIP2`'s `bstream` is not there. Filled by ZIP1-2 (`unzOpenCurrentFile3`).
mutable struct file_in_zip64_read_info_s{H, S <: ZipSource{H}}
    read_buffer::Vector{UInt8}
    stream::Ptr{Cvoid}
    pos_in_zipfile::UInt64
    stream_initialised::UInt
    offset_local_extrafield::UInt64
    size_local_extrafield::Cuint
    pos_local_extrafield::UInt64
    total_out_64::UInt64
    crc32::UInt
    crc32_wait::UInt
    rest_read_compressed::UInt64
    rest_read_uncompressed::UInt64
    z_filefunc::ZFilefunc64_32{H, S}
    filestream::H
    compression_method::UInt
    byte_before_the_zipfile::UInt64
    raw::Cint
end

# unzip.c 171-199 `unz64_s`: internal information about the archive
mutable struct unz64_s{H, S <: ZipSource{H}}
    z_filefunc::ZFilefunc64_32{H, S}
    is64bitOpenFunction::Cint
    filestream::H                                 # io structure of the zipfile
    gi::unz_global_info64                         # public global information
    byte_before_the_zipfile::UInt64               # byte before the zipfile, (>0 for sfx)
    num_file::UInt64                              # number of the current file in the zipfile
    pos_in_central_dir::UInt64                    # pos of the current file in the central dir
    current_file_ok::UInt64                       # flag about the usability of the current file
    central_pos::UInt64                           # position of the beginning of the central dir
    size_central_dir::UInt64                      # size of the central directory
    offset_central_dir::UInt64                    # offset of start of central directory with respect to the starting disk number
    cur_file_info::unz_file_info64                # public info about the current file in zip
    cur_file_info_internal::unz_file_info64_internal    # private info about it
    pfile_in_zip_read::Union{Nothing, file_in_zip64_read_info_s{H, S}}   # about the current file if we are decompressing it
    encrypted::Cint
    isZip64::Cint
end
unz64_s(
    ff::ZFilefunc64_32{H, S}, is64bitOpenFunction::Cint, filestream::H
) where {H, S <: ZipSource{H}} = unz64_s{H, S}(
    ff, is64bitOpenFunction, filestream, unz_global_info64(), 0, 0, 0, 0, 0, 0, 0,
    unz_file_info64(), unz_file_info64_internal(), nothing, 0, 0
)

# DIVERGES: 1. `*c = *s`: the embedded value structs are copied, the entry reader and the table are shared.
_unz64_copy(s::unz64_s{H, S}) where {H, S} = unz64_s{H, S}(
    s.z_filefunc, s.is64bitOpenFunction, s.filestream, copy(s.gi),
    s.byte_before_the_zipfile, s.num_file, s.pos_in_central_dir, s.current_file_ok,
    s.central_pos, s.size_central_dir, s.offset_central_dir, copy(s.cur_file_info),
    copy(s.cur_file_info_internal), s.pfile_in_zip_read, s.encrypted, s.isZip64
)

# PORT: unzip.c unzClone (210-227): clone an unzFile; SWI's addition, for the memory source only
# DIVERGES: 1.
unzClone(::Nothing)::Nothing = nothing                                  # file==NULL
function unzClone(s::unz64_s{H, S})::Union{Nothing, unz64_s{H, S}} where {H, S}
    s.pfile_in_zip_read !== nothing && return nothing
    zio_has_clone(s.z_filefunc.zfile_func64) || return nothing
    c = _unz64_copy(s)
    c.filestream = ZCLONE64(c.z_filefunc, c.filestream)
    return c
end

# PORT: unzip.c unz64local_getShort (233-252)
# DIVERGES: 2. 5.
function unz64local_getShort(
    ff::ZFilefunc64_32{H}, filestream::H
)::Tuple{Cint, UInt} where {H}
    c = Vector{UInt8}(undef, 2)
    err = ZREAD64(ff, filestream, c, 2) % Cint
    if err == 2
        return (UNZ_OK, UInt(c[1]) | (UInt(c[2]) << 8))
    else
        if ZERROR64(ff, filestream) != 0
            return (UNZ_ERRNO, UInt(0))
        else
            return (UNZ_EOF, UInt(0))
        end
    end
end

# PORT: unzip.c unz64local_getLong (254-272)
# DIVERGES: 2. 5.
function unz64local_getLong(
    ff::ZFilefunc64_32{H}, filestream::H
)::Tuple{Cint, UInt} where {H}
    c = Vector{UInt8}(undef, 4)
    err = ZREAD64(ff, filestream, c, 4) % Cint
    if err == 4
        return (
            UNZ_OK,
            UInt(c[1]) | (UInt(c[2]) << 8) | (UInt(c[3]) << 16) | (UInt(c[4]) << 24)
        )
    else
        if ZERROR64(ff, filestream) != 0
            return (UNZ_ERRNO, UInt(0))
        else
            return (UNZ_EOF, UInt(0))
        end
    end
end

# PORT: unzip.c unz64local_getLong64 (275-294)
# DIVERGES: 2. 5.
function unz64local_getLong64(
    ff::ZFilefunc64_32{H}, filestream::H
)::Tuple{Cint, UInt64} where {H}
    c = Vector{UInt8}(undef, 8)
    err = ZREAD64(ff, filestream, c, 8) % Cint
    if err == 8
        x =
            UInt64(c[1]) | (UInt64(c[2]) << 8) | (UInt64(c[3]) << 16) |
            (UInt64(c[4]) << 24) |
            (UInt64(c[5]) << 32) | (UInt64(c[6]) << 40) | (UInt64(c[7]) << 48) |
            (UInt64(c[8]) << 56)
        return (UNZ_OK, x)
    else
        if ZERROR64(ff, filestream) != 0
            return (UNZ_ERRNO, UInt64(0))
        else
            return (UNZ_EOF, UInt64(0))
        end
    end
end

# PORT: unzip.c strcmpcasenosensitive_internal (297-315): My own strcmpi / strcasecmp
# DIVERGES: the names are NUL-free byte vectors (the C's `char *` strings); the end of a name is the end of the vector.
function strcmpcasenosensitive_internal(
    fileName1::AbstractVector{UInt8}, fileName2::AbstractVector{UInt8}
)::Cint
    i1 = 1
    i2 = 1
    while true
        c1 = i1 <= length(fileName1) ? fileName1[i1] : 0x00
        c2 = i2 <= length(fileName2) ? fileName2[i2] : 0x00
        i1 += 1
        i2 += 1
        if c1 >= UInt8('a') && c1 <= UInt8('z')
            c1 -= 0x20
        end
        if c2 >= UInt8('a') && c2 <= UInt8('z')
            c2 -= 0x20
        end
        if c1 == 0x00
            return c2 == 0x00 ? Cint(0) : Cint(-1)
        end
        if c2 == 0x00
            return Cint(1)
        end
        if c1 < c2
            return Cint(-1)
        end
        if c1 > c2
            return Cint(1)
        end
    end
end

# PORT: unzip.c unzStringFileNameCompare (337-347)
# DIVERGES: the names are byte vectors (see `strcmpcasenosensitive_internal`); `strcmp` is the byte order up to the first difference or the
# end (the C's value is any negative or positive int, here -1, 0 or 1: callers test `== 0`).
function unzStringFileNameCompare(
    fileName1::AbstractVector{UInt8}, fileName2::AbstractVector{UInt8},
    iCaseSensitivity::Int
)::Cint
    if iCaseSensitivity == 0
        iCaseSensitivity = CASESENSITIVITYDEFAULTVALUE
    end

    if iCaseSensitivity == 1
        return Cint(cmp(fileName1, fileName2))                          # strcmp
    end

    return strcmpcasenosensitive_internal(fileName1, fileName2)
end

# PORT: unzip.c unz64local_SearchCentralDir (361-414): locate the central directory of a zipfile (at the end, just before the global comment)
function unz64local_SearchCentralDir(ff::ZFilefunc64_32{H}, filestream::H)::UInt64 where {H}
    uMaxBack = UInt64(0xffff)                                           # maximum size of global comment
    uPosFound = CENTRALDIRINVALID

    if ZSEEK64(ff, filestream, 0, ZLIB_FILEFUNC_SEEK_END) != 0
        return CENTRALDIRINVALID
    end

    uSizeFile = ZTELL64(ff, filestream)

    if uMaxBack > uSizeFile
        uMaxBack = uSizeFile
    end

    buf = Vector{UInt8}(undef, Int(BUFREADCOMMENT) + 4)

    uBackRead = UInt64(4)
    while uBackRead < uMaxBack
        if uBackRead + BUFREADCOMMENT > uMaxBack
            uBackRead = uMaxBack
        else
            uBackRead += BUFREADCOMMENT
        end
        uReadPos = uSizeFile - uBackRead

        uReadSize = if ((BUFREADCOMMENT + 4) < (uSizeFile - uReadPos))
            UInt(BUFREADCOMMENT + 4)
        else
            UInt(uSizeFile - uReadPos)
        end
        if ZSEEK64(ff, filestream, uReadPos, ZLIB_FILEFUNC_SEEK_SET) != 0
            break
        end

        if ZREAD64(ff, filestream, buf, uReadSize) != uReadSize
            break
        end

        i = Int(uReadSize % Cint) - 3                                   # for (i=(int)uReadSize-3; (i--)>0;)
        while true
            iold = i
            i -= 1
            iold > 0 || break
            if buf[i + 1] == 0x50 && buf[i + 2] == 0x4b &&
                buf[i + 3] == 0x05 && buf[i + 4] == 0x06
                uPosFound = uReadPos + UInt64(i % UInt32)
                break
            end
        end

        if uPosFound != CENTRALDIRINVALID
            break
        end
    end
    return uPosFound
end

# PORT: unzip.c unz64local_SearchCentralDir64 (421-515): locate the zip64 central directory of a zipfile (at the end, just before the global comment)
function unz64local_SearchCentralDir64(
    ff::ZFilefunc64_32{H}, filestream::H
)::UInt64 where {H}
    uMaxBack = UInt64(0xffff)                                           # maximum size of global comment
    uPosFound = CENTRALDIRINVALID

    if ZSEEK64(ff, filestream, 0, ZLIB_FILEFUNC_SEEK_END) != 0
        return CENTRALDIRINVALID
    end

    uSizeFile = ZTELL64(ff, filestream)

    if uMaxBack > uSizeFile
        uMaxBack = uSizeFile
    end

    buf = Vector{UInt8}(undef, Int(BUFREADCOMMENT) + 4)

    uBackRead = UInt64(4)
    while uBackRead < uMaxBack
        if uBackRead + BUFREADCOMMENT > uMaxBack
            uBackRead = uMaxBack
        else
            uBackRead += BUFREADCOMMENT
        end
        uReadPos = uSizeFile - uBackRead

        uReadSize = if ((BUFREADCOMMENT + 4) < (uSizeFile - uReadPos))
            UInt(BUFREADCOMMENT + 4)
        else
            UInt(uSizeFile - uReadPos)
        end
        if ZSEEK64(ff, filestream, uReadPos, ZLIB_FILEFUNC_SEEK_SET) != 0
            break
        end

        if ZREAD64(ff, filestream, buf, uReadSize) != uReadSize
            break
        end

        i = Int(uReadSize % Cint) - 3
        while true
            iold = i
            i -= 1
            iold > 0 || break
            if buf[i + 1] == 0x50 && buf[i + 2] == 0x4b &&
                buf[i + 3] == 0x06 && buf[i + 4] == 0x07
                uPosFound = uReadPos + UInt64(i % UInt32)
                break
            end
        end

        if uPosFound != CENTRALDIRINVALID
            break
        end
    end
    if uPosFound == CENTRALDIRINVALID
        return CENTRALDIRINVALID
    end

    # Zip64 end of central directory locator
    if ZSEEK64(ff, filestream, uPosFound, ZLIB_FILEFUNC_SEEK_SET) != 0
        return CENTRALDIRINVALID
    end

    # the signature, already checked
    (e, uL) = unz64local_getLong(ff, filestream)
    e != UNZ_OK && return CENTRALDIRINVALID

    # number of the disk with the start of the zip64 end of central directory
    (e, uL) = unz64local_getLong(ff, filestream)
    e != UNZ_OK && return CENTRALDIRINVALID
    uL != 0 && return CENTRALDIRINVALID

    # relative offset of the zip64 end of central directory record
    (e, relativeOffset) = unz64local_getLong64(ff, filestream)
    e != UNZ_OK && return CENTRALDIRINVALID

    # total number of disks
    (e, uL) = unz64local_getLong(ff, filestream)
    e != UNZ_OK && return CENTRALDIRINVALID
    uL != 1 && return CENTRALDIRINVALID

    # Goto end of central directory record
    if ZSEEK64(ff, filestream, relativeOffset, ZLIB_FILEFUNC_SEEK_SET) != 0
        return CENTRALDIRINVALID
    end

    # the signature
    (e, uL) = unz64local_getLong(ff, filestream)
    e != UNZ_OK && return CENTRALDIRINVALID

    uL != 0x06064b50 && return CENTRALDIRINVALID

    return relativeOffset
end

# PORT: unzip.c unzGoToFirstFile (1095-1108): set the current file of the zipfile to the first file
# DIVERGES: 1. 4 (the file-info reader it calls is a placeholder in ZIP1-1).
unzGoToFirstFile(::Nothing)::Cint = UNZ_PARAMERROR
function unzGoToFirstFile(s::unz64_s)::Cint
    s.pos_in_central_dir = s.offset_central_dir
    s.num_file = 0
    err = unz64local_GetCurrentFileInfoInternal(
        s, s.cur_file_info, s.cur_file_info_internal, nothing, UInt(0), nothing, UInt(0),
        nothing, UInt(0)
    )
    s.current_file_ok = (err == UNZ_OK) ? 1 : 0
    return err
end

# PLACEHOLDER (DIVERGES: 4): unzip.c unz64local_GetCurrentFileInfoInternal (801-1054) is ZIP1-2's. Same signature as the C's: the file, the public and
# the internal info records to fill, and three optional buffers with their sizes (`nothing` is NULL).
function unz64local_GetCurrentFileInfoInternal(
    s::unz64_s, pfile_info::unz_file_info64, pfile_info_internal::unz_file_info64_internal,
    szFileName::Union{Nothing, Vector{UInt8}}, fileNameBufferSize::UInt,
    extraField::Union{Nothing, Vector{UInt8}}, extraFieldBufferSize::UInt,
    szComment::Union{Nothing, Vector{UInt8}}, commentBufferSize::UInt
)::Cint
    return UNZ_INTERNALERROR
end

# PLACEHOLDER (DIVERGES: 4): unzip.c unzCloseCurrentFile (1904-1950) is ZIP1-2's.
unzCloseCurrentFile(s::unz64_s)::Cint = UNZ_PARAMERROR

# PORT: unzip.c unzOpenInternal (526-703): open a Zip file; `path` is what the source's open function takes (a file name, a stream, a memory region)
# DIVERGES: 1. 3.
function unzOpenInternal(
    path, pzlib_filefunc64_32_def::ZFilefunc64_32{H, S}, is64bitOpenFunction::Cint
)::Union{Nothing, unz64_s{H, S}} where {H, S}
    if unz_copyright[1] != ' '
        return nothing
    end

    err = UNZ_OK

    filestream = ZOPEN64(
        pzlib_filefunc64_32_def, path,
        ZLIB_FILEFUNC_MODE_READ | ZLIB_FILEFUNC_MODE_EXISTING
    )
    if filestream === nothing
        return nothing
    end
    us = unz64_s(pzlib_filefunc64_32_def, is64bitOpenFunction, filestream)

    central_pos = unz64local_SearchCentralDir64(us.z_filefunc, filestream)
    if central_pos != CENTRALDIRINVALID
        us.isZip64 = 1

        if ZSEEK64(us.z_filefunc, filestream, central_pos, ZLIB_FILEFUNC_SEEK_SET) != 0
            err = UNZ_ERRNO
        end

        # the signature, already checked
        (e, uL) = unz64local_getLong(us.z_filefunc, filestream)
        e != UNZ_OK && (err = UNZ_ERRNO)

        # size of zip64 end of central directory record
        (e, uL64) = unz64local_getLong64(us.z_filefunc, filestream)
        e != UNZ_OK && (err = UNZ_ERRNO)

        # version made by
        (e, uS) = unz64local_getShort(us.z_filefunc, filestream)
        e != UNZ_OK && (err = UNZ_ERRNO)

        # version needed to extract
        (e, uS) = unz64local_getShort(us.z_filefunc, filestream)
        e != UNZ_OK && (err = UNZ_ERRNO)

        # number of this disk
        (e, number_disk) = unz64local_getLong(us.z_filefunc, filestream)
        e != UNZ_OK && (err = UNZ_ERRNO)

        # number of the disk with the start of the central directory
        (e, number_disk_with_CD) = unz64local_getLong(us.z_filefunc, filestream)
        e != UNZ_OK && (err = UNZ_ERRNO)

        # total number of entries in the central directory on this disk
        (e, x) = unz64local_getLong64(us.z_filefunc, filestream)
        us.gi.number_entry = x
        e != UNZ_OK && (err = UNZ_ERRNO)

        # total number of entries in the central directory
        (e, number_entry_CD) = unz64local_getLong64(us.z_filefunc, filestream)
        e != UNZ_OK && (err = UNZ_ERRNO)

        if number_entry_CD != us.gi.number_entry ||
            number_disk_with_CD != 0 ||
            number_disk != 0
            err = UNZ_BADZIPFILE
        end

        # size of the central directory
        (e, x) = unz64local_getLong64(us.z_filefunc, filestream)
        us.size_central_dir = x
        e != UNZ_OK && (err = UNZ_ERRNO)

        # offset of start of central directory with respect to the starting disk number
        (e, x) = unz64local_getLong64(us.z_filefunc, filestream)
        us.offset_central_dir = x
        e != UNZ_OK && (err = UNZ_ERRNO)

        us.gi.size_comment = 0
    else
        central_pos = unz64local_SearchCentralDir(us.z_filefunc, filestream)
        if central_pos == CENTRALDIRINVALID
            err = UNZ_ERRNO
        end

        us.isZip64 = 0

        if ZSEEK64(us.z_filefunc, filestream, central_pos, ZLIB_FILEFUNC_SEEK_SET) != 0
            err = UNZ_ERRNO
        end

        # the signature, already checked
        (e, uL) = unz64local_getLong(us.z_filefunc, filestream)
        e != UNZ_OK && (err = UNZ_ERRNO)

        # number of this disk
        (e, number_disk) = unz64local_getShort(us.z_filefunc, filestream)
        e != UNZ_OK && (err = UNZ_ERRNO)

        # number of the disk with the start of the central directory
        (e, number_disk_with_CD) = unz64local_getShort(us.z_filefunc, filestream)
        e != UNZ_OK && (err = UNZ_ERRNO)

        # total number of entries in the central dir on this disk
        (e, uL) = unz64local_getShort(us.z_filefunc, filestream)
        e != UNZ_OK && (err = UNZ_ERRNO)
        us.gi.number_entry = uL

        # total number of entries in the central dir
        (e, uL) = unz64local_getShort(us.z_filefunc, filestream)
        e != UNZ_OK && (err = UNZ_ERRNO)
        number_entry_CD = uL

        if number_entry_CD != us.gi.number_entry ||
            number_disk_with_CD != 0 ||
            number_disk != 0
            err = UNZ_BADZIPFILE
        end

        # size of the central directory
        (e, uL) = unz64local_getLong(us.z_filefunc, filestream)
        e != UNZ_OK && (err = UNZ_ERRNO)
        us.size_central_dir = uL

        # offset of start of central directory with respect to the starting disk number
        (e, uL) = unz64local_getLong(us.z_filefunc, filestream)
        e != UNZ_OK && (err = UNZ_ERRNO)
        us.offset_central_dir = uL

        # zipfile comment length
        (e, x) = unz64local_getShort(us.z_filefunc, filestream)
        us.gi.size_comment = x
        e != UNZ_OK && (err = UNZ_ERRNO)
    end

    if central_pos < us.offset_central_dir + us.size_central_dir && err == UNZ_OK
        err = UNZ_BADZIPFILE
    end

    if err != UNZ_OK
        ZCLOSE64(us.z_filefunc, filestream)
        return nothing
    end

    us.byte_before_the_zipfile = central_pos -
                                 (us.offset_central_dir + us.size_central_dir)
    us.central_pos = central_pos
    us.pfile_in_zip_read = nothing
    us.encrypted = 0

    s = _unz64_copy(us)
    unzGoToFirstFile(s)
    return s
end

# PORT: unzip.c unzOpen2_64 (718-730): open a Zip file with the caller's low level API (src/minizip/ioapi.jl)
# DIVERGES: 1. 3 (the NULL table has no code yet (by design): `pzlib_filefunc_def` is required).
function unzOpen2_64(
    path, pzlib_filefunc_def::S
)::Union{Nothing, unz64_s{H, S}} where {H, S <: ZipSource{H}}
    zlib_filefunc64_32_def_fill = ZFilefunc64_32(pzlib_filefunc_def)
    return unzOpenInternal(path, zlib_filefunc64_32_def_fill, Cint(1))
end

# PORT: unzip.c unzClose (745-757): close a ZipFile opened with unzOpen; an entry still open is closed first
# DIVERGES: 1.
unzClose(::Nothing)::Cint = UNZ_PARAMERROR
function unzClose(s::unz64_s)::Cint
    if s.pfile_in_zip_read !== nothing
        unzCloseCurrentFile(s)
    end

    ZCLOSE64(s.z_filefunc, s.filestream)
    return UNZ_OK
end
