# ORIGINAL: ZIP1's rows for the mapping of pl-zip.c — `map_file` and `unmap_file` (swipl-devel 18168e629eab, the pin: 1207-1340) and
# the typedef `mapped_file` (45-52). The expected values are the C at the pin, hand-written: the two functions are file-local statics
# that swipl 10.1.20 cannot be asked about from Prolog, so each testset names the C lines it follows (the same convention as
# test_locgap1.jl). test/core_lang/test_zip1.jl — on every term type (the rows build no term):
#   * the happy path on REAL files under a mktempdir and libc's own calls (`MAPFILE_LIBC`): the bytes read through the mapping are
#     the file's, `stop - start` is `st_size` (1238, for a size that is no page and for one that is), the descriptor is closed
#     again (1241), the region is in /proc/self/maps until `unmap_file` (1307-1308) and gone after it;
#   * the failure branches: a file that cannot be opened (1219, 1244-1247), an empty file (mmap refuses length 0, 1232-1238, then 1244-1247),
#     a directory (opens, fstat answers, mmap fails: 1244-1247), each by the real call, and each by an injected fake (open fails, fstat
#     fails, mmap fails) with the exact calls it makes (the descriptor 0 is a valid one: `fd >= 0`, 1219);
#   * `unmap_file`: `munmap(start, end - start)` when `start` is set, nothing when it is NULL (1307-1308), by a fake and by the real call;
#   * the pins: `MAP_FAILED` is `(void *)-1` (1203-1205); `O_RDONLY`, `PROT_READ` and `MAP_SHARED` have the values of <fcntl.h> and
#     <sys/mman.h> (Linux, macOS); libc's five calls (`_mapfile_*`) each by itself.
# NOT HERE: the Windows arm (1250-1300: `CreateFileW` ...), the arm without mmap and the `SIZEOF_VOIDP < 8` size test (1224-1230): none is
# compiled for this kernel (file header 5, src/pl-zip.jl); `malloc` failing (1211-1212) cannot happen. The callers of the two functions
# (zip_open_archive, 1340-1345; the release at 504-506; the clone's `mapped_file = NULL`, 668) wait for the zipper (header 1).
# Mutation-tested by tools/mutants/ZIP1MAP.py.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

# the call log of a fake: `mkapi(log; ...)` records each call as a tuple and answers what the keywords say
function mkapi(
    log::Vector{Any};
    fd::Int=3, size::Int=5, addr::UInt=UInt(0x1000), openfails::Bool=false,
    fstatfails::Bool=false, mmapfails::Bool=false
)
    return LK.MapFileApi(
        name -> (push!(log, (:open, name)); openfails ? -1 : fd),
        f -> (push!(log, (:fstat, f)); fstatfails ? -1 : size),
        (n, f) -> (
            push!(log, (:mmap, n, f));
            mmapfails ? LK.MAP_FAILED : Ptr{UInt8}(addr)
        ),
        f -> (push!(log, (:close, f)); 0),
        (p, n) -> (push!(log, (:munmap, UInt(p), n)); 0)
    )
end

# the number of descriptors this process holds (Linux; `nothing` elsewhere). `readdir` holds one of its own: the same on both sides.
_nfds() = isdir("/proc/self/fd") ? length(readdir("/proc/self/fd")) : nothing

# is the address `p` inside a mapping of this process (Linux /proc/self/maps); `nothing` where there is no such file
function _mapped(p::Ptr{UInt8})
    isfile("/proc/self/maps") || return nothing
    a = UInt(p)
    # read the whole file first: an early `return` out of `eachline(path)` would leave its descriptor open until the GC
    # (the descriptor count of the row that calls this is under test)
    for line in readlines("/proc/self/maps")
        m = match(r"^([0-9a-f]+)-([0-9a-f]+) ", line)
        m === nothing && continue
        parse(UInt, m[1]; base=16) <= a < parse(UInt, m[2]; base=16) && return true
    end
    return false
end

@testset "pins: MAP_FAILED, O_RDONLY, PROT_READ, MAP_SHARED, mapped_file (pl-zip.c:45-52, 1203-1205)" begin
    # UNVERIFIED on the kernel: gate decides
    @test UInt(LK.MAP_FAILED) == typemax(UInt)                     # `((void *)-1)`
    @test LK.MAP_FAILED isa Ptr{UInt8}
    @test LK.MAPFILE_O_RDONLY === Cint(0)                          # <fcntl.h>
    @test LK.MAPFILE_PROT_READ === Cint(1)                         # <sys/mman.h>
    @test LK.MAPFILE_MAP_SHARED === Cint(1)
    mf = LK.mapped_file(Ptr{UInt8}(UInt(0x1000)), Ptr{UInt8}(UInt(0x1005)))
    @test UInt(mf.start) == 0x1000                                 # `char *start`
    @test UInt(mf.stop) == 0x1005                                  # `char *end`
    @test fieldnames(LK.mapped_file) == (:start, :stop)            # the POSIX fields only
    @test LK.MAPFILE_LIBC isa LK.MapFileApi
    @test fieldnames(LK.MapFileApi) == (:open, :fstat, :mmap, :close, :munmap)
end

@testset "map_file (pl-zip.c:1207-1301), real files: the bytes, the size, the closed descriptor, the region" begin
    # UNVERIFIED on the kernel: gate decides
    mktempdir() do d
        for n in (300, Sys.PAGESIZE, Sys.PAGESIZE + 1)       # a size that is no page, one page, one page and a byte
            path = joinpath(d, "f$n.zip")
            data = UInt8[UInt8((i * 7 + 3) % 256) for i in 1:n]
            write(path, data)
            before = _nfds()
            mf = LK.map_file(path)
            @test mf isa LK.mapped_file
            mf isa LK.mapped_file || continue                      # (nothing is read through a failed mapping)
            @test mf.stop - mf.start == n                          # `mf->end = mf->start + buf.st_size` (1238)
            @test mf.start != LK.MAP_FAILED
            @test copy(unsafe_wrap(Vector{UInt8}, mf.start, n)) == data   # PROT_READ over the file's bytes
            @test _nfds() == before                                # `close(fd)` (1241): no descriptor kept
            inmap = _mapped(mf.start)
            inmap === nothing || @test inmap                       # mapped until `unmap_file`
            @test LK.unmap_file(mf) === nothing
            inmap === nothing || @test !_mapped(mf.start)          # `munmap(mf->start, mf->end - mf->start)` (1307-1308)
            @test _nfds() == before
        end
        # the default argument is libc's: the same file, mapped through `MAPFILE_LIBC`
        path = joinpath(d, "g.zip")
        write(path, b"PK\x03\x04abc")
        mf = LK.map_file(path, LK.MAPFILE_LIBC)
        @test mf isa LK.mapped_file
        if mf isa LK.mapped_file
            @test copy(unsafe_wrap(Vector{UInt8}, mf.start, 7)) == b"PK\x03\x04abc"
            LK.unmap_file(mf, LK.MAPFILE_LIBC)
        end
        mf = LK.map_file(path)                                     # a second mapping of the same file
        @test mf isa LK.mapped_file
        mf isa LK.mapped_file && LK.unmap_file(mf)
    end
end

@testset "map_file (pl-zip.c:1218-1247), real failures: no file, empty file, a directory -> NULL, and no descriptor kept" begin
    # UNVERIFIED on the kernel: gate decides
    mktempdir() do d
        before = _nfds()
        @test LK.map_file(joinpath(d, "missing.zip")) === nothing  # `open` fails: start stays MAP_FAILED, `free(mf); return NULL`
        @test _nfds() == before
        empty = joinpath(d, "empty.zip")
        write(empty, UInt8[])
        @test LK.map_file(empty) === nothing                       # mmap of length 0 is EINVAL: MAP_FAILED (1232-1238, 1244-1247)
        @test _nfds() == before                                    # and `close(fd)` ran all the same
        @test LK.map_file(d) === nothing                           # a directory opens, `fstat` answers, mmap fails (ENODEV)
        @test _nfds() == before
    end
end

@testset "map_file (pl-zip.c:1218-1249), injected calls: the exact call sequence of each branch" begin
    # UNVERIFIED on the kernel: gate decides
    log = Any[]
    # the happy path: open, fstat, mmap(st_size, fd), close; the answer holds start and start + st_size
    mf = LK.map_file("a.zip", mkapi(log))
    @test log == Any[(:open, "a.zip"), (:fstat, 3), (:mmap, 5, 3), (:close, 3)]
    @test mf isa LK.mapped_file
    @test UInt(mf.start) == 0x1000
    @test UInt(mf.stop) == 0x1005
    # descriptor 0 is a valid one (`fd >= 0`, 1219)
    empty!(log)
    mf = LK.map_file("a.zip", mkapi(log; fd=0, size=9, addr=UInt(0x2000)))
    @test log == Any[(:open, "a.zip"), (:fstat, 0), (:mmap, 9, 0), (:close, 0)]
    @test mf isa LK.mapped_file
    @test (UInt(mf.start), UInt(mf.stop)) == (0x2000, 0x2009)
    # an empty file whose mmap the fake lets through: mmap is called all the same, with length 0 (no size test of its own)
    empty!(log)
    mf = LK.map_file("a.zip", mkapi(log; size=0, addr=UInt(0x3000)))
    @test log == Any[(:open, "a.zip"), (:fstat, 3), (:mmap, 0, 3), (:close, 3)]
    @test mf isa LK.mapped_file
    @test (UInt(mf.start), UInt(mf.stop)) == (0x3000, 0x3000)
    # open fails: nothing else is called, NULL
    empty!(log)
    @test LK.map_file("a.zip", mkapi(log; openfails=true)) === nothing
    @test log == Any[(:open, "a.zip")]
    # fstat fails: no mmap, but the descriptor is closed, NULL
    empty!(log)
    @test LK.map_file("a.zip", mkapi(log; fstatfails=true)) === nothing
    @test log == Any[(:open, "a.zip"), (:fstat, 3), (:close, 3)]
    # mmap fails: the descriptor is closed, NULL
    empty!(log)
    @test LK.map_file("a.zip", mkapi(log; mmapfails=true)) === nothing
    @test log == Any[(:open, "a.zip"), (:fstat, 3), (:mmap, 5, 3), (:close, 3)]
    # a name with a space goes to `open` as it is
    empty!(log)
    LK.map_file("dir/b c.zip", mkapi(log; openfails=true))
    @test log == Any[(:open, "dir/b c.zip")]
end

@testset "unmap_file (pl-zip.c:1304-1320): munmap(start, end - start) when start is set, nothing for NULL" begin
    # UNVERIFIED on the kernel: gate decides
    log = Any[]
    api = mkapi(log)
    mf = LK.mapped_file(Ptr{UInt8}(UInt(0x1000)), Ptr{UInt8}(UInt(0x1005)))
    @test LK.unmap_file(mf, api) === nothing
    @test log == Any[(:munmap, 0x1000, 5)]                         # the start and the length `end - start`
    empty!(log)
    mf = LK.mapped_file(Ptr{UInt8}(UInt(0x4000)), Ptr{UInt8}(UInt(0x6000)))
    LK.unmap_file(mf, api)
    @test log == Any[(:munmap, 0x4000, 0x2000)]
    # `if (mf->start)`: a zeroed struct (`memset(mf, 0, ...)`, 1213) is not unmapped
    empty!(log)
    @test LK.unmap_file(LK.mapped_file(Ptr{UInt8}(C_NULL), Ptr{UInt8}(C_NULL)), api) ===
        nothing
    @test isempty(log)
    @test LK.unmap_file(LK.mapped_file(Ptr{UInt8}(C_NULL), Ptr{UInt8}(UInt(0x10))), api) ===
        nothing
    @test isempty(log)
end

@testset "libc's five calls (_mapfile_*), each by itself" begin
    # UNVERIFIED on the kernel: gate decides
    mktempdir() do d
        path = joinpath(d, "h.bin")
        write(path, collect(UInt8, 1:100))
        @test LK._mapfile_open(joinpath(d, "missing")) == -1       # `open` fails: -1
        fd = LK._mapfile_open(path)
        @test fd >= 0
        @test LK._mapfile_fstat(fd) == 100                         # st_size
        p = LK._mapfile_mmap(Int64(100), fd)
        @test p != LK.MAP_FAILED
        if p != LK.MAP_FAILED
            @test copy(unsafe_wrap(Vector{UInt8}, p, 100)) == collect(UInt8, 1:100)
        end
        @test LK._mapfile_close(fd) == 0
        @test LK._mapfile_fstat(1_000_000) == -1                   # a descriptor that is not open: `fstat` fails (EBADF)
        @test LK._mapfile_fstat(-1) == -1
        @test LK._mapfile_mmap(Int64(100), 1_000_000) == LK.MAP_FAILED   # no such descriptor, no mapping
        @test LK._mapfile_close(1_000_000) == -1                   # `close` of it fails
        p != LK.MAP_FAILED && @test LK._mapfile_munmap(p, 100) == 0
        fd = LK._mapfile_open(path)
        @test LK._mapfile_mmap(Int64(0), fd) == LK.MAP_FAILED      # length 0: EINVAL
        LK._mapfile_close(fd)
    end
end

# ── S13-ZIP2: the entry streams of pl-zip.c (Sread_zip_entry 732-744, Swrite_zip_entry 746-756, Sclose_zip_entry 768-791,
# Scontrol_zip_entry 793-818) as the methods `Sfilter_read/write/close/control` of `ZipEntry <: AbstractSfilter`. The expected values are
# the C at the pin, hand-written: the four are file-local statics (the stream layer calls them through `Szipfunctions`), so no Prolog
# call reaches them without `SopenZIP` (a named refusal). The rows build the zipper by hand (`zipper()` and its fields) over a writer
# (`zipOpen2_64` on a byte vector) and a reader (`unzOpen2_64` on a memory region). Mutation-tested by tools/mutants/ZIP1MAP.py (ZE-*).
# NOT HERE: `SIO_GETSIZE`'s failure branch (`unzGetCurrentFileInfo64` != UNZ_OK: no archive state makes the call fail from outside),
# `errno = EPERM` of a read or write with no reader or writer (no twin, DIVERGES 32).

# a source that WRITES into a byte vector (the writer's file functions: open, write, tell, seek, close, error)
mutable struct _ZEBuf
    data::Vector{UInt8}
    pos::Int
end
struct _ZESource <: LK.ZipSource{_ZEBuf} end
LK.zio_open(::_ZESource, b::_ZEBuf, mode::Int) = b
function LK.zio_write(::_ZESource, b::_ZEBuf, buf::Vector{UInt8}, size::UInt)::UInt
    n = Int(size)
    b.pos + n > length(b.data) && resize!(b.data, b.pos + n)
    n > 0 && copyto!(b.data, b.pos + 1, buf, 1, n)
    b.pos += n
    return size
end
LK.zio_tell(::_ZESource, b::_ZEBuf)::UInt64 = UInt64(b.pos)
function LK.zio_seek(::_ZESource, b::_ZEBuf, offset::UInt64, origin::Int)::Int
    if origin == LK.ZLIB_FILEFUNC_SEEK_SET
        b.pos = Int(offset)
    elseif origin == LK.ZLIB_FILEFUNC_SEEK_CUR
        b.pos += Int(offset % Int64)
    else
        b.pos = length(b.data) - Int(offset)
    end
    return 0
end
LK.zio_close(::_ZESource, b::_ZEBuf)::Int = 0
LK.zio_error(::_ZESource, b::_ZEBuf)::Int = 0

const _ZE_TEXT = Vector{UInt8}(repeat("zip entry text ", 30))     # 450 bytes

# a writer over a fresh byte vector with the entry `a.txt` opened (zipOpenNewFileInZip4_64 as pl-zip.c passes the defaults)
function _ze_writer()
    b = _ZEBuf(UInt8[], 0)
    zi = LK.zipOpen2_64(b, Cint(0), nothing, _ZESource())
    rc = LK.zipOpenNewFileInZip4_64(
        zi, Vector{UInt8}("a.txt"), nothing, nothing, UInt(0), nothing, UInt(0), nothing,
        Cint(8), Cint(-1), Cint(0), Cint(15), Cint(8), Cint(0), nothing, UInt(0), UInt(0),
        UInt(0), Cint(0)
    )
    return b, zi, rc
end

# an archive of the one entry `a.txt` holding `data`
function _ze_archive(data::Vector{UInt8})
    b, zi, rc = _ze_writer()
    @assert rc == LK.ZIP_OK
    @assert LK.zipWriteInFileInZip(zi, data, UInt(length(data))) == LK.ZIP_OK
    @assert LK.zipCloseFileInZip(zi) == LK.ZIP_OK
    @assert LK.zipClose(zi, nothing) == LK.ZIP_OK
    return b.data
end

# the first entry of the archive `bytes` opened for reading
function _ze_reader(bytes::Vector{UInt8})
    u = LK.unzOpen2_64(LK.ZMemStream(bytes), LK.ZMemSource())
    @assert u !== nothing
    @assert LK.unzGoToFirstFile(u) == LK.UNZ_OK
    @assert LK.unzOpenCurrentFile(u) == LK.UNZ_OK
    return u
end

# every byte of the open entry of `u`
function _ze_readall(u)::Vector{UInt8}
    out = UInt8[]
    buf = zeros(UInt8, 4096)
    while true
        r = LK.unzReadCurrentFile(u, buf, UInt(length(buf)))
        r <= 0 && break
        append!(out, buf[1:Int(r)])
    end
    return out
end

@testset "ZipEntry: the record of an entry stream (pl-zip.c Szipfunctions)" begin
    z = LK.zipper()
    e = LK.ZipEntry(z)
    @test e isa LK.AbstractSfilter
    @test e.z === z
    @test e.buf == UInt8[]
    # the default methods of the abstract type are replaced, not inherited: a method of ZipEntry exists for each callback
    @test which(LK.Sfilter_read, Tuple{LK.ZipEntry, Vector{UInt8}, Int, Int}).sig.parameters[2] ===
        LK.ZipEntry
    @test which(LK.Sfilter_write, Tuple{LK.ZipEntry, Vector{UInt8}, Int, Int}).sig.parameters[2] ===
        LK.ZipEntry
    @test which(LK.Sfilter_close, Tuple{LK.ZipEntry}).sig.parameters[2] === LK.ZipEntry
    @test which(LK.Sfilter_control, Tuple{LK.ZipEntry, Int, Any}).sig.parameters[2] ===
        LK.ZipEntry
end

@testset "Swrite_zip_entry, Sclose_zip_entry: the written entry (pl-zip.c 746-756, 768-791)" begin
    b, zi, rc = _ze_writer()
    @test rc == LK.ZIP_OK
    z = LK.zipper()
    z.writer = zi
    z.state = LK.ZIP_WRITE_ENTRY
    z.owner = 7
    e = LK.ZipEntry(z)
    # `size` bytes of `mem` from index 1: the count, the bytes reach the entry
    @test LK.Sfilter_write(e, _ZE_TEXT, 1, 450) == 450
    # from an index above 1: the bytes `from:from+size-1` only
    padded = vcat(UInt8[0xff, 0xff, 0xff], _ZE_TEXT, UInt8[0xee, 0xee])
    @test LK.Sfilter_write(e, padded, 4, 450) == 450
    # the entry closes with minizip's code; a zipper in no special state goes back to idle and keeps its owner
    @test LK.Sfilter_close(e) == LK.ZIP_OK
    @test z.state == LK.ZIP_IDLE
    @test z.owner == 7
    @test z.writer === zi
    # a write after the close: minizip answers an error, the stream answers -1
    @test LK.Sfilter_write(e, _ZE_TEXT, 1, 10) == -1
    # the archive holds the two writes in this order
    @test LK.zipClose(zi, nothing) == LK.ZIP_OK
    u = _ze_reader(b.data)
    @test _ze_readall(u) == vcat(_ZE_TEXT, _ZE_TEXT)
    @test LK.unzCloseCurrentFile(u) == LK.UNZ_OK
    LK.unzClose(u)
    # no writer: -1
    @test LK.Sfilter_write(LK.ZipEntry(LK.zipper()), _ZE_TEXT, 1, 10) == -1
end

@testset "Sclose_zip_entry: the three ways out (pl-zip.c 768-791)" begin
    # release(true): the zipper goes idle and gives up the ownership
    b, zi, rc = _ze_writer()
    z = LK.zipper()
    z.writer = zi
    z.state = LK.ZIP_WRITE_ENTRY
    z.flags = LK.ZIP_RELEASE_ON_CLOSE
    z.owner = 7
    @test LK.Sfilter_close(LK.ZipEntry(z)) == LK.ZIP_OK
    @test z.state == LK.ZIP_IDLE
    @test z.owner == 0
    @test z.writer === zi                       # the archive stays open
    @test LK.zipClose(zi, nothing) == LK.ZIP_OK

    # a delayed zip_close_/2 (state ZIP_CLOSE): the zipper is released AND closed now
    b, zi, rc = _ze_writer()
    @test LK.zipWriteInFileInZip(zi, _ZE_TEXT, UInt(450)) == LK.ZIP_OK
    z = LK.zipper("a.zip")
    z.writer = zi
    z.state = LK.ZIP_CLOSE
    z.owner = 7
    @test LK.Sfilter_close(LK.ZipEntry(z)) == LK.ZIP_OK
    @test z.state == LK.ZIP_IDLE                # zrelease
    @test z.owner == 0
    @test z.writer === nothing                  # close_zipper
    @test z.path === nothing
    u = LK.unzOpen2_64(LK.ZMemStream(b.data), LK.ZMemSource())
    @test u !== nothing                         # the central directory was written by zipClose
    if u !== nothing
        @test LK.unzGoToFirstFile(u) == LK.UNZ_OK
        @test LK.unzOpenCurrentFile(u) == LK.UNZ_OK
        @test _ze_readall(u) == _ZE_TEXT
        LK.unzClose(u)
    end

    # a read entry: unzCloseCurrentFile's code; the reader stays
    u = _ze_reader(_ze_archive(_ZE_TEXT))
    z = LK.zipper()
    z.reader = u
    z.state = LK.ZIP_READ_ENTRY
    z.owner = 7
    @test _ze_readall(u) == _ZE_TEXT
    @test LK.Sfilter_close(LK.ZipEntry(z)) == LK.UNZ_OK
    @test u.pfile_in_zip_read === nothing
    @test z.state == LK.ZIP_IDLE
    @test z.owner == 7
    @test z.reader === u
    LK.unzClose(u)

    # neither: rc stays -1 and the zipper goes idle
    z = LK.zipper()
    z.state = LK.ZIP_READ_ENTRY
    @test LK.Sfilter_close(LK.ZipEntry(z)) == -1
    @test z.state == LK.ZIP_IDLE
end

@testset "Sread_zip_entry: the read entry (pl-zip.c 732-744)" begin
    data = vcat(_ZE_TEXT, reverse(_ZE_TEXT))        # 900 bytes
    u = _ze_reader(_ze_archive(data))
    z = LK.zipper()
    z.reader = u
    e = LK.ZipEntry(z)
    # 100 bytes into mem at index 11: nothing else of mem is touched
    mem = zeros(UInt8, 200)
    @test LK.Sfilter_read(e, mem, 11, 100) == 100
    @test mem[11:110] == data[1:100]
    @test all(==(0x00), mem[1:10])
    @test all(==(0x00), mem[111:200])
    # the next read goes on where the last stopped; a read larger than what is left answers what is left
    big = zeros(UInt8, 2000)
    @test LK.Sfilter_read(e, big, 1, 2000) == 800
    @test big[1:800] == data[101:900]
    @test all(==(0x00), big[801:2000])
    # the end of the entry: 0
    @test LK.Sfilter_read(e, big, 1, 2000) == 0
    LK.unzCloseCurrentFile(u)
    LK.unzClose(u)
    # no reader: -1, and mem is not touched
    mem2 = zeros(UInt8, 10)
    @test LK.Sfilter_read(LK.ZipEntry(LK.zipper()), mem2, 1, 10) == -1
    @test all(==(0x00), mem2)
end

@testset "Scontrol_zip_entry: the actions (pl-zip.c 793-818)" begin
    u = _ze_reader(_ze_archive(_ZE_TEXT))
    z = LK.zipper()
    z.reader = u
    e = LK.ZipEntry(z)
    # SIO_GETSIZE: the uncompressed size of the current entry, through the Ref
    sz = Ref{Int64}(-5)
    @test LK.Sfilter_control(e, LK.SIO_GETSIZE, sz) == 0
    @test sz[] == 450
    # a flush and a new encoding are accepted and do nothing
    @test LK.Sfilter_control(e, LK.SIO_FLUSHOUTPUT, nothing) == 0
    @test LK.Sfilter_control(e, LK.SIO_SETENCODING, Ref(LK.ENC_UTF8)) == 0
    @test sz[] == 450
    # the others fail
    for op in (
        LK.SIO_GETFILENO,
        LK.SIO_LASTERROR,
        LK.SIO_GETPENDING,
        LK.SIO_GETREPOSITION,
        0,
        6,
        99
    )
        @test LK.Sfilter_control(e, op, nothing) == -1
    end
    LK.unzCloseCurrentFile(u)
    LK.unzClose(u)
    # SIO_GETSIZE with no reader (an entry being written): -1 and the Ref is not written
    b, zi, rc = _ze_writer()
    zw = LK.zipper()
    zw.writer = zi
    sz2 = Ref{Int64}(-5)
    @test LK.Sfilter_control(LK.ZipEntry(zw), LK.SIO_GETSIZE, sz2) == -1
    @test sz2[] == -5
    LK.zipCloseFileInZip(zi)
    LK.zipClose(zi, nothing)
end
