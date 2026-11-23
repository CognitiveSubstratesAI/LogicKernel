# CLASS: test
# ORIGINAL: ZIP1 piece ZIP1-4a's gate - the OPEN half of the hand-ported minizip writer (src/minizip/zip.jl: zipOpen2_64/zipOpen3, zipOpenNewFileInZip4_64,
# Write_LocalFileHeader, zip64FlushWriteBuffer, the little-endian writers, the DOS date and the central-directory block list; zip.c 123-1376). BLIND-CODED:
# nothing here has run (no Julia process was started to write this file). Every expectation is derived, none invented: the bytes follow the zip format
# (APPNOTE.TXT 4.3.7: local file header 0x04034b50, version needed to extract, general purpose flag, method, DOS time then DOS date, crc-32, compressed and
# uncompressed size, name length, extra length, name, extra field; 4.3.12 the central directory header at 0x02014b50; 4.5.3 the zip64 extended information extra field
# with header id 0x0001, data size 16, the two 8-byte sizes), the dos date packing (date = (year-1980)<<9 | month<<5 | day, time = hour<<11 | minute<<5 | second/2),
# and the C's own rules (zip.c: the flag bits for the level, the 0xffffffff placeholders and the 20 extra bytes of the zip64 request, `err` overwritten by each of the
# four zip64 puts, the 0xffffffff offset from 4 GiB). The archive is written into a byte vector by a source defined HERE (the pin's memory source refuses writes:
# ioapi.jl zio_write for ZMemSource answers -1): `_WSource`, which can fail the nth write call and report a position above 4 GiB. The deflater is proved by
# deflating the same data through an independent z_stream made with src/pl-zlib.jl's wrappers. No term type is used.
# NOT covered here (ZIP1-4b): zipWriteInFileInZip, zipCloseFileInZip(Raw64), zipClose and the end records; `zipOpenNewFileInZip4_64` with an entry still open calls
# `zipCloseFileInZip`, which ZIP1-4b defines, so that path is not exercised.
using Test, LogicKernel
const LK = LogicKernel

# ── a source that WRITES into a byte vector ──────────────────────────────────────────────────────────────────────────────

mutable struct _WBuf
    data::Vector{UInt8}
    pos::Int                    # 0-based file position
    base::UInt64                # added to what the tell reports (to reach 4 GiB without 4 GiB of memory)
    fail_open::Bool
    mode::Int                   # the mode of the last open
    nwrites::Int                # write calls so far
    fail_at::Int                # the write call with this number (1-based) writes nothing and answers 0; 0 = none
end
_wbuf(; data=UInt8[], base=0, fail_open=false, fail_at=0) =
    _WBuf(copy(data), 0, UInt64(base), fail_open, 0, 0, fail_at)

struct _WSource <: LK.ZipSource{_WBuf} end
function LK.zio_open(::_WSource, b::_WBuf, mode::Int)
    b.mode = mode
    return b.fail_open ? nothing : b
end
function LK.zio_write(::_WSource, b::_WBuf, buf::Vector{UInt8}, size::UInt)::UInt
    b.nwrites += 1
    b.nwrites == b.fail_at && return UInt(0)
    n = Int(size)
    if b.pos + n > length(b.data)
        resize!(b.data, b.pos + n)
    end
    n > 0 && copyto!(b.data, b.pos + 1, buf, 1, n)
    b.pos += n
    return size
end
LK.zio_tell(::_WSource, b::_WBuf)::UInt64 = UInt64(b.pos) + b.base
function LK.zio_seek(::_WSource, b::_WBuf, offset::UInt64, origin::Int)::Int
    if origin == LK.ZLIB_FILEFUNC_SEEK_SET
        b.pos = Int(offset)
    elseif origin == LK.ZLIB_FILEFUNC_SEEK_CUR
        b.pos += Int(offset % Int64)
    else
        b.pos = length(b.data) - Int(offset)
    end
    return 0
end
LK.zio_close(::_WSource, b::_WBuf)::Int = 0
LK.zio_error(::_WSource, b::_WBuf)::Int = 0

# ── helpers ──────────────────────────────────────────────────────────────────────────────────────────────────────────────

_le(x::Integer, n::Int) = UInt8[UInt8((x >> (8 * i)) & 0xff) for i in 0:(n - 1)]
_b(s::String) = Vector{UInt8}(s)

_zopen(b::_WBuf; append=0, gc=nothing) = LK.zipOpen2_64(b, Cint(append), gc, _WSource())

# zipOpenNewFileInZip4_64 with the arguments pl-zip.c passes by default, each overridable
function _newfile(
    zi;
    name=_b("a.txt"),
    zipfi=nothing,
    xl=nothing,
    xg=nothing,
    comment=nothing,
    method=8,
    level=-1,
    raw=0,
    wbits=15,
    memlevel=8,
    strategy=0,
    password=nothing,
    versionmadeby=0,
    flagbase=0,
    zip64=0,
    szxl=xl === nothing ? 0 : length(xl),
    szxg=xg === nothing ? 0 : length(xg)
)
    return LK.zipOpenNewFileInZip4_64(
        zi, name, zipfi, xl, UInt(szxl), xg, UInt(szxg), comment, Cint(method), Cint(level),
        Cint(raw), Cint(wbits), Cint(memlevel), Cint(strategy), password, UInt(0),
        UInt(versionmadeby), UInt(flagbase), Cint(zip64)
    )
end

# a zip_fileinfo with a fixed DOS date
function _fi(; dos=0, tm=LK.tm_zip(), ia=0, ea=0)
    return LK.zip_fileinfo(tm, UInt(dos), UInt(ia), UInt(ea))
end

const _DOS = 0x5873a6b5                            # an arbitrary non-zero dos date (date word 0x5873, time word 0xa6b5)

# a fresh archive and one entry; answers (buffer, archive, return code)
function _entry(; kw...)
    b = _wbuf()
    zi = _zopen(b)
    rc = _newfile(zi; kw...)
    return (b, zi, rc)
end

# the local file header of the C for a non-zip64 entry
_lh(; flag=0, method=8, dos=_DOS, name=_b("a.txt"), extra=UInt8[], zip64=false) = vcat(
    _le(0x04034b50, 4),
    _le(zip64 ? 45 : 20, 2),
    _le(flag, 2),
    _le(method, 2),
    _le(dos, 4),
    _le(0, 4),
    _le(zip64 ? 0xffffffff : 0, 4),
    _le(zip64 ? 0xffffffff : 0, 4),
    _le(length(name), 2),
    _le(length(extra) + (zip64 ? 20 : 0), 2),
    name,
    extra,
    zip64 ? vcat(_le(1, 2), _le(16, 2), _le(0, 8), _le(0, 8)) : UInt8[]
)

# raw deflate of `data` through a z_stream of our own; answers the bytes (the wrappers of src/pl-zlib.jl, parameters as given)
function _deflate_ref(data::Vector{UInt8}, level, wbits, memlevel, strategy)
    strm = LK.z_stream_alloc()
    @assert LK.zlib_deflate_init2!(
        strm, Cint(level), LK.Z_DEFLATED, Cint(wbits), Cint(memlevel), Cint(strategy)
    ) == LK.Z_OK
    out = zeros(UInt8, length(data) + 256)
    GC.@preserve data out begin
        LK.z_stream_set_next_in!(strm, pointer(data))
        LK.z_stream_set_avail_in!(strm, UInt32(length(data)))
        LK.z_stream_set_next_out!(strm, pointer(out))
        LK.z_stream_set_avail_out!(strm, UInt32(length(out)))
        @assert LK.zlib_deflate!(strm, LK.Z_FINISH) == LK.Z_STREAM_END
        n = length(out) - Int(LK.z_stream_avail_out(strm))
    end
    LK.zlib_deflate_end!(strm)
    LK.z_stream_free(strm)
    return out[1:n]
end

# finish the deflater that zipOpenNewFileInZip4_64 left in `zi` on `data`; answers the bytes it produced into `zi.ci.buffered_data`
function _deflate_in(zi, data::Vector{UInt8})
    strm = zi.ci.stream
    GC.@preserve data zi begin
        LK.z_stream_set_next_in!(strm, pointer(data))
        LK.z_stream_set_avail_in!(strm, UInt32(length(data)))
        @assert LK.zlib_deflate!(strm, LK.Z_FINISH) == LK.Z_STREAM_END
        n = LK.ZIP_BUFSIZE - Int(LK.z_stream_avail_out(strm))
    end
    return zi.ci.buffered_data[1:n]
end

const _TEXT = Vector{UInt8}(repeat("hello world ", 20))   # 240 bytes, periodic: compresses well, stored does not

# ── the archive opens ────────────────────────────────────────────────────────────────────────────────────────────────────

@testset "zipOpen2_64 / zipOpen3 (zip.c 829-921): a new archive" begin
    b = _wbuf()
    gc = Ref{Union{Nothing, Vector{UInt8}}}(_b("junk"))
    zi = _zopen(b; gc=gc)
    @test zi isa LK.zip64_internal
    @test b.mode == (
        LK.ZLIB_FILEFUNC_MODE_READ | LK.ZLIB_FILEFUNC_MODE_WRITE |
        LK.ZLIB_FILEFUNC_MODE_CREATE
    )
    @test b.mode == 11
    @test isempty(b.data)                                   # nothing is written at the open
    @test gc[] === nothing                                  # *globalcomment = ziinit.globalcomment, NULL for a new archive
    @test zi.begin_pos == 0
    @test zi.in_opened_file_inzip == 0
    @test zi.number_entry == 0
    @test zi.add_position_when_writing_offset == 0
    @test zi.globalcomment === nothing
    @test zi.ci.stream_initialised == 0
    @test zi.ci.stream != C_NULL
    @test zi.central_dir.first_block === nothing
    @test zi.central_dir.last_block === nothing
    @test zi.filestream === b

    # no globalcomment pointer is the NULL pointer
    @test _zopen(_wbuf()) isa LK.zip64_internal

    # a failed open is NULL
    @test _zopen(_wbuf(; fail_open=true)) === nothing

    # the begin position is what the tell answers (here above 4 GiB: the value is kept whole)
    zb = _zopen(_wbuf(; base=0x1_0000_0005))
    @test zb.begin_pos == 0x1_0000_0005

    # APPEND_STATUS_CREATEAFTER: the position is moved to the end, the open mode is EXISTING
    b2 = _wbuf(; data=_b("12345"))
    z2 = _zopen(b2; append=1)
    @test z2 isa LK.zip64_internal
    @test b2.mode == (
        LK.ZLIB_FILEFUNC_MODE_READ | LK.ZLIB_FILEFUNC_MODE_WRITE |
        LK.ZLIB_FILEFUNC_MODE_EXISTING
    )
    @test b2.mode == 7
    @test b2.pos == 5
    @test z2.begin_pos == 5
    # with the create-mode the position is not moved
    b2c = _wbuf(; data=_b("12345"))
    z2c = _zopen(b2c; append=0)
    @test b2c.pos == 0
    @test z2c.begin_pos == 0

    # APPEND_STATUS_ADDINZIP is not ported (the load of the central directory): NULL, with *globalcomment already stored, mode EXISTING
    b3 = _wbuf(; data=_b("12345"))
    gc3 = Ref{Union{Nothing, Vector{UInt8}}}(_b("junk"))
    @test _zopen(b3; append=2, gc=gc3) === nothing
    @test b3.mode == 7
    @test gc3[] === nothing
    @test b3.pos == 0                                       # no seek to the end for ADDINZIP
end

@testset "zip64local_putValue (zip.c 290-310)" begin
    ff = LK.ZFilefunc64_32(_WSource())
    put(x, n; fail_at=0) = begin
        b = _wbuf(; fail_at=fail_at)
        rc = LK.zip64local_putValue(ff, b, UInt64(x), n)
        (rc, b.data)
    end
    @test put(0x04034b50, 4) == (LK.ZIP_OK, UInt8[0x50, 0x4b, 0x03, 0x04])    # "PK" 03 04
    @test put(0x1234, 2) == (LK.ZIP_OK, UInt8[0x34, 0x12])
    @test put(0xab, 1) == (LK.ZIP_OK, UInt8[0xab])
    @test put(0x0102030405060708, 8) == (LK.ZIP_OK, UInt8[8, 7, 6, 5, 4, 3, 2, 1])
    @test put(0, 8) == (LK.ZIP_OK, zeros(UInt8, 8))
    # exactly nbByte bytes are written
    @test length(put(0xffffffff, 4)[2]) == 4
    @test length(put(5, 2)[2]) == 2
    # a value that does not fit is all 0xff ("data overflow - hack for ZIP64")
    @test put(0x1_0000, 2) == (LK.ZIP_OK, UInt8[0xff, 0xff])
    @test put(0x1ffff, 2) == (LK.ZIP_OK, UInt8[0xff, 0xff])
    @test put(0xffff, 2) == (LK.ZIP_OK, UInt8[0xff, 0xff])                        # fits: the same bytes by value
    @test put(0xfffe, 2) == (LK.ZIP_OK, UInt8[0xfe, 0xff])
    @test put(0x100, 1) == (LK.ZIP_OK, UInt8[0xff])
    @test put(0x1_0000_0000, 4) == (LK.ZIP_OK, UInt8[0xff, 0xff, 0xff, 0xff])
    @test put(typemax(UInt64), 8) == (LK.ZIP_OK, fill(0xff, 8))
    @test put(typemax(UInt64), 4) == (LK.ZIP_OK, fill(0xff, 4))
    # a short write is ZIP_ERRNO
    @test put(1, 4; fail_at=1)[1] == LK.ZIP_ERRNO
    @test put(1, 4; fail_at=1)[2] == UInt8[]
end

@testset "zip64local_putValue_inmemory (zip.c 312-327)" begin
    mk() = fill(0xaa, 8)
    d = mk()
    @test LK.zip64local_putValue_inmemory(d, 2, UInt64(0x04030201), 4) === nothing
    @test d == UInt8[0xaa, 0xaa, 1, 2, 3, 4, 0xaa, 0xaa]
    d = mk()
    LK.zip64local_putValue_inmemory(d, 0, UInt64(0x1234), 2)
    @test d == UInt8[0x34, 0x12, 0xaa, 0xaa, 0xaa, 0xaa, 0xaa, 0xaa]
    d = mk()
    LK.zip64local_putValue_inmemory(d, 7, UInt64(0x55), 1)
    @test d == UInt8[0xaa, 0xaa, 0xaa, 0xaa, 0xaa, 0xaa, 0xaa, 0x55]
    d = mk()
    LK.zip64local_putValue_inmemory(d, 0, UInt64(0x0807060504030201), 8)
    @test d == UInt8[1, 2, 3, 4, 5, 6, 7, 8]
    # overflow: all 0xff, only the nbByte bytes
    d = mk()
    LK.zip64local_putValue_inmemory(d, 1, UInt64(0x1_0000), 2)
    @test d == UInt8[0xaa, 0xff, 0xff, 0xaa, 0xaa, 0xaa, 0xaa, 0xaa]
    d = mk()
    LK.zip64local_putValue_inmemory(d, 0, UInt64(0x100), 1)
    @test d == UInt8[0xff, 0xaa, 0xaa, 0xaa, 0xaa, 0xaa, 0xaa, 0xaa]
    d = mk()
    LK.zip64local_putValue_inmemory(d, 0, UInt64(0xffff), 2)
    @test d[1:2] == UInt8[0xff, 0xff]
    LK.zip64local_putValue_inmemory(d, 0, UInt64(0xfffe), 2)
    @test d[1:2] == UInt8[0xfe, 0xff]
end

@testset "zip64local_TmzDateToDosDate (zip.c 332-341)" begin
    tm(; sec=0, min=0, hour=0, mday=1, mon=0, year=2023) =
        LK.tm_zip(sec, min, hour, mday, mon, year)
    dos(t) = LK.zip64local_TmzDateToDosDate(t)
    pack(y, mo, d, h, mi, s) =
        UInt(((((y - 1980) << 9) | (mo << 5) | d) << 16) | (h << 11) | (mi << 5) | (s ÷ 2))
    # tm_year may be the full year (>= 1980) or the years since 1900 (>= 80); tm_mon counts from 0
    @test dos(tm(; year=2023, mon=10, mday=25, hour=21, min=45, sec=21)) ==
        pack(2023, 11, 25, 21, 45, 21)
    @test dos(tm(; year=123, mon=10, mday=25, hour=21, min=45, sec=21)) ==
        pack(2023, 11, 25, 21, 45, 21)
    @test dos(tm(; year=1980, mon=0, mday=1)) == pack(1980, 1, 1, 0, 0, 0)
    @test dos(tm(; year=80, mon=0, mday=1)) == pack(1980, 1, 1, 0, 0, 0)
    # a year below 80 is left as is (the C's else-if falls through)
    @test dos(tm(; year=70, mon=0, mday=1)) == UInt(((70 << 9) | (1 << 5) | 1) << 16)
    @test dos(tm(; year=79, mon=0, mday=1)) == UInt(((79 << 9) | (1 << 5) | 1) << 16)
    # seconds are halved (rounding down), each field has its own place
    @test dos(tm(; year=2000, sec=59)) == pack(2000, 1, 1, 0, 0, 59)
    @test dos(tm(; year=2000, sec=1)) == pack(2000, 1, 1, 0, 0, 1)
    @test dos(tm(; year=2000, min=59)) == pack(2000, 1, 1, 0, 59, 0)
    @test dos(tm(; year=2000, hour=23)) == pack(2000, 1, 1, 23, 0, 0)
    @test dos(tm(; year=2000, mon=11, mday=31)) == pack(2000, 12, 31, 0, 0, 0)
    @test dos(tm(; year=2107, mon=5, mday=15)) == pack(2107, 6, 15, 0, 0, 0)
end

# ── the central-directory block list ─────────────────────────────────────────────────────────────────────────────────────

@testset "allocate_new_datablock, init_linkedlist, add_data_in_datablock (zip.c 198-278)" begin
    blk = LK.allocate_new_datablock()
    @test blk.next_datablock === nothing
    @test blk.avail_in_this_block == 4080                   # 4096 - 4*4
    @test blk.filled_in_this_block == 0
    @test length(blk.data) == 4080

    ll = LK.linkedlist_data(LK.allocate_new_datablock(), LK.allocate_new_datablock())
    @test LK.init_linkedlist(ll) === nothing
    @test ll.first_block === nothing
    @test ll.last_block === nothing

    # the first add makes the first block
    ll = LK.linkedlist_data(nothing, nothing)
    @test LK.add_data_in_datablock(ll, UInt8[1, 2, 3, 4, 5, 6, 7, 8, 9, 10], UInt(10)) ==
        LK.ZIP_OK
    @test ll.first_block !== nothing
    @test ll.first_block === ll.last_block
    @test ll.first_block.filled_in_this_block == 10
    @test ll.first_block.avail_in_this_block == 4070
    @test ll.first_block.data[1:10] == UInt8[1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
    @test ll.first_block.next_datablock === nothing

    # only the first `len` bytes of the vector are taken
    ll2 = LK.linkedlist_data(nothing, nothing)
    LK.add_data_in_datablock(ll2, UInt8[7, 8, 9, 10], UInt(2))
    @test ll2.first_block.filled_in_this_block == 2
    @test ll2.first_block.data[1:3] == UInt8[7, 8, 0]

    # a second add continues in the same block
    LK.add_data_in_datablock(ll, UInt8[11, 12], UInt(2))
    @test ll.first_block.filled_in_this_block == 12
    @test ll.first_block.data[9:12] == UInt8[9, 10, 11, 12]

    # an add that overflows the block spills into a new one, no byte lost or reordered
    data = UInt8[UInt8(i % 251) for i in 1:5000]
    ll3 = LK.linkedlist_data(nothing, nothing)
    @test LK.add_data_in_datablock(ll3, data[1:10], UInt(10)) == LK.ZIP_OK
    @test LK.add_data_in_datablock(ll3, data[11:5000], UInt(4990)) == LK.ZIP_OK
    f = ll3.first_block
    l = ll3.last_block
    @test f !== l
    @test f.next_datablock === l
    @test f.filled_in_this_block == 4080
    @test f.avail_in_this_block == 0
    @test l.filled_in_this_block == 920
    @test l.avail_in_this_block == 3160
    @test l.next_datablock === nothing
    @test vcat(f.data[1:4080], l.data[1:920]) == data

    # a block filled exactly allocates its successor only when more comes
    ll4 = LK.linkedlist_data(nothing, nothing)
    LK.add_data_in_datablock(ll4, zeros(UInt8, 4080), UInt(4080))
    @test ll4.first_block === ll4.last_block
    @test ll4.first_block.avail_in_this_block == 0
    LK.add_data_in_datablock(ll4, UInt8[0x42], UInt(1))
    @test ll4.first_block !== ll4.last_block
    @test ll4.last_block.data[1] == 0x42
    @test ll4.last_block.filled_in_this_block == 1

    # three blocks
    ll5 = LK.linkedlist_data(nothing, nothing)
    LK.add_data_in_datablock(ll5, zeros(UInt8, 8161), UInt(8161))
    @test ll5.first_block.next_datablock.next_datablock === ll5.last_block
    @test ll5.last_block.filled_in_this_block == 1

    # len 0 on a fresh list still makes the first block (the C allocates before its loop)
    ll6 = LK.linkedlist_data(nothing, nothing)
    @test LK.add_data_in_datablock(ll6, UInt8[], UInt(0)) == LK.ZIP_OK
    @test ll6.first_block !== nothing
    @test ll6.first_block.filled_in_this_block == 0

    # a NULL list
    @test LK.add_data_in_datablock(nothing, UInt8[1], UInt(1)) == LK.ZIP_INTERNALERROR
end

# ── zipOpenNewFileInZip4_64: the local header ────────────────────────────────────────────────────────────────────────────

@testset "zipOpenNewFileInZip4_64: the local file header bytes (zip.c 933-1019)" begin
    # a deflated entry, no zip64, with a local extra field
    xl = UInt8[0xca, 0xfe, 0x01, 0x00, 0xaa]
    b, zi, rc = _entry(; zipfi=_fi(; dos=_DOS), xl=xl)
    @test rc == LK.ZIP_OK
    @test b.data == _lh(; extra=xl)
    @test length(b.data) == 30 + 5 + 5
    @test zi.in_opened_file_inzip == 1
    @test zi.ci.stream_initialised == LK.Z_DEFLATED
    @test zi.ci.method == 8
    @test zi.ci.raw == 0
    @test zi.ci.zip64 == 0
    @test zi.ci.pos_local_header == 0
    @test zi.ci.pos_zip64extrainfo == 0
    @test zi.ci.dosDate == _DOS
    @test zi.ci.crc32 == 0
    @test zi.ci.encrypt == 0
    @test zi.ci.pos_in_buffered_data == 0
    @test zi.ci.totalCompressedData == 0
    @test zi.ci.totalUncompressedData == 0

    # a stored entry: method 0, no deflater
    b, zi, rc = _entry(; zipfi=_fi(; dos=_DOS), method=0)
    @test rc == LK.ZIP_OK
    @test b.data == _lh(; method=0)
    @test zi.ci.stream_initialised == 0
    @test zi.in_opened_file_inzip == 1

    # raw: the method is written but there is no deflater
    b, zi, rc = _entry(; zipfi=_fi(; dos=_DOS), raw=1)
    @test rc == LK.ZIP_OK
    @test b.data == _lh(; method=8)
    @test zi.ci.stream_initialised == 0
    @test zi.ci.raw == 1

    # a local extra field with size 0 writes nothing for it, an empty name (NULL name is "-")
    b, zi, rc = _entry(; zipfi=_fi(; dos=_DOS), name=nothing)
    @test rc == LK.ZIP_OK
    @test b.data == _lh(; name=_b("-"))

    # the flag word: the level bits, OR'ed into flagBase
    for (level, bits) in
        ((-1, 0), (0, 0), (1, 6), (2, 4), (3, 0), (5, 0), (7, 0), (8, 2), (9, 2))
        b, zi, rc = _entry(; zipfi=_fi(; dos=_DOS), level=level, method=0)
        @test rc == LK.ZIP_OK
        @test b.data == _lh(; flag=bits, method=0)
        @test zi.ci.flag == bits
        b, zi, rc = _entry(; zipfi=_fi(; dos=_DOS), level=level, method=0, flagbase=0x800)
        @test b.data == _lh(; flag=0x800 | bits, method=0)
        @test zi.ci.flag == (0x800 | bits)
    end

    # the date: a zip_fileinfo with dosDate 0 is converted from its tm, a NULL one is 0
    tm = LK.tm_zip(21, 45, 21, 25, 10, 2023)
    want = LK.zip64local_TmzDateToDosDate(tm)
    @test want != 0
    b, zi, rc = _entry(; zipfi=_fi(; dos=0, tm=tm))
    @test b.data == _lh(; dos=want)
    @test zi.ci.dosDate == want
    b, zi, rc = _entry(; zipfi=_fi(; dos=_DOS, tm=tm))                # a given dosDate wins
    @test b.data == _lh(; dos=_DOS)
    b, zi, rc = _entry(; zipfi=nothing)
    @test b.data == _lh(; dos=0)
    @test zi.ci.dosDate == 0

    # the second entry begins where the first one's header ended
    b = _wbuf()
    z = _zopen(b)
    @test _newfile(z; zipfi=_fi(; dos=_DOS)) == LK.ZIP_OK
    @test z.ci.pos_local_header == 0
    z.in_opened_file_inzip = 0                                          # (the close is ZIP1-4b)
    @test _newfile(z; zipfi=_fi(; dos=_DOS), name=_b("bc")) == LK.ZIP_OK
    @test z.ci.pos_local_header == 35
    @test b.data == vcat(_lh(), _lh(; name=_b("bc")))
end

@testset "zipOpenNewFileInZip4_64: the zip64 request" begin
    xl = UInt8[0xca, 0xfe, 0x01, 0x00, 0xaa]
    b, zi, rc = _entry(; zipfi=_fi(; dos=_DOS), xl=xl, zip64=1)
    @test rc == LK.ZIP_OK
    @test b.data == _lh(; extra=xl, zip64=true)
    @test length(b.data) == 30 + 5 + 5 + 20
    @test zi.ci.zip64 == 1
    @test zi.ci.pos_zip64extrainfo == 30 + 5 + 5                       # where the zip64 extra block starts

    # no local extra field: the block follows the name
    b, zi, rc = _entry(; zipfi=_fi(; dos=_DOS), zip64=1)
    @test b.data == _lh(; zip64=true)
    @test zi.ci.pos_zip64extrainfo == 35

    # a non-zero position: the offset is the tell
    b = _wbuf(; data=_b("123456789"))
    z = _zopen(b; append=1)
    @test _newfile(z; zipfi=_fi(; dos=_DOS), zip64=1) == LK.ZIP_OK
    @test z.ci.pos_local_header == 9
    @test z.ci.pos_zip64extrainfo == 9 + 35
    @test b.data == vcat(_b("123456789"), _lh(; zip64=true))

    # err is overwritten by each of the four zip64 puts: write call 13, 14 or 15 failing alone is lost, 16 is seen
    # (the calls: 1 magic, 2 version, 3 flag, 4 method, 5 date, 6 crc, 7 csize, 8 usize, 9 name length, 10 extra length, 11 name, 12 extra, 13-16 the block)
    for k in (13, 14, 15)
        bk = _wbuf(; fail_at=k)
        zk = _zopen(bk)
        @test _newfile(zk; zipfi=_fi(; dos=_DOS), xl=UInt8[1, 2], zip64=1) == LK.ZIP_OK
        @test zk.in_opened_file_inzip == 1
        @test bk.nwrites == 16
    end
    bk = _wbuf(; fail_at=16)
    zk = _zopen(bk)
    @test _newfile(zk; zipfi=_fi(; dos=_DOS), xl=UInt8[1, 2], zip64=1) == LK.ZIP_ERRNO
    @test zk.in_opened_file_inzip == 0
    @test bk.nwrites == 16
end

@testset "zipOpenNewFileInZip4_64: a failing write stops the header" begin
    xl = UInt8[1, 2, 3]
    full = _lh(; extra=xl)
    sizes = (4, 2, 2, 2, 4, 4, 4, 4, 2, 2, 5, 3)       # the 12 write calls of the header without zip64
    for k in 1:12
        bk = _wbuf(; fail_at=k)
        zk = _zopen(bk)
        rc = _newfile(zk; zipfi=_fi(; dos=_DOS), xl=xl)
        @test rc == LK.ZIP_ERRNO
        @test bk.nwrites == k                           # no write after the failed one
        @test bk.data == full[1:sum(sizes[1:(k - 1)])]
        @test zk.in_opened_file_inzip == 0
        @test zk.ci.stream_initialised == 0             # the deflater is not started
    end
    # the name write is skipped for an empty name, the extra write for no extra field: the ten puts only
    b = _wbuf()
    z = _zopen(b)
    @test _newfile(z; zipfi=_fi(; dos=_DOS), name=UInt8[]) == LK.ZIP_OK
    @test b.nwrites == 10
    @test b.data == _lh(; name=UInt8[])
    # a non-empty name and no extra field: eleven calls
    b = _wbuf()
    z = _zopen(b)
    @test _newfile(z; zipfi=_fi(; dos=_DOS)) == LK.ZIP_OK
    @test b.nwrites == 11
end

# ── the central header kept for the close ───────────────────────────────────────────────────────────────────────────────

# the central header of the C (zip.c 1105-1150) for the given fields
_ch(;
    vmb=0,
    flag=0,
    method=8,
    dos=_DOS,
    name=_b("a.txt"),
    xg=UInt8[],
    comment=UInt8[],
    ia=0,
    ea=0,
    off=0
) =
    vcat(
        _le(0x02014b50, 4),
        _le(vmb, 2),
        _le(20, 2),
        _le(flag, 2),
        _le(method, 2),
        _le(dos, 4),
        _le(0, 4),
        _le(0, 4),
        _le(0, 4),
        _le(length(name), 2),
        _le(length(xg), 2),
        _le(length(comment), 2),
        _le(0, 2),
        _le(ia, 2),
        _le(ea, 4),
        _le(off, 4),
        name,
        xg,
        comment
    )

@testset "zipOpenNewFileInZip4_64: the central header kept in memory (zip.c 1093-1160)" begin
    xg = UInt8[0x11, 0x22, 0x33, 0x44, 0x55, 0x66]
    com = _b("note")
    fi = _fi(; dos=_DOS, ia=1, ea=0x81a40000)
    b, zi, rc = _entry(;
        zipfi=fi, xg=xg, comment=com, level=9, flagbase=0x800, versionmadeby=0x0314
    )
    @test rc == LK.ZIP_OK
    want = _ch(; vmb=0x0314, flag=0x802, xg=xg, comment=com, ia=1, ea=0x81a40000)
    @test length(want) == 46 + 5 + 6 + 4
    @test zi.ci.size_centralheader == length(want)
    @test zi.ci.size_centralExtra == 6
    @test zi.ci.size_centralExtraFree == 32
    @test length(zi.ci.central_header) == length(want) + 32
    @test zi.ci.central_header[1:length(want)] == want
    @test all(==(0x00), zi.ci.central_header[(length(want) + 1):end])
    # the local header does not carry the global extra field nor the comment
    @test b.data == _lh(; flag=0x802)

    # NULL zipfi, name and comment, no global extra field
    b, zi, rc = _entry(; zipfi=nothing, name=nothing)
    want = _ch(; dos=0, name=_b("-"))
    @test zi.ci.central_header[1:length(want)] == want
    @test zi.ci.size_centralheader == 46 + 1

    # the offset of the local header: the tell, less add_position_when_writing_offset
    b = _wbuf(; data=_b("123456789"))
    z = _zopen(b; append=1)
    z.add_position_when_writing_offset = 4
    @test _newfile(z; zipfi=fi) == LK.ZIP_OK
    @test z.ci.pos_local_header == 9
    @test z.ci.central_header[1:51] == _ch(; ia=1, ea=0x81a40000, off=5)

    # from 4 GiB - 1 the offset is the 0xffffffff of the zip64 convention, below it the value itself
    for (base, off) in
        (
        (0xfffffffd, 0xfffffffd),
        (0xfffffffe, 0xfffffffe),
        (0xffffffff, 0xffffffff),
        (0x1_0000_0000, 0xffffffff),
        (0x2_0000_0005, 0xffffffff)
    )
        bb = _wbuf(; base=base)
        zz = _zopen(bb)
        zz.add_position_when_writing_offset = 3
        @test _newfile(zz; zipfi=fi) == LK.ZIP_OK
        sub = base >= 0xffffffff ? off : off - 3
        @test zz.ci.central_header[43:46] == _le(sub, 4)
    end
end

# ── the argument checks, the deflater ───────────────────────────────────────────────────────────────────────────────────

@testset "zipOpenNewFileInZip4_64: the argument checks (zip.c 1042-1075)" begin
    function refused(; kw...)
        b = _wbuf()
        zi = _zopen(b)
        rc = _newfile(zi; zipfi=_fi(; dos=_DOS), kw...)
        return (rc, isempty(b.data), b.nwrites, zi.in_opened_file_inzip)
    end
    ref = (LK.ZIP_PARAMERROR, true, 0, 0)
    @test refused(; method=12) == ref
    @test refused(; method=1) == ref
    @test refused(; method=9) == ref
    @test refused(; method=-1) == ref
    @test refused(; password=_b("secret")) == ref
    @test refused(; password=UInt8[]) == ref
    @test refused(; name=zeros(UInt8, 0x10000) .+ 0x61) == ref
    @test refused(; comment=zeros(UInt8, 0x10000) .+ 0x61) == ref
    @test refused(; szxl=0x10000) == ref
    @test refused(; szxg=0x10000) == ref
    @test LK.ZIP_PARAMERROR == _newfile(nothing)
    @test LK.ZIP_PARAMERROR == _newfile(nothing; password=_b("x"))
    @test LK.ZIP_PARAMERROR == _newfile(nothing; method=12)

    # the limit is 0xffff, which is accepted
    (rc, empty, nw, op) = refused(; name=zeros(UInt8, 0xffff) .+ 0x61)
    @test (rc, empty, op) == (LK.ZIP_OK, false, 1)
    (rc, empty, nw, op) = refused(; comment=zeros(UInt8, 0xffff) .+ 0x61)
    @test (rc, op) == (LK.ZIP_OK, 1)
    (rc, empty, nw, op) = refused(; xl=zeros(UInt8, 0xffff))
    @test (rc, empty, op) == (LK.ZIP_OK, false, 1)
    (rc, empty, nw, op) = refused(; xg=zeros(UInt8, 0xffff))
    @test (rc, op) == (LK.ZIP_OK, 1)
    # method 0 and 8 are accepted
    @test refused(; method=0)[1] == LK.ZIP_OK
    @test refused(; method=8)[1] == LK.ZIP_OK
    # the name length goes into the header as the 16-bit value
    b = _wbuf()
    zi = _zopen(b)
    nm = zeros(UInt8, 0xffff) .+ 0x61
    _newfile(zi; zipfi=_fi(; dos=_DOS), name=nm)
    @test b.data[27:28] == UInt8[0xff, 0xff]
    @test b.data[31:(30 + 0xffff)] == nm
end

@testset "zipOpenNewFileInZip4_64: the deflater (zip.c 1166-1232)" begin
    # the stream is in the state zip.c leaves it in
    b, zi, rc = _entry(; zipfi=_fi(; dos=_DOS))
    strm = zi.ci.stream
    @test rc == LK.ZIP_OK
    @test LK.z_stream_avail_in(strm) == 0
    @test LK.z_stream_avail_out(strm) == LK.ZIP_BUFSIZE
    @test LK.ZIP_BUFSIZE == 65536
    @test LK.z_stream_next_out(strm) == pointer(zi.ci.buffered_data)
    @test LK.z_stream_total_in(strm) == 0
    @test LK.z_stream_total_out(strm) == 0
    @test length(zi.ci.buffered_data) == 65536

    # windowBits 15 and -15 both make a RAW deflater (no zlib header, no adler): the bytes are those of an independent raw deflater
    want = _deflate_ref(_TEXT, -1, -15, 8, 0)
    @test !isempty(want)
    @test want[1] != 0x78                              # a zlib-wrapped stream starts 0x78
    for wb in (15, -15)
        _, z, r = _entry(; zipfi=_fi(; dos=_DOS), wbits=wb)
        @test r == LK.ZIP_OK
        @test _deflate_in(z, _TEXT) == want
    end

    # level and strategy reach deflateInit2: three parameter sets with three distinct outputs, each as the independent deflater makes it
    sets = ((-1, 0), (0, 0), (-1, 2))
    outs = [_deflate_ref(_TEXT, lv, -15, 8, st) for (lv, st) in sets]
    @test length(unique(length.(outs))) == 3
    for ((lv, st), out) in zip(sets, outs)
        _, z, r = _entry(; zipfi=_fi(; dos=_DOS), level=lv, strategy=st)
        @test r == LK.ZIP_OK
        @test _deflate_in(z, _TEXT) == out
    end

    # an invalid parameter of each kind is zlib's Z_STREAM_ERROR; the header is already written, the entry is not open, no deflater is initialised
    for kw in (
        (memlevel=0,),
        (memlevel=10,),
        (wbits=7,),
        (wbits=16,),
        (strategy=5,),
        (level=10,)
    )
        b, zi, rc = _entry(; zipfi=_fi(; dos=_DOS), kw...)
        @test rc == LK.Z_STREAM_ERROR
        @test zi.in_opened_file_inzip == 0
        @test zi.ci.stream_initialised == 0
        @test length(b.data) == 35
    end
    # the same invalid parameters are not looked at for a stored or a raw entry
    for kw in ((memlevel=0,), (wbits=7,), (strategy=5,))
        @test _entry(; zipfi=_fi(; dos=_DOS), method=0, kw...)[3] == LK.ZIP_OK
        @test _entry(; zipfi=_fi(; dos=_DOS), raw=1, kw...)[3] == LK.ZIP_OK
    end
    # a valid memLevel other than the default (1 and 9)
    @test _entry(; zipfi=_fi(; dos=_DOS), memlevel=1)[3] == LK.ZIP_OK
    @test _entry(; zipfi=_fi(; dos=_DOS), memlevel=9)[3] == LK.ZIP_OK
end

@testset "zip64FlushWriteBuffer (zip.c 1340-1376)" begin
    b = _wbuf()
    zi = _zopen(b)
    strm = zi.ci.stream
    totin(n) = unsafe_store!(Ptr{UInt}(strm + LK.Z_STREAM_OFF_TOTAL_IN), UInt(n))
    fill_buf(s) = (
        copyto!(zi.ci.buffered_data, 1, _b(s), 1, length(s));
        zi.ci.pos_in_buffered_data=length(s)
    )

    fill_buf("ABCDE")
    totin(7)
    @test LK.zip64FlushWriteBuffer(zi) == LK.ZIP_OK
    @test b.data == _b("ABCDE")                            # exactly pos_in_buffered_data bytes
    @test zi.ci.totalCompressedData == 5
    @test zi.ci.totalUncompressedData == 7
    @test LK.z_stream_total_in(strm) == 0
    @test zi.ci.pos_in_buffered_data == 0

    # the totals accumulate
    fill_buf("xy")
    totin(3)
    @test LK.zip64FlushWriteBuffer(zi) == LK.ZIP_OK
    @test b.data == _b("ABCDExy")
    @test zi.ci.totalCompressedData == 7
    @test zi.ci.totalUncompressedData == 10

    # nothing buffered: no bytes, the uncompressed total is still booked
    totin(4)
    @test LK.zip64FlushWriteBuffer(zi) == LK.ZIP_OK
    @test b.data == _b("ABCDExy")
    @test zi.ci.totalCompressedData == 7
    @test zi.ci.totalUncompressedData == 14

    # a short write is ZIP_ERRNO, the totals are booked and the buffer emptied all the same (the C goes on)
    fill_buf("QRS")
    totin(9)
    b.fail_at = b.nwrites + 1
    @test LK.zip64FlushWriteBuffer(zi) == LK.ZIP_ERRNO
    @test b.data == _b("ABCDExy")
    @test zi.ci.totalCompressedData == 10
    @test zi.ci.totalUncompressedData == 23
    @test LK.z_stream_total_in(strm) == 0
    @test zi.ci.pos_in_buffered_data == 0
end
