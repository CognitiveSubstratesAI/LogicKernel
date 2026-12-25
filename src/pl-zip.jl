# UPSTREAM: swipl-devel src/pl-zip.c @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-zip.h @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  2018-2022, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: a port of the pin's src/pl-zip.c, read from the pin (git show 18168e62) for this file
#
# ZIP1 (pl-zip.c), lane F: the zip archives of the resource database and of library(zip), as far as the kernel
# can follow them. Upstream drives minizip (`zipFile`, `unzFile`: a reader and a writer of the zip format over
# zlib's deflate) through three kinds of input (a file, a memory region, a Prolog stream). The kernel's minizip
# files (src/minizip) hold the reader and the writer over zlib's deflate (src/zlib4pl.jl): `zip_open_stream/3` makes a zipper over
# a Prolog stream (S13Y); `zip_open_archive` and `zip_open_archive_mem` (a file, a memory region) are written since S13AS (a zipper over the mapped
# file or over a byte vector; `SopenZIP`, an entry stream by name, as well). What the kernel does follow is everything that runs BEFORE the first minizip call:
#   * `get_zipper`: a term is a zipper only if it is a blob of the `zipper` type. The type is registered by
#     `initZip` at upstream's boot and no zipper blob is ever made here, so every term fails `get_zipper` with
#     `type_error(zipper, T)` (`instantiation_error` for an unbound term, as `PL_type_error` raises it). The
#     predicates that start with `get_zipper` (`zip_clone/2`, `zip_close_/2`, `zip_lock/1`, `zip_unlock/1`,
#     `zipper_goto/2`, `zip_file_info_/3`) therefore answer what upstream answers for a non-zipper argument;
#   * the option lists (`zip_open_stream/3`: close_parent; `zipper_open_current/3`: type, encoding, bom, release,
#     reposition) and the stream argument (`PL_get_stream`), read before the archive is touched, with
#     upstream's errors;
#   * `'$rc_handle'/1` is the exception, see DIVERGES 3 (`zipper_open_new_file_in_zip/4` is written since S13AM).
# (S13 pick: `zown`, `zdisown`, `zlock`, `zunlock`, `valid_transitions`, `zacquire`, `zrelease`, `close_zipper`, `release_zipper`, `zget_time` and
# `zip_close_archive` are written below, over the zipper of 12 fields; `Sread_zip_entry`, `Swrite_zip_entry`, `Sclose_zip_entry` and `Scontrol_zip_entry` are the methods of `ZipEntry <: AbstractSfilter`, S13-ZIP2, over the stream layer of S05.)
# S13AQ: `zip_clone/2` is the body of pl-zip.c 640-672 (the reader and ZIP_MEMORY test, a copy of the zipper with its own reader from `unzClone`, no mapping).
# S13AQ: `zip_file_info_/3` is the body of pl-zip.c 1143-1175 (`get_zipper`, the reader, `unzGetCurrentFileInfo64`, `unzGetOffset64`, `zget_time`, the `info/6` term).
# S13AO: `zip_lock/1` and `zip_unlock/1` are the bodies of pl-zip.c 706-726 (`get_zipper`, then `zlock` or `zunlock`).
# S13AO: `zipper_open_current/3` is the body of pl-zip.c 1060-1138 (the option checks, `zacquire(ZIP_READ_ENTRY)`, `unzOpenCurrentFile`, the `ZipEntry` stream, the BOM).
# S13AO: `zipper_goto/2` is the body of pl-zip.c 972-1043 (`first`, `next`, `file(Name)`, `offset(Pos)` over `unzGoToFirstFile`, `unzGoToNextFile`, `unzLocateFile`, `unzSetOffset64`).
# S13AM: `zipper_open_new_file_in_zip/4` is the body of pl-zip.c 889-945 (options, level and method checks, `zacquire`, `zipOpenNewFileInZip4_64`, the `ZipEntry` stream).
# S13AL: `zip_close_/2` is the body of pl-zip.c (the comment checked, `zacquire(z, ZIP_CLOSE)`, `close_zipper`); its two minizip calls (`zipClose`, `unzClose`) are written.
# Left out as unreachable without a zipper (pl-zip.c line numbers at the pin): the locking and state machine
# `zown`, `zdisown`, `zlock`, `zunlock`, `valid_transitions`, `zacquire`, `zrelease` (102-224: they work on
# a `zipper` struct and its mutex), the entry streams `Sread_zip_entry` ... `Szipfunctions_repositioning` (732-840), `zget_time`
# (858-875), the mapping (`map_file`, `unmap_file`: ZIP1-MAP below) and `zip_close_archive` (1414-1421): none is
# called before a zipper exists. Of those, `Sseek_zip_entry` (a seek that is ESPIPE) is ported (below); the queue's `zip_file_info_` and `zip_close_` are the
# predicate names of `zip_file_info` and `zip_close` (`pl_zip_file_info3_va`, `pl_zip_close2_va`).
# ZIP2 ported the pieces that call no minizip function: minizip's file functions (`zopen64_file` ... `zclone_mem`, pl-zip.c
# 235-449: the callbacks `unzOpen2_64` and `zipOpen2_64` are handed, over a file, a Prolog stream and a memory region), `zset_time`
# (842-856), `zipper_file` and `initZip` (1467-1482). The tables `zfile_functions`, `zstream_functions` and `zmem_functions` that
# hand them to minizip wait for the minizip structs (`zlib_filefunc64_def`).
# ZIPB ported the blob of the archive, as far as it needs no lock and no minizip call: `write_zipper`, `acquire_zipper`, `save_zipper`,
# `load_zipper` (the hooks of `zipper_blob`, each with the zipper as the argument) and `unify_zipper` (with
# a registry of zippers as the argument, see there). `zacquire` and `zrelease` wait for `zown` and `zdisown` (the locks), `zip_close_archive`
# for `close_zipper` (zipClose, unzClose, munmap).
# ZIP1-MAP adds the mapping of pl-zip.c (the typedef `mapped_file`, 45-52; `map_file` and `unmap_file`, 1207-1322): the two functions
# stand alone, no zipper field holds the result (`z->mapped_file`, pl-zip.h:77, and its callers at 504-506, 668, 1340-1345 wait for
# the zipper, DIVERGES 1).
#
# DIVERGES (file-wide):
#   1. THE ZIPPER BLOB NAMES A SLOT: `zipper` is a Julia struct and the blob's payload is its number in `gd.zippers` (upstream: a pointer to
#      `struct zipper`), so `get_zipper` finds a zipper by `zipper_of_word`. `zip_open_stream/3` makes zippers (a writer or a reader over a Prolog
#      stream, S13Y); `zip_open_archive`, `zip_open_archive_mem` (a file, a memory region; S13AS) make them over a file or a byte vector (since
#      S13AQ no predicate stops after a successful `get_zipper`).
#   2. (retired, S13AM) `zipper_open_new_file_in_zip/4` is the body of pl-zip.c 889-945: `PL_scan_options` reads `OPT_STRING` since this piece
#      (src/os/pl-option.jl); the entry is opened by `zipOpenNewFileInZip4_64` and the stream is a `ZipEntry` filter (DIVERGES 31).
#   3. `'$rc_handle'/1`: `GD->resources.DB` (`gd.resources_DB`, S13AS) is the resource database; the kernel sets it only through
#      `PL_set_resource_db_mem` (pl-init.c 1687) and opens none at boot (pl-init.c 1515-1520 open the executable's own zip; the kernel has
#      no boot archive: `openResourceDB` (pl-init.c 1351, written in S13AU, called by nothing) would find `<home>/boot.prc`, and the home tree has none),
#      so the predicate fails until a database is set.
#   4. (retired, S13GETS4) `term_stream_handle` locks the stream as `PL_get_stream` does: the zipper keeps it (`zclose_stream`
#      releases it) and the error exit releases it.
#   5. THE MINIZIP CALLBACKS: C's `voidpf opaque` of a file function is always NULL here (`Nothing`); `uLong` and `ZPOS64_T` are
#      `UInt64`, `int` and `long` are `Int`; a buffer is a byte vector filled from index 1; a file name a `String`; a function
#      that sets `errno` sets libc's through `Base.Libc.errno` (`zwrite_mem`, `zseek64_mem`, `zopen64_file`).
#   6. A MEMORY REGION is a `mem_stream` of a byte vector and offsets from 0 (upstream: three pointers); `zclone_mem` shares the
#      vector as the struct copy shares the region, `zclose_mem` has no `free` to call (the GC), and `zseek64_mem` adds its offset
#      to the offsets without the wrap of a pointer sum (upstream's own guard for `-1` is kept).
#   7. THE MAPPING (`mapped_file`, `map_file`, `unmap_file`) is the POSIX arm of pl-zip.c's `#ifdef HAVE_MMAP` and nothing else:
#      the Windows arm (`CreateFileW`, `CreateFileMapping`, `MapViewOfFile`; the handles `hfile` and `hmap`) and the arm of a system
#      without mmap are not compiled on Linux/macOS either; the `#if SIZEOF_VOIDP < 8` test of `st_size > SIZE_MAX` (a
#      `size_t` representation error) is not compiled for the 64-bit kernel. The system calls `open`, `fstat`, `mmap`, `close`,
#      `munmap` are the fields of a `MapFileApi` (its default, `MAPFILE_LIBC`, is libc's own: `ccall`s into `LIBC`; `fstat` is Julia's
#      `stat` of the descriptor); a caller-owned value, so a test can fail each call. `malloc` failing (`return NULL`) cannot
#      happen for an immutable value; `free(mf)` is the garbage collector's.
#   1b. `free(path)` and `free(z)` of `close_zipper` and `zip_close_archive` are dropping the references to the values (the GC); `unmap_file`
#      of `close_zipper` is called (S13AS), since `zip_open_archive` makes a mapping.
#   23. THE LOCKS ARE THE ONE-THREAD FORM (as src/pl-mutex.jl): no `simpleMutex`, only `owner` and `lock_count`; the
#      debug `assert(z->owner == tid)` of `zdisown` is omitted (NDEBUG); `zip_clone`'s `simpleMutexInit(&z->lock)`
#      (on the original: an upstream slip) has no twin.
#   26. `zipper_state` and the flags are `Int` constants (no `@enum`); `zacquire` returns `(Bool, prev_state)` where C
#      writes `*prev_state` (`ZIP_END` when it fails, the caller's initial value).
#   29. `release_zipper` is the `release` hook of upstream's `zipper_blob`; the atom GC calls it. The zipper is the one of
#      the blob's number (`zipper_of_word`); `free(z)` empties its slot of `gd.zippers`, and the number is not given out again.
#   30. upstream's thread-local `LD` at a close is an argument of `close_zipper` (the closing thread's) and a field of `ZipEntry`
#       (the thread that opened the entry: a stream's close function takes no local data); `zip_close_archive` and
#       `release_zipper` have none, so a close error there is returned and not raised.
#   31. ONE ENTRY STREAM TYPE. upstream's two `IOFUNCTIONS` tables, `Szipfunctions` and `Szipfunctions_repositioning`, differ only in
#      `Sseek_zip_entry`, which always fails (`errno = ESPIPE`, -1); both are `ZipEntry`, which has no seek slot
#      (`Sfilter_seek_slots` 0, the non-repositioning table's), and `Sseek_zip_entry` stays the plain function below it. The `reposition(true)`
#      buffer sizing is the caller's (`SopenZIP`).
#   32. The `SIO_GETSIZE` answer is written through the `Ref{Int64}` the stream layer passes (upstream: `int64_t *`); `Sdprintf("Failed to get
#      size\n")` is `print(stderr, ...)`. The buffers the entry functions get are the array and an index (src/os/pl-stream.jl), so a read goes
#      through a scratch vector of the entry and a write passes `mem` itself when `from == 1`, a copy otherwise: minizip's functions take a
#      vector from index 1. `errno = EPERM` of a read or write with no reader or writer has no twin (the filter answers -1 only).
#   34. `zip_open_archive`: the mapped file is a vector over the mapping itself (`unsafe_wrap`, no copy), and a `mapped_file` that `unmap_file`
#      releases is the one the zipper keeps; the bytes are not valid after `close_zipper`/`zip_close_archive` (as upstream's region after
#      `munmap`). `zip_open_archive_mem` takes a `Vector{UInt8}` as is and copies any other vector.
#   33. `zip_open_stream/3`: the zipper is made with `zipper{PL_local_data{T}}` (the local data is the `ZStreamSource`'s, DIVERGES 4 of src/minizip/ioapi.jl),
#      `malloc` failing has no twin, the error exit's `free(z)` is the garbage collector's.
#   (notes 23, 26, 30-33 are the numbers of wip/zip1-r1, src/pl-zip.jl 1-60, S13 pick; 27 belongs to code not picked here.)

# PORT: pl-zip.h RC_RDONLY
"The flag of `zip_open_archive`: open for reading (pl-zip.h)."
const RC_RDONLY = Int(0x01)
# PORT: pl-zip.h RC_WRONLY
"The flag of `zip_open_archive`: open for writing (pl-zip.h)."
const RC_WRONLY = Int(0x02)
# PORT: pl-zip.h RC_CREATE
"The flag of `zip_open_archive`: create the archive (pl-zip.h)."
const RC_CREATE = Int(0x04)
# PORT: pl-zip.h RC_TRUNC
"The flag of `zip_open_archive`: truncate the archive (pl-zip.h)."
const RC_TRUNC = Int(0x08)
# PORT: pl-zip.h RC_RDWR
"The flags of `zip_open_archive`: open for reading and writing (pl-zip.h)."
const RC_RDWR = RC_RDONLY | RC_WRONLY

# PORT: pl-zip.h zipper_state as ZIP_IDLE
"The state of a zipper (pl-zip.h `zipper_state`): idle (DIVERGES 26)."
const ZIP_IDLE = 0
"The state of a zipper: scanning the entries (pl-zip.h)."
const ZIP_SCAN = 1
"The state of a zipper: an entry is open for reading (pl-zip.h)."
const ZIP_READ_ENTRY = 2
"The state of a zipper: an entry is open for writing (pl-zip.h)."
const ZIP_WRITE_ENTRY = 3
"The state of a zipper: closed (pl-zip.h)."
const ZIP_CLOSE = 4
"The end mark of `valid_transitions` and the failed previous state of `zacquire` (pl-zip.h)."
const ZIP_END = -1

# PORT: pl-zip.h ZIP_RELEASE_ON_CLOSE
# The two flags of a zipper (ZIP_CLOSE_STREAM_ON_CLOSE below).
"The flag of a zipper: release it when its entry stream is closed (pl-zip.h `ZIP_RELEASE_ON_CLOSE`)."
const ZIP_RELEASE_ON_CLOSE = 1
# PORT: pl-zip.h ZIP_CLOSE_STREAM_ON_CLOSE
"The flag of a zipper: close the input stream with the zipper (pl-zip.h `ZIP_CLOSE_STREAM_ON_CLOSE`)."
const ZIP_CLOSE_STREAM_ON_CLOSE = 2

# PORT: pl-zip.h zipper_input as ZIP_FILE
"The input type of a zipper: a file (pl-zip.h `ZIP_FILE`)."
const ZIP_FILE = 0
"The input type of a zipper: a Prolog stream (pl-zip.h `ZIP_STREAM`)."
const ZIP_STREAM = 1
"The input type of a zipper: a memory region (pl-zip.h `ZIP_MEMORY`)."
const ZIP_MEMORY = 2

# PORT: pl-zip.c mapped_file
# DIVERGES: the POSIX fields only (header, 7); `end` is a keyword, so `stop`; an immutable value, where upstream's is a malloc'ed
# struct that `unmap_file` frees.
"A file mapped into memory (pl-zip.c `struct mapped_file`): `start` is its first byte, `stop` one past its last."
struct mapped_file
    start::Ptr{UInt8}
    stop::Ptr{UInt8}
end

# PORT: pl-zip.h zipper
# DIVERGES: the fields `path` and `symbol` (0: none) are upstream's; `serial` is the zipper's number in a registry of zippers, the payload
# of its blob and what stands for the pointer `%p` prints (ZIPB, see `unify_zipper`); the rest (`writer`, `reader`, `input`, `input_type`,
# `state`, `flags`, `owner`, `lock_count`, `mapped_file`, `lock`) belongs to minizip and the locks (see the file header, 1). Nothing
# makes a value but the tests.
"A zipper (pl-zip.h `struct zipper`): the zip archive a `<zipper>(Address)` blob names; here its path, blob atom word and registry number."
mutable struct zipper{LD} <: AbstractZipper
    path::Union{Nothing, String}
    symbol::UInt64                              # <zipper>(address) blob; 0: none yet
    serial::Int                                 # the number in a registry of zippers; 0: none yet
    writer::Union{
        Nothing, zip64_internal{IOSTREAM, ZFileSource},
        zip64_internal{IOSTREAM, ZStreamSource{LD}}, zip64_internal{ZMemStream, ZMemSource}
    }
    reader::Union{
        Nothing, unz64_s{IOSTREAM, ZFileSource}, unz64_s{IOSTREAM, ZStreamSource{LD}},
        unz64_s{ZMemStream, ZMemSource}
    }
    input::Union{Nothing, IOSTREAM, ZMemStream}
    input_type::Int
    state::Int
    flags::Int
    owner::Int
    lock_count::Int
    mapped_file::Union{Nothing, mapped_file}    # Nothing, or the `mapped_file` of `map_file`
end
# `LD` is the type of the local data a stream source (`ZStreamSource{LD}`, the input of type ZIP_STREAM) releases its stream with; the
# three sources (file, stream, memory) are the only ones pl-zip.c opens a reader or writer over. A zipper made without it is `zipper{Nothing}`.
zipper{LD}(path::Union{Nothing, String}, symbol::UInt64, serial::Int) where {LD} =
    zipper{LD}(
        path, symbol, serial, nothing, nothing, nothing, ZIP_FILE, ZIP_IDLE, 0, 0, 0,
        nothing
    )
zipper(path::Union{Nothing, String}, symbol::UInt64, serial::Int) =
    zipper{Nothing}(path, symbol, serial)
zipper(path::Union{Nothing, String}) = zipper(path, UInt64(0), 0)
zipper() = zipper(nothing)

# PORT: pl-zip.c initZip
# (pl-zip.c:1478-1482 at the pin; called by pl-setup.c:150, after `initTries`, before `initUndo`)
# DIVERGES: the database's atom table is the argument. Upstream's `zipper_blob.atom_name` is not set before the registration and `ATOM_zipper`
# does not exist (src/ATOMS), so `PL_register_blob_type` makes the atom `zipper` (`PL_new_atom(type->name)`): here the same, `lookupAtom`.
"Register the zipper blob type in `atoms` (pl-zip.c `initZip`)."
function initZip!(atoms::atoms_t)::Nothing
    PL_register_blob_type(atoms, zipper_blob)
    return nothing
end

# PORT: pl-zip.c rc_strerror
"The text of the resource error `eno`: upstream knows one (pl-zip.c)."
rc_strerror(eno::Int)::String = "Unknown resource error"


# ── ACCESS ARCHIVES AS STREAMS (pl-zip.c) ──────────────────────────────────────────────────────────

# (*) As we map the resource file, we should not write it in place. If we do so anyway, a Prolog process running on this state
# is left with unreadable resources once it tries to access them. (upstream's note, reworded: a file made to be written is removed first and made
# read-only.)

# PORT: pl-zip.c zopen64_file
# DIVERGES: the stream or `nothing` (NULL) and then the errno of the failure is set (`RemoveFile` and `Sopen_file` answer it
# as a value); `RemoveFile` answers 0 for success (upstream: true).
"Open the file `filename` for minizip: a new read-only file (`wm444b`; an old one is removed first) to create, else `rb` (pl-zip.c)."
function zopen64_file(
    opaque::Nothing, filename::String, mode::Int
)::Union{Nothing, IOSTREAM}
    modes = ""
    if (mode & ZLIB_FILEFUNC_MODE_CREATE) != 0
        modes *= "w"
        modes *= "m444"
        if ExistsFile(filename)
            eno = RemoveFile(filename)
            if eno != 0
                Base.Libc.errno(eno)
                return nothing                  # see (*)
            end
        end
    else
        modes *= "r"
    end
    modes *= "b"

    s, eno = Sopen_file(filename, modes)
    s === nothing && Base.Libc.errno(eno)
    return s
end

# PORT: pl-zip.c zread_file
# DIVERGES: the stream is an `IOSTREAM` and `buf` a byte vector (see the file header, 5).
"Read up to `size` bytes of the stream `stream` into `buf`: the number read (pl-zip.c)."
function zread_file(
    opaque::Nothing, stream::IOSTREAM, buf::Vector{UInt8}, size::UInt64
)::UInt64
    return UInt64(Sfread(buf, 1, Int(size), stream))
end

# PORT: pl-zip.c zwrite_file
"Write `size` bytes of `buf` to the stream `stream`: the number written (pl-zip.c)."
function zwrite_file(
    opaque::Nothing, stream::IOSTREAM, buf::Vector{UInt8}, size::UInt64
)::UInt64
    return UInt64(Sfwrite(buf, 1, Int(size), stream))
end

# PORT: pl-zip.c ztell64_file
# DIVERGES: the answer `Stell64` gives for an error, -1, is read as the unsigned `ZPOS64_T` (C's conversion).
"The position of the stream `stream` (pl-zip.c)."
function ztell64_file(opaque::Nothing, stream::IOSTREAM)::UInt64
    return reinterpret(UInt64, Stell64(stream))
end

# PORT: pl-zip.c zseek64_file
# DIVERGES: the unsigned offset is passed as the signed one `Sseek64` takes (C's conversion).
"Seek the stream `stream`: 0, or -1 (pl-zip.c)."
function zseek64_file(opaque::Nothing, stream::IOSTREAM, offset::UInt64, origin::Int)::Int
    return Sseek64(stream, reinterpret(Int64, offset), origin)
end

# PORT: pl-zip.c zclose_file
"Close the file stream `stream`: 0, or -1 (pl-zip.c)."
function zclose_file(opaque::Nothing, stream::IOSTREAM)::Int
    return Sclose(stream)
end

# PORT: pl-zip.c zerror_file
"Is the stream `stream` in error: 1 or 0, -1 if it is not a stream (pl-zip.c)."
function zerror_file(opaque::Nothing, stream::IOSTREAM)::Int
    return Sferror(stream)
end

# PORT: pl-zip.c zopen64_stream
# DIVERGES: the stream is the argument and the answer, as upstream's `(voidpf)stream`.
"Open the Prolog stream `stream` for minizip: the stream itself, whatever the mode (pl-zip.c)."
function zopen64_stream(opaque::Nothing, stream::IOSTREAM, mode::Int)::IOSTREAM
    return stream
end

# PORT: pl-zip.c zclose_stream
# DIVERGES: the local data is the argument (`PL_release_stream` takes it, upstream's `GET_LD`); the stream stays open: it
# is flushed and released, a Prolog stream a zipper was opened on belongs to its caller.
"Close minizip's use of the Prolog stream `stream`: flush it and release it, answering the flush's 0 or -1 (pl-zip.c)."
function zclose_stream(
    ld::PL_local_data{T}, opaque::Nothing, stream::IOSTREAM
)::Int where {T}
    rc = Sflush(stream)
    PL_release_stream(ld, stream)
    return rc
end

# ── MEMORY REGION (pl-zip.c) ─────────────────────────────────────────────────────────────────────

# PORT: pl-zip.c mem_stream
# DIVERGES: the region is a byte vector and `start`, `stop` (upstream's `end`) and `here` are offsets into it from 0, as the file
# header says (6).
"A memory region read as a zip archive (pl-zip.c `struct mem_stream`): its bytes, and the offsets of its start, end and current position."
mutable struct mem_stream
    data::Vector{UInt8}
    start::Int                                  # Start of the region
    stop::Int                                   # End of the region
    here::Int                                   # Current file pointer
end

# PORT: pl-zip.c zopen64_mem
"Open the memory region `stream` for minizip's reader: positioned at its start (pl-zip.c)."
function zopen64_mem(opaque::Nothing, stream::mem_stream, mode::Int)::mem_stream
    @assert (mode & ZLIB_FILEFUNC_MODE_CREATE) == 0
    stream.here = stream.start
    return stream
end

# PORT: pl-zip.c zread_mem
# DIVERGES: `here + size > end` is `size > end - here`: the same without the sum of a pointer and a size that may exceed the
# region.
"Read up to `size` bytes of the region `mem` into `buf`: the number copied (pl-zip.c)."
function zread_mem(
    opaque::Nothing, mem::mem_stream, buf::Vector{UInt8}, size::UInt64
)::UInt64
    avail = UInt64(mem.stop - mem.here)
    ncopy = size > avail ? avail : size
    n = Int(ncopy)
    copyto!(buf, 1, mem.data, mem.here + 1, n)  # memcpy(buf, mem->here, copy)
    mem.here += n
    return ncopy
end

# PORT: pl-zip.c zwrite_mem
"A memory region cannot be written: `errno` is `EACCES` and the answer `(uLong)-1` (pl-zip.c)."
function zwrite_mem(
    opaque::Nothing, stream::mem_stream, buf::Vector{UInt8}, size::UInt64
)::UInt64
    Base.Libc.errno(EACCES)
    return typemax(UInt64)
end

# PORT: pl-zip.c ztell64_mem
"The position in the region `mem` from its start (pl-zip.c)."
function ztell64_mem(opaque::Nothing, mem::mem_stream)::UInt64
    return UInt64(mem.here - mem.start)
end

# PORT: pl-zip.c zseek64_mem
# DIVERGES: the new position is summed without a wrap (see the file header, 6), so an offset above the region is clamped to
# its end for SEEK_SET and SEEK_CUR and is EINVAL for SEEK_END, where upstream's pointer sum would wrap; the `-1` guard
# (upstream's own, for UBSAN) is kept. The unsigned `offset` is read as its value.
"Seek in the region `mem`: 0 with `here` moved, or -1 with `errno` EINVAL; a position past the end is its end (pl-zip.c)."
function zseek64_mem(opaque::Nothing, mem::mem_stream, offset::UInt64, origin::Int)::Int
    # Avoid UBSAN in start + offset
    if origin == SIO_SEEK_SET && offset == typemax(UInt64)
        Base.Libc.errno(EINVAL)
        return -1
    end

    if origin == SIO_SEEK_SET
        p = Int128(mem.start) + Int128(offset)
    elseif origin == SIO_SEEK_CUR
        p = Int128(mem.here) + Int128(offset)
    elseif origin == SIO_SEEK_END
        p = Int128(mem.stop) - Int128(offset)
    else
        Base.Libc.errno(EINVAL)
        return -1
    end

    if p < mem.start
        Base.Libc.errno(EINVAL)
        return -1
    elseif p > mem.stop
        p = Int128(mem.stop)
    end

    mem.here = Int(p)
    return 0
end

# PORT: pl-zip.c zclose_mem
# DIVERGES: the `free(mem)` is the GC's.
"Close the memory region `mem`: 0 (pl-zip.c)."
function zclose_mem(opaque::Nothing, mem::mem_stream)::Int
    return 0
end

# PORT: pl-zip.c zerror_mem
"A memory region has no error state: 0 (pl-zip.c)."
function zerror_mem(opaque::Nothing, mem::mem_stream)::Int
    return 0
end

# PORT: pl-zip.c zclone_mem
# DIVERGES: the `malloc` cannot fail (upstream answers NULL then); the clone shares the vector, as upstream's struct copy shares the
# region.
"A second reader of the region `mem`, at the same position (pl-zip.c)."
function zclone_mem(opaque::Nothing, mem::mem_stream)::mem_stream
    return mem_stream(mem.data, mem.start, mem.stop, mem.here)
end

# ORIGINAL: upstream's `PL_blob_data(symbol, NULL, &type)` of a zipper blob with its type test, as `trie_of_word`: the payload is the zipper's number in
# `gd.zippers` (`unify_zipper` below puts a zipper there when it gives it its first number), 0 or a number past the table (a blob made by the 5-argument
# `unify_zipper` over a registry of the caller's) names none.
"The zipper the blob atom word `w` names, or `nothing` when `w` is no zipper blob or its number is in no `gd.zippers` slot."
function zipper_of_word(
    gd::PL_global_data{T}, w::word
)::Union{Nothing, zipper{PL_local_data{T}}} where {T}
    at = atomValue(gd.atoms, w)
    at.type === zipper_blob || return nothing
    serial = reinterpret(Int64, at.name[1:8])[1]
    (1 <= serial <= length(gd.zippers)) || return nothing
    gd.zippers[Int(serial)] === nothing && return nothing       # its blob was released
    return gd.zippers[Int(serial)]::zipper{PL_local_data{T}}
end

# PORT: pl-zip.c get_zipper
# DIVERGES: returns the zipper or `nothing` with the error raised, where upstream writes `*zipper` and returns a Boolean; the zipper is found by the
# number in the blob's payload (`zipper_of_word`: `gd.zippers`), where upstream's payload is its address. A term that is no zipper blob, or a zipper
# blob no `gd.zippers` slot holds, raises `type_error(zipper, T)` (upstream: `PL_get_blob` fails or `type != &zipper_blob`).
"The zipper the term `t` names, or `nothing` with `type_error(zipper, T)` raised (pl-zip.c)."
function get_zipper(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, zipper{PL_local_data{T}}} where {T}
    a = PL_get_atom(ld, t)                      # PL_get_blob(t, &p, &len, &type)
    if a !== nothing && is_blob(a)
        z = zipper_of_word(_query_gd(ld), blob_handle(a))
        z === nothing || return z               # type == &zipper_blob: *zipper = p; return true
    end
    PL_type_error(ld, "zipper", t)
    return nothing
end

# ORIGINAL: the 3-argument form of `unify_zipper` that the lane's `zunlock` and `zacquire` call: a zipper without a number gets the next
# one of the database (`gd.zip_serial`: upstream's payload is the zipper's address, unique among the database's blobs), so the pointer
# `%p` of an error term names the same zipper on every call. The number is set before the 5-argument form runs, which then
# finds none to give and leaves the registry it is passed (an empty one here) alone.
"Unify `t` with the blob of the zipper `z`, numbered by `gd.zip_serial` (the call `zunlock` and `zacquire` make)."
function unify_zipper(ld::PL_local_data{T}, t::term_t, z::zipper)::Bool where {T}
    gd = _query_gd(ld)
    if z.symbol == 0 && z.serial == 0
        z.serial = registry_add!(gd.zippers, z) # the payload names the zipper by its place here (`zipper_of_word`)
        gd.zip_serial = z.serial
    end
    return unify_zipper(gd, ld, t, z, zipper[])
end

# PORT: pl-zip.c zown
# pl-zip.c 102-110
# DIVERGES: 23.
"Make the calling thread the owner of the zipper (pl-zip.c `zown`)."
function zown(ld::PL_local_data{T}, z::zipper)::Nothing where {T}
    tid = PL_thread_self(ld)
    z.owner != tid && (z.owner = tid)
    return nothing
end

# PORT: pl-zip.c zdisown
# pl-zip.c 112-124
# DIVERGES: 23.
"Give up the ownership of the zipper unless it is locked (pl-zip.c `zdisown`)."
function zdisown(z::zipper)::Nothing
    z.lock_count == 0 && (z.owner = 0)
    return nothing
end

# PORT: pl-zip.c zlock
# pl-zip.c 126-139
# DIVERGES: 23.
"Lock the zipper for the calling thread (pl-zip.c `zlock`)."
function zlock(ld::PL_local_data{T}, z::zipper)::Bool where {T}
    tid = PL_thread_self(ld)
    if z.owner != tid
        z.owner = tid
        z.lock_count = 1
    else
        z.lock_count += 1
    end
    return true
end

# PORT: pl-zip.c zunlock
# pl-zip.c 141-165
# DIVERGES: 23.
"Release one lock of the zipper; `permission_error(unlock, zipper, Z)` when the caller holds none (pl-zip.c `zunlock`)."
function zunlock(ld::PL_local_data{T}, z::zipper)::Bool where {T}
    tid = PL_thread_self(ld)
    if z.owner == tid && z.lock_count != 0
        z.lock_count -= 1
        z.lock_count == 0 && (z.owner = 0)
        return true
    end
    t = PL_new_term_ref(ld)
    return t != 0 && unify_zipper(ld, t, z) && _zip_permission_error(ld, "unlock", t)
end

# PORT: pl-zip.c valid_transitions
# pl-zip.c 168-181
"The allowed state changes of a zipper, ended by `(ZIP_END, ZIP_END)` (pl-zip.c `valid_transitions`)."
const valid_transitions = (
    (ZIP_IDLE, ZIP_SCAN), (ZIP_SCAN, ZIP_SCAN), (ZIP_SCAN, ZIP_READ_ENTRY),
    (ZIP_IDLE, ZIP_WRITE_ENTRY), (ZIP_IDLE, ZIP_CLOSE), (ZIP_SCAN, ZIP_CLOSE),
    (ZIP_READ_ENTRY, ZIP_CLOSE), (ZIP_END, ZIP_END)
)

# PORT: pl-zip.c zacquire
# pl-zip.c 185-215
# DIVERGES: 26. Returns `(ok, previous state)`; the `DEBUG(MSG_ZIP_STATE, ...)` trace has no twin.
"Move the zipper to `state` if that is a valid transition, else raise `permission_error(Action, zipper, Z)` (pl-zip.c `zacquire`)."
function zacquire(
    ld::PL_local_data{T}, z::zipper, state::Int, action::String
)::Tuple{Bool, Int} where {T}
    zown(ld, z)
    for (from, to) in valid_transitions
        from == ZIP_END && break
        if from == z.state && to == state
            prev = z.state
            z.state = state
            return (true, prev)
        end
    end
    t = PL_new_term_ref(ld)
    ok = t != 0 && unify_zipper(ld, t, z) && _zip_permission_error(ld, action, t)
    return (ok, ZIP_END)
end

# PORT: pl-zip.c zrelease
# pl-zip.c 217-224
"Return the zipper to the idle state and give up its ownership (pl-zip.c `zrelease`)."
function zrelease(z::zipper)::Bool
    z.state = ZIP_IDLE
    zdisown(z)
    return true
end

# PORT: pl-zip.c PL_permission_error as _zip_permission_error
# DIVERGES: the kernel has no wrapper: `PL_error(..., ERR_PERMISSION, ...)` as src/pl-rec.jl `rec_error`.
"Raise `permission_error(Action, zipper, Culprit)`; false."
function _zip_permission_error(
    ld::PL_local_data{T}, action::String, t::term_t
)::Bool where {T}
    return PL_error(
        ld, "", 0, "", ERR_PERMISSION, mk_sym(T, Symbol(action)), mk_sym(T, :zipper), t
    )
end

# PORT: pl-zip.c close_zipper
# pl-zip.c 471-512
# DIVERGES: 1b (`free(path)` is dropping the reference; `unmap_file` is called), 30.
"Close the minizip handle and the input of the zipper; the minizip result (pl-zip.c `close_zipper`; may be called twice)."
function close_zipper(
    z::zipper, ld::Union{Nothing, AbstractLocalData}=nothing
)::Int
    rc = 0
    zf = z.writer
    uzf = z.reader
    if zf !== nothing
        z.writer = nothing
        ld === nothing || _zip_on_member(_zip_closer!, zf, (ld,))
        rc = _zip_on_member(zipClose, zf, (nothing,))
    elseif uzf !== nothing
        z.reader = nothing
        ld === nothing || _zip_on_reader(_zip_closer!, uzf, (ld,))
        rc = unzClose(uzf)
    end
    z.path = nothing
    inp = z.input
    if inp !== nothing
        if z.input_type == ZIP_STREAM
            if (z.flags & ZIP_CLOSE_STREAM_ON_CLOSE) != 0
                z.input = nothing
                ld === nothing ? Sclose(inp::IOSTREAM) : Sclose(inp::IOSTREAM, ld)
            end
        end
        z.input = nothing
    end
    mf = z.mapped_file
    if mf !== nothing                           # if ( z->mapped_file ) { unmap_file(z->mapped_file); z->mapped_file = NULL; }
        unmap_file(mf)
        z.mapped_file = nothing
    end
    return Int(rc)
end

# ORIGINAL (S13ZIPC): no C twin: upstream's close functions read the thread's `LD`; here the file stream and the stream source of
# a reader or writer are given the closing thread's local data before it is closed.
"Make `ld` the local data the close of the minizip handle `h` reports its errors in."
_zip_closer!(::Nothing, ld::AbstractLocalData)::Nothing = nothing
_zip_closer!(h, ld::AbstractLocalData)::Nothing =
    _zip_source_closer!(h.z_filefunc.zfile_func64, h.filestream, ld)

# ORIGINAL (S13ZIPC): see `_zip_closer!`; a memory source raises nothing.
"`_zip_closer!` for the source `src` of a handle over `stream`."
_zip_source_closer!(src::ZipSource, stream, ld::AbstractLocalData)::Nothing = nothing
function _zip_source_closer!(
    ::ZFileSource, stream::IOSTREAM, ld::AbstractLocalData
)::Nothing
    stream.ld = ld
    return nothing
end
function _zip_source_closer!(
    src::ZStreamSource{LD}, stream::IOSTREAM, ld::LD
)::Nothing where {LD <: AbstractLocalData}
    src.ld = ld
    return nothing
end

# PORT: pl-zip.c release_zipper
# pl-zip.c 514-528
# DIVERGES: 29. A blob whose zipper is not in `gd.zippers` (the 5-argument `unify_zipper` over a registry of the caller's) has nothing to
# close here: the slot of its number may be another zipper's, so the zipper's `symbol` is compared. `simpleMutexDelete` is left out (Julia's GC).
"The `release` hook of the zipper blob: close the zipper and forget it (pl-zip.c `release_zipper`)."
function release_zipper(ld::PL_local_data{T}, aref::word)::Bool where {T}
    gd = _query_gd(ld)
    z = zipper_of_word(gd, aref)
    (z === nothing || z.symbol != aref) && return true
    if gd.resources_DB === z                    # if ( z == GD->resources.DB )
        gd.resources_DB = nothing               #   GD->resources.DB = NULL
    end
    close_zipper(z, ld)
    gd.zippers[z.serial] = nothing              # free(z)
    return true
end

# PORT: pl-zip.c zip_open_stream_options
"The options of `zip_open_stream/3` (pl-zip.c)."
const zip_open_stream_options = (PL_option_t(:close_parent, OPT_BOOL),)

# PORT: pl-zip.c zip_open_stream as pl_zip_open_stream3_va
# (PRED_IMPL("zip_open_stream", 3, zip_open_stream, 0), pl-zip.c 585-630 at the pin)
# DIVERGES: 1b, 4, 33: the zipper is made with the stream as its input, the `close_parent` option as `ZIP_CLOSE_STREAM_ON_CLOSE` and the path `<stream>`;
# `malloc` failing (`PL_resource_error("memory")`) cannot happen; the error exit releases the stream and makes the warning `zip_open/4 failed`
# (upstream's `free(z)` is the garbage collector's).
"`zip_open_stream(+Stream, -Zipper, +Options)`: a zipper on a Prolog stream, a writer on an output stream, a reader on an input stream (pl-zip.c)."
function pl_zip_open_stream3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    A2 = PL__t0 + 1
    A3 = PL__t0 + 2
    LD = PL_local_data{T}
    vals = PL_scan_options(ld, A3, 0, "zip_options", zip_open_stream_options)
    vals === nothing && return FFALSE
    close_parent = vals[1] isa Bool ? (vals[1]::Bool) : false
    stream = term_stream_handle(ld, A1, SH_ERRORS)
    stream === nothing && return FFALSE
    z = zipper{LD}("<stream>", UInt64(0), 0)
    if close_parent
        z.flags |= ZIP_CLOSE_STREAM_ON_CLOSE        # set(z, ZIP_CLOSE_STREAM_ON_CLOSE)
    end
    z.input_type = ZIP_STREAM
    z.input = stream
    if (stream.flags & SIO_OUTPUT) != 0
        w = zipOpen2_64(stream, Cint(0), nothing, ZStreamSource(ld))
        if w !== nothing
            z.writer = w
            return unify_zipper(ld, A2, z) ? FTRUE : FFALSE
        end
    else
        r = unzOpen2_64(stream, ZStreamSource(ld))
        if r !== nothing
            z.reader = r
            return unify_zipper(ld, A2, z) ? FTRUE : FFALSE
        end
    end
    PL_release_stream(ld, stream)                   # error: if ( stream ) PL_release_stream(stream);
    PL_warningX(_query_gd(ld), ld, "zip_open/4 failed")
    return FFALSE
end

# PORT: pl-zip.c zip_clone as pl_zip_clone2_va
# (PRED_IMPL("zip_clone", 2, zip_clone, 0), pl-zip.c 640-672 at the pin)
# DIVERGES: 1b, 23 (`*clone = *z` is the 12-field constructor over the fields of `z`: the blob word and the registry number are 0, so `unify_zipper`
# gives the clone its own; `owner` and `lock_count` 0; `strdup(path)` is the same immutable `String`; `malloc` failing, `PL_resource_error("memory")`,
# has no twin; `simpleMutexInit(&z->lock)` has none either). `unzClone` answers `nothing` (NULL) when the entry reader is open or the source has no
# clone function: the clone then has no reader, as upstream's.
"`zip_clone(+Zipper, -Clone)`: a second reader of a memory-mapped archive (pl-zip.c)."
function pl_zip_clone2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    A2 = PL__t0 + 1
    z = get_zipper(ld, A1)
    z === nothing && return FFALSE                      # if ( get_zipper(A1, &z) )
    if z.reader === nothing || z.input_type != ZIP_MEMORY
        return PL_permission_error(ld, "clone", "zipper", A1) ? FTRUE : FFALSE
    end
    # *clone = *z; clone->symbol = 0; clone->owner = 0; clone->lock_count = 0; (the number 0 too: the blob is its own)
    clone = typeof(z)(
        z.path, UInt64(0), 0, z.writer, z.reader, z.input, z.input_type, z.state, z.flags,
        0, 0, z.mapped_file
    )
    clone.reader = unzClone(clone.reader)               # clone->reader = unzClone(clone->reader)
    clone.mapped_file = nothing                         # clone->mapped_file = NULL: I'm just a clone
    return unify_zipper(ld, A2, clone) ? FTRUE : FFALSE
end

# PORT: pl-zip.c zip_close_ as pl_zip_close2_va
# (PRED_IMPL("zip_close_", 2, zip_close, 0), pl-zip.c 676-698 at the pin)
# DIVERGES: `comment` is read as upstream does
# (`PL_get_chars` with `CVT_ATOM|CVT_STRING|CVT_EXCEPTION|REP_UTF8`, that is `PL_cvt_i_string`) and, as upstream, never handed on: `close_zipper`
# calls `zipClose(zf, NULL)`; `PL_warning("zip_close/2 failed")` is `PL_warningX` and fails.
"`zip_close_(+Zipper, +Comment)`: close a zipper at once, or when its open entry is closed (pl-zip.c)."
function pl_zip_close2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    A2 = PL__t0 + 1
    z = get_zipper(ld, A1)
    z === nothing && return FFALSE                  # get_zipper(A1, &z) &&
    if !PL_is_variable(ld, A2)                      # (PL_is_variable(A2) || PL_get_chars(A2, &comment, flags)) &&
        PL_cvt_i_string(ld, A2) === nothing && return FFALSE
    end
    ok, prev_state = zacquire(ld, z, ZIP_CLOSE, "close")    # zacquire(z, ZIP_CLOSE, &prev_state, "close")
    ok || return FFALSE
    if prev_state == ZIP_READ_ENTRY
        PL_register_atom(ld.atoms, z.symbol)        # PL_register_atom(z->symbol)
        return FTRUE                                # delay: Sclose_zip_entry closes the zipper
    elseif close_zipper(z, ld) == 0
        return FTRUE
    end
    PL_warningX(_query_gd(ld), ld, "zip_close/2 failed")
    return FFALSE
end

# PORT: pl-zip.c zip_lock as pl_zip_lock1_va
# (PRED_IMPL("zip_lock", 1, zip_lock, 0), pl-zip.c 706-715 at the pin)
# DIVERGES: 23 (the lock is the one-thread form).
"`zip_lock(+Zipper)`: lock a zipper for the calling thread (pl-zip.c)."
function pl_zip_lock1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    z = get_zipper(ld, PL__t0)
    z === nothing && return FFALSE                  # if ( get_zipper(A1, &z) )
    return zlock(ld, z) ? FTRUE : FFALSE            #   return zlock(z);
end

# PORT: pl-zip.c zip_unlock as pl_zip_unlock1_va
# (PRED_IMPL("zip_unlock", 1, zip_unlock, 0), pl-zip.c 717-726 at the pin)
# DIVERGES: 23; `permission_error(unlock, zipper, Z)` is raised by `zunlock` when the caller holds no lock.
"`zip_unlock(+Zipper)`: release the lock of a zipper (pl-zip.c)."
function pl_zip_unlock1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    z = get_zipper(ld, PL__t0)
    z === nothing && return FFALSE                  # if ( get_zipper(A1, &z) )
    return zunlock(ld, z) ? FTRUE : FFALSE          #   return zunlock(z);
end

# PORT: pl-zip.c zip_new_file_options
"The options of `zipper_open_new_file_in_zip/4` (pl-zip.c 876-885)."
const zip_new_file_options = (
    PL_option_t(:extra, OPT_STRING),
    PL_option_t(:comment, OPT_STRING),
    PL_option_t(:time, OPT_DOUBLE),
    PL_option_t(:method, OPT_ATOM),
    PL_option_t(:level, OPT_INT),
    PL_option_t(:zip64, OPT_BOOL)
)

# ORIGINAL (S13AM): minizip's `const char *` is read up to its first NUL (`strlen`); the texts the predicate gets are byte vectors that may hold one.
"The bytes of `b` before the first NUL, as C's `strlen` reads a `char *` (a vector without a NUL is returned as it is)."
function _zip_cstr(b::Vector{UInt8})::Vector{UInt8}
    n = findfirst(iszero, b)
    return n === nothing ? b : b[1:(n - 1)]
end

# ORIGINAL (S13BD): Julia-only dispatch glue, no C twin. The `writer` of a zipper is a Union of the minizip writers over the three sources (file, Prolog
# stream, memory) and `nothing`. Handed to `zipOpenNewFileInZip4_64` together with its other Union arguments (`extra`, `comment`), the call is not split
# into one call per member, so the callee is inferred with the whole Union and pairs the table `z_filefunc` of one source with the handle `filestream` of
# another (the pairs `ZMemSource` with an `IOSTREAM`, `ZFileSource` with a `ZMemStream`): a pairing the program never makes, that `report_package` of
# JET reports as a missing method of `call_ztell64` / `call_zseek64`. `_zip_on_writer` tests the field once and calls with each member alone.
"The member types of the `writer` of a zipper: over a file (this one), over a Prolog stream (`_ZIP_WRITER_STREAM`), over memory (`_ZIP_WRITER_MEM`)."
const _ZIP_WRITER_FILE = zip64_internal{IOSTREAM, ZFileSource}
const _ZIP_WRITER_STREAM = zip64_internal{IOSTREAM, <:ZStreamSource}
const _ZIP_WRITER_MEM = zip64_internal{ZMemStream, ZMemSource}

"Call `f(w, args...)` (`args` a tuple) with `w` the writer of the zipper `z`, one concrete member type per call (`nothing` when `z` has no writer); the result of `f`."
@inline _zip_on_writer(f::F, z::zipper, args::A) where {F, A <: Tuple} =
    _zip_on_member(f, z.writer, args)

"`_zip_on_writer` for a writer `w` already read from its zipper (`close_zipper` clears the field first)."
@inline function _zip_on_member(f::F, w, args::A) where {F, A <: Tuple}
    if w isa _ZIP_WRITER_FILE
        return f(w, args...)
    elseif w isa _ZIP_WRITER_STREAM
        return f(w, args...)
    elseif w isa _ZIP_WRITER_MEM
        return f(w, args...)
    end
    return f(nothing, args...)
end

# ORIGINAL (S13JT3): Julia-only dispatch glue, no C twin: `_zip_on_member` for the `reader` of a zipper, for the same reason (the pairing of the table of
# one source with the handle of another, that `report_package` of JET reports for `unzGetCurrentFileInfo64`).
"The member types of the `reader` of a zipper: over a file (this one), over a Prolog stream (`_ZIP_READER_STREAM`), over memory (`_ZIP_READER_MEM`)."
const _ZIP_READER_FILE = unz64_s{IOSTREAM, ZFileSource}
const _ZIP_READER_STREAM = unz64_s{IOSTREAM, <:ZStreamSource}
const _ZIP_READER_MEM = unz64_s{ZMemStream, ZMemSource}

"Call `f(r, args...)` (`args` a tuple) with `r` a reader already read from its zipper, one concrete member type per call; the result of `f`."
function _zip_on_reader(f::F, r, args::A) where {F, A <: Tuple}
    if r isa _ZIP_READER_FILE
        return f(r, args...)
    elseif r isa _ZIP_READER_STREAM
        return f(r, args...)
    elseif r isa _ZIP_READER_MEM
        return f(r, args...)
    end
    return f(nothing, args...)
end

# PORT: pl-zip.c zipper_open_new_file_in_zip as pl_zipper_open_new_file_in_zip4_va
# (PRED_IMPL("zipper_open_new_file_in_zip", 4, zipper_open_new_file_in_zip, 0), pl-zip.c 889-945 at the pin)
# DIVERGES: 18, 31, 32 (the options come back as values of `PL_scan_options`, `extra` and `comment` as byte vectors read up to a NUL,
# an empty one for the NULL of an option not given (minizip writes the same entry for both); `time(NULL)` is
# `floor(time())`; the entry stream is `Snew(ZipEntry(z), SIO_OUTPUT, Sfilterfunctions)`); upstream's `-MAX_WBITS` and `VERSIONMADEBY` (0) are the
# arguments as written; an entry that minizip refuses (`rc != 0`) or a stream `Snew` cannot make leaves the zipper in `ZIP_WRITE_ENTRY` and fails,
# as upstream does.
"`zipper_open_new_file_in_zip(+Zipper, +Name, -Stream, +Options)`: an output stream for a new entry of a zipper that writes (pl-zip.c)."
function pl_zipper_open_new_file_in_zip4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    A2 = PL__t0 + 1
    A3 = PL__t0 + 2
    A4 = PL__t0 + 3
    ftime = Float64(floor(Int64, time()))               # double ftime = (double)time(NULL)
    vals = PL_scan_options(ld, A4, 0, "zip_options", zip_new_file_options)
    vals === nothing && return FFALSE
    extra = vals[1] isa Vector{UInt8} ? _zip_cstr(vals[1]::Vector{UInt8}) : UInt8[]
    comment = vals[2] isa Vector{UInt8} ? _zip_cstr(vals[2]::Vector{UInt8}) : UInt8[]
    vals[3] isa Float64 && (ftime = vals[3]::Float64)
    method = vals[4] isa T ? vals[4]::T : mk_sym(T, :deflated)
    level = vals[5] isa Int ? (vals[5]::Int) : 6
    zip64 = vals[6] isa Bool ? (vals[6]::Bool) : false
    extralen = length(extra)    # extralen = strlen(extra)

    if level < 1 || level > 9
        ex = PL_new_term_ref(ld)
        ok =
            ex != 0 && PL_put_integer(ld, ex, level) && PL_domain_error(ld, "zip_level", ex)
        return ok ? FTRUE : FFALSE
    end

    imethod = Cint(0)
    if _sym_is(method, :deflated)
        imethod = Z_DEFLATED
    elseif _sym_is(method, :store)
        imethod = Cint(0)
    else
        ex = PL_new_term_ref(ld)
        ok = ex != 0 && PL_put_atom(ld, ex, method) && PL_domain_error(ld, "zip_method", ex)
        return ok ? FTRUE : FFALSE
    end

    z = get_zipper(ld, A1)
    z === nothing && return FFALSE
    fname = PL_cvt_i_string(ld, A2)                     # PL_get_chars(A2, &fname, CVT_ATOM|CVT_STRING|CVT_EXCEPTION|REP_UTF8)
    fname === nothing && return FFALSE
    ok, _ = zacquire(ld, z, ZIP_WRITE_ENTRY, "new_file")
    ok || return FFALSE

    zipfi = zip_fileinfo()                              # memset(&zipfi, 0, sizeof(zipfi))
    zset_time(zipfi, ftime)
    rc = _zip_on_writer(
        zipOpenNewFileInZip4_64, z,
        (_zip_cstr(fname), zipfi, extra, UInt(extralen), nothing,
            UInt(0), comment, imethod, Cint(level), Cint(0), -MAX_WBITS, DEF_MEM_LEVEL,
            Z_DEFAULT_STRATEGY, nothing, UInt(0), UInt(0), UInt(0), Cint(zip64 ? 1 : 0))
    )
    if rc == 0
        s = Snew(ZipEntry(z, ld), UInt32(SIO_OUTPUT), Sfilterfunctions)
        z.flags |= ZIP_RELEASE_ON_CLOSE                 # set(z, ZIP_RELEASE_ON_CLOSE)
        return PL_unify_stream(ld, A3, s) ? FTRUE : FFALSE
    end
    return FFALSE
end

# PORT: pl-zip.c zipper_goto as pl_zipper_goto2_va
# (PRED_IMPL("zipper_goto", 2, zipper_goto, 0), pl-zip.c 972-1043 at the pin)
# DIVERGES: 23 (the lock); the `assert(0)` of an unexpected minizip result is an `error` after the `Sdprintf` line (`print(stderr, ...)`, 32); a name is
# read as bytes and cut at its first NUL (`_zip_cstr`, as `char *`); `UNZ_OK` and `UNZ_END_OF_LIST_OF_FILE` are the only results of `unzLocateFile` the C
# lets pass, a name of 256 bytes or more gives `UNZ_PARAMERROR` and so the `assert(0)`; the offset is `PL_get_int64_ex` reinterpreted as `ZPOS64_T`.
"`zipper_goto(+Zipper, +File)`: make `first`, `next`, `file(Name)` or `offset(Pos)` the current entry (pl-zip.c)."
function pl_zipper_goto2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    A2 = PL__t0 + 1
    z = get_zipper(ld, A1)
    z === nothing && return FFALSE                      # if ( get_zipper(A1, &z) )
    if z.reader === nothing                             #   if ( !z->reader )
        PL_warningX(_query_gd(ld), ld, "Not open for reading")  # return PL_warning("Not open for reading")
        return FFALSE
    end
    ok, _ = zacquire(ld, z, ZIP_SCAN, "goto")           #   if ( !zacquire(z, ZIP_SCAN, NULL, "goto") ) return false
    ok || return FFALSE
    a = PL_get_atom(ld, A2)
    if a !== nothing                                    #   if ( PL_get_atom(A2, &a) )
        if _sym_is(a, :first)
            rc = unzGoToFirstFile(z.reader)
        elseif _sym_is(a, :next)
            rc = unzGoToNextFile(z.reader)
        else
            return PL_domain_error(ld, "zipper_goto", A2) ? FTRUE : FFALSE
        end
        rc == UNZ_OK && return FTRUE
        if rc == UNZ_END_OF_LIST_OF_FILE
            zrelease(z)
            return FFALSE
        end
        print(
            _std_io(Base.stderr, 2),
            "zipper_goto/2: rc=",
            rc,
            " (",
            _sym_is(a, :first) ? "first" : "next",
            ")\n"
        )
        error("zipper_goto/2: unexpected minizip result")    # assert(0)
    elseif PL_is_functor(ld, A2, mk_sym(T, :file), 1)   #   else if ( PL_is_functor(A2, FUNCTOR_file1) )
        arg = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, A2, arg) || return FFALSE
        fname = PL_cvt_i_string(ld, arg)                # PL_get_chars(arg, &fname, CVT_ATOM|CVT_STRING|CVT_EXCEPTION|REP_UTF8)
        fname === nothing && return FFALSE
        name = _zip_cstr(fname)
        rc = unzLocateFile(z.reader, name, 1)           # unzLocateFile(z->reader, fname, true)
        rc == UNZ_OK && return FTRUE
        if rc == UNZ_END_OF_LIST_OF_FILE
            zrelease(z)
            return FFALSE
        end
        print(
            _std_io(Base.stderr, 2),
            "zipper_goto/2: rc=", rc, " file(", String(copy(name)), ")\n"
        )
        error("zipper_goto/2: unexpected minizip result")    # assert(0)
    elseif PL_is_functor(ld, A2, mk_sym(T, :offset), 1) #   else if ( PL_is_functor(A2, FUNCTOR_offset1) )
        arg = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, A2, arg) || return FFALSE
        offset = PL_get_int64_ex(ld, arg)
        offset === nothing && return FFALSE
        if unzSetOffset64(z.reader, reinterpret(UInt64, Int64(offset))) == UNZ_OK
            return FTRUE
        end
        zrelease(z)                                     # default: zrelease(z); return PL_existence_error("zip_entry", arg)
        return PL_existence_error(ld, "zip_entry", arg) ? FTRUE : FFALSE
    end
    zrelease(z)                                         #   else { zrelease(z); return PL_type_error("zipper_goto", A2) }
    return PL_type_error(ld, "zipper_goto", A2) ? FTRUE : FFALSE
end

# PORT: pl-zip.c zipopen3_options
"The options of `zipper_open_current/3` (pl-zip.c)."
const zipopen3_options = (
    PL_option_t(:type, OPT_ATOM),
    PL_option_t(:encoding, OPT_ATOM),
    PL_option_t(:bom, OPT_BOOL),
    PL_option_t(:release, OPT_BOOL),
    PL_option_t(:reposition, OPT_BOOL)
)

# PORT: pl-zip.c zipper_open_current as pl_zipper_open_current3_va
# (PRED_IMPL("zipper_open_current", 3, zipper_open_current, 0), pl-zip.c 1060-1138 at the pin)
# DIVERGES: 31 (`Szipfunctions` and `Szipfunctions_repositioning` are both `ZipEntry`); the options' values are returned by `PL_scan_options` (`nothing`:
# the default); `stream_encoding_options` answers `(encoding, bom)`; the `reposition` size is read by `unzGetCurrentFileInfo64` with no name, extra and
# comment buffer (the three arrays only hold what the size does not need); `Snew` cannot fail, so `PL_resource_error("memory")` has no twin;
# `(size_t)info.uncompressed_size` is the `Int64` of the same bits.
"`zipper_open_current(+Zipper, -Stream, +Options)`: an input stream on the current entry (pl-zip.c)."
function pl_zipper_open_current3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    A2 = PL__t0 + 1
    A3 = PL__t0 + 2
    vals = PL_scan_options(ld, A3, 0, "stream_option", zipopen3_options)
    vals === nothing && return FFALSE
    type = vals[1] isa T ? vals[1]::T : mk_sym(T, :text)
    encoding = vals[2] isa T ? vals[2]::T : nothing
    bom = vals[3] isa Bool ? (vals[3]::Bool ? 1 : 0) : -1
    release = vals[4] isa Bool ? (vals[4]::Bool) : true
    reposition = vals[5] isa Bool ? (vals[5]::Bool) : false
    size = 0
    flags = SIO_INPUT | SIO_RECORDPOS | SIO_FBUF
    eb = stream_encoding_options(ld, type, encoding, bom)
    eb === nothing && return FFALSE
    enc, bom = eb
    bom == -1 && (bom = 1)                              # if ( bom == -1 ) bom = true
    if _sym_is(type, :text)
        flags |= SIO_TEXT
    elseif !_sym_is(type, :binary)
        t = PL_new_term_ref(ld)
        PL_put_atom(ld, t, type)
        return PL_domain_error(ld, "type", t) ? FTRUE : FFALSE
    end
    z = get_zipper(ld, A1)
    z === nothing && return FFALSE                      # if ( get_zipper(A1, &z) )
    if z.reader === nothing                             #   if ( !z->reader )
        PL_warningX(_query_gd(ld), ld, "Not open for reading")
        return FFALSE
    end
    ok, _ = zacquire(ld, z, ZIP_READ_ENTRY, "open_current")
    ok || return FFALSE
    release && (z.flags |= ZIP_RELEASE_ON_CLOSE)        # if ( release ) set(z, ZIP_RELEASE_ON_CLOSE)
    if reposition
        info = unz_file_info64()
        if _zip_on_reader(
            unzGetCurrentFileInfo64, z.reader,
            (info, nothing, UInt(0), nothing, UInt(0), nothing, UInt(0))
        ) == UNZ_OK
            size = Int(reinterpret(Int64, info.uncompressed_size))
        end
    end
    if unzOpenCurrentFile(z.reader) == UNZ_OK
        s = Snew(ZipEntry(z, ld), UInt32(flags), Sfilterfunctions)
        (s.flags & SIO_TEXT) != 0 && (s.unicode_atoms = ld.unicode_atoms)
        s.encoding = enc
        if reposition && size != 0
            Ssetbuffer(s, nothing, size)
        end
        if bom != 0 && ScheckBOM(s) < 0
            st = PL_acquire_stream(s)                   # return PL_release_stream(PL_acquire_stream(s))
            return (st !== nothing && PL_release_stream(ld, st)) ? FTRUE : FFALSE
        end
        return PL_unify_stream(ld, A2, s) ? FTRUE : FFALSE
    end
    PL_warningX(_query_gd(ld), ld, "Failed to open current")
    return FFALSE
end

# ORIGINAL (S13AQ): `PL_unify_term(A3, PL_FUNCTOR_CHARS, "info", 6, PL_INT64, c, PL_INT64, u, PL_UTF8_CHARS, extra, PL_UTF8_STRING, comment,
# PL_DOUBLE, time, PL_INT64, offset)` of zip_file_info_/3 (pl-fli.c `PL_unify_termv`), one unify per argument in order: the functor
# `info/6` first, then the arguments left to right; `PL_UTF8_CHARS` is an atom and `PL_UTF8_STRING` a string of the UTF-8 text up to its first NUL (`strlen`).
"Unify `t` with `info(CSize, USize, Extra, Comment, Time, Offset)` (the `PL_unify_term` of pl-zip.c `zip_file_info`)."
function _unify_zip_info6(
    ld::PL_local_data{T}, t::term_t, csize::Int, usize::Int, extra::Vector{UInt8},
    comment::Vector{UInt8}, time::Float64, offset::Int
)::Bool where {T}
    PL_unify_functor(ld, t, mk_sym(T, :info), 6) || return false
    a = PL_new_term_ref(ld)
    _PL_get_arg(ld, 1, t, a)
    PL_unify_int64(ld, a, csize) || return false
    _PL_get_arg(ld, 2, t, a)
    PL_unify_int64(ld, a, usize) || return false
    _PL_get_arg(ld, 3, t, a)
    PL_unify_chars(ld, a, PL_ATOM | Int(REP_UTF8), -1, _zip_cstr(extra)) || return false
    _PL_get_arg(ld, 4, t, a)
    PL_unify_chars(ld, a, PL_STRING | Int(REP_UTF8), -1, _zip_cstr(comment)) || return false
    _PL_get_arg(ld, 5, t, a)
    PL_unify_float(ld, a, time) || return false
    _PL_get_arg(ld, 6, t, a)
    return PL_unify_int64(ld, a, offset)
end

# PORT: pl-zip.c zip_file_info_ as pl_zip_file_info3_va
# (PRED_IMPL("zip_file_info_", 3, zip_file_info, 0), pl-zip.c 1143-1175 at the pin)
# DIVERGES: 8 of src/minizip/unzip.jl for the buffers (`char fname[PATH_MAX]`, `extra[1024]`, `comment[1024]`) are byte vectors one byte longer than the
# size handed to minizip and ZERO-FILLED: minizip puts a NUL after a name or a comment that fits and none after an extra field, so the C reads an
# extra field up to the first NUL it meets, past the field into uninitialised stack when it holds none (`extra[0] = comment[0] = EOS` is the empty
# case); here the text ends at the first NUL, at the end of the field at the latest (a name or comment of the buffer's size or more is cut at it, as
# `unzLocateFile`'s). The zipper is not acquired (the state stays: an entry may be open); `PL_warning("Not open for reading")` is `PL_warningX`.
"`zip_file_info_(+Zipper, -Name, -Info)`: the name and `info/6` of the current entry (pl-zip.c)."
function pl_zip_file_info3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    A2 = PL__t0 + 1
    A3 = PL__t0 + 2
    z = get_zipper(ld, A1)
    z === nothing && return FFALSE                      # if ( get_zipper(A1, &z) )
    if z.reader === nothing                             #   if ( !z->reader )
        PL_warningX(_query_gd(ld), ld, "Not open for reading")
        return FFALSE
    end
    info = unz_file_info64()
    fname = zeros(UInt8, PATH_MAX + 1)                  # char fname[PATH_MAX]
    extra = zeros(UInt8, 1024 + 1)                      # char extra[1024]
    comment = zeros(UInt8, 1024 + 1)                    # char comment[1024]; extra[0] = comment[0] = EOS
    if _zip_on_reader(
        unzGetCurrentFileInfo64, z.reader,
        (info, fname, UInt(PATH_MAX), extra, UInt(1024), comment, UInt(1024))
    ) == UNZ_OK
        offset = unzGetOffset64(z.reader)               # ZPOS64_T offset = unzGetOffset64(z->reader)
        named = PL_unify_chars(ld, A2, PL_ATOM | Int(REP_UTF8), -1, _zip_cstr(fname))
        named || return FFALSE
        csize = reinterpret(Int64, info.compressed_size)        # (int64_t)info.compressed_size
        usize = reinterpret(Int64, info.uncompressed_size)      # (int64_t)info.uncompressed_size
        off = reinterpret(Int64, offset)                        # PL_INT64, offset
        told = _unify_zip_info6(ld, A3, csize, usize, extra, comment, zget_time(info), off)
        return told ? FTRUE : FFALSE
    end
    return FFALSE
end

# PORT: pl-zip.c $rc_handle as pl_rc_handle1_va
# (PRED_IMPL("$rc_handle", 1, rc_handle, 0))
# pl-zip.c 1179-1195 (the pin)
# DIVERGES: see the file header, 3: `gd.resources_DB` is `nothing` until `PL_set_resource_db_mem` sets it.
"`'\$rc_handle'(-Handle)`: the zipper of the resource database; fails when the system has none (pl-zip.c)."
function pl_rc_handle1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1 = PL__t0
    h = gd.resources_handle
    if h === nothing                            # if ( !GD->resources.handle )
        db = gd.resources_DB
        if db !== nothing && unify_zipper(ld, A1, db::zipper{PL_local_data{T}})
            a = PL_get_atom(ld, A1)             # PL_get_atom(A1, &GD->resources.handle)
            if a !== nothing
                PL_register_atom(ld, a)         # PL_register_atom(GD->resources.handle)
                gd.resources_handle = a
                return FTRUE
            end
        end
        return FFALSE
    end
    return PL_unify_atom(ld, A1, h) ? FTRUE : FFALSE
end

# ── HANDLE ENTRIES (pl-zip.c) ──────────────────────────────────────────────────────────────────


# PORT: pl-zip.c zset_time
# DIVERGES: `PL_localtime_r` answers false where `localtime_r` gives NULL (a time with no year `struct tm` holds): upstream reads
# through the NULL, here `info` is left as it was. `(time_t)t` is the x86-64 conversion of C (`_c_int64`, src/os/pl-tai.jl).
"Set the date of the entry `info` to the local time of the Unix time `t` (pl-zip.c)."
function zset_time(info::zip_fileinfo, t::Float64)::Nothing
    rb = CTm()
    tmzip = info.tmz_date
    itime = _c_int64(t)

    PL_localtime_r(itime, rb) || return nothing
    tmzip.tm_sec = rb.tm_sec
    tmzip.tm_min = rb.tm_min
    tmzip.tm_hour = rb.tm_hour
    tmzip.tm_mday = rb.tm_mday
    tmzip.tm_mon = rb.tm_mon
    tmzip.tm_year = rb.tm_year
    return nothing
end

# ── MAPPING (pl-zip.c 1201-1322): a zip file read through a read-only shared mapping ─────────────────────────────────────

# PORT: pl-zip.c zget_time
# pl-zip.c 859-873
"The modification time of the entry `info` describes, as a Unix time (pl-zip.c `zget_time`)."
function zget_time(info::unz_file_info64)::Float64
    t = info.tmu_date
    tm = CTm()
    tm.tm_sec = Int32(t.tm_sec)
    tm.tm_min = Int32(t.tm_min)
    tm.tm_hour = Int32(t.tm_hour)
    tm.tm_mday = Int32(t.tm_mday)
    tm.tm_mon = Int32(t.tm_mon)
    tm.tm_year = Int32(Int(t.tm_year) - 1900)
    tm.tm_isdst = Int32(-1)
    return Float64(_c_mktime(tm))
end

# (`struct mapped_file`, pl-zip.c 45-52, is defined above `zipper`, whose field `mapped_file` holds it.)

# PORT: pl-zip.c MAP_FAILED
"What `mmap` answers when it fails: `(void *)-1` (pl-zip.c 1203-1205 defines it when <sys/mman.h> does not)."
const MAP_FAILED = Ptr{UInt8}(typemax(UInt))

# ORIGINAL (ZIP1-MAP): the values of <fcntl.h> `O_RDONLY` and <sys/mman.h> `PROT_READ`, `MAP_SHARED` that `map_file` passes (the same
# on Linux and macOS).
"`O_RDONLY` (<fcntl.h>): the flag of `map_file`'s `open`."
const MAPFILE_O_RDONLY = Cint(0)
"`PROT_READ` (<sys/mman.h>): the protection of `map_file`'s `mmap`."
const MAPFILE_PROT_READ = Cint(1)
"`MAP_SHARED` (<sys/mman.h>): the flags of `map_file`'s `mmap`."
const MAPFILE_MAP_SHARED = Cint(1)

# ORIGINAL (ZIP1-MAP): the five system calls of `map_file` and `unmap_file`, as the fields of a caller-owned value (header, 7).
# `open(name)` answers the descriptor or -1; `fstat(fd)` answers `st_size`, or -1 when `fstat` fails; `mmap(size, fd)` answers the
# address or `MAP_FAILED`; `close(fd)` and `munmap(start, length)` answer libc's result.
"The system calls `map_file` and `unmap_file` make: `open`, `fstat`, `mmap`, `close`, `munmap` (`MAPFILE_LIBC` is libc's)."
struct MapFileApi{O, S, M, C, U}
    open::O
    fstat::S
    mmap::M
    close::C
    munmap::U
end

# ORIGINAL (ZIP1-MAP): libc's `open(name, O_RDONLY)`: the descriptor, or -1.
_mapfile_open(name::String)::Int =
    Int(ccall((:open, LIBC), Cint, (Cstring, Cint), name, MAPFILE_O_RDONLY))

# ORIGINAL (ZIP1-MAP): `fstat(fd)`: the file's size in bytes, or -1 when the descriptor cannot be examined. Julia's `stat` of the
# descriptor (as `Sfdopen`'s check), which raises an `IOError` for some failures and answers a status with `ioerrno` set for others.
function _mapfile_fstat(fd::Int)::Int64
    st = try
        stat(RawFD(fd))
    catch e
        e isa Base.IOError || rethrow()
        return Int64(-1)
    end
    return st.ioerrno == 0 ? Int64(st.size) : Int64(-1)
end

# ORIGINAL (ZIP1-MAP): libc's `mmap(NULL, size, PROT_READ, MAP_SHARED, fd, 0)`: the address, or `MAP_FAILED`.
_mapfile_mmap(size::Int64, fd::Int)::Ptr{UInt8} =
    ccall(
        (:mmap, LIBC), Ptr{UInt8}, (Ptr{Cvoid}, Csize_t, Cint, Cint, Cint, Int64),
        C_NULL, size % Csize_t, MAPFILE_PROT_READ, MAPFILE_MAP_SHARED, fd, 0
    )

# ORIGINAL (ZIP1-MAP): libc's `close(fd)`.
_mapfile_close(fd::Int)::Int = Int(ccall((:close, LIBC), Cint, (Cint,), fd))

# ORIGINAL (ZIP1-MAP): libc's `munmap(start, length)`.
_mapfile_munmap(start::Ptr{UInt8}, len::Int)::Int =
    Int(ccall((:munmap, LIBC), Cint, (Ptr{Cvoid}, Csize_t), start, len % Csize_t))

"libc's `open`, `fstat`, `mmap`, `close` and `munmap`: the default of `map_file` and `unmap_file`."
const MAPFILE_LIBC = MapFileApi(
    _mapfile_open, _mapfile_fstat, _mapfile_mmap, _mapfile_close, _mapfile_munmap
)

# PORT: pl-zip.c map_file
# DIVERGES: header, 7. The result is a `mapped_file` value, or `nothing` where upstream answers NULL (the file cannot be opened or
# examined, or `mmap` fails: an empty file is one, `mmap` refuses length 0); a name with a NUL byte is an `ArgumentError` at the
# `ccall` (C would read the name up to the NUL).
"The file `name` mapped read-only and shared, or `nothing` (pl-zip.c `map_file`): the descriptor is closed again whatever `mmap` did."
function map_file(name::String, api::MapFileApi=MAPFILE_LIBC)::Union{Nothing, mapped_file}
    start = MAP_FAILED                                  # `mf->start = MAP_FAILED`
    stop = Ptr{UInt8}(C_NULL)                           # `memset(mf, 0, sizeof(*mf))`
    fd = api.open(name)
    if fd >= 0
        size = api.fstat(fd)
        if size >= 0                                    # `fstat(fd, &buf) == 0`
            start = api.mmap(size, fd)
            stop = start + size                         # `mf->end = mf->start + st_size`
        end
        api.close(fd)
    end
    start == MAP_FAILED && return nothing
    return mapped_file(start, stop)
end

# PORT: pl-zip.c unmap_file
# DIVERGES: header, 7: `free(mf)` is the garbage collector's, so the value stays readable after the call.
"Unmap the file `mf` (pl-zip.c `unmap_file`): `munmap` of its bytes when it has a start."
function unmap_file(mf::mapped_file, api::MapFileApi=MAPFILE_LIBC)::Nothing
    mf.start != Ptr{UInt8}(C_NULL) && api.munmap(mf.start, Int(mf.stop - mf.start))
    return nothing
end

# PORT: pl-zip.c zip_open_archive
# pl-zip.c 1328-1383 (the pin; HAVE_FILE_MAPPING is defined on Linux, so the read-only branch is the mapping one)
# DIVERGES: 1b, 34. `malloc` failing (`return NULL`) cannot happen; `simpleMutexInit` has no twin (23); the `DEBUG(MSG_ZIP, ...)` traces have none.
# A read-only open maps the file (`map_file`) and opens the mapped bytes with `zip_open_archive_mem`; the zipper keeps the mapping in `mapped_file`
# and the path (`strdup(file)`). A mapping that cannot be made, or a region minizip cannot read, answers `nothing` (NULL); the mapping of a region
# minizip refuses is unmapped. Any other flags open a zip WRITER over the file (`zipOpen2_64(file, false, NULL, &zfile_functions)`).
"Open the zip archive `file` (pl-zip.c): a zipper over its mapped bytes (`RC_RDONLY`) or a writer onto it; `nothing` (NULL) when it cannot be opened."
function zip_open_archive(
    ld::PL_local_data{T}, file::String, flags::Int
)::Union{Nothing, zipper{PL_local_data{T}}} where {T}
    r = nothing
    if (flags & RC_RDONLY) != 0
        # DIVERGES: C's successful `open`/`fstat`/`mmap`/`close` and minizip's reads of memory leave `errno` alone; the Julia
        # runtime between them may not. openResourceDB reads it ("not a ZIP file" when 0), so it is put back.
        err = Libc.errno()
        mf = map_file(file)
        if mf !== nothing
            r = zip_open_archive_mem(ld, _zip_mapped_bytes(mf), flags)
            if r !== nothing
                r.mapped_file = mf
            else
                unmap_file(mf)
                Libc.errno(err)
            end
        end
    else
        w = zipOpen2_64(file, Cint(0), nothing, ZFileSource())
        w === nothing && return nothing
        r = zipper{PL_local_data{T}}(nothing, UInt64(0), 0)
        r.writer = w
        r.input_type = ZIP_FILE
        r.input = nothing
    end
    if r !== nothing
        r.path = file                           # r->path = strdup(file)
    end
    return r
end

# ORIGINAL: the bytes of a mapped file as a vector (DIVERGES 34): the mapping's own memory, no copy; valid until `unmap_file`.
"The bytes `start` .. `stop - 1` of the mapped file `mf` as a vector over the mapping itself (no copy)."
function _zip_mapped_bytes(mf::mapped_file)::Vector{UInt8}
    return unsafe_wrap(Vector{UInt8}, mf.start, Int(mf.stop - mf.start))
end

# PORT: pl-zip.c zip_open_archive_mem
# pl-zip.c 1385-1412 (the pin)
# DIVERGES: 1b, 34. `malloc` failing has no twin; `simpleMutexInit` has none (23). The region is read as a `Vector{UInt8}` (any other vector is copied),
# `mems->start`/`end` are the synthetic addresses of `ZMemStream` (ioapi.jl, 2). `assert((flags&RC_RDONLY))` is `@assert`.
"Open a zip archive held in the byte vector `mem` (pl-zip.c): a zipper of input type `ZIP_MEMORY`; `nothing` (NULL) when minizip cannot read it."
function zip_open_archive_mem(
    ld::PL_local_data{T}, mem::AbstractVector{UInt8}, flags::Int
)::Union{Nothing, zipper{PL_local_data{T}}} where {T}
    @assert (flags & RC_RDONLY) != 0
    mems = ZMemStream(mem isa Vector{UInt8} ? mem : Vector{UInt8}(mem))
    reader = unzOpen2_64(mems, ZMemSource())
    reader === nothing && return nothing        # if ( !(z.reader = unzOpen2_64(mems, &zmem_functions)) ) return NULL
    r = zipper{PL_local_data{T}}(nothing, UInt64(0), 0)
    r.reader = reader
    r.flags |= ZIP_CLOSE_STREAM_ON_CLOSE        # set(r, ZIP_CLOSE_STREAM_ON_CLOSE)
    r.input_type = ZIP_MEMORY
    r.input = mems
    return r
end

# PORT: pl-zip.c zip_close_archive
# pl-zip.c 1415-1421
# DIVERGES: 1b (`free(z)`).
"Close the archive `z` (pl-zip.c): the minizip result."
zip_close_archive(z::zipper)::Int = close_zipper(z)

# PORT: pl-zip.c SopenZIP
# pl-zip.c 1423-1465 (the pin)
# DIVERGES: 18, 31, 32. `ld` is an argument (`zacquire` needs it); `time(NULL)` is `floor(time())` as in `zipper_open_new_file_in_zip/4`; the argument `flags` is
# unused, as upstream's. The name is read up to its first NUL (`_zip_cstr`). The reader branch leaves the zipper in `ZIP_SCAN` (a name not found) or
# `ZIP_READ_ENTRY` (an entry minizip cannot open) and answers `nothing`, as upstream does; a writer's entry that minizip refuses leaves it in `ZIP_WRITE_ENTRY`.
"Open the entry `name` of the zipper `z` as a stream (pl-zip.c): an input stream when `z` reads, an output stream onto a new entry when it writes; `nothing` (NULL) on failure."
function SopenZIP(
    ld::PL_local_data{T}, z::zipper, name::String, flags::Int
)::Union{Nothing, IOSTREAM} where {T}
    cname = _zip_cstr(Vector{UInt8}(codeunits(name)))
    if z.reader !== nothing
        ok, _ = zacquire(ld, z, ZIP_SCAN, "goto")
        if ok && unzLocateFile(z.reader, cname, 1) == UNZ_OK
            ok, _ = zacquire(ld, z, ZIP_READ_ENTRY, "open_current")
            if ok && unzOpenCurrentFile(z.reader) == UNZ_OK
                z.flags |= ZIP_RELEASE_ON_CLOSE         # set(z, ZIP_RELEASE_ON_CLOSE)
                return Snew(ZipEntry(z, ld), UInt32(SIO_INPUT), Sfilterfunctions)
            end
        end
    else
        ok, _ = zacquire(ld, z, ZIP_WRITE_ENTRY, "new_file")
        ok || return nothing
        zipfi = zip_fileinfo()                          # memset(&zipfi, 0, sizeof(zipfi))
        zset_time(zipfi, Float64(floor(Int64, time())))
        rc = _zip_on_writer(
            zipOpenNewFileInZip4_64, z,
            (cname, zipfi, nothing, UInt(0), nothing, UInt(0),
                nothing, Z_DEFLATED, Cint(6), Cint(0), -MAX_WBITS, DEF_MEM_LEVEL,
                Z_DEFAULT_STRATEGY, nothing, UInt(0), UInt(0), UInt(0), Cint(0))
        )
        if rc == 0
            z.flags |= ZIP_RELEASE_ON_CLOSE             # set(z, ZIP_RELEASE_ON_CLOSE)
            return Snew(ZipEntry(z, ld), UInt32(SIO_OUTPUT), Sfilterfunctions)
        end
    end
    return nothing
end

# PORT: pl-zip.c Szipfunctions as ZipEntry
# ENTRY STREAMS (Sread_zip_entry 732-744, Swrite_zip_entry 746-756, Sseek_zip_entry 758-766,
# Sclose_zip_entry 768-791, Scontrol_zip_entry 793-818, Szipfunctions 820-826, Szipfunctions_repositioning 829-835)
# DIVERGES: 31, 32.
"The record of an entry stream (pl-zip.c: the `zipper` is the stream's `handle`): the zipper and a scratch vector of the reads."
mutable struct ZipEntry{LD} <: AbstractSfilter
    z::zipper{LD}
    buf::Vector{UInt8}
    ld::Union{Nothing, LD}                  # DIVERGES: 30
end
ZipEntry(z::zipper{LD}) where {LD} = ZipEntry{LD}(z, UInt8[], nothing)
ZipEntry(z::zipper{LD}, ld) where {LD} =
    ZipEntry{LD}(z, UInt8[], ld isa LD ? ld : nothing)

# PORT: pl-zip.c Sread_zip_entry as Sfilter_read
# pl-zip.c 732-744
# DIVERGES: 32 (the buffer is the array and an index; `errno = EPERM` has no twin: the stream layer reads only -1).
"Read up to `size` bytes of the current entry into `mem` at `from`: the count, 0 at its end, -1 on error (pl-zip.c)."
function Sfilter_read(e::ZipEntry, mem::Vector{UInt8}, from::Int, size::Int)::Int
    z = e.z
    r = z.reader
    r === nothing && return -1
    length(e.buf) < size && resize!(e.buf, size)
    n = Int(unzReadCurrentFile(r, e.buf, UInt(size)))
    n > 0 && copyto!(mem, from, e.buf, 1, n)
    return n
end

# PORT: pl-zip.c Swrite_zip_entry as Sfilter_write
# pl-zip.c 746-756
# DIVERGES: 32 (`mem` itself when `from == 1`, a copy otherwise; no `errno = EPERM`).
"Write the `size` bytes of `mem` at `from` to the entry being written: `size`, or -1 (pl-zip.c)."
function Sfilter_write(e::ZipEntry, mem::Vector{UInt8}, from::Int, size::Int)::Int
    w = e.z.writer
    w === nothing && return -1
    buf = from == 1 ? mem : mem[from:(from + size - 1)]
    rc = zipWriteInFileInZip(w, buf, UInt(size))
    return rc == ZIP_OK ? size : -1
end

# PORT: pl-zip.c Sclose_zip_entry as Sfilter_close
# pl-zip.c 768-791
# DIVERGES: 30.
"Close the entry; a delayed `zip_close_/2` closes the zipper now, a `release(true)` entry releases it (pl-zip.c)."
function Sfilter_close(e::ZipEntry)::Int
    z = e.z
    rc = -1
    w = z.writer
    r = z.reader
    if w !== nothing
        rc = Int(_zip_on_member(zipCloseFileInZip, w, ()))
    elseif r !== nothing
        rc = Int(unzCloseCurrentFile(r))
    end
    if z.state == ZIP_CLOSE
        ld = e.ld
        zrelease(z)
        close_zipper(z, ld)
        ld isa PL_local_data && PL_register_atom(ld.atoms, z.symbol)    # PL_register_atom(z->symbol)
    elseif (z.flags & ZIP_RELEASE_ON_CLOSE) != 0
        zrelease(z)
    else
        z.state = ZIP_IDLE
    end
    return rc
end

# PORT: pl-zip.c Scontrol_zip_entry as Sfilter_control
# pl-zip.c 793-818
# DIVERGES: 32.
"`SIO_GETSIZE` is the uncompressed size of the current entry, a flush or a new encoding is accepted, the rest fails (pl-zip.c)."
function Sfilter_control(e::ZipEntry, op::Int, arg)::Int
    if op == SIO_GETSIZE
        r = e.z.reader
        if r !== nothing
            info = unz_file_info64()
            if _zip_on_reader(
                unzGetCurrentFileInfo64, r,
                (info, nothing, UInt(0), nothing, UInt(0), nothing, UInt(0))
            ) == UNZ_OK
                arg[] = reinterpret(Int64, info.uncompressed_size)
                return 0
            end
            print(_std_io(Base.stderr, 2), "Failed to get size\n")
        end
        return -1
    elseif op == SIO_FLUSHOUTPUT || op == SIO_SETENCODING
        return 0
    end
    return -1
end

# PORT: pl-zip.c Sseek_zip_entry
# DIVERGES: the pair `(position, errno)` the stream layer's seek functions answer (`Sseek_julia_io`): -1 and ESPIPE, upstream's
# `errno = ESPIPE; return -1`. No stream has this function set (an entry stream needs a zipper, see `SopenZIP`).
"The seek of a zip entry's stream (`Szipfunctions_repositioning`): it cannot seek, `(-1, ESPIPE)` (pl-zip.c)."
function Sseek_zip_entry(handle, pos::Int64, whence::Int)::Tuple{Int64, Int}
    return (Int64(-1), ESPIPE)
end

# PORT: pl-zip.c zipper_file
"The path of the archive of the zipper `z`, or `nothing` (pl-zip.c)."
function zipper_file(z::zipper)::Union{Nothing, String}
    return z.path
end

# ── ARCHIVE BLOB (pl-zip.c) ──────────────────────────────────────────────────────────────────────

# ORIGINAL: the payload of a zipper blob (upstream: the zipper's address, `PL_BLOB_NOCOPY` data), as `_trie_bytes`.
"The 8 bytes of a zipper blob: the zipper's number in a registry of zippers, little-endian."
_zipper_bytes(serial::Int)::Vector{UInt8} = collect(reinterpret(UInt8, Int64[serial]))

# ORIGINAL: the text `%p` makes of the zipper's address: its registry number in hexadecimal (a zipper has no address here).
"The pointer text of the zipper `z`: `0x` and its registry number in hexadecimal."
_zipper_pointer(z::zipper)::String = "0x" * string(z.serial; base=16)

# ORIGINAL: the payload of a zipper blob (`_zipper_bytes`) read back: `PL_blob_data(aref, NULL, NULL)`.
"The number of the zipper that the blob atom word `aref` names."
_zipper_number(ld::PL_local_data, aref::word)::Int64 =
    only(reinterpret(Int64, atomValue(_query_gd(ld).atoms, aref).name[1:sizeof(Int64)]))

# PORT: pl-zip.c write_zipper
# DIVERGES: the zipper is the argument (upstream: `PL_blob_data(aref, NULL, NULL)`; the method below is the `write` slot's);
# `%p` is `_zipper_pointer`; the flags are not read (upstream does not read them either); `Sfputs` for `Sfprintf`.
"Write the zipper `z` as `<zipper>(Pointer)` on the stream `s`: true (pl-zip.c)."
function write_zipper(s::IOSTREAM, z::zipper, flags::Int)::Bool
    Sfputs("<zipper>(" * _zipper_pointer(z) * ")", s)
    return true
end

# ORIGINAL: `write_zipper` in the form of the `write` slot of `PL_blob_t` (writeAtom, src/pl-write.jl, calls it). `%p` is the blob's word, as
# for the stream, clause and record blobs: it is the number `lookupLiveBlob` compares when the text is read back with blob(resolve). A
# zipper whose slot of `gd.zippers` is empty is written too, as upstream writes the address.
"The `write` slot of `zipper_blob`: write the zipper of the blob `aref` as `<zipper>(Pointer)`; true."
function write_zipper(ld::PL_local_data, s::IOSTREAM, aref::word, flags::Int)::Bool
    text = "<zipper>(0x" * string(aref; base=16) * ")"
    Sfputs(text, s)
    return true
end

# PORT: pl-zip.c acquire_zipper
# DIVERGES: the zipper is the argument (see `write_zipper`); `lookupBlob` calls it for a new atom with the zipper as `data`.
"A zipper blob was made: the zipper `z` remembers its atom `aref` (pl-zip.c)."
function acquire_zipper(z::zipper, aref::UInt64)::Nothing
    z.symbol = aref                             # ref->symbol = aref
    return nothing
end

# PORT: pl-zip.c save_zipper
# DIVERGES: the zipper is the argument (see `write_zipper`) and the database and local data are too (`PL_warning` is `PL_warningX`);
# the stream `fd` is not read (upstream: `(void)fd`).
"Saving a zipper blob (to a saved state) is refused with a warning: false (pl-zip.c)."
function save_zipper(
    gd::PL_global_data{T}, ld::PL_local_data{T}, z::zipper, fd::IOSTREAM
)::Bool where {T}
    return PL_warningX(
        gd, ld, "Cannot save reference to <zipper>(" * _zipper_pointer(z) * ")"
    )
end

# PORT: pl-zip.c load_zipper
# DIVERGES: the local data is the argument (`PL_new_atom` needs the table, upstream's `GD`); the stream `fd` is not read (`(void)fd`).
"Loading a zipper blob (from a saved state) makes the plain atom `<zipper>` (pl-zip.c)."
function load_zipper(ld::PL_local_data, fd::IOSTREAM)::word
    return lookupAtom(_query_gd(ld).atoms, Vector{UInt8}(codeunits("<zipper>")))   # PL_new_atom
end

# ORIGINAL: `save_zipper` in the form of the `save` slot of `PL_blob_t`: the zipper's number is the blob's payload (`_zipper_bytes`).
"The `save` slot of `zipper_blob`: `save_zipper`'s warning for the zipper of the blob `aref`, and false."
function save_zipper(ld::PL_local_data, aref::word, fd::IOSTREAM)::Bool
    serial = _zipper_number(ld, aref)
    return PL_warningX(
        _query_gd(ld), ld,
        "Cannot save reference to <zipper>(0x" * string(serial; base=16) * ")"
    )
end

# PORT: pl-zip.c zipper_blob
# (pl-zip.c:545-555 at the pin: PL_BLOB_NOCOPY, name "zipper")
"The blob type of a zipper (pl-zip.c `zipper_blob`): not copied, non-text, named `zipper`."
const zipper_blob = PL_blob_t(
    PL_BLOB_NOCOPY,
    "zipper",
    release_zipper,
    nothing,
    write_zipper,
    acquire_zipper,
    save_zipper,
    load_zipper
)

# PORT: pl-zip.c unify_zipper
# DIVERGES: the database and local data are arguments, and so is `refs`, the registry of zippers the blob's payload is the number in
# (upstream: the blob's data is the zipper's address); the 3-argument form above numbers the zipper in `gd.zippers` first and is the
# one the kernel calls; a zipper without a number is put in `refs` here. `PL_unify_blob` is
# `lookupBlob` (which calls `acquire` for a new atom), the blob term of its atom (`_blob_term!`) and `PL_unify_atomic`.
"Unify the term reference `t` with the blob of the zipper `z`: its symbol when it has one, else a new blob of type `zipper` (pl-zip.c)."
function unify_zipper(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, z::zipper, refs::Vector{zipper}
)::Bool where {T}
    if z.symbol != 0                            # if ( zipper->symbol )
        a = _blob_term!(gd.atoms, gd.atom_symbols, T, z.symbol)
        return PL_unify_atomic(ld, t, a)        #   return PL_unify_atom(t, zipper->symbol)
    end
    if z.serial == 0
        push!(refs, z)
        z.serial = length(refs)
    end
    bytes = _zipper_bytes(z.serial)
    w, _ = lookupBlob(gd.atoms, bytes, length(bytes), zipper_blob, z, ld)   # calls `acquire_zipper`
    a = _blob_term!(gd.atoms, gd.atom_symbols, T, w)
    rc = PL_unify_atomic(ld, t, a)              # PL_unify_blob(t, zipper, sizeof(*zipper), &zipper_blob)
    PL_unregister_atom(gd.atoms, w, ld)         # PL_unify_blob: PL_unregister_atom(a), lookupBlob's reference
    return rc
end

# PORT: pl-zip.c BeginPredDefs as PL_predicates_from_zip
"pl-zip.c's registration table (`BeginPredDefs(zip)`)."
const PL_predicates_from_zip = (
    PL_extension("zip_open_stream", 3, pl_zip_open_stream3_va, PL_FA_VARARGS),
    PL_extension("zip_clone", 2, pl_zip_clone2_va, PL_FA_VARARGS),
    PL_extension("zip_close_", 2, pl_zip_close2_va, PL_FA_VARARGS),
    PL_extension("zip_lock", 1, pl_zip_lock1_va, PL_FA_VARARGS),
    PL_extension("zip_unlock", 1, pl_zip_unlock1_va, PL_FA_VARARGS),
    PL_extension(
        "zipper_open_new_file_in_zip", 4, pl_zipper_open_new_file_in_zip4_va, PL_FA_VARARGS
    ),
    PL_extension("zipper_goto", 2, pl_zipper_goto2_va, PL_FA_VARARGS),
    PL_extension("zipper_open_current", 3, pl_zipper_open_current3_va, PL_FA_VARARGS),
    PL_extension("zip_file_info_", 3, pl_zip_file_info3_va, PL_FA_VARARGS),
    PL_extension("\$rc_handle", 1, pl_rc_handle1_va, PL_FA_VARARGS)
)
