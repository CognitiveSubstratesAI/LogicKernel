# UPSTREAM: swipl-devel src/minizip/zip.c @ 18168e629eab
# UPSTREAM: swipl-devel src/minizip/zip.h @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (C) 1998-2010 Gilles Vollant (minizip) ( http://www.winimage.com/zLibDll/minizip.html )
# COPYRIGHT: Modifications for Zip64 support Copyright (C) 2009-2010 Mathias Svensson ( http://result42.com )
# allow-new-artifact: a hand port of the reached subset of the pin's minizip (D-1006 (5): inside the D-1002 (5) fence), ZIP1-4a
#
# ZIP1-4a (evidence/R2/zip1_plan.md section 4): PART 1 OF THE WRITER. zip.c at the pin, the parts pl-zip.c reaches: the structs (`linkedlist_datablock_internal`,
# `linkedlist_data`, `curfile64_info`, `zip64_internal`, `tm_zip`, `zip_fileinfo`), the central-directory block list (`allocate_new_datablock`, `init_linkedlist`,
# `add_data_in_datablock`), the writers (`zip64local_putValue`, `zip64local_putValue_inmemory`, `zip64local_TmzDateToDosDate`), `zipOpen3`/`zipOpen2_64`
# (a NEW archive), `Write_LocalFileHeader`, `zipOpenNewFileInZip4_64` and `zip64FlushWriteBuffer`. ZIP1-4b adds `zipWriteInFileInZip`, `zipCloseFileInZipRaw64`,
# `zipCloseFileInZip`, the end-record writers and `zipClose` (the block-list releases `free_datablock`/`free_linkedlist` come with it: nothing here frees).
# Not ported (never reached, plan section 0 finding 2): append mode (`LoadCentralDirectoryRecord` and both `SearchCentralDir*` of zip.c, ~365 lines), the
# 32-bit API (`zipOpen`, `zipOpen2`, `zipOpen64`, `zipOpenNewFileInZip`..`zipOpenNewFileInZip3_64`, `zipOpenNewFileInZip4`), crypt, bzip2 (`HAVE_BZIP2` is unset
# in the SWI build), `zipRemoveExtraInfoBlock`. Nothing here has run (no Julia process was started when this file was written).
#
# DIVERGES (file-wide; numbering continues src/minizip/unzip.jl's 1-13):
#  14. `zipFile` (a `void *` to a `zip64_internal`) is the `zip64_internal{H,S}` object itself, `NULL` is `nothing`: `zipOpen3` and `zipOpen2_64` answer
#      `Union{Nothing, zip64_internal}`; `zipOpenNewFileInZip4_64(::Nothing, ...)` is the `file == NULL` test (`ZIP_PARAMERROR`; the `NOCRYPT` password test
#      before it answers the same). The struct is parametrised by the handle type `H` and the source `S` of src/minizip/ioapi.jl (its DIVERGES 1).
#      `ZFilefunc64_32` is the 64-bit table only (ioapi.jl DIVERGES 1); a NULL table (`pzlib_filefunc_def == NULL`, the stdio default) is not ported
#      (ioapi.jl DIVERGES 5): `zipOpen2_64` requires its table.
#  15. THE NAME `Z_BUFSIZE` is taken by src/pl-zlib.jl (`SIO_BUFSIZE`, zlib4pl's buffer), so zip.c's `Z_BUFSIZE` (64*1024) is `ZIP_BUFSIZE` here.
#  16. APPEND MODE. `zipOpen3` is ported for `append` `APPEND_STATUS_CREATE` and `APPEND_STATUS_CREATEAFTER` only (the seek to the end is two lines). pl-zip.c
#      passes `false` (0) at 620 and 1366, so `APPEND_STATUS_ADDINZIP` (the `LoadCentralDirectoryRecord` call) is not reached: it answers `err = ZIP_INTERNALERROR`
#      (the C's failing return: the stream stays open, as the C's `free(zi); return NULL` leaves it), and `globalcomment` is the C's `ziinit.globalcomment`,
#      NULL for a new archive. `globalcomment` (`zipcharpc *`) is `nothing` or a `Ref{Union{Nothing, Vector{UInt8}}}` the function stores NULL into.
#      The C builds `ziinit` on the stack before `zi = ALLOC(...)` and copies it (`*zi = ziinit`); here the one object is built after the open (ZIP1-1's
#      unzOpenInternal, DIVERGES 3): nothing between the open and the copy reads it. `ALLOC` failures (a NULL return) are not modelled.
#  17. CRYPT. zip.c compiles its crypt code in (`NOCRYPT` is not defined by the build) but pl-zip.c always passes `password == NULL`, so every `password != NULL`
#      branch (the `flag |= 1`, the `crypthead` write, `zencode` in `zip64FlushWriteBuffer`, the `keys`/`pcrc_32_tab`/`crypt_header_size` fields, `encrypt` != 0)
#      is dead and not ported; a non-NULL password answers `ZIP_PARAMERROR`, as the `NOCRYPT` `#ifdef` at the head of `zipOpenNewFileInZip4_64` does. `encrypt` stays
#      a field (always 0). The `HAVE_BZIP2` branches (`bstream`, `Z_BZIP2ED` init) are absent: the method test at the head of the function refuses 12.
#  18. STRINGS AND BUFFERS. A `const char *` (file name, comment) and a `const void *` (extra field) is `nothing` (NULL) or a `Vector{UInt8}` without NUL (`strlen` is
#      its length, ZIP1-2's DIVERGES 8); the sizes (`size_t`, `uLong`) are `UInt`; a size above the vector's length is a BoundsError (undefined in the C). `char *central_header`
#      is a `Vector{UInt8}` of `size_centralheader + size_centralExtraFree` zeros (`ALLOC` is uninitialised), `buffered_data[Z_BUFSIZE]` a vector of `ZIP_BUFSIZE`
#      bytes; the C's pointer-plus-offset arguments (`central_header+4`) are the vector and a 0-based offset (`zip64local_putValue_inmemory(dest, offset, x, nbByte)`).
#  19. THE `z_stream`. The C embeds it in `curfile64_info`; here `ci.stream` is `z_stream_alloc`'s record (src/pl-zlib.jl), made by `zipOpen3`, reused by every
#      file, released by ZIP1-4b's `zipClose`. `next_out` holds the address of `ci.buffered_data` (a Julia vector's data does not move while the object lives;
#      callers of ZIP1-4b's writers `GC.@preserve` the archive); `total_in`, `total_out` and `data_type` have no setter in pl-zlib.jl and are stored by their
#      offsets. `Z_BINARY` is 0, `deflateInit2` is `zlib_deflate_init2!`.
#  20. C integer conversions: `(uLong)` of an `int` is the sign-extending `% UInt` (zip64local_TmzDateToDosDate's `tm_year`); `uLong`/`ZPOS64_T`/`uInt` arithmetic wraps
#      as the C's (`UInt`, `UInt64`, `Cuint`); the `short HeaderID` and `DataSize` of Write_LocalFileHeader are `Int16`, converted `% UInt64`.
#  21. THE `zip64local_putValue` OUT OF RANGE rule ("data overflow - hack for ZIP64") is kept: a value that does not fit `nbByte` bytes is all `0xff` bytes.
#      `x` is a `UInt64`; callers write the C's `(uLong)` casts as `UInt64(...)`.

# zip.h:72-77 and :112-114.
const ZIP_OK = Cint(0)
const ZIP_EOF = Cint(0)
const ZIP_ERRNO = Z_ERRNO
const ZIP_PARAMERROR = Cint(-102)
const ZIP_BADZIPFILE = Cint(-103)
const ZIP_INTERNALERROR = Cint(-104)
const APPEND_STATUS_CREATE = Cint(0)
const APPEND_STATUS_CREATEAFTER = Cint(1)
const APPEND_STATUS_ADDINZIP = Cint(2)

const Z_BINARY = Cint(0)                          # zlib.h
const ZIP_BUFSIZE = 64 * 1024                     # zip.c:66 Z_BUFSIZE (DIVERGES: 15)
const SIZEDATA_INDATABLOCK = 4096 - 4 * 4         # zip.c:110
const LOCALHEADERMAGIC = 0x04034b50               # zip.c:112
const CENTRALHEADERMAGIC = 0x02014b50             # zip.c:113
const ENDHEADERMAGIC = 0x06054b50                 # zip.c:114
const ZIP64ENDHEADERMAGIC = 0x6064b50             # zip.c:115
const ZIP64ENDLOCHEADERMAGIC = 0x7064b50          # zip.c:116
const FLAG_LOCALHEADER_OFFSET = 0x06              # zip.c:118
const CRC_LOCALHEADER_OFFSET = 0x0e               # zip.c:119
const SIZECENTRALHEADER = 0x2e                    # zip.c:121 (46)

const zip_copyright = " zip 1.01 Copyright 1998-2004 Gilles Vollant - http://www.winimage.com/zLibDll"

# zip.h:89-97 `tm_zip`: date/time info
mutable struct tm_zip
    tm_sec::Cint
    tm_min::Cint
    tm_hour::Cint
    tm_mday::Cint
    tm_mon::Cint
    tm_year::Cint
end
tm_zip() = tm_zip(0, 0, 0, 0, 0, 0)

# zip.h:99-107 `zip_fileinfo`
mutable struct zip_fileinfo
    tmz_date::tm_zip                              # date in understandable format
    dosDate::UInt                                 # if dosDate == 0, tmz_date is used
    internal_fa::UInt                             # internal file attributes, 2 bytes
    external_fa::UInt                             # external file attributes, 4 bytes
end
zip_fileinfo() = zip_fileinfo(tm_zip(), 0, 0, 0)

# zip.c:123-130 `linkedlist_datablock_internal`
mutable struct linkedlist_datablock_internal
    next_datablock::Union{Nothing, linkedlist_datablock_internal}
    avail_in_this_block::UInt
    filled_in_this_block::UInt
    unused::UInt                                  # for future use and alignment
    data::Vector{UInt8}                           # [SIZEDATA_INDATABLOCK]
end

# zip.c:132-136 `linkedlist_data`
mutable struct linkedlist_data
    first_block::Union{Nothing, linkedlist_datablock_internal}
    last_block::Union{Nothing, linkedlist_datablock_internal}
end

# zip.c:139-172 `curfile64_info` (DIVERGES: 17 the crypt and bzip2 fields, 19 the stream, 18 the buffers)
mutable struct curfile64_info
    stream::Ptr{Cvoid}                            # zLib stream structure for deflate
    stream_initialised::Cint                      # 1 is stream is initialised
    pos_in_buffered_data::Cuint                   # last written byte in buffered_data
    pos_local_header::UInt64                      # offset of the local header of the file currently writing
    central_header::Vector{UInt8}                 # central header data for the current file
    size_centralExtra::UInt
    size_centralheader::UInt                      # size of the central header for cur file
    size_centralExtraFree::UInt                   # extra bytes allocated to the centralheader but not used
    flag::UInt                                    # flag of the file currently writing
    method::Cint                                  # compression method of file currently writing
    raw::Cint                                     # 1 for directly writing raw data
    buffered_data::Vector{UInt8}                  # buffer contain compressed data to be written [Z_BUFSIZE]
    dosDate::UInt
    crc32::UInt
    encrypt::Cint
    zip64::Cint                                   # add ZIP64 extended information in the extra field
    pos_zip64extrainfo::UInt64
    totalCompressedData::UInt64
    totalUncompressedData::UInt64
end
curfile64_info(stream::Ptr{Cvoid}) = curfile64_info(
    stream, 0, 0, 0, UInt8[], 0, 0, 0, 0, 0, 0, zeros(UInt8, ZIP_BUFSIZE), 0, 0, 0, 0,
    0, 0, 0
)

# zip.c:174-190 `zip64_internal` (DIVERGES: 14, 16)
mutable struct zip64_internal{H, S <: ZipSource{H}}
    z_filefunc::ZFilefunc64_32{H, S}
    filestream::H                                 # io structure of the zipfile
    central_dir::linkedlist_data                  # datablock with central dir in construction
    in_opened_file_inzip::Cint                    # 1 if a file in the zip is currently writing
    ci::curfile64_info                            # info on the file currently writing
    begin_pos::UInt64                             # position of the beginning of the zipfile
    add_position_when_writing_offset::UInt64
    number_entry::UInt64
    globalcomment::Union{Nothing, Vector{UInt8}}
end

# ── the block list of the central directory under construction: zip.c 198-283 ────────────────────────────────────────────

# PORT: zip.c allocate_new_datablock (198-209)
# DIVERGES: 16 (no NULL return); `unused` is 0 (the C's is uninitialised), the data block is zeros.
function allocate_new_datablock()::linkedlist_datablock_internal
    return linkedlist_datablock_internal(
        nothing, UInt(SIZEDATA_INDATABLOCK), 0, 0, zeros(UInt8, SIZEDATA_INDATABLOCK)
    )
end

# PORT: zip.c init_linkedlist (220-222)
function init_linkedlist(ll::linkedlist_data)::Nothing
    ll.first_block = nothing
    ll.last_block = nothing
    return nothing
end

# PORT: zip.c add_data_in_datablock (230-278)
# DIVERGES: 18 (`buf` is a vector, its first `len` bytes are copied); 16 (`ll == NULL` and the NULL block checks are not modelled).
add_data_in_datablock(::Nothing, ::Vector{UInt8}, ::UInt)::Cint = ZIP_INTERNALERROR
function add_data_in_datablock(ll::linkedlist_data, buf::Vector{UInt8}, len::UInt)::Cint
    if ll.last_block === nothing
        ll.first_block = ll.last_block = allocate_new_datablock()
    end

    ldi = ll.last_block::linkedlist_datablock_internal
    from_copy = 1                                                       # `from_copy = (const unsigned char*)buf`

    while len > 0
        if ldi.avail_in_this_block == 0
            ldi.next_datablock = allocate_new_datablock()
            ldi = ldi.next_datablock::linkedlist_datablock_internal
            ll.last_block = ldi
        end

        if ldi.avail_in_this_block < len
            copy_this = ldi.avail_in_this_block % Cuint
        else
            copy_this = len % Cuint
        end

        to_copy = Int(ldi.filled_in_this_block) + 1                     # `&(ldi->data[ldi->filled_in_this_block])`

        for i in 0:(Int(copy_this) - 1)
            ldi.data[to_copy + i] = buf[from_copy + i]
        end

        ldi.filled_in_this_block += copy_this
        ldi.avail_in_this_block -= copy_this
        from_copy += Int(copy_this)
        len -= copy_this
    end
    return ZIP_OK
end

# ── little-endian writers and the DOS date: zip.c 290-341 ────────────────────────────────────────────────────────────────

# PORT: zip.c zip64local_putValue (290-310): inputs a long in LSB order to the given file; nbByte == 1, 2, 4 or 8
# DIVERGES: 18 (the 8-byte buffer is a vector), 21.
function zip64local_putValue(
    pzlib_filefunc_def::ZFilefunc64_32{H}, filestream::H, x::UInt64, nbByte::Int
)::Cint where {H}
    buf = zeros(UInt8, 8)
    for n in 0:(nbByte - 1)
        buf[n + 1] = (x & 0xff) % UInt8
        x >>= 8
    end
    if x != 0
        # data overflow - hack for ZIP64 (X Roche)
        for n in 0:(nbByte - 1)
            buf[n + 1] = 0xff
        end
    end

    if ZWRITE64(pzlib_filefunc_def, filestream, buf, UInt(nbByte)) != UInt(nbByte)
        return ZIP_ERRNO
    else
        return ZIP_OK
    end
end

# PORT: zip.c zip64local_putValue_inmemory (312-327)
# DIVERGES: 18 (`dest` is the vector, `offset` the C's `+N`, 0-based), 21.
function zip64local_putValue_inmemory(
    dest::Vector{UInt8}, offset::Int, x::UInt64, nbByte::Int
)::Nothing
    for n in 0:(nbByte - 1)
        dest[offset + n + 1] = (x & 0xff) % UInt8
        x >>= 8
    end

    if x != 0
        # data overflow - hack for ZIP64
        for n in 0:(nbByte - 1)
            dest[offset + n + 1] = 0xff
        end
    end
    return nothing
end

# PORT: zip.c zip64local_TmzDateToDosDate (332-341)
# DIVERGES: 20.
function zip64local_TmzDateToDosDate(ptm::tm_zip)::UInt
    year = ptm.tm_year % UInt
    if year >= 1980
        year -= 1980
    elseif year >= 80
        year -= 80
    end
    return (
        (
            (
                (ptm.tm_mday % UInt) + (32 * ((ptm.tm_mon + Cint(1)) % UInt)) + (512 * year)
            ) << 16
        ) |
        (
            ((ptm.tm_sec % UInt) ÷ 2) + (32 * (ptm.tm_min % UInt)) +
            (2048 * (ptm.tm_hour % UInt))
        )
    )
end

# ── opening: zip.c 829-921 ───────────────────────────────────────────────────────────────────────────────────────────────

# PORT: zip.c zipOpen3 (829-897): `append` is APPEND_STATUS_CREATE for a new archive (pl-zip.c passes false)
# DIVERGES: 14, 16.
function zipOpen3(
    pathname, append::Cint, globalcomment, pzlib_filefunc64_32_def::ZFilefunc64_32{H, S}
)::Union{Nothing, zip64_internal{H, S}} where {H, S}
    err = ZIP_OK

    z_filefunc = pzlib_filefunc64_32_def                                # zip.c:839 `ziinit.z_filefunc = *pzlib_filefunc64_32_def`

    filestream = ZOPEN64(
        z_filefunc, pathname,
        if (append == APPEND_STATUS_CREATE)
            (
            ZLIB_FILEFUNC_MODE_READ | ZLIB_FILEFUNC_MODE_WRITE | ZLIB_FILEFUNC_MODE_CREATE
        )
        else
            (
            ZLIB_FILEFUNC_MODE_READ | ZLIB_FILEFUNC_MODE_WRITE | ZLIB_FILEFUNC_MODE_EXISTING
        )
        end
    )

    if filestream === nothing
        return nothing
    end

    if append == APPEND_STATUS_CREATEAFTER
        ZSEEK64(z_filefunc, filestream, 0, ZLIB_FILEFUNC_SEEK_END)
    end

    ziinit = zip64_internal{H, S}(
        z_filefunc, filestream, linkedlist_data(nothing, nothing), 0,
        curfile64_info(z_stream_alloc()), ZTELL64(z_filefunc, filestream), 0, 0, nothing
    )
    init_linkedlist(ziinit.central_dir)

    # now we add file in a zipfile
    if append == APPEND_STATUS_ADDINZIP
        # Read and Cache Central Directory Records: LoadCentralDirectoryRecord is not ported (DIVERGES: 16)
        err = ZIP_INTERNALERROR
    end

    if globalcomment !== nothing
        globalcomment[] = ziinit.globalcomment
    end

    if err != ZIP_OK
        z_stream_free(ziinit.ci.stream)
        return nothing
    else
        return ziinit
    end
end

# PORT: zip.c zipOpen2_64 (910-921): open a new zip file with the caller's low level API
# DIVERGES: 14, 16.
function zipOpen2_64(
    pathname, append::Cint, globalcomment, pzlib_filefunc_def::S
)::Union{Nothing, zip64_internal{H, S}} where {H, S <: ZipSource{H}}
    zlib_filefunc64_32_def_fill = ZFilefunc64_32(pzlib_filefunc_def)
    return zipOpen3(pathname, append, globalcomment, zlib_filefunc64_32_def_fill)
end

# ── the local file header: zip.c 933-1019 ────────────────────────────────────────────────────────────────────────────────

# PORT: zip.c Write_LocalFileHeader (933-1019): write the local header (the crc and the sizes are placeholders, patched at the close)
# DIVERGES: 18, 20. `err` is overwritten by each put exactly as the C's (only the last of the four zip64 puts counts).
function Write_LocalFileHeader(
    zi::zip64_internal, filename::Vector{UInt8}, size_extrafield_local::UInt,
    extrafield_local::Union{Nothing, Vector{UInt8}}
)::Cint
    # write the local header
    size_filename = length(filename) % Cuint                            # `(uInt)strlen(filename)`
    size_extrafield = size_extrafield_local

    err = zip64local_putValue(
        zi.z_filefunc, zi.filestream, UInt64(LOCALHEADERMAGIC), 4
    )

    if err == ZIP_OK
        if zi.ci.zip64 != 0
            err = zip64local_putValue(zi.z_filefunc, zi.filestream, UInt64(45), 2) # version needed to extract
        else
            err = zip64local_putValue(zi.z_filefunc, zi.filestream, UInt64(20), 2) # version needed to extract
        end
    end

    if err == ZIP_OK
        err = zip64local_putValue(zi.z_filefunc, zi.filestream, UInt64(zi.ci.flag), 2)
    end

    if err == ZIP_OK
        err = zip64local_putValue(zi.z_filefunc, zi.filestream, UInt64(zi.ci.method), 2)
    end

    if err == ZIP_OK
        err = zip64local_putValue(zi.z_filefunc, zi.filestream, UInt64(zi.ci.dosDate), 4)
    end

    # CRC / Compressed size / Uncompressed size will be filled in later and rewritten later
    if err == ZIP_OK
        err = zip64local_putValue(zi.z_filefunc, zi.filestream, UInt64(0), 4) # crc 32, unknown
    end
    if err == ZIP_OK
        if zi.ci.zip64 != 0
            err = zip64local_putValue(zi.z_filefunc, zi.filestream, UInt64(0xFFFFFFFF), 4) # compressed size, unknown
        else
            err = zip64local_putValue(zi.z_filefunc, zi.filestream, UInt64(0), 4) # compressed size, unknown
        end
    end
    if err == ZIP_OK
        if zi.ci.zip64 != 0
            err = zip64local_putValue(zi.z_filefunc, zi.filestream, UInt64(0xFFFFFFFF), 4) # uncompressed size, unknown
        else
            err = zip64local_putValue(zi.z_filefunc, zi.filestream, UInt64(0), 4) # uncompressed size, unknown
        end
    end

    if err == ZIP_OK
        err = zip64local_putValue(
            zi.z_filefunc, zi.filestream, UInt64(size_filename), 2
        )
    end

    if zi.ci.zip64 != 0
        size_extrafield += 20
    end

    if err == ZIP_OK
        err = zip64local_putValue(
            zi.z_filefunc, zi.filestream, UInt64(size_extrafield), 2
        )
    end

    if err == ZIP_OK && size_filename > 0
        if ZWRITE64(zi.z_filefunc, zi.filestream, filename, size_filename) != size_filename
            err = ZIP_ERRNO
        end
    end

    if err == ZIP_OK && size_extrafield_local > 0
        if ZWRITE64(
            zi.z_filefunc, zi.filestream, extrafield_local::Vector{UInt8},
            size_extrafield_local
        ) != size_extrafield_local
            err = ZIP_ERRNO
        end
    end

    if err == ZIP_OK && zi.ci.zip64 != 0
        # write the Zip64 extended info
        HeaderID = Int16(1)
        DataSize = Int16(16)
        CompressedSize = UInt64(0)
        UncompressedSize = UInt64(0)

        # Remember position of Zip64 extended info for the local file header. (needed when we update size after done with file)
        zi.ci.pos_zip64extrainfo = ZTELL64(zi.z_filefunc, zi.filestream)

        err = zip64local_putValue(zi.z_filefunc, zi.filestream, HeaderID % UInt64, 2)
        err = zip64local_putValue(zi.z_filefunc, zi.filestream, DataSize % UInt64, 2)

        err = zip64local_putValue(zi.z_filefunc, zi.filestream, UncompressedSize, 8)
        err = zip64local_putValue(zi.z_filefunc, zi.filestream, CompressedSize, 8)
    end

    return err
end

# forward declaration: zip.c zipCloseFileInZip (1718) is ZIP1-4b's; `zipOpenNewFileInZip4_64` closes an entry still open with it
function zipCloseFileInZip end

# NOTE (zip.c 1022-1028). When writing RAW the ZIP64 extended information in extrafield_local and extrafield_global needs to be stripped before calling
# this function (zipRemoveExtraInfoBlock, not ported: pl-zip.c passes raw = 0).
# PORT: zip.c zipOpenNewFileInZip4_64 (1029-1247): start a new entry: the local header is written, the deflater initialised
# DIVERGES: 14, 17, 18, 19, 20.
zipOpenNewFileInZip4_64(::Nothing, ::Any...)::Cint = ZIP_PARAMERROR   # file == NULL (and, before it, the NOCRYPT password test)
function zipOpenNewFileInZip4_64(
    zi::zip64_internal, filename::Union{Nothing, Vector{UInt8}},
    zipfi::Union{Nothing, zip_fileinfo}, extrafield_local::Union{Nothing, Vector{UInt8}},
    size_extrafield_local::UInt, extrafield_global::Union{Nothing, Vector{UInt8}},
    size_extrafield_global::UInt, comment::Union{Nothing, Vector{UInt8}}, method::Cint,
    level::Cint, raw::Cint, windowBits::Cint, memLevel::Cint, strategy::Cint,
    password::Union{Nothing, Vector{UInt8}}, crcForCrypting::UInt, versionMadeBy::UInt,
    flagBase::UInt, zip64::Cint
)::Cint
    err = ZIP_OK

    if password !== nothing                                             # zip.c:1042 `#ifdef NOCRYPT` (DIVERGES: 17)
        return ZIP_PARAMERROR
    end

    if method != 0 && method != Z_DEFLATED
        return ZIP_PARAMERROR
    end

    # The filename and comment length must fit in 16 bits.
    if filename !== nothing && length(filename) > 0xffff
        return ZIP_PARAMERROR
    end
    if comment !== nothing && length(comment) > 0xffff
        return ZIP_PARAMERROR
    end
    # The extra field length must fit in 16 bits. If the member also requires a Zip64 extra block, that will also need to fit within that 16-bit
    # length, but that will be checked for later.
    if size_extrafield_local > 0xffff || size_extrafield_global > 0xffff
        return ZIP_PARAMERROR
    end

    if zi.in_opened_file_inzip == 1
        err = zipCloseFileInZip(zi)
        if err != ZIP_OK
            return err
        end
    end

    if filename === nothing
        filename = Vector{UInt8}("-")
    end

    if comment === nothing
        size_comment = Cuint(0)
    else
        size_comment = length(comment) % Cuint
    end

    size_filename = length(filename) % Cuint

    if zipfi === nothing
        zi.ci.dosDate = 0
    else
        if zipfi.dosDate != 0
            zi.ci.dosDate = zipfi.dosDate
        else
            zi.ci.dosDate = zip64local_TmzDateToDosDate(zipfi.tmz_date)
        end
    end

    zi.ci.flag = flagBase
    if level == 8 || level == 9
        zi.ci.flag |= 2
    end
    if level == 2
        zi.ci.flag |= 4
    end
    if level == 1
        zi.ci.flag |= 6
    end

    zi.ci.crc32 = 0
    zi.ci.method = method
    zi.ci.encrypt = 0
    zi.ci.stream_initialised = 0
    zi.ci.pos_in_buffered_data = 0
    zi.ci.raw = raw
    zi.ci.pos_local_header = ZTELL64(zi.z_filefunc, zi.filestream)

    zi.ci.size_centralheader =
        UInt(SIZECENTRALHEADER) + UInt(size_filename) + size_extrafield_global +
        UInt(size_comment)
    zi.ci.size_centralExtraFree = 32 # Extra space we have reserved in case we need to add ZIP64 extra info data

    zi.ci.central_header = zeros(
        UInt8, Int(zi.ci.size_centralheader + zi.ci.size_centralExtraFree)
    )

    ch = zi.ci.central_header
    zi.ci.size_centralExtra = size_extrafield_global
    zip64local_putValue_inmemory(ch, 0, UInt64(CENTRALHEADERMAGIC), 4)
    # version info
    zip64local_putValue_inmemory(ch, 4, UInt64(versionMadeBy), 2)
    zip64local_putValue_inmemory(ch, 6, UInt64(20), 2)
    zip64local_putValue_inmemory(ch, 8, UInt64(zi.ci.flag), 2)
    zip64local_putValue_inmemory(ch, 10, UInt64(zi.ci.method), 2)
    zip64local_putValue_inmemory(ch, 12, UInt64(zi.ci.dosDate), 4)
    zip64local_putValue_inmemory(ch, 16, UInt64(0), 4) # crc
    zip64local_putValue_inmemory(ch, 20, UInt64(0), 4) # compr size
    zip64local_putValue_inmemory(ch, 24, UInt64(0), 4) # uncompr size
    zip64local_putValue_inmemory(ch, 28, UInt64(size_filename), 2)
    zip64local_putValue_inmemory(ch, 30, UInt64(size_extrafield_global), 2)
    zip64local_putValue_inmemory(ch, 32, UInt64(size_comment), 2)
    zip64local_putValue_inmemory(ch, 34, UInt64(0), 2) # disk nm start

    if zipfi === nothing
        zip64local_putValue_inmemory(ch, 36, UInt64(0), 2)
    else
        zip64local_putValue_inmemory(ch, 36, UInt64(zipfi.internal_fa), 2)
    end

    if zipfi === nothing
        zip64local_putValue_inmemory(ch, 38, UInt64(0), 4)
    else
        zip64local_putValue_inmemory(ch, 38, UInt64(zipfi.external_fa), 4)
    end

    if zi.ci.pos_local_header >= 0xffffffff
        zip64local_putValue_inmemory(ch, 42, UInt64(0xffffffff), 4)
    else
        zip64local_putValue_inmemory(
            ch, 42, UInt64(zi.ci.pos_local_header) - zi.add_position_when_writing_offset, 4
        )
    end

    for i in 0:(Int(size_filename) - 1)
        ch[SIZECENTRALHEADER + i + 1] = filename[i + 1]
    end

    for i in 0:(Int(size_extrafield_global) - 1)
        ch[SIZECENTRALHEADER + size_filename + i + 1] = (extrafield_global::Vector{UInt8})[i + 1]
    end

    for i in 0:(Int(size_comment) - 1)
        ch[SIZECENTRALHEADER + size_filename + size_extrafield_global + i + 1] = (comment::Vector{
            UInt8
        })[i + 1]
    end

    zi.ci.zip64 = zip64
    zi.ci.totalCompressedData = 0
    zi.ci.totalUncompressedData = 0
    zi.ci.pos_zip64extrainfo = 0

    err = Write_LocalFileHeader(zi, filename, size_extrafield_local, extrafield_local)

    strm = zi.ci.stream
    z_stream_set_avail_in!(strm, UInt32(0))
    z_stream_set_avail_out!(strm, UInt32(ZIP_BUFSIZE))
    z_stream_set_next_out!(strm, pointer(zi.ci.buffered_data))
    unsafe_store!(Ptr{UInt}(strm + Z_STREAM_OFF_TOTAL_IN), UInt(0))     # DIVERGES: 19
    unsafe_store!(Ptr{UInt}(strm + Z_STREAM_OFF_TOTAL_OUT), UInt(0))
    unsafe_store!(Ptr{Cint}(strm + Z_STREAM_OFF_DATA_TYPE), Z_BINARY)

    if err == ZIP_OK && zi.ci.method == Z_DEFLATED && zi.ci.raw == 0
        # (the `Z_BZIP2ED` branch is absent: DIVERGES 17)
        unsafe_store!(Ptr{Ptr{Cvoid}}(strm + Z_STREAM_OFF_ZALLOC), C_NULL)
        unsafe_store!(Ptr{Ptr{Cvoid}}(strm + Z_STREAM_OFF_ZFREE), C_NULL)
        unsafe_store!(Ptr{Ptr{Cvoid}}(strm + Z_STREAM_OFF_OPAQUE), C_NULL)

        if windowBits > 0
            windowBits = -windowBits
        end

        err = zlib_deflate_init2!(strm, level, Z_DEFLATED, windowBits, memLevel, strategy)

        if err == Z_OK
            zi.ci.stream_initialised = Z_DEFLATED
        end
    end

    if err == Z_OK
        zi.in_opened_file_inzip = 1
    end
    return err
end

# ── flushing the output buffer: zip.c 1340-1376 ──────────────────────────────────────────────────────────────────────────

# PORT: zip.c zip64FlushWriteBuffer (1340-1376): write `buffered_data[0:pos_in_buffered_data)` and book the totals
# DIVERGES: 17 (no `encrypt` branch, no bzip2 totals), 19.
function zip64FlushWriteBuffer(zi::zip64_internal)::Cint
    err = ZIP_OK

    if ZWRITE64(
        zi.z_filefunc, zi.filestream, zi.ci.buffered_data,
        UInt(zi.ci.pos_in_buffered_data)
    ) != UInt(zi.ci.pos_in_buffered_data)
        err = ZIP_ERRNO
    end

    zi.ci.totalCompressedData += zi.ci.pos_in_buffered_data

    zi.ci.totalUncompressedData += z_stream_total_in(zi.ci.stream)
    unsafe_store!(Ptr{UInt}(zi.ci.stream + Z_STREAM_OFF_TOTAL_IN), UInt(0))

    zi.ci.pos_in_buffered_data = 0

    return err
end
