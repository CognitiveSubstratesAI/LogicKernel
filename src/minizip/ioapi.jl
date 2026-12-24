# UPSTREAM: swipl-devel src/minizip/ioapi.c @ 18168e629eab
# UPSTREAM: swipl-devel src/minizip/ioapi.h @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (C) 1998-2010 Gilles Vollant (minizip) ( http://www.winimage.com/zLibDll/minizip.html )
# COPYRIGHT: Modifications for Zip64 support Copyright (C) 2009-2010 Mathias Svensson ( http://result42.com )
# allow-new-artifact: a hand port of the reached subset of the pin's minizip (D-1006 (5): inside the D-1002 (5) fence), ZIP1-1
#
# ZIP1-1 (evidence/R2/zip1_plan.md): THE IO LAYER OF MINIZIP. minizip is nowhere as a JLL (plan section 0), so the 16 functions pl-zip.c calls
# are ported by hand over src/zlib4pl.jl (this file, src/minizip/unzip.jl, src/minizip/zip.jl). The C reads and writes the archive through a table
# of function pointers (`zlib_filefunc64_def`, ioapi.h) that pl-zip.c fills three ways: a file (`zfile_functions`), a Prolog stream
# (`zstream_functions`) and a memory region (`zmem_functions`) - pl-zip.c 235-442 at the pin. This file holds the table's Julia form, the three
# sources and the three `call_z*` functions of ioapi.c 43-76. Of ioapi.c the default stdio file functions (`fopen_file_func` and the
# `fill_fopen*_filefunc` functions) and the 32-bit forwarding (`fill_zlib_filefunc64_32_def_from_filefunc32`) have no code yet (by design): pl-zip.c always passes
# its own 64-bit table, so they are unreachable. Nothing here has run (no Julia process was started when this file was written).
#
# DIVERGES (file-wide):
#   1. THE FUNCTION TABLE IS A TYPE. `zlib_filefunc64_def` (a struct of function pointers plus `opaque`) is a subtype of `ZipSource{H}`, `H` the type of
#      the open handle (`voidpf`): `ZFileSource` and `ZStreamSource` (handle `IOSTREAM`), `ZMemSource` (handle `ZMemStream`). The table's entries are
#      the methods `zio_open`, `zio_read`, `zio_write`, `zio_tell`, `zio_seek`, `zio_close`, `zio_error`, `zio_has_clone` and `zio_clone`, dispatched on
#      it (as `AbstractSfilter` is for the stream filters); a `NULL` entry is a method that says so (`zio_has_clone` is false except for memory). `opaque`
#      is always NULL in pl-zip.c and is not modelled. `zlib_filefunc64_32_def` is `ZFilefunc64_32`, the 64-bit table only: its three 32-bit entries
#      are `NULL` in `unzOpen2_64`/`zipOpen2_64`, so the 32-bit branches of `call_zseek64`/`call_ztell64` and of `call_zopen64` are not reachable and
#      are not written. ZPOS64_T is `UInt64`, `uLong` is `UInt` (64-bit); a read or write count is a `UInt`, so zwrite_mem's `(uLong)-1` is `typemax(UInt)`.
#   2. THE MEMORY REGION. `mem_stream` holds three pointers. `ZMemStream` holds the byte vector and the three pointers as `UInt64` addresses, a
#      region starting at the synthetic address `ZMEM_BASE`: pointer arithmetic is `UInt64` arithmetic and wraps like the C's, so the tests of
#      `zseek64_mem` (`p < start`, `p > end`, the `(ZPOS64_T)-1` UBSAN guard) behave as for a region at a real address. `zclose_mem` frees the struct
#      (`free(mem)`): a no-op here, the garbage collector's. `zclone_mem` copies the three pointers and shares the bytes, as the C's `*clone = *mem`.
#   3. BUFFERS. `ZREAD64`/`ZWRITE64` fill and read a byte vector from index 1 (as `Sfread`/`Sfwrite` of src/os/pl-stream.jl do); minizip's callers
#      pass a vector sized for the call.
#   4. THE FILE SOURCE reports a failed `Sopen_file` as NULL (`nothing`) and puts its errno into `Libc.errno` (upstream: Sopen_file leaves it in
#      errno); `RemoveFile` answers 0 or an errno (src/os/pl-files.jl), so the test `!RemoveFile(filename)` of the C is `!= 0` here. The stream
#      source's close needs the local data `ld` for `PL_release_stream`, held in `ZStreamSource` (upstream: the thread's `LD`).
#   5. NO DEFAULT TABLE. `unzOpenInternal(path, NULL, ...)` would use `fill_fopen64_filefunc`; pl-zip.c never passes NULL, so a table is required.

# ZPOS64_T and the limits of ioapi.h:47-60.
const MAXU32 = 0xffffffff                         # ioapi.h:47
const ZLIB_FILEFUNC_SEEK_CUR = 1                  # ioapi.h:55
const ZLIB_FILEFUNC_SEEK_END = 2                  # ioapi.h:56
const ZLIB_FILEFUNC_SEEK_SET = 0                  # ioapi.h:57
# ORIGINAL: minizip's `ZLIB_FILEFUNC_MODE_READ` (src/minizip/ioapi.h): the mode of a file function's `open` for reading.
"The mode `open` of minizip's file functions is called with for reading (ioapi.h)."
const ZLIB_FILEFUNC_MODE_READ = 1
# ORIGINAL: minizip's `ZLIB_FILEFUNC_MODE_WRITE` (src/minizip/ioapi.h): the mode of a file function's `open` for writing.
"The mode `open` of minizip's file functions is called with for writing (ioapi.h)."
const ZLIB_FILEFUNC_MODE_WRITE = 2
# ORIGINAL: minizip's `ZLIB_FILEFUNC_MODE_CREATE` (src/minizip/ioapi.h): the mode bit of a file function's `open` that creates the file.
"The mode bit `open` of minizip's file functions is called with to create the file (ioapi.h)."
const ZLIB_FILEFUNC_MODE_CREATE = 8
const ZLIB_FILEFUNC_MODE_READWRITEFILTER = 3      # ioapi.h:61
const ZLIB_FILEFUNC_MODE_EXISTING = 4             # ioapi.h:63

# DIVERGES (2) The address the memory region of `ZMemStream` pretends to start at.
const ZMEM_BASE = UInt64(0x0000_1000_0000_0000)

# pl-zip.c 331 `mem_stream`: the region `[start, stop)` and the file pointer `here`, all addresses (DIVERGES: 2).
mutable struct ZMemStream
    data::Vector{UInt8}
    start::UInt64
    stop::UInt64
    here::UInt64
end
"A memory region over `data` (what `zip_open_archive_mem` fills a `mem_stream` with)."
ZMemStream(data::Vector{UInt8}) =
    ZMemStream(data, ZMEM_BASE, ZMEM_BASE + UInt64(length(data)), ZMEM_BASE)

"""
`zlib_filefunc64_def` (ioapi.h): a source of archive bytes, the function table of pl-zip.c. `H` is the type of the open handle (`voidpf`).
DIVERGES: 1.
"""
abstract type ZipSource{H} end

# pl-zip.c 286 `zfile_functions`: a file named by a string.
struct ZFileSource <: ZipSource{IOSTREAM} end

# pl-zip.c 316 `zstream_functions`: a Prolog stream the caller holds; `ld` is for `PL_release_stream` (DIVERGES: 4).
mutable struct ZStreamSource{LD} <: ZipSource{IOSTREAM}
    ld::LD                                  # the thread that closes: `_zip_closer!` (src/pl-zip.jl)
end

# pl-zip.c 433 `zmem_functions`: a memory region.
struct ZMemSource <: ZipSource{ZMemStream} end

"""
`zlib_filefunc64_32_def` (ioapi.h): the table `unzOpenInternal` and `zipOpen3` keep. Only the 64-bit table is modelled (DIVERGES: 1).
"""
struct ZFilefunc64_32{H, S}
    zfile_func64::S
end
# `H` is the handle type of the source `S <: ZipSource{H}` (the parameters carry no bound, so the field checker can instantiate them).
ZFilefunc64_32(src::S) where {H, S <: ZipSource{H}} = ZFilefunc64_32{H, S}(src)

# ── the file source: pl-zip.c 233-296 ────────────────────────────────────────────────────────────────────────────────────

# pl-zip.c zopen64_file (its # PORT marker is on pl-zip.jl's zopen64_file, the tree's copy) (234-254)
# DIVERGES (4)
function zio_open(::ZFileSource, filename::String, mode::Int)::Union{Nothing, IOSTREAM}
    modes = ""
    if (mode & ZLIB_FILEFUNC_MODE_CREATE) != 0                          # pl-zip.c:239
        modes *= "wm444"                                                # pl-zip.c:240-242
        if ExistsFile(filename)                                         # pl-zip.c:243
            if RemoveFile(filename) != 0                                # pl-zip.c:244
                return nothing                                          # see (*)
            end
        end
    else
        modes *= "r"                                                    # pl-zip.c:249
    end
    modes *= "b"                                                        # pl-zip.c:250

    (s, e) = Sopen_file(filename, modes)                                # pl-zip.c:253
    s === nothing && Libc.errno(e)
    return s
end

# pl-zip.c zread_file (its # PORT marker is on pl-zip.jl's zread_file, the tree's copy) (256-259)
function zio_read(
    ::Union{ZFileSource, ZStreamSource}, s::IOSTREAM, buf::Vector{UInt8}, size::UInt
)::UInt
    return Sfread(buf, 1, Int(size), s) % UInt
end

# pl-zip.c zwrite_file (its # PORT marker is on pl-zip.jl's zwrite_file, the tree's copy) (261-264)
function zio_write(
    ::Union{ZFileSource, ZStreamSource}, s::IOSTREAM, buf::Vector{UInt8}, size::UInt
)::UInt
    return Sfwrite(buf, 1, Int(size), s) % UInt
end

# pl-zip.c ztell64_file (its # PORT marker is on pl-zip.jl's ztell64_file, the tree's copy) (266-269)
function zio_tell(::Union{ZFileSource, ZStreamSource}, s::IOSTREAM)::UInt64
    return Stell64(s) % UInt64
end

# pl-zip.c zseek64_file (its # PORT marker is on pl-zip.jl's zseek64_file, the tree's copy) (271-274)
function zio_seek(
    ::Union{ZFileSource, ZStreamSource}, s::IOSTREAM, offset::UInt64, origin::Int
)::Int
    return Sseek64(s, offset % Int64, origin)
end

# pl-zip.c zclose_file (its # PORT marker is on pl-zip.jl's zclose_file, the tree's copy) (276-279)
zio_close(::ZFileSource, s::IOSTREAM)::Int = Sclose(s)

# pl-zip.c zerror_file (its # PORT marker is on pl-zip.jl's zerror_file, the tree's copy) (281-284)
zio_error(::Union{ZFileSource, ZStreamSource}, s::IOSTREAM)::Int = Sferror(s)

# ── the stream source: pl-zip.c 298-324 ──────────────────────────────────────────────────────────────────────────────────

# pl-zip.c zopen64_stream (its # PORT marker is on pl-zip.jl's zopen64_stream, the tree's copy) (298-301): the stream the caller passed is the handle
zio_open(::ZStreamSource, stream::IOSTREAM, mode::Int)::IOSTREAM = stream

# pl-zip.c zclose_stream (its # PORT marker is on pl-zip.jl's zclose_stream, the tree's copy) (304-313)
function zio_close(src::ZStreamSource, s::IOSTREAM)::Int
    rc = Sflush(s)                                                      # pl-zip.c:309
    PL_release_stream(src.ld, s)                                        # pl-zip.c:310
    return rc
end

# ── the memory source: pl-zip.c 326-443 ──────────────────────────────────────────────────────────────────────────────────

# pl-zip.c zopen64_mem (its # PORT marker is on pl-zip.jl's zopen64_mem, the tree's copy) (338-346)
function zio_open(::ZMemSource, mem::ZMemStream, mode::Int)::ZMemStream
    @assert (mode & ZLIB_FILEFUNC_MODE_CREATE) == 0                     # pl-zip.c:342
    mem.here = mem.start                                                # pl-zip.c:343
    return mem
end

# pl-zip.c zread_mem (its # PORT marker is on pl-zip.jl's zread_mem, the tree's copy) (348-362)
function zio_read(::ZMemSource, mem::ZMemStream, buf::Vector{UInt8}, size::UInt)::UInt
    if mem.here + size > mem.stop                                       # pl-zip.c:353; UInt64 arithmetic wraps as the C's
        ncopy = mem.stop - mem.here                                     # pl-zip.c:354
    else
        ncopy = UInt64(size)                                            # pl-zip.c:356
    end

    copyto!(buf, 1, mem.data, Int(mem.here - mem.start) + 1, Int(ncopy))   # pl-zip.c:358 memcpy
    mem.here += ncopy                                                   # pl-zip.c:359

    return ncopy % UInt
end

# pl-zip.c zwrite_mem (its # PORT marker is on pl-zip.jl's zwrite_mem, the tree's copy) (364-368): errno = EACCES; return -1 (the uLong wrap of -1)
function zio_write(::ZMemSource, mem::ZMemStream, buf::Vector{UInt8}, size::UInt)::UInt
    Libc.errno(Libc.EACCES)
    return typemax(UInt)
end

# pl-zip.c ztell64_mem (its # PORT marker is on pl-zip.jl's ztell64_mem, the tree's copy) (370-375)
zio_tell(::ZMemSource, mem::ZMemStream)::UInt64 = mem.here - mem.start

# pl-zip.c zseek64_mem (its # PORT marker is on pl-zip.jl's zseek64_mem, the tree's copy) (377-406)
function zio_seek(::ZMemSource, mem::ZMemStream, offset::UInt64, origin::Int)::Int
    # Avoid UBSAN in start + offset
    if origin == ZLIB_FILEFUNC_SEEK_SET && offset == typemax(UInt64)    # pl-zip.c:383
        Libc.errno(Libc.EINVAL)                                         # pl-zip.c:384
        return -1
    end

    if origin == ZLIB_FILEFUNC_SEEK_SET                                 # pl-zip.c:388
        p = mem.start + offset
    elseif origin == ZLIB_FILEFUNC_SEEK_CUR                             # pl-zip.c:389
        p = mem.here + offset
    elseif origin == ZLIB_FILEFUNC_SEEK_END                             # pl-zip.c:390
        p = mem.stop - offset
    else                                                                # pl-zip.c:391
        Libc.errno(Libc.EINVAL)
        return -1
    end

    if p < mem.start                                                    # pl-zip.c:395
        Libc.errno(Libc.EINVAL)
        return -1
    elseif p > mem.stop                                                 # pl-zip.c:397
        p = mem.stop
    end

    mem.here = p                                                        # pl-zip.c:403

    return 0
end

# pl-zip.c zclose_mem (its # PORT marker is on pl-zip.jl's zclose_mem, the tree's copy) (408-414): `free(mem)`; the garbage collector's here (DIVERGES: 2)
zio_close(::ZMemSource, mem::ZMemStream)::Int = 0

# pl-zip.c zerror_mem (its # PORT marker is on pl-zip.jl's zerror_mem, the tree's copy) (416-419)
zio_error(::ZMemSource, mem::ZMemStream)::Int = 0

# pl-zip.c zclone_mem (its # PORT marker is on pl-zip.jl's zclone_mem, the tree's copy) (421-431): copy the three pointers, share the bytes (DIVERGES: 2)
zio_clone(::ZMemSource, mem::ZMemStream)::ZMemStream =
    ZMemStream(mem.data, mem.start, mem.stop, mem.here)

# `zclone_file` is the NULL entry of the file and stream tables (pl-zip.c 449: only `zmem_functions` names one).
zio_has_clone(::ZipSource)::Bool = false
zio_has_clone(::ZMemSource)::Bool = true
# Never called (`unzClone` tests `zio_has_clone` first): the handle itself keeps the call site total and typed.
zio_clone(::ZipSource{H}, h::H) where {H} = h

# ── ioapi.h macros and ioapi.c call_z* ───────────────────────────────────────────────────────────────────────────────────

# ioapi.h:111-119 ZREAD64, ZWRITE64, ZCLOSE64, ZERROR64, ZCLONE64
ZREAD64(ff::ZFilefunc64_32{H}, filestream::H, buf::Vector{UInt8}, size) where {H} =
    zio_read(ff.zfile_func64, filestream, buf, UInt(size))
ZWRITE64(ff::ZFilefunc64_32{H}, filestream::H, buf::Vector{UInt8}, size) where {H} =
    zio_write(ff.zfile_func64, filestream, buf, UInt(size))
ZCLOSE64(ff::ZFilefunc64_32{H}, filestream::H) where {H} =
    zio_close(ff.zfile_func64, filestream)
ZERROR64(ff::ZFilefunc64_32{H}, filestream::H) where {H} =
    zio_error(ff.zfile_func64, filestream)
ZCLONE64(ff::ZFilefunc64_32{H}, filestream::H) where {H} =
    zio_clone(ff.zfile_func64, filestream)

# PORT: ioapi.c call_zopen64
# ioapi.c (43-50)
# DIVERGES: 1. The `zopen32_file` branch (a NULL 64-bit open) is not reachable.
call_zopen64(ff::ZFilefunc64_32, filename, mode::Int) =
    zio_open(ff.zfile_func64, filename, mode)

# PORT: ioapi.c call_zseek64
# ioapi.c (52-63)
# DIVERGES: 1. The `zseek32_file` branch (a NULL 64-bit seek) is not reachable.
call_zseek64(ff::ZFilefunc64_32{H}, filestream::H, offset::UInt64, origin::Int) where {H} =
    zio_seek(ff.zfile_func64, filestream, offset, origin)

# PORT: ioapi.c call_ztell64
# ioapi.c (65-76)
# DIVERGES: 1. The `ztell32_file` branch is not reachable.
call_ztell64(ff::ZFilefunc64_32{H}, filestream::H) where {H} =
    zio_tell(ff.zfile_func64, filestream)

# ioapi.h:127-129 ZOPEN64, ZTELL64, ZSEEK64
ZOPEN64(ff::ZFilefunc64_32, filename, mode::Int) = call_zopen64(ff, filename, mode)
ZTELL64(ff::ZFilefunc64_32, filestream) = call_ztell64(ff, filestream)
ZSEEK64(ff::ZFilefunc64_32, filestream, pos, mode::Int) =
    call_zseek64(ff, filestream, UInt64(pos), mode)
