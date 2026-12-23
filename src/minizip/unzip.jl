# UPSTREAM: swipl-devel src/minizip/unzip.c @ 18168e629eab
# UPSTREAM: swipl-devel src/minizip/unzip.h @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (C) 1998-2010 Gilles Vollant (minizip) ( http://www.winimage.com/zLibDll/minizip.html )
# COPYRIGHT: Modifications of Unzip for Zip64 Copyright (C) 2007-2008 Even Rouault
# COPYRIGHT: Modifications for Zip64 support on both zip and unzip Copyright (C) 2009-2010 Mathias Svensson ( http://result42.com )
# allow-new-artifact: a hand port of the reached subset of the pin's minizip (D-1006 (5): inside the D-1002 (5) fence), ZIP1-1
#
# ZIP1-1 (evidence/R2/zip1_plan.md section 4): PART 1 OF THE READER. unzip.c at the pin, the parts pl-zip.c reaches: the structs (`tm_unz`,
# `unz_global_info64`, `unz_file_info64`, `unz_file_info64_internal`, `file_in_zip64_read_info_s`, `unz64_s`), `unzClone` (SWI's addition), the three
# little-endian readers, `unzStringFileNameCompare`, `unz64local_SearchCentralDir`/`64`, `unzOpenInternal`, `unzOpen2_64`, `unzClose`, and
# `unzGoToFirstFile` (which `unzOpenInternal` calls). ZIP1-2 adds the entry info (`unz64local_DosDateToTmuDate`, `unz64local_GetCurrentFileInfoInternal`,
# `unzGetCurrentFileInfo64`), the walk (`unzGoToNextFile`, `unzLocateFile`) and `unzCloseCurrentFile`; the offsets and the entry reader (`unzOpenCurrentFile3`,
# `unzReadCurrentFile`) come with the next piece. ZIP1-3b adds `unzReadCurrentFile`, `unzGetOffset64` and `unzSetOffset64`.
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
#   4. RETIRED in ZIP1-2: the ZIP1-1 placeholders of `unz64local_GetCurrentFileInfoInternal` and `unzCloseCurrentFile` are replaced by the C's.
#   5. A C `int` conversion of a count (`(int)ZREAD64(...)`) is `% Cint` (the wrap of the C cast); `ALLOC` failures (a NULL return) are not modelled.
#   6. ZIP1-2: the C's locals `unz_file_info64 file_info` and `file_info_internal` are uninitialised, here zeroed; each field is set from a reader's
#      `(err, value)` pair (2), which is 0 on an error, as the C's `*pX = 0`.
#   7. `*pfile_info = file_info` and `*pfile_info_internal = file_info_internal` (struct assignments to a caller's record, or none for NULL):
#      `_assign_file_info!` and the single field `offset_curfile`; the local `tmu_date` object is handed over, nothing else holds it.
#   8. ZIP1-2: the optional buffers (`char *`, `void *`) are `Vector{UInt8}` of at least the size argument's length (NUL at index `size + 1` when the name
#      or comment fits, as the C's `*(szFileName+size_filename)='\0'`), `nothing` is NULL, the sizes (`uLong`) are `UInt`; a name is a byte vector without
#      NUL, `strlen` is its length. `unzLocateFile`'s buffer is zero-filled (the C's is uninitialised: a stored name of 256 bytes or more leaves it
#      without a NUL and `strcmp` reads past it, undefined; here byte 257 is 0) and the name compared is the bytes up to the first NUL.
#   9. C integer conversions: `long lSeek` arithmetic with `uLong` operands is `Int64` with the unsigned wrap (`% Int64`), `(ZPOS64_T)lSeek` is
#      `% UInt64` (a negative lSeek is the huge SEEK_CUR offset that the sources wrap: ioapi.jl `zio_seek`), `(int)` of a date field is `% Cint`.
#  10. `unzCloseCurrentFile`: the C embeds the `z_stream` in the entry record and `free`s the record; here the record is `z_stream_alloc`'s
#      pointer, which this function releases with `z_stream_free` after `inflateEnd` (a NULL pointer skips `inflateEnd`); `free(read_buffer)` is an
#      empty vector.
#  11. ZIP1-2c: `unz64local_CheckCurrentFileCoherencyHeader`'s out-parameters (`piSizeVar`, `poffset_local_extrafield`, `psize_local_extrafield`) are the
#      tuple `(err, iSizeVar, offset, size)`; the early `return UNZ_ERRNO` on a failed seek answers the zeroed outputs, as the C's initialised ones.
#  12. ZIP1-2c: `unzOpenCurrentFile3`: `int *method`, `int *level` are `nothing` or a `Ref{Cint}`; `password` is `nothing` or a byte vector, and a
#      non-NULL one is UNZ_PARAMERROR (the C's `#else` of `#ifndef NOUNCRYPT`: NOUNCRYPT is defined at the top of unzip.c, so there is no `keys` /
#      `pcrc_32_tab`); the record `pfile_in_zip_read_info` is built once its fields are known (the C allocates it first and fills it in turn: nothing in
#      between reads it) and its `z_stream` is ALWAYS allocated (the C embeds it; a stored entry's `unzReadCurrentFile` uses `stream.avail_in` and
#      `next_in` too), released by `unzCloseCurrentFile` or by the failed-init return; `ALLOC` failures (NULL returns) are not modelled; a bzip2 entry
#      (method 12) without HAVE_BZIP2 is read raw (`raw = 1`), as the C's `#else`; `err = UNZ_BADZIPFILE` for an unknown method is dead, as in the C (the
#      coherency check has already refused the entry).
#  13. ZIP1-3b: `unzReadCurrentFile`: `voidp buf` is a `Vector{UInt8}` filled from index 1 and `size_t len` a `UInt`; a `len` beyond the buffer (undefined in the
#      C) is an `AssertionError`; `read_buffer == NULL` is the empty vector that `unzCloseCurrentFile` leaves; the `uInt` counters are `Cuint` (wrapping as the
#      C's), `(int)iRead` is `% Cint`; the `NOUNCRYPT` decode block and the `HAVE_BZIP2` branch are left out by design (empty); the pointer and counter fields of the
#      `z_stream` are read and written through the `z_stream_*` accessors of src/zlib4pl.jl (and the `total_out` offset); `unzGetOffset64(NULL)` is 0,
#      `unzSetOffset64`'s `pos` is a `UInt64`.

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

# unzip.c 140-166 `file_in_zip64_read_info_s`: the entry being read and decompressed. `stream` is the `z_stream` record of src/zlib4pl.jl
# (`z_stream_alloc`, a null pointer while no inflater runs; the C embeds it), `read_buffer` the compressed-data buffer (`char *`).
# `HAVE_BZIP2`'s `bstream` is not there. Filled by ZIP1-2 (`unzOpenCurrentFile3`).
mutable struct file_in_zip64_read_info_s{H, S}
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
mutable struct unz64_s{H, S}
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

# DIVERGES (1) `*c = *s`: the embedded value structs are copied, the entry reader and the table are shared.
_unz64_copy(s::unz64_s{H, S}) where {H, S} = unz64_s{H, S}(
    s.z_filefunc, s.is64bitOpenFunction, s.filestream, copy(s.gi),
    s.byte_before_the_zipfile, s.num_file, s.pos_in_central_dir, s.current_file_ok,
    s.central_pos, s.size_central_dir, s.offset_central_dir, copy(s.cur_file_info),
    copy(s.cur_file_info_internal), s.pfile_in_zip_read, s.encrypted, s.isZip64
)

# PORT: unzip.c unzClone
# unzip.c (210-227): clone an unzFile; SWI's addition, for the memory source only
# DIVERGES: 1.
unzClone(::Nothing)::Nothing = nothing                                  # file==NULL
function unzClone(s::unz64_s{H, S})::Union{Nothing, unz64_s{H, S}} where {H, S}
    s.pfile_in_zip_read !== nothing && return nothing
    zio_has_clone(s.z_filefunc.zfile_func64) || return nothing
    c = _unz64_copy(s)
    c.filestream = ZCLONE64(c.z_filefunc, c.filestream)
    return c
end

# PORT: unzip.c unz64local_getShort
# unzip.c (233-252)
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

# PORT: unzip.c unz64local_getLong
# unzip.c (254-272)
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

# PORT: unzip.c unz64local_getLong64
# unzip.c (275-294)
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

# PORT: unzip.c strcmpcasenosensitive_internal
# unzip.c (297-315): My own strcmpi / strcasecmp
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

# PORT: unzip.c unzStringFileNameCompare
# unzip.c (337-347)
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

# PORT: unzip.c unz64local_SearchCentralDir
# unzip.c (361-414): locate the central directory of a zipfile (at the end, just before the global comment)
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

# PORT: unzip.c unz64local_SearchCentralDir64
# unzip.c (421-515): locate the zip64 central directory of a zipfile (at the end, just before the global comment)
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

# PORT: unzip.c unzGoToFirstFile
# unzip.c (1095-1108): set the current file of the zipfile to the first file
# DIVERGES: 1.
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

# PORT: unzip.c unz64local_DosDateToTmuDate
# unzip.c (786-796): translate date/time from Dos format to tm_unz
# DIVERGES: 9.
function unz64local_DosDateToTmuDate(ulDosDate::UInt, ptm::tm_unz)::Nothing
    uDate = UInt64(ulDosDate >> 16)
    ptm.tm_mday = (uDate & 0x1f) % Cint
    ptm.tm_mon = (((uDate & 0x1E0) ÷ 0x20) - 1) % Cint
    ptm.tm_year = (((uDate & 0x0FE00) ÷ 0x0200) + 1980) % Cint
    ptm.tm_hour = ((ulDosDate & 0xF800) ÷ 0x800) % Cint
    ptm.tm_min = ((ulDosDate & 0x7E0) ÷ 0x20) % Cint
    ptm.tm_sec = (2 * (ulDosDate & 0x1f)) % Cint
    return nothing
end

# PORT: unzip.c unz64local_GetCurrentFileInfoInternal
# unzip.c (801-1034): get info about the current file in the zipfile, with internal only info.
# The three optional buffers (`nothing` is NULL) are byte vectors at least as long as their size argument, except that a name or a comment that
# fits gets its NUL at index `size + 1` (the C's `*(szFileName+size_filename)='\0'`).
# DIVERGES: 2. 5. 6. 7. 8. 9. The buffers are `@nospecialize`: the caller hands on three unions, eight combinations for one body.
unz64local_GetCurrentFileInfoInternal(
    ::Nothing, ::Union{Nothing, unz_file_info64},
    ::Union{Nothing, unz_file_info64_internal},
    @nospecialize(szFileName::Union{Nothing, Vector{UInt8}}), ::UInt,
    @nospecialize(extraField::Union{Nothing, Vector{UInt8}}), ::UInt,
    @nospecialize(szComment::Union{Nothing, Vector{UInt8}}), ::UInt
)::Cint = UNZ_PARAMERROR  # file==NULL
function unz64local_GetCurrentFileInfoInternal(
    s::unz64_s{H, S}, pfile_info::Union{Nothing, unz_file_info64},
    pfile_info_internal::Union{Nothing, unz_file_info64_internal},
    @nospecialize(szFileName::Union{Nothing, Vector{UInt8}}), fileNameBufferSize::UInt,
    @nospecialize(extraField::Union{Nothing, Vector{UInt8}}), extraFieldBufferSize::UInt,
    @nospecialize(szComment::Union{Nothing, Vector{UInt8}}), commentBufferSize::UInt
)::Cint where {H, S}
    file_info = unz_file_info64()
    file_info_internal = unz_file_info64_internal()
    err = UNZ_OK
    lSeek = Int64(0)
    ff = s.z_filefunc
    fs = s.filestream

    if ZSEEK64(
        ff, fs, s.pos_in_central_dir + s.byte_before_the_zipfile, ZLIB_FILEFUNC_SEEK_SET
    ) != 0
        err = UNZ_ERRNO
    end

    # we check the magic
    if err == UNZ_OK
        (e, uMagic) = unz64local_getLong(ff, fs)
        if e != UNZ_OK
            err = UNZ_ERRNO
        elseif uMagic != 0x02014b50
            err = UNZ_BADZIPFILE
        end
    end

    (e, file_info.version) = unz64local_getShort(ff, fs)
    e != UNZ_OK && (err = UNZ_ERRNO)
    (e, file_info.version_needed) = unz64local_getShort(ff, fs)
    e != UNZ_OK && (err = UNZ_ERRNO)
    (e, file_info.flag) = unz64local_getShort(ff, fs)
    e != UNZ_OK && (err = UNZ_ERRNO)
    (e, file_info.compression_method) = unz64local_getShort(ff, fs)
    e != UNZ_OK && (err = UNZ_ERRNO)
    (e, file_info.dosDate) = unz64local_getLong(ff, fs)
    e != UNZ_OK && (err = UNZ_ERRNO)

    unz64local_DosDateToTmuDate(file_info.dosDate, file_info.tmu_date)

    (e, file_info.crc) = unz64local_getLong(ff, fs)
    e != UNZ_OK && (err = UNZ_ERRNO)

    (e, uL) = unz64local_getLong(ff, fs)
    e != UNZ_OK && (err = UNZ_ERRNO)
    file_info.compressed_size = uL

    (e, uL) = unz64local_getLong(ff, fs)
    e != UNZ_OK && (err = UNZ_ERRNO)
    file_info.uncompressed_size = uL

    (e, file_info.size_filename) = unz64local_getShort(ff, fs)
    e != UNZ_OK && (err = UNZ_ERRNO)
    (e, file_info.size_file_extra) = unz64local_getShort(ff, fs)
    e != UNZ_OK && (err = UNZ_ERRNO)
    (e, file_info.size_file_comment) = unz64local_getShort(ff, fs)
    e != UNZ_OK && (err = UNZ_ERRNO)
    (e, file_info.disk_num_start) = unz64local_getShort(ff, fs)
    e != UNZ_OK && (err = UNZ_ERRNO)
    (e, file_info.internal_fa) = unz64local_getShort(ff, fs)
    e != UNZ_OK && (err = UNZ_ERRNO)
    (e, file_info.external_fa) = unz64local_getLong(ff, fs)
    e != UNZ_OK && (err = UNZ_ERRNO)

    # relative offset of local header
    (e, uL) = unz64local_getLong(ff, fs)
    e != UNZ_OK && (err = UNZ_ERRNO)
    file_info_internal.offset_curfile = uL

    lSeek += file_info.size_filename % Int64

    if err == UNZ_OK && szFileName !== nothing
        if file_info.size_filename < fileNameBufferSize
            szFileName[Int(file_info.size_filename) + 1] = 0x00
            uSizeRead = file_info.size_filename
        else
            uSizeRead = fileNameBufferSize
        end

        if file_info.size_filename > 0 && fileNameBufferSize > 0
            if ZREAD64(ff, fs, szFileName, uSizeRead) != uSizeRead
                err = UNZ_ERRNO
            end
        end
        lSeek -= uSizeRead % Int64
    end

    # Read extrafield
    if err == UNZ_OK && extraField !== nothing
        if file_info.size_file_extra < extraFieldBufferSize
            uSizeRead = file_info.size_file_extra
        else
            uSizeRead = extraFieldBufferSize
        end

        if lSeek != 0
            if ZSEEK64(ff, fs, lSeek % UInt64, ZLIB_FILEFUNC_SEEK_CUR) == 0
                lSeek = Int64(0)
            else
                err = UNZ_ERRNO
            end
        end

        if file_info.size_file_extra > 0 && extraFieldBufferSize > 0
            if ZREAD64(ff, fs, extraField, uSizeRead) != uSizeRead
                err = UNZ_ERRNO
            end
        end

        lSeek += (file_info.size_file_extra % Int64) - (uSizeRead % Int64)
    else
        lSeek += file_info.size_file_extra % Int64
    end

    if err == UNZ_OK && file_info.size_file_extra != 0
        acc = UInt(0)

        # since lSeek now points to after the extra field we need to move back
        lSeek -= file_info.size_file_extra % Int64

        if lSeek != 0
            if ZSEEK64(ff, fs, lSeek % UInt64, ZLIB_FILEFUNC_SEEK_CUR) == 0
                lSeek = Int64(0)
            else
                err = UNZ_ERRNO
            end
        end

        while acc < file_info.size_file_extra
            (e, headerId) = unz64local_getShort(ff, fs)
            e != UNZ_OK && (err = UNZ_ERRNO)

            (e, dataSize) = unz64local_getShort(ff, fs)
            e != UNZ_OK && (err = UNZ_ERRNO)

            # ZIP64 extra fields
            if headerId == 0x0001
                if file_info.uncompressed_size == MAXU32
                    (e, file_info.uncompressed_size) = unz64local_getLong64(ff, fs)
                    e != UNZ_OK && (err = UNZ_ERRNO)
                end

                if file_info.compressed_size == MAXU32
                    (e, file_info.compressed_size) = unz64local_getLong64(ff, fs)
                    e != UNZ_OK && (err = UNZ_ERRNO)
                end

                if file_info_internal.offset_curfile == MAXU32
                    # Relative Header offset
                    (e, file_info_internal.offset_curfile) = unz64local_getLong64(ff, fs)
                    e != UNZ_OK && (err = UNZ_ERRNO)
                end

                if file_info.disk_num_start == 0xffff
                    # Disk Start Number
                    (e, file_info.disk_num_start) = unz64local_getLong(ff, fs)
                    e != UNZ_OK && (err = UNZ_ERRNO)
                end
            else
                if ZSEEK64(ff, fs, dataSize, ZLIB_FILEFUNC_SEEK_CUR) != 0
                    err = UNZ_ERRNO
                end
            end

            acc += 2 + 2 + dataSize
        end
    end

    if err == UNZ_OK && szComment !== nothing
        if file_info.size_file_comment < commentBufferSize
            szComment[Int(file_info.size_file_comment) + 1] = 0x00
            uSizeRead = file_info.size_file_comment
        else
            uSizeRead = commentBufferSize
        end

        if lSeek != 0
            if ZSEEK64(ff, fs, lSeek % UInt64, ZLIB_FILEFUNC_SEEK_CUR) == 0
                lSeek = Int64(0)
            else
                err = UNZ_ERRNO
            end
        end

        if file_info.size_file_comment > 0 && commentBufferSize > 0
            if ZREAD64(ff, fs, szComment, uSizeRead) != uSizeRead
                err = UNZ_ERRNO
            end
        end
        lSeek += (file_info.size_file_comment % Int64) - (uSizeRead % Int64)
    else
        lSeek += file_info.size_file_comment % Int64
    end

    if err == UNZ_OK && pfile_info !== nothing
        _assign_file_info!(pfile_info, file_info)
    end
    if err == UNZ_OK && pfile_info_internal !== nothing
        pfile_info_internal.offset_curfile = file_info_internal.offset_curfile
    end

    return err
end

# `*pfile_info = file_info` (a struct copy): every field; `tmu_date` is handed over (`file_info` is a local that dies with the call).
function _assign_file_info!(dst::unz_file_info64, src::unz_file_info64)::Nothing
    dst.version = src.version
    dst.version_needed = src.version_needed
    dst.flag = src.flag
    dst.compression_method = src.compression_method
    dst.dosDate = src.dosDate
    dst.crc = src.crc
    dst.compressed_size = src.compressed_size
    dst.uncompressed_size = src.uncompressed_size
    dst.size_filename = src.size_filename
    dst.size_file_extra = src.size_file_extra
    dst.size_file_comment = src.size_file_comment
    dst.disk_num_start = src.disk_num_start
    dst.internal_fa = src.internal_fa
    dst.external_fa = src.external_fa
    dst.tmu_date = src.tmu_date
    return nothing
end

# PORT: unzip.c unzGetCurrentFileInfo64
# unzip.c (1043-1052): write info about the current file of the zipfile (no preparation of the structure is needed)
# DIVERGES: 8.
unzGetCurrentFileInfo64(
    file::Union{Nothing, unz64_s}, pfile_info::Union{Nothing, unz_file_info64},
    szFileName::Union{Nothing, Vector{UInt8}}, fileNameBufferSize::UInt,
    extraField::Union{Nothing, Vector{UInt8}}, extraFieldBufferSize::UInt,
    szComment::Union{Nothing, Vector{UInt8}}, commentBufferSize::UInt
)::Cint = unz64local_GetCurrentFileInfoInternal(
    file, pfile_info, nothing, szFileName, fileNameBufferSize, extraField,
    extraFieldBufferSize, szComment, commentBufferSize
)

# PORT: unzip.c unzGoToNextFile
# unzip.c (1115-1136): set the current file of the zipfile to the next file;
# UNZ_END_OF_LIST_OF_FILE if the actual file was the latest
unzGoToNextFile(::Nothing)::Cint = UNZ_PARAMERROR
function unzGoToNextFile(s::unz64_s)::Cint
    s.current_file_ok == 0 && return UNZ_END_OF_LIST_OF_FILE
    if s.gi.number_entry != 0xffff                  # 2^16 files overflow hack
        if s.num_file + 1 == s.gi.number_entry
            return UNZ_END_OF_LIST_OF_FILE
        end
    end
    s.pos_in_central_dir +=
        UInt64(SIZECENTRALDIRITEM) + s.cur_file_info.size_filename +
        s.cur_file_info.size_file_extra + s.cur_file_info.size_file_comment
    s.num_file += 1
    err = unz64local_GetCurrentFileInfoInternal(
        s, s.cur_file_info, s.cur_file_info_internal, nothing, UInt(0), nothing, UInt(0),
        nothing, UInt(0)
    )
    s.current_file_ok = (err == UNZ_OK) ? 1 : 0
    return err
end

# PORT: unzip.c unzLocateFile
# unzip.c (1147-1201): try to locate the file szFileName in the zipfile (the name is a byte vector without NUL); for the
# iCaseSensitivity signification see unzStringFileNameCompare. UNZ_OK if the file is found (it becomes the current file),
# UNZ_END_OF_LIST_OF_FILE if it is not.
# DIVERGES: 1. 8.
unzLocateFile(::Nothing, ::AbstractVector{UInt8}, ::Integer)::Cint = UNZ_PARAMERROR
function unzLocateFile(
    s::unz64_s, szFileName::AbstractVector{UInt8}, iCaseSensitivity::Integer
)::Cint
    # strlen(szFileName)>=UNZ_MAXFILENAMEINZIP
    length(szFileName) >= UNZ_MAXFILENAMEINZIP && return UNZ_PARAMERROR
    s.current_file_ok == 0 && return UNZ_END_OF_LIST_OF_FILE

    # Save the current state
    num_fileSaved = s.num_file
    pos_in_central_dirSaved = s.pos_in_central_dir
    cur_file_infoSaved = copy(s.cur_file_info)
    cur_file_info_internalSaved = copy(s.cur_file_info_internal)

    err = unzGoToFirstFile(s)

    while err == UNZ_OK
        szCurrentFileName = zeros(UInt8, UNZ_MAXFILENAMEINZIP + 1)
        err = unzGetCurrentFileInfo64(
            s, nothing, szCurrentFileName, UInt(UNZ_MAXFILENAMEINZIP), nothing, UInt(0),
            nothing, UInt(0)
        )

        if err == UNZ_OK
            n =
                something(
                    findfirst(==(0x00), szCurrentFileName), length(szCurrentFileName) + 1
                ) - 1
            if unzStringFileNameCompare(
                @view(szCurrentFileName[1:n]), szFileName, Int(iCaseSensitivity)
            ) == 0
                return UNZ_OK
            end
            err = unzGoToNextFile(s)
        end
    end

    # We failed, so restore the state of the 'current file' to where we were.
    s.num_file = num_fileSaved
    s.pos_in_central_dir = pos_in_central_dirSaved
    s.cur_file_info = cur_file_infoSaved
    s.cur_file_info_internal = cur_file_info_internalSaved
    return err
end

# PORT: unzip.c unzCloseCurrentFile
# unzip.c (1904-1942): close the file in zip opened with unzOpenCurrentFile; UNZ_CRCERROR if all the file was read but
# the CRC is not good
# DIVERGES: 10.
unzCloseCurrentFile(::Nothing)::Cint = UNZ_PARAMERROR
function unzCloseCurrentFile(s::unz64_s)::Cint
    err = UNZ_OK
    pfile_in_zip_read_info = s.pfile_in_zip_read
    pfile_in_zip_read_info === nothing && return UNZ_PARAMERROR

    if pfile_in_zip_read_info.rest_read_uncompressed == 0 && pfile_in_zip_read_info.raw == 0
        if pfile_in_zip_read_info.crc32 != pfile_in_zip_read_info.crc32_wait
            err = UNZ_CRCERROR
        end
    end

    pfile_in_zip_read_info.read_buffer = UInt8[]                        # free(read_buffer); read_buffer = NULL
    if pfile_in_zip_read_info.stream_initialised == Z_DEFLATED
        if pfile_in_zip_read_info.stream != C_NULL
            zlib_inflate_end!(pfile_in_zip_read_info.stream)
        end
    end
    z_stream_free(pfile_in_zip_read_info.stream)                       # the C embeds the z_stream: free(pfile_in_zip_read_info)
    pfile_in_zip_read_info.stream = C_NULL
    pfile_in_zip_read_info.stream_initialised = 0
    s.pfile_in_zip_read = nothing
    return err
end

# PORT: unzip.c unz64local_CheckCurrentFileCoherencyHeader
# unzip.c (1291-1371): read the local header of the current entry and check it against the central directory
# info; answers `(err, iSizeVar, offset_local_extrafield, size_local_extrafield)`: the size of the file name plus the extra field in the local header, the
# offset and the size of the local extra field
# DIVERGES: 5. 9. 11.
function unz64local_CheckCurrentFileCoherencyHeader(
    s::unz64_s
)::Tuple{Cint, Cuint, UInt64, Cuint}
    err = UNZ_OK
    ff = s.z_filefunc
    fs = s.filestream
    piSizeVar = Cuint(0)
    poffset_local_extrafield = UInt64(0)
    psize_local_extrafield = Cuint(0)

    if ZSEEK64(
        ff, fs, s.cur_file_info_internal.offset_curfile + s.byte_before_the_zipfile,
        ZLIB_FILEFUNC_SEEK_SET
    ) != 0
        return (UNZ_ERRNO, piSizeVar, poffset_local_extrafield, psize_local_extrafield)
    end

    if err == UNZ_OK
        (e, uMagic) = unz64local_getLong(ff, fs)
        if e != UNZ_OK
            err = UNZ_ERRNO
        elseif uMagic != 0x04034b50
            err = UNZ_BADZIPFILE
        end
    end

    (e, uData) = unz64local_getShort(ff, fs)                    # version
    e != UNZ_OK && (err = UNZ_ERRNO)

    (e, uFlags) = unz64local_getShort(ff, fs)
    e != UNZ_OK && (err = UNZ_ERRNO)

    (e, uData) = unz64local_getShort(ff, fs)                    # compression method
    if e != UNZ_OK
        err = UNZ_ERRNO
    elseif err == UNZ_OK && uData != s.cur_file_info.compression_method
        err = UNZ_BADZIPFILE
    end

    if err == UNZ_OK && s.cur_file_info.compression_method != 0 &&
        s.cur_file_info.compression_method != Z_BZIP2ED &&
        s.cur_file_info.compression_method != Z_DEFLATED
        err = UNZ_BADZIPFILE
    end

    (e, uData) = unz64local_getLong(ff, fs)                     # date/time
    e != UNZ_OK && (err = UNZ_ERRNO)

    (e, uData) = unz64local_getLong(ff, fs)                     # crc
    if e != UNZ_OK
        err = UNZ_ERRNO
    elseif err == UNZ_OK && uData != s.cur_file_info.crc && (uFlags & 8) == 0
        err = UNZ_BADZIPFILE
    end

    (e, uData) = unz64local_getLong(ff, fs)                     # size compr
    if e != UNZ_OK
        err = UNZ_ERRNO
    elseif uData != 0xFFFFFFFF && err == UNZ_OK &&
        uData != s.cur_file_info.compressed_size && (uFlags & 8) == 0
        err = UNZ_BADZIPFILE
    end

    (e, uData) = unz64local_getLong(ff, fs)                     # size uncompr
    if e != UNZ_OK
        err = UNZ_ERRNO
    elseif uData != 0xFFFFFFFF && err == UNZ_OK &&
        uData != s.cur_file_info.uncompressed_size && (uFlags & 8) == 0
        err = UNZ_BADZIPFILE
    end

    (e, size_filename) = unz64local_getShort(ff, fs)
    if e != UNZ_OK
        err = UNZ_ERRNO
    elseif err == UNZ_OK && size_filename != s.cur_file_info.size_filename
        err = UNZ_BADZIPFILE
    end

    piSizeVar += size_filename % Cuint

    (e, size_extra_field) = unz64local_getShort(ff, fs)
    e != UNZ_OK && (err = UNZ_ERRNO)
    poffset_local_extrafield =
        s.cur_file_info_internal.offset_curfile + UInt64(SIZEZIPLOCALHEADER) +
        UInt64(size_filename)
    psize_local_extrafield = size_extra_field % Cuint

    piSizeVar += size_extra_field % Cuint

    return (err, piSizeVar, poffset_local_extrafield, psize_local_extrafield)
end

# PORT: unzip.c unzOpenCurrentFile3
# unzip.c (1377-1545): open for reading data the current file in the zipfile; UNZ_OK when it is opened
# DIVERGES: 5. 12.
unzOpenCurrentFile3(
    ::Nothing, ::Union{Nothing, Base.RefValue{Cint}}, ::Union{Nothing, Base.RefValue{Cint}},
    ::Cint, ::Union{Nothing, Vector{UInt8}}
)::Cint = UNZ_PARAMERROR         # file==NULL
function unzOpenCurrentFile3(
    s::unz64_s{H, S}, method::Union{Nothing, Base.RefValue{Cint}},
    level::Union{Nothing, Base.RefValue{Cint}}, raw::Cint,
    password::Union{Nothing, Vector{UInt8}}
)::Cint where {H, S}
    err = UNZ_OK
    password !== nothing && return UNZ_PARAMERROR                       # NOUNCRYPT

    s.current_file_ok == 0 && return UNZ_PARAMERROR

    if s.pfile_in_zip_read !== nothing
        unzCloseCurrentFile(s)
    end

    (e, iSizeVar, offset_local_extrafield, size_local_extrafield) = unz64local_CheckCurrentFileCoherencyHeader(
        s
    )
    e != UNZ_OK && return UNZ_BADZIPFILE

    read_buffer = Vector{UInt8}(undef, UNZ_BUFSIZE)
    stream = z_stream_alloc()                                           # the C embeds the z_stream in the record
    pos_local_extrafield = UInt64(0)
    stream_initialised = UInt(0)

    if method !== nothing
        method[] = s.cur_file_info.compression_method % Cint
    end

    if level !== nothing
        level[] = 6
        flag6 = s.cur_file_info.flag & 0x06
        if flag6 == 6
            level[] = 1
        elseif flag6 == 4
            level[] = 2
        elseif flag6 == 2
            level[] = 9
        end
    end

    if s.cur_file_info.compression_method != 0 &&
        s.cur_file_info.compression_method != Z_BZIP2ED &&
        s.cur_file_info.compression_method != Z_DEFLATED
        err = UNZ_BADZIPFILE
    end

    unsafe_store!(Ptr{UInt}(stream + Z_STREAM_OFF_TOTAL_OUT), UInt(0))  # stream.total_out = 0

    if s.cur_file_info.compression_method == Z_BZIP2ED && raw == 0
        raw = Cint(1)                                                   # no HAVE_BZIP2
    elseif s.cur_file_info.compression_method == Z_DEFLATED && raw == 0
        unsafe_store!(Ptr{Ptr{Cvoid}}(stream + Z_STREAM_OFF_ZALLOC), C_NULL)
        unsafe_store!(Ptr{Ptr{Cvoid}}(stream + Z_STREAM_OFF_ZFREE), C_NULL)
        unsafe_store!(Ptr{Ptr{Cvoid}}(stream + Z_STREAM_OFF_OPAQUE), C_NULL)
        unsafe_store!(Ptr{Ptr{Cvoid}}(stream + Z_STREAM_OFF_NEXT_IN), C_NULL)
        unsafe_store!(Ptr{Cuint}(stream + Z_STREAM_OFF_AVAIL_IN), Cuint(0))

        err = zlib_inflate_init2!(stream, Cint(-MAX_WBITS))
        if err == Z_OK
            stream_initialised = UInt(Z_DEFLATED)
        else
            z_stream_free(stream)                                       # free(read_buffer); free(pfile_in_zip_read_info)
            return err
        end
    end

    pfile_in_zip_read_info = file_in_zip64_read_info_s{H, S}(
        read_buffer, stream,
        s.cur_file_info_internal.offset_curfile + UInt64(SIZEZIPLOCALHEADER) +
        UInt64(iSizeVar),
        stream_initialised, offset_local_extrafield, size_local_extrafield,
        pos_local_extrafield, UInt64(0), UInt(0), s.cur_file_info.crc,
        s.cur_file_info.compressed_size, s.cur_file_info.uncompressed_size,
        s.z_filefunc, s.filestream, s.cur_file_info.compression_method,
        s.byte_before_the_zipfile, raw
    )

    unsafe_store!(Ptr{Cuint}(stream + Z_STREAM_OFF_AVAIL_IN), Cuint(0))  # stream.avail_in = 0

    s.pfile_in_zip_read = pfile_in_zip_read_info
    s.encrypted = 0

    return UNZ_OK
end

# PORT: unzip.c unzOpenCurrentFile
# unzip.c (1547-1549)
unzOpenCurrentFile(::Nothing)::Cint = UNZ_PARAMERROR
unzOpenCurrentFile(s::unz64_s)::Cint =
    unzOpenCurrentFile3(s, nothing, nothing, Cint(0), nothing)

# PORT: unzip.c unzReadCurrentFile
# unzip.c (1586-1791): read `len` bytes from the current file inside the zip into `buf` (index 1 on); the number of bytes copied,
# UNZ_EOF (0) at the end of the file, or an error (< 0). A stored (or raw) entry is copied from `read_buffer`, a deflate entry is inflated
# (`Z_SYNC_FLUSH`); `read_buffer` is refilled from the source in `UNZ_BUFSIZE` blocks.
# DIVERGES: 13.
unzReadCurrentFile(::Nothing, ::Vector{UInt8}, ::UInt)::Cint = UNZ_PARAMERROR
function unzReadCurrentFile(s::unz64_s, buf::Vector{UInt8}, len::UInt)::Cint
    err = UNZ_OK
    iRead = Cuint(0)
    pfile_in_zip_read_info = s.pfile_in_zip_read

    pfile_in_zip_read_info === nothing && return UNZ_PARAMERROR

    # (`read_buffer == NULL`: an entry record whose buffer was freed has the empty vector, see `unzCloseCurrentFile`)
    isempty(pfile_in_zip_read_info.read_buffer) && return UNZ_END_OF_LIST_OF_FILE
    len == 0 && return Cint(0)
    @assert len <= length(buf) "unzReadCurrentFile: len exceeds the buffer"

    rd = pfile_in_zip_read_info
    stream = rd.stream
    GC.@preserve buf rd begin
        z_stream_set_next_out!(stream, pointer(buf))

        z_stream_set_avail_out!(stream, len % Cuint)

        if len > rd.rest_read_uncompressed && rd.raw == 0
            z_stream_set_avail_out!(stream, rd.rest_read_uncompressed % Cuint)
        end

        if len > rd.rest_read_compressed + UInt64(z_stream_avail_in(stream)) && rd.raw != 0
            z_stream_set_avail_out!(
                stream, (rd.rest_read_compressed % Cuint) + z_stream_avail_in(stream)
            )
        end

        while z_stream_avail_out(stream) > 0
            if z_stream_avail_in(stream) == 0 && rd.rest_read_compressed > 0
                uReadThis = Cuint(UNZ_BUFSIZE)
                if rd.rest_read_compressed < uReadThis
                    uReadThis = rd.rest_read_compressed % Cuint
                end
                uReadThis == 0 && return UNZ_EOF
                if ZSEEK64(
                    rd.z_filefunc, rd.filestream,
                    rd.pos_in_zipfile + rd.byte_before_the_zipfile,
                    ZLIB_FILEFUNC_SEEK_SET
                ) != 0
                    return UNZ_ERRNO
                end
                if ZREAD64(rd.z_filefunc, rd.filestream, rd.read_buffer, uReadThis) !=
                    uReadThis
                    return UNZ_ERRNO
                end

                rd.pos_in_zipfile += uReadThis

                rd.rest_read_compressed -= uReadThis

                z_stream_set_next_in!(stream, pointer(rd.read_buffer))
                z_stream_set_avail_in!(stream, uReadThis)
            end

            if rd.compression_method == 0 || rd.raw != 0
                if z_stream_avail_in(stream) == 0 && rd.rest_read_compressed == 0
                    return (iRead == 0) ? UNZ_EOF : (iRead % Cint)
                end

                if z_stream_avail_out(stream) < z_stream_avail_in(stream)
                    uDoCopy = z_stream_avail_out(stream)
                else
                    uDoCopy = z_stream_avail_in(stream)
                end

                pin = z_stream_next_in(stream)
                pout = z_stream_next_out(stream)
                for i in 0:(Int(uDoCopy) - 1)
                    unsafe_store!(pout, unsafe_load(pin, i + 1), i + 1)
                end

                rd.total_out_64 = rd.total_out_64 + uDoCopy

                rd.crc32 = zlib_crc32(rd.crc32, z_stream_next_out(stream), uDoCopy)
                rd.rest_read_uncompressed -= uDoCopy
                z_stream_set_avail_in!(stream, z_stream_avail_in(stream) - uDoCopy)
                z_stream_set_avail_out!(stream, z_stream_avail_out(stream) - uDoCopy)
                z_stream_set_next_out!(stream, pout + uDoCopy)
                z_stream_set_next_in!(stream, pin + uDoCopy)
                unsafe_store!(
                    Ptr{UInt}(stream + Z_STREAM_OFF_TOTAL_OUT),
                    z_stream_total_out(stream) + uDoCopy
                )
                iRead += uDoCopy
            elseif rd.compression_method == Z_BZIP2ED
                # `#ifdef HAVE_BZIP2` is unset: the branch is empty and unreachable (`unzOpenCurrentFile3` made the entry raw)
            else
                flush = Z_SYNC_FLUSH

                uTotalOutBefore = UInt64(z_stream_total_out(stream))
                bufBefore = z_stream_next_out(stream)

                err = zlib_inflate!(stream, flush)

                if err >= 0 && z_stream_msg(stream) !== nothing
                    err = Z_DATA_ERROR
                end

                uTotalOutAfter = UInt64(z_stream_total_out(stream))
                # Detect overflow, because z_stream.total_out is uLong (32 bits)
                if uTotalOutAfter < uTotalOutBefore
                    uTotalOutAfter += UInt64(1) << 32
                end
                uOutThis = uTotalOutAfter - uTotalOutBefore

                rd.total_out_64 = rd.total_out_64 + uOutThis

                rd.crc32 = zlib_crc32(rd.crc32, bufBefore, uOutThis % Cuint)

                rd.rest_read_uncompressed -= uOutThis

                iRead += (uTotalOutAfter - uTotalOutBefore) % Cuint

                if err == Z_STREAM_END
                    return (iRead == 0) ? UNZ_EOF : (iRead % Cint)
                end
                err != Z_OK && break
            end
        end
    end

    err == Z_OK && return iRead % Cint
    return err
end

# PORT: unzip.c unzGetOffset64
# unzip.c (1977-1989): the position of the current file's entry in the central directory (0 when there is no current file or
# the walk is past the last entry)
unzGetOffset64(::Nothing)::UInt64 = UInt64(0)
function unzGetOffset64(s::unz64_s)::UInt64
    s.current_file_ok == 0 && return UInt64(0)
    if s.gi.number_entry != 0 && s.gi.number_entry != 0xffff
        s.num_file == s.gi.number_entry && return UInt64(0)
    end
    return s.pos_in_central_dir
end

# PORT: unzip.c unzSetOffset64
# unzip.c (2000-2015): make the entry at central-directory position `pos` the current file and read its info
unzSetOffset64(::Nothing, ::UInt64)::Cint = UNZ_PARAMERROR
function unzSetOffset64(s::unz64_s, pos::UInt64)::Cint
    s.pos_in_central_dir = pos
    s.num_file = s.gi.number_entry                  # hack
    err = unz64local_GetCurrentFileInfoInternal(
        s, s.cur_file_info, s.cur_file_info_internal, nothing, UInt(0), nothing, UInt(0),
        nothing, UInt(0)
    )
    s.current_file_ok = (err == UNZ_OK) ? 1 : 0
    return err
end

# PORT: unzip.c unzOpenInternal
# unzip.c (526-703): open a Zip file; `path` is what the source's open function takes (a file name, a stream, a memory region)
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

# PORT: unzip.c unzOpen2_64
# unzip.c (718-730): open a Zip file with the caller's low level API (src/minizip/ioapi.jl)
# DIVERGES: 1. 3 (the NULL table has no code yet (by design): `pzlib_filefunc_def` is required).
function unzOpen2_64(
    path, pzlib_filefunc_def::S
)::Union{Nothing, unz64_s{H, S}} where {H, S <: ZipSource{H}}
    zlib_filefunc64_32_def_fill = ZFilefunc64_32(pzlib_filefunc_def)
    return unzOpenInternal(path, zlib_filefunc64_32_def_fill, Cint(1))
end

# PORT: unzip.c unzClose
# unzip.c (745-757): close a ZipFile opened with unzOpen; an entry still open is closed first
# DIVERGES: 1.
unzClose(::Nothing)::Cint = UNZ_PARAMERROR
function unzClose(s::unz64_s)::Cint
    if s.pfile_in_zip_read !== nothing
        unzCloseCurrentFile(s)
    end

    ZCLOSE64(s.z_filefunc, s.filestream)
    return UNZ_OK
end
