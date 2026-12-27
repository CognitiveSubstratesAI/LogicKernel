# ORIGINAL: direct calls of pl-zip.c's minizip file functions (`zopen64_file` ... `zclone_mem`, pl-zip.c 235-449), `zset_time`, `zipper_file` and
# `initZip` (src/pl-zip.jl, step ZIP2). No swipl differential: these are the callbacks minizip's `unzOpen2_64` and `zipOpen2_64` are handed over a
# file, a Prolog stream and a memory region, and swipl has no predicate that reaches one without a zip reader, so every expected value is written by
# hand from the C text of the pin (src/pl-zip.c @ 18168e629eab), the reason given at each row. The kernel's zip predicates, whose differential is
# test/core_lang/test_zip1_swipl.jl, never reach them (no zipper can be made).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the term layer, through the local data `zclose_stream` raises its errors on: src/pl-zip.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _ZT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _ZBYTES = collect(UInt8, 0x01:0x0a)              # ten bytes, 1..10

@testset "ZIP2: a memory region: zopen64_mem, zread_mem, zwrite_mem, ztell64_mem" begin
    m = LK.mem_stream(copy(_ZBYTES), 0, 10, 4)
    # pl-zip.c: zopen64_mem sets `here` to `start` and answers the stream itself
    @test LK.zopen64_mem(nothing, m, LK.ZLIB_FILEFUNC_MODE_READ) === m
    @test m.here == 0
    # pl-zip.c: `assert(!(mode&ZLIB_FILEFUNC_MODE_CREATE))`
    @test_throws AssertionError LK.zopen64_mem(nothing, m, LK.ZLIB_FILEFUNC_MODE_CREATE)
    # a short read: `copy = size`, `here` moves by it
    buf = zeros(UInt8, 6)
    @test LK.zread_mem(nothing, m, buf, UInt64(4)) === UInt64(4)
    @test buf == UInt8[1, 2, 3, 4, 0, 0]
    @test LK.ztell64_mem(nothing, m) === UInt64(4)
    # a read past the end: `here + size > end` copies `end - here`
    @test LK.zread_mem(nothing, m, buf, UInt64(100)) === UInt64(6)
    @test buf == UInt8[5, 6, 7, 8, 9, 10]
    @test LK.ztell64_mem(nothing, m) === UInt64(10)
    # at the end: nothing is copied, the buffer is not touched
    @test LK.zread_mem(nothing, m, buf, UInt64(3)) === UInt64(0)
    @test buf == UInt8[5, 6, 7, 8, 9, 10]
    @test LK.ztell64_mem(nothing, m) === UInt64(10)
    # a read of exactly the rest: not past the end, the whole `size`
    LK.zopen64_mem(nothing, m, LK.ZLIB_FILEFUNC_MODE_READ)
    @test LK.zread_mem(nothing, m, zeros(UInt8, 10), UInt64(10)) === UInt64(10)
    @test m.here == 10
    @test LK.zread_mem(nothing, m, zeros(UInt8, 1), UInt64(0)) === UInt64(0)
    # a region that starts inside its vector: the offsets count from `start`, and `zopen64_mem` rewinds to it
    r = LK.mem_stream(copy(_ZBYTES), 2, 8, 9)
    LK.zopen64_mem(nothing, r, LK.ZLIB_FILEFUNC_MODE_READ)
    @test r.here == 2
    @test LK.ztell64_mem(nothing, r) === UInt64(0)
    buf = zeros(UInt8, 10)
    @test LK.zread_mem(nothing, r, buf, UInt64(10)) === UInt64(6)
    @test buf[1:6] == UInt8[3, 4, 5, 6, 7, 8] && all(==(0x00), buf[7:10])
    @test LK.ztell64_mem(nothing, r) === UInt64(6)
    # pl-zip.c: zwrite_mem sets errno to EACCES and answers (uLong)-1; the region is not touched
    d = copy(_ZBYTES)
    w = LK.mem_stream(d, 0, 10, 3)
    Base.Libc.errno(0)
    @test LK.zwrite_mem(nothing, w, UInt8[0xff, 0xff], UInt64(2)) === typemax(UInt64)
    @test Base.Libc.errno() == 13                      # EACCES, errno.h
    @test d == _ZBYTES && w.here == 3
end

@testset "ZIP2: a memory region: zseek64_mem, zclose_mem, zerror_mem, zclone_mem" begin
    # SEEK_SET, SEEK_CUR, SEEK_END of stdio are 0, 1, 2 (ioapi.h's ZLIB_FILEFUNC_SEEK_*: the same numbers)
    sk(m, off, org) = LK.zseek64_mem(nothing, m, UInt64(off), org)
    m = LK.mem_stream(copy(_ZBYTES), 2, 8, 2)          # the region is bytes 3..8: start 2, end 8
    # pl-zip.c: SEEK_SET p = start + offset
    @test sk(m, 3, 0) == 0 && m.here == 5 && LK.ztell64_mem(nothing, m) === UInt64(3)
    # SEEK_CUR: p = here + offset
    @test sk(m, 1, 1) == 0 && m.here == 6
    # SEEK_END: p = end - offset
    @test sk(m, 1, 2) == 0 && m.here == 7
    @test sk(m, 6, 2) == 0 && m.here == 2             # exactly the start: not before it
    @test sk(m, 0, 0) == 0 && m.here == 2
    @test sk(m, 0, 2) == 0 && m.here == 8             # exactly the end
    # SEEK_SET counts from the start whatever `here` is (start 2 + 1, from here 8)
    @test sk(m, 1, 0) == 0 && m.here == 3
    # a position past the end is the end, not an error
    @test sk(m, 7, 0) == 0 && m.here == 8
    m.here = 4
    @test sk(m, 100, 1) == 0 && m.here == 8
    @test sk(m, 0, 1) == 0 && m.here == 8
    # a position before the start: EINVAL, -1, `here` as it was
    m.here = 5
    Base.Libc.errno(0)
    @test sk(m, 7, 2) == -1 && Base.Libc.errno() == 22 && m.here == 5   # EINVAL, errno.h
    # an unknown origin: EINVAL, -1
    Base.Libc.errno(0)
    @test sk(m, 1, 3) == -1 && Base.Libc.errno() == 22 && m.here == 5
    Base.Libc.errno(0)
    @test sk(m, 1, -1) == -1 && Base.Libc.errno() == 22 && m.here == 5
    # the UBSAN guard of upstream: SEEK_SET with (ZPOS64_T)-1 is EINVAL, but another origin is the sum
    Base.Libc.errno(0)
    @test sk(m, typemax(UInt64), 0) == -1 && Base.Libc.errno() == 22 && m.here == 5
    @test sk(m, typemax(UInt64), 1) == 0 && m.here == 8   # CUR: a position past the end is the end (no wrap here, see the header)
    # zseek then zread: the bytes from the new position
    LK.zopen64_mem(nothing, m, LK.ZLIB_FILEFUNC_MODE_READ)
    @test sk(m, 2, 0) == 0
    buf = zeros(UInt8, 2)
    @test LK.zread_mem(nothing, m, buf, UInt64(2)) === UInt64(2) && buf == UInt8[5, 6]

    # pl-zip.c: zclose_mem answers 0 and zerror_mem answers 0
    @test LK.zclose_mem(nothing, m) == 0
    @test LK.zerror_mem(nothing, m) == 0

    # zclone_mem: a copy of the three offsets, over the same bytes; moving the clone leaves the original
    m.here = 6
    c = LK.zclone_mem(nothing, m)
    @test c !== m && c.data === m.data
    @test (c.start, c.stop, c.here) == (2, 8, 6)
    c.here = 3
    @test m.here == 6
    @test LK.zread_mem(nothing, c, buf, UInt64(2)) === UInt64(2) && buf == UInt8[4, 5]
    @test m.here == 6 && c.here == 5
end

@testset "ZIP2: a file: zopen64_file, zwrite_file, zread_file, ztell64_file, zseek64_file" begin
    dir = mktempdir()
    path = joinpath(dir, "z.bin")
    create = LK.ZLIB_FILEFUNC_MODE_WRITE | LK.ZLIB_FILEFUNC_MODE_CREATE
    # pl-zip.c: ZLIB_FILEFUNC_MODE_CREATE opens `wm444b`: a new, read-only, binary file
    w = LK.zopen64_file(nothing, path, create)
    @test w isa LK.IOSTREAM
    @test (w.flags & LK.SIO_OUTPUT) != 0 && (w.flags & LK.SIO_TEXT) == 0
    @test LK.zwrite_file(nothing, w, UInt8[1, 2, 3, 4, 5], UInt64(5)) === UInt64(5)
    @test LK.ztell64_file(nothing, w) === UInt64(5)
    @test LK.zwrite_file(nothing, w, UInt8[0xff, 6, 7], UInt64(2)) === UInt64(2)   # only `size` of the buffer
    @test LK.ztell64_file(nothing, w) === UInt64(7)
    @test LK.zclose_file(nothing, w) == 0
    @test read(path) == UInt8[1, 2, 3, 4, 5, 0xff, 6]
    @test (stat(path).mode & 0o222) == 0               # `m444`: no write bit (the umask only removes more)
    # an existing file is removed first, then made again: the old content is gone
    w = LK.zopen64_file(nothing, path, create)
    @test w isa LK.IOSTREAM
    @test LK.zwrite_file(nothing, w, UInt8[9, 8, 7], UInt64(3)) === UInt64(3)
    @test LK.zclose_file(nothing, w) == 0
    @test read(path) == UInt8[9, 8, 7]
    # any other mode: `rb`
    r = LK.zopen64_file(nothing, path, LK.ZLIB_FILEFUNC_MODE_READ)
    @test r isa LK.IOSTREAM
    @test (r.flags & LK.SIO_INPUT) != 0 && (r.flags & LK.SIO_TEXT) == 0
    buf = zeros(UInt8, 8)
    # a read of more than the file holds: the bytes there are
    @test LK.zread_file(nothing, r, buf, UInt64(8)) === UInt64(3)
    @test buf == UInt8[9, 8, 7, 0, 0, 0, 0, 0]
    @test LK.ztell64_file(nothing, r) === UInt64(3)
    @test LK.zread_file(nothing, r, buf, UInt64(2)) === UInt64(0)     # at the end
    # the three origins
    @test LK.zseek64_file(nothing, r, UInt64(1), 0) == 0 &&
        LK.ztell64_file(nothing, r) === UInt64(1)
    fill!(buf, 0x00)
    @test LK.zread_file(nothing, r, buf, UInt64(1)) === UInt64(1) && buf[1] == 8
    @test LK.zseek64_file(nothing, r, UInt64(0), 1) == 0 &&
        LK.ztell64_file(nothing, r) === UInt64(2)
    @test LK.zseek64_file(nothing, r, UInt64(0), 2) == 0 &&
        LK.ztell64_file(nothing, r) === UInt64(3)
    @test LK.zseek64_file(nothing, r, UInt64(0), 0) == 0 &&
        LK.ztell64_file(nothing, r) === UInt64(0)
    LK.zclose_file(nothing, r)
    # the unsigned offset reaches `Sseek64` as the signed one: (ZPOS64_T)-1 is a seek to -1, which fails
    r = LK.zopen64_file(nothing, path, LK.ZLIB_FILEFUNC_MODE_READ)
    @test LK.zseek64_file(nothing, r, typemax(UInt64), 0) == -1
    LK.zclose_file(nothing, r)
    # a file that is not there: NULL and the errno of the open (ENOENT)
    Base.Libc.errno(0)
    @test LK.zopen64_file(nothing, joinpath(dir, "missing"), LK.ZLIB_FILEFUNC_MODE_READ) ===
        nothing
    @test Base.Libc.errno() == 2                       # ENOENT, errno.h
    # a file that cannot be removed: NULL and the errno of the removal (EACCES: a directory nobody may write to; root may)
    if Base.Libc.getuid() != 0
        ro = mktempdir()
        rpath = joinpath(ro, "z.bin")
        write(rpath, UInt8[1])
        chmod(ro, 0o555)
        try
            Base.Libc.errno(0)
            @test LK.zopen64_file(nothing, rpath, create) === nothing
            @test Base.Libc.errno() == 13              # EACCES, errno.h
            @test read(rpath) == UInt8[1]              # not truncated: the removal failed first
        finally
            chmod(ro, 0o755)
            rm(ro; recursive=true, force=true)
        end
    end
    rm(dir; recursive=true, force=true)
end

@testset "ZIP2: a Prolog stream, zerror_file: zopen64_stream, zclose_stream" begin
    dir = mktempdir()
    path = joinpath(dir, "s.bin")
    gd = LK.PL_global_data{_ZT}()
    ld = LK.PL_local_data{_ZT}(gd)
    s, eno = LK.Sopen_file(path, "wb")
    @test s isa LK.IOSTREAM && eno == 0
    # pl-zip.c: zopen64_stream answers the stream it is given, for any mode
    @test LK.zopen64_stream(nothing, s, LK.ZLIB_FILEFUNC_MODE_READ) === s
    @test LK.zopen64_stream(
        nothing, s, LK.ZLIB_FILEFUNC_MODE_WRITE | LK.ZLIB_FILEFUNC_MODE_CREATE
    ) === s
    # zerror_file is Sferror: 0, then 1 once the stream is in error
    @test LK.zerror_file(nothing, s) == 0
    # pl-zip.c: zclose_stream flushes the stream and releases it; the stream stays open, the flush answers 0
    @test LK.zwrite_file(nothing, s, UInt8[1, 2, 3], UInt64(3)) === UInt64(3)
    @test s.bufp > s.buffer                            # three bytes wait in the buffer
    LK.Slock(s)                                        # the caller's PL_get_stream, which zclose_stream releases
    @test LK.zclose_stream(ld, nothing, s) == 0
    @test s.bufp == s.buffer                           # flushed
    @test s.magic == LK.SIO_MAGIC                      # still open
    @test LK.zwrite_file(nothing, s, UInt8[4], UInt64(1)) === UInt64(1)   # still usable
    s.flags |= LK.SIO_FERR
    @test LK.zerror_file(nothing, s) == 1
    s.flags &= ~LK.SIO_FERR
    @test LK.zerror_file(nothing, s) == 0
    @test LK.zclose_file(nothing, s) == 0
    @test read(path) == UInt8[1, 2, 3, 4]
    # a closed stream is not a stream: Sferror answers -1
    @test LK.zerror_file(nothing, s) == -1
    rm(dir; recursive=true, force=true)
end

# The date of an entry: zset_time fills tm_sec .. tm_year from `localtime_r` and nothing else. The oracle is libc's own `localtime_r`, reached
# through `Libc.TmStruct` (the same call, the same time zone), fed the truncated time (`(time_t)t` cuts the fraction toward zero).
@testset "ZIP2: zset_time sets the date of an entry from the local time" begin
    function date_of(info::LK.zip_fileinfo)
        d = info.tmz_date
        return (d.tm_sec, d.tm_min, d.tm_hour, d.tm_mday, d.tm_mon, d.tm_year)
    end
    oracle(t) = (
        tm=Base.Libc.TmStruct(trunc(t));
        (tm.sec, tm.min, tm.hour, tm.mday, tm.month, tm.year)
    )
    for t in (0.0, 1.0e9, 1.7e9, 1.7e9 + 0.999, 86399.5, 951782400.0, 4.1e9)
        info = LK.zip_fileinfo()
        @test LK.zset_time(info, t) === nothing
        @test date_of(info) == oracle(t)
        # nothing but the date: the DOS date and both attribute words stay as they were
        @test info.dosDate == 0 && info.internal_fa == 0 && info.external_fa == 0
    end
    # a fraction below one second is cut, not rounded
    a = LK.zip_fileinfo()
    b = LK.zip_fileinfo()
    LK.zset_time(a, 1.7e9 + 0.999)
    LK.zset_time(b, 1.7e9)
    @test date_of(a) == date_of(b)
    # a second call overwrites the first, field by field
    info = LK.zip_fileinfo()
    LK.zset_time(info, 1.0e9)
    LK.zset_time(info, 1.7e9)
    @test date_of(info) == oracle(1.7e9)
    # the other fields of the info are not touched
    info = LK.zip_fileinfo(LK.tm_zip(), 7, 8, 9)
    LK.zset_time(info, 1.0e9)
    @test info.dosDate == 7 && info.internal_fa == 8 && info.external_fa == 9
    # a time `localtime_r` has no answer for (NaN and the x86 cast of 1e30 are both INT64_MIN, a year no `int` holds): upstream reads
    # through the NULL; here the entry stays as it was (DIVERGES, src/pl-zip.jl). The oracle: libc answers NULL for it
    tm = Base.Libc.TmStruct()
    @test ccall(
        :localtime_r,
        Ptr{Base.Libc.TmStruct},
        (Ref{Int}, Ref{Base.Libc.TmStruct}),
        typemin(Int),
        tm
    ) == C_NULL
    for t in (NaN, 1.0e30, -Inf)
        info = LK.zip_fileinfo()
        LK.zset_time(info, 1.0e9)
        before = date_of(info)
        @test LK.zset_time(info, t) === nothing
        @test date_of(info) == before
    end
end

@testset "ZIP2: zipper_file, zipper_blob and initZip!: the rank chain trie, zipper, undo" begin
    # pl-zip.c: zipper_file answers the path of the archive, NULL when there is none
    @test LK.zipper_file(LK.zipper("/x/y.zip")) == "/x/y.zip"
    @test LK.zipper_file(LK.zipper("")) == ""
    @test LK.zipper_file(LK.zipper()) === nothing
    @test LK.zipper_file(LK.zipper(nothing)) === nothing
    # pl-zip.c: `zipper_blob = { PL_BLOB_MAGIC, PL_BLOB_NOCOPY, "zipper", ... }`: no copy, not text, named `zipper`
    @test LK.zipper_blob.name == "zipper"
    @test LK.zipper_blob.flags == LK.PL_BLOB_NOCOPY
    @test LK.zipper_blob.flags & LK.PL_BLOB_TEXT == 0
    # initZip! registers the type in the table it is given, pl-setup.c's order: initDBRef, initTries, initZip, initUndo, initWrap
    atoms = LK.do_init_atoms!(LK.atoms_t())
    @test LK._blob_registration(atoms, LK.zipper_blob) === nothing
    LK.initDBRef!(atoms)
    LK.initTries!(atoms)
    @test LK.initZip!(atoms) === nothing
    LK.initUndo!(atoms)
    LK.initWrap!(atoms)
    treg = LK._blob_registration(atoms, LK.trie_blob)
    zreg = LK._blob_registration(atoms, LK.zipper_blob)
    ureg = LK._blob_registration(atoms, LK.undo_blob)
    wreg = LK._blob_registration(atoms, LK.closure_blob)
    @test treg !== nothing && zreg !== nothing && ureg !== nothing && wreg !== nothing
    # each type registered later ranks one lower: not text, so `nontext_rank` counts down
    @test zreg.rank == treg.rank - 1 && ureg.rank == zreg.rank - 1 &&
        wreg.rank == ureg.rank - 1
    @test zreg.rank < 0 && zreg.padding == 0
    # the registration made the atom `zipper`: the one lookup finds it
    @test zreg.atom_name == LK.lookupAtom(atoms, Vector{UInt8}(codeunits("zipper")))
    @test zreg.atom_name != 0
    # a second call is a no-op: no second registration, no new rank
    n = length(atoms.types)
    r = atoms.nontext_rank
    @test LK.initZip!(atoms) === nothing
    @test length(atoms.types) == n && atoms.nontext_rank == r
    @test LK._blob_registration(atoms, LK.zipper_blob) === zreg
    # the booted database has it registered: setupProlog calls initZip! after initTries! and before initUndo!
    gd = LK.setupProlog(_ZT)
    bz = LK._blob_registration(gd.atoms, LK.zipper_blob)
    @test bz !== nothing
    @test bz.rank == LK._blob_registration(gd.atoms, LK.trie_blob).rank - 1
    @test LK._blob_registration(gd.atoms, LK.undo_blob).rank == bz.rank - 1
end
