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
# zlib's deflate) through three kinds of input (a file, a memory region, a Prolog stream). The kernel has no
# zip library and no deflate, so NO ZIPPER CAN BE MADE: the one maker, `unify_zipper` after a successful
# `zip_open_stream/3`, `zip_open_archive` or `zip_open_archive_mem`, sits behind a named refusal (NotPortedError,
# step ZIP1). What the kernel does follow is everything that runs BEFORE the first minizip call:
#   * `get_zipper`: a term is a zipper only if it is a blob of the `zipper` type. The type is registered by
#     `initZip` at upstream's boot and no zipper blob is ever made here, so every term fails `get_zipper` with
#     `type_error(zipper, T)` (`instantiation_error` for an unbound term, as `PL_type_error` raises it). The
#     predicates that start with `get_zipper` (`zip_clone/2`, `zip_close_/2`, `zip_lock/1`, `zip_unlock/1`,
#     `zipper_goto/2`, `zip_file_info_/3`) therefore answer what upstream answers for a non-zipper argument;
#   * the option lists (`zip_open_stream/3`: close_parent; `zipper_open_current/3`: type, encoding, bom, release,
#     reposition) and the stream argument (`PL_get_stream`), read before the archive is touched, with
#     upstream's errors;
#   * `zipper_open_new_file_in_zip/4` and `'$rc_handle'/1` are the two exceptions, see DIVERGES 2 and 3.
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
# `load_zipper` (the hooks of `zipper_blob`, each with the zipper as the argument: `PL_blob_t` has no hook slots) and `unify_zipper` (with
# a registry of zippers as the argument, see there). `zacquire` and `zrelease` wait for `zown` and `zdisown` (the locks), `zip_close_archive`
# for `close_zipper` (zipClose, unzClose, munmap).
# ZIP1-MAP adds the mapping of pl-zip.c (the typedef `mapped_file`, 45-52; `map_file` and `unmap_file`, 1207-1322): the two functions
# stand alone, no zipper field holds the result (`z->mapped_file`, pl-zip.h:77, and its callers at 504-506, 668, 1340-1345 wait for
# the zipper, DIVERGES 1).
#
# DIVERGES (file-wide):
#   1. NO ZIPPER BLOB: `zipper` holds `path` only and `get_zipper` can never return one (upstream: a pointer to
#      `struct zipper`). The code after a successful `get_zipper` is the named refusal at the place where the
#      first minizip call of that predicate stands.
#   2. `zipper_open_new_file_in_zip/4` refuses at entry: its option table (extra, comment: `OPT_STRING`; time:
#      `OPT_DOUBLE`) uses option types `PL_scan_options` (src/os/pl-option.jl) does not read, and the entry it
#      opens is a deflate writer. A scan that dropped those options silently would be a stub.
#   3. `'$rc_handle'/1`: `GD->resources.DB` is the resource database opened at boot from the executable's zip
#      (pl-init.c `rc_open_archive`); the kernel opens none, so the field has no twin and the predicate fails
#      (the first branch of the upstream body with `GD->resources.DB == NULL`).
#   4. NO LOCKS: `SIO_OUTPUT` is read from the stream's flags without `PL_get_stream`'s lock; a stream found by
#      `term_stream_handle` has none to release (`PL_release_stream` calls of the error exits are no twin).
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

# PORT: pl-zip.h zipper
# DIVERGES: the fields `path` and `symbol` (0: none) are upstream's; `serial` is the zipper's number in a registry of zippers, the payload
# of its blob and what stands for the pointer `%p` prints (ZIPB, see `unify_zipper`); the rest (`writer`, `reader`, `input`, `input_type`,
# `state`, `flags`, `owner`, `lock_count`, `mapped_file`, `lock`) belongs to minizip and the locks (see the file header, 1). Nothing
# makes a value but the tests.
"A zipper (pl-zip.h `struct zipper`): the zip archive a `<zipper>(Address)` blob names; here its path, blob atom word and registry number."
mutable struct zipper
    path::Union{Nothing, String}
    symbol::UInt64                              # <zipper>(address) blob; 0: none yet
    serial::Int                                 # the number in a registry of zippers; 0: none yet
end
zipper(path::Union{Nothing, String}) = zipper(path, UInt64(0), 0)
zipper() = zipper(nothing)

# PORT: pl-zip.c zipper_blob
# (pl-zip.c:545-555 at the pin: PL_BLOB_NOCOPY, name "zipper"; the release, write, acquire, save and load hooks are not slots of `PL_blob_t`)
# DIVERGES: only the type exists here (no zipper blob is ever made, see the file header, 1); it has no user but `initZip!`.
"The blob type of a zipper (pl-zip.c `zipper_blob`): not copied, non-text, named `zipper`."
const zipper_blob = PL_blob_t(PL_BLOB_NOCOPY, "zipper")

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

# ORIGINAL: minizip's `ZLIB_FILEFUNC_MODE_READ` (src/minizip/ioapi.h): the mode of a file function's `open` for reading.
"The mode `open` of minizip's file functions is called with for reading (ioapi.h)."
const ZLIB_FILEFUNC_MODE_READ = 1
# ORIGINAL: minizip's `ZLIB_FILEFUNC_MODE_WRITE` (src/minizip/ioapi.h): the mode of a file function's `open` for writing.
"The mode `open` of minizip's file functions is called with for writing (ioapi.h)."
const ZLIB_FILEFUNC_MODE_WRITE = 2
# ORIGINAL: minizip's `ZLIB_FILEFUNC_MODE_CREATE` (src/minizip/ioapi.h): the mode bit of a file function's `open` that creates the file.
"The mode bit `open` of minizip's file functions is called with to create the file (ioapi.h)."
const ZLIB_FILEFUNC_MODE_CREATE = 8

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

# PORT: pl-zip.c get_zipper
# DIVERGES: returns the zipper or `nothing` with the error raised, where upstream writes `*zipper` and returns
# a Boolean; no term is a zipper (see the file header), so the answer is always `nothing`.
"The zipper the term `t` names, or `nothing` with `type_error(zipper, T)` raised (pl-zip.c)."
function get_zipper(ld::PL_local_data{T}, t::term_t)::Union{Nothing, zipper} where {T}
    PL_type_error(ld, "zipper", t)
    return nothing
end

# PORT: pl-zip.c zip_open_stream_options
"The options of `zip_open_stream/3` (pl-zip.c)."
const zip_open_stream_options = (PL_option_t(:close_parent, OPT_BOOL),)

# PORT: pl-zip.c zip_open_stream as pl_zip_open_stream3_va
# (PRED_IMPL("zip_open_stream", 3, zip_open_stream, 0))
# DIVERGES: refused by name at the first minizip call, after the option list and the stream are read, as
# upstream's order; `close_parent` is only read by the code behind the refusal.
"`zip_open_stream(+Stream, -Zipper, +Options)`: a zipper on a Prolog stream (pl-zip.c)."
function pl_zip_open_stream3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    A3 = PL__t0 + 2
    vals = PL_scan_options(ld, A3, 0, "zip_options", zip_open_stream_options)
    vals === nothing && return FFALSE
    s = term_stream_handle(ld, A1, SH_ERRORS)
    s === nothing && return FFALSE
    if (s.flags & SIO_OUTPUT) != 0
        throw(
            NotPortedError{T}(
                mk_sym(T, :zip_open_stream),
                "zipOpen2_64: a zip writer needs minizip and deflate (pl-zip.c:620)",
                "ZIP1"
            )
        )
    end
    throw(
        NotPortedError{T}(
            mk_sym(T, :zip_open_stream),
            "unzOpen2_64: a zip reader needs minizip and inflate (pl-zip.c:628)",
            "ZIP1"
        )
    )
end

# PORT: pl-zip.c zip_clone as pl_zip_clone2_va
# (PRED_IMPL("zip_clone", 2, zip_clone, 0))
"`zip_clone(+Zipper, -Clone)`: a second reader of a memory-mapped archive (pl-zip.c)."
function pl_zip_clone2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    z = get_zipper(ld, PL__t0)
    z === nothing && return FFALSE
    throw(
        NotPortedError{T}(
            mk_sym(T, :zip_clone), "unzClone of a zipper's reader (pl-zip.c:667)", "ZIP1"
        )
    )
end

# PORT: pl-zip.c zip_close as pl_zip_close2_va
# (PRED_IMPL("zip_close_", 2, zip_close, 0))
"`zip_close_(+Zipper, +Comment)`: close a zipper (pl-zip.c)."
function pl_zip_close2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    z = get_zipper(ld, PL__t0)
    z === nothing && return FFALSE
    throw(
        NotPortedError{T}(
            mk_sym(T, :zip_close_),
            "zipClose and unzClose of a zipper (pl-zip.c:479)",
            "ZIP1"
        )
    )
end

# PORT: pl-zip.c zip_lock as pl_zip_lock1_va
# (PRED_IMPL("zip_lock", 1, zip_lock, 0))
"`zip_lock(+Zipper)`: lock a zipper for the calling thread (pl-zip.c)."
function pl_zip_lock1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    z = get_zipper(ld, PL__t0)
    z === nothing && return FFALSE
    throw(
        NotPortedError{T}(
            mk_sym(T, :zip_lock), "zlock: the lock of a zipper (pl-zip.c:127)", "ZIP1"
        )
    )
end

# PORT: pl-zip.c zip_unlock as pl_zip_unlock1_va
# (PRED_IMPL("zip_unlock", 1, zip_unlock, 0))
"`zip_unlock(+Zipper)`: release the lock of a zipper (pl-zip.c)."
function pl_zip_unlock1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    z = get_zipper(ld, PL__t0)
    z === nothing && return FFALSE
    throw(
        NotPortedError{T}(
            mk_sym(T, :zip_unlock), "zunlock: the lock of a zipper (pl-zip.c:142)", "ZIP1"
        )
    )
end

# PORT: pl-zip.c zipper_open_new_file_in_zip as pl_zipper_open_new_file_in_zip4_va
# (PRED_IMPL("zipper_open_new_file_in_zip", 4, zipper_open_new_file_in_zip, 0))
# DIVERGES: refused at entry (see the file header, 2); upstream scans the options `extra`, `comment`, `time`,
# `method`, `level` and `zip64`, checks `level` (1-9) and `method` (deflated, store), then reads the zipper.
"`zipper_open_new_file_in_zip(+Zipper, +Name, -Stream, +Options)`: an output stream for a new entry (pl-zip.c)."
function pl_zipper_open_new_file_in_zip4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    throw(
        NotPortedError{T}(
            mk_sym(T, :zipper_open_new_file_in_zip),
            "a zip entry writer: options extra, comment, time; deflate (pl-zip.c:889)",
            "ZIP1"
        )
    )
end

# PORT: pl-zip.c zipper_goto as pl_zipper_goto2_va
# (PRED_IMPL("zipper_goto", 2, zipper_goto, 0))
"`zipper_goto(+Zipper, +File)`: make `first`, `next`, `file(Name)` or `offset(Pos)` the current entry (pl-zip.c)."
function pl_zipper_goto2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    z = get_zipper(ld, PL__t0)
    z === nothing && return FFALSE
    throw(
        NotPortedError{T}(
            mk_sym(T, :zipper_goto),
            "unzGoToFirstFile, unzGoToNextFile, unzLocateFile (pl-zip.c:989)",
            "ZIP1"
        )
    )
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
# (PRED_IMPL("zipper_open_current", 3, zipper_open_current, 0))
# DIVERGES: the options' values are returned by `PL_scan_options` (`nothing`: the default); refused by name at
# `unzOpenCurrentFile`, after the option list, the encoding and the type are checked and the zipper is read.
"`zipper_open_current(+Zipper, -Stream, +Options)`: an input stream on the current entry (pl-zip.c)."
function pl_zipper_open_current3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    A3 = PL__t0 + 2
    vals = PL_scan_options(ld, A3, 0, "stream_option", zipopen3_options)
    vals === nothing && return FFALSE
    type = vals[1] isa T ? vals[1]::T : mk_sym(T, :text)
    encoding = vals[2] isa T ? vals[2]::T : nothing
    bom = vals[3] isa Bool ? (vals[3]::Bool ? 1 : 0) : -1
    eb = stream_encoding_options(ld, type, encoding, bom)
    eb === nothing && return FFALSE
    if !_sym_is(type, :text) && !_sym_is(type, :binary)
        t = PL_new_term_ref(ld)
        PL_put_atom(ld, t, type)
        PL_domain_error(ld, "type", t)
        return FFALSE
    end
    z = get_zipper(ld, A1)
    z === nothing && return FFALSE
    throw(
        NotPortedError{T}(
            mk_sym(T, :zipper_open_current),
            "unzOpenCurrentFile: an entry reader needs inflate (pl-zip.c:1118)",
            "ZIP1"
        )
    )
end

# PORT: pl-zip.c zip_file_info as pl_zip_file_info3_va
# (PRED_IMPL("zip_file_info_", 3, zip_file_info, 0))
"`zip_file_info_(+Zipper, -Name, -Info)`: the name and `info/6` of the current entry (pl-zip.c)."
function pl_zip_file_info3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    z = get_zipper(ld, PL__t0)
    z === nothing && return FFALSE
    throw(
        NotPortedError{T}(
            mk_sym(T, :zip_file_info_),
            "unzGetCurrentFileInfo64 of a zipper (pl-zip.c:1158)",
            "ZIP1"
        )
    )
end

# PORT: pl-zip.c rc_handle as pl_rc_handle1_va
# (PRED_IMPL("$rc_handle", 1, rc_handle, 0))
# DIVERGES: see the file header, 3: `GD->resources.DB` is NULL, so the body is its first branch's failure.
"`'\$rc_handle'(-Handle)`: the zipper of the resource database; fails when the system has none (pl-zip.c)."
function pl_rc_handle1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return FFALSE
end

# ── HANDLE ENTRIES (pl-zip.c) ──────────────────────────────────────────────────────────────────

# ORIGINAL: minizip's `tm_zip` (src/minizip/zip.h): the date of an entry in the fields `struct tm` has, as far as `zset_time` fills them.
"The date of a zip entry (minizip's `tm_zip`): seconds, minutes, hours, day of the month, month since January, years since 1900."
mutable struct tm_zip
    tm_sec::Int32
    tm_min::Int32
    tm_hour::Int32
    tm_mday::Int32
    tm_mon::Int32
    tm_year::Int32
end
tm_zip() = tm_zip(0, 0, 0, 0, 0, 0)

# ORIGINAL: minizip's `zip_fileinfo` (src/minizip/zip.h): what `zipOpenNewFileInZip4_64` is told of an entry (`zset_time` fills its date).
"What a zip entry is made with (minizip's `zip_fileinfo`): its date, DOS date and the internal and external file attributes."
mutable struct zip_fileinfo
    tmz_date::tm_zip
    dosDate::UInt64
    internal_fa::UInt64
    external_fa::UInt64
end
zip_fileinfo() = zip_fileinfo(tm_zip(), 0, 0, 0)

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

# PORT: pl-zip.c mapped_file
# DIVERGES: the POSIX fields only (header, 7); `end` is a keyword, so `stop`; an immutable value, where upstream's is a malloc'ed
# struct that `unmap_file` frees.
"A file mapped into memory (pl-zip.c `struct mapped_file`): `start` is its first byte, `stop` one past its last."
struct mapped_file
    start::Ptr{UInt8}
    stop::Ptr{UInt8}
end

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
    mf.start != Ptr{UInt8}(C_NULL) && api.munmap(mf.start, mf.stop - mf.start)
    return nothing
end

# PORT: pl-zip.c zip_open_archive
# DIVERGES: refused by name: the caller (pl-init.c's resource database, pl-load.c) needs a zip reader.
"Open the zip archive `file` (pl-zip.c): a named refusal."
function zip_open_archive(ld::PL_local_data{T}, file::String, flags::Int)::Union{} where {T}
    throw(
        NotPortedError{T}(
            mk_sym(T, :zip_open_archive),
            "zip_open_archive: unzOpen2_64 and zipOpen2_64 of a file (pl-zip.c:1351)",
            "ZIP1"
        )
    )
end

# PORT: pl-zip.c zip_open_archive_mem
# DIVERGES: refused by name: a memory region needs a zip reader.
"Open a zip archive held in memory (pl-zip.c): a named refusal."
function zip_open_archive_mem(
    ld::PL_local_data{T}, mem::AbstractVector{UInt8}, flags::Int
)::Union{} where {T}
    throw(
        NotPortedError{T}(
            mk_sym(T, :zip_open_archive_mem),
            "zip_open_archive_mem: unzOpen2_64 of a memory region (pl-zip.c:1398)",
            "ZIP1"
        )
    )
end

# PORT: pl-zip.c SopenZIP
# DIVERGES: refused by name: a stream on an archive entry needs a zipper.
"Open the entry `name` of the archive `z` as a stream (pl-zip.c): a named refusal."
function SopenZIP(
    ld::PL_local_data{T}, z::zipper, name::String, flags::Int
)::Union{} where {T}
    throw(
        NotPortedError{T}(
            mk_sym(T, :SopenZIP),
            "SopenZIP: a stream on a zip entry (pl-zip.c:1429)",
            "ZIP1"
        )
    )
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
_zipper_pointer(z::zipper)::String = "0x" * string(z.serial; base = 16)

# PORT: pl-zip.c write_zipper
# DIVERGES: the zipper is the argument (upstream: `PL_blob_data(aref, NULL, NULL)`, the blob's hook slot `write` has no twin in `PL_blob_t`);
# `%p` is `_zipper_pointer`; the flags are not read (upstream does not read them either); `Sfputs` for `Sfprintf`.
"Write the zipper `z` as `<zipper>(Pointer)` on the stream `s`: true (pl-zip.c)."
function write_zipper(s::IOSTREAM, z::zipper, flags::Int)::Bool
    Sfputs("<zipper>(" * _zipper_pointer(z) * ")", s)
    return true
end

# PORT: pl-zip.c acquire_zipper
# DIVERGES: the zipper is the argument (see `write_zipper`); called by `unify_zipper` for an atom it has just made, where upstream's
# `lookupBlob` calls the hook.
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
function load_zipper(ld::PL_local_data{T}, fd::IOSTREAM)::T where {T}
    return PL_new_atom_nchars(ld, -1, codeunits("<zipper>"))
end

# PORT: pl-zip.c unify_zipper
# DIVERGES: the database and local data are arguments, and so is `refs`, the registry of zippers the blob's payload is the number in
# (upstream: the blob's data is the zipper's address; a `PL_global_data` field for it must wait for `zipper` to be defined before
# src/pl-global.jl, as `gd.undo_refs` is for `record`); a zipper without a number is put in `refs` here. `PL_unify_blob` is
# `lookupBlob`, the blob term of its atom (`_blob_term!`) and `PL_unify_atomic`, with the `acquire` hook called for a new atom.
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
    w, fresh = lookupBlob(gd.atoms, bytes, length(bytes), zipper_blob)
    fresh && acquire_zipper(z, w)                 # the `acquire` hook of the type, run by lookupBlob upstream
    a = _blob_term!(gd.atoms, gd.atom_symbols, T, w)
    return PL_unify_atomic(ld, t, a)            # PL_unify_blob(t, zipper, sizeof(*zipper), &zipper_blob)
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
