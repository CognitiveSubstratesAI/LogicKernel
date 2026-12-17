# CLASS: test
# ORIGINAL: ZIP1 piece ZIP1-1's gate - the IO layer and the open/close half of the hand-ported minizip (src/minizip/ioapi.jl, src/minizip/unzip.jl: unzOpen2_64,
# unzClose, unzClone, unzGoToFirstFile, the little-endian readers, SearchCentralDir/64, the name compare; src/zlib4pl.jl zlib_crc32, DEF_MEM_LEVEL). BLIND-CODED:
# nothing here has run (no Julia process was started to write this file). Every expectation is derived, none invented: the archives are BUILT HERE from the zip
# format (APPNOTE.TXT: local file header 0x04034b50, central directory header 0x02014b50, end of central directory record 0x06054b50 with its 22 fixed bytes and
# comment, zip64 end record 0x06064b50 and locator 0x07064b50), so each field the reader must find is a number this file wrote; the memory region's rows follow
# pl-zip.c 348-431 (read clamps at the end, seek clamps to the end and refuses a position before the start or `(ZPOS64_T)-1`, write answers -1 with EACCES); the
# scan distances follow unzip.c 361-414 (the record is found while it starts within the last 0xffff bytes: a comment of at most 65513 bytes); crc32 is the
# definition (reflected polynomial 0xEDB88320, check value 0xCBF43926 for "123456789"). No term type is used: the stream source `ZStreamSource` needs a local data and is
# NOT exercised here (named: its rows belong with the predicates of ZIP1-5, where a stream exists). ZIP1-2 (the last testsets of this file) replaces the two
# placeholders of ZIP1-1: unz64local_GetCurrentFileInfoInternal, unzGetCurrentFileInfo64, unzGoToNextFile, unzLocateFile, unz64local_DosDateToTmuDate and
# unzCloseCurrentFile (unzip.c 786-1052, 1115-1201, 1904-1942); the dos date follows the APPNOTE packing (date = (year-1980)<<9 | month<<5 | day, time = hour<<11 | minute<<5 | second/2).
using Test, LogicKernel
const LK = LogicKernel

# ── the archives, built from the format ──────────────────────────────────────────────────────────────────────────────────────

# the `n` low-order bytes of `x`, little endian
_le(x::Integer, n::Int) = UInt8[UInt8((x >> (8 * i)) & 0xff) for i in 0:(n - 1)]

# the CRC-32 of the definition, bit by bit (not zlib's)
function _crc32_ref(data::Vector{UInt8})::UInt32
    crc = 0xffffffff
    for b in data
        crc = xor(crc, UInt32(b))
        for _ in 1:8
            crc = (crc & 1) != 0 ? xor(crc >> 1, 0xedb88320) : (crc >> 1)
        end
    end
    return xor(crc, 0xffffffff)
end

const _NAME = Vector{UInt8}("a.txt")
const _DATA = Vector{UInt8}("hello")
const _CRC = _crc32_ref(_DATA)

# local file header (30 bytes) + name + stored data: 40 bytes
_local_entry() = vcat(
    _le(0x04034b50, 4), _le(10, 2), _le(0, 2), _le(0, 2), _le(0, 2), _le(0x21, 2),
    _le(_CRC, 4), _le(5, 4), _le(5, 4), _le(length(_NAME), 2), _le(0, 2), _NAME, _DATA
)

# central directory header (46 bytes) + name: 51 bytes; the local header is at offset 0
_central_entry() = vcat(
    _le(0x02014b50, 4), _le(20, 2), _le(10, 2), _le(0, 2), _le(0, 2), _le(0, 2),
    _le(0x21, 2), _le(_CRC, 4), _le(5, 4), _le(5, 4), _le(length(_NAME), 2), _le(0, 2),
    _le(0, 2), _le(0, 2), _le(0, 2), _le(0, 4), _le(0, 4), _NAME
)

# end of central directory record: 22 bytes + comment
_eocd(;
    disk=0, cdisk=0, here=1, total=1, size=51, offset=40, comment=UInt8[]
) = vcat(
    _le(0x06054b50, 4), _le(disk, 2), _le(cdisk, 2), _le(here, 2), _le(total, 2),
    _le(size, 4), _le(offset, 4), _le(length(comment), 2), comment
)

const _ENTRY_LEN = 40
const _CD_LEN = 51
const _EOCD_POS = _ENTRY_LEN + _CD_LEN        # 91: where the end record starts in the plain archive

_plain(; kw...) = vcat(_local_entry(), _central_entry(), _eocd(; kw...))

# zip64 end record (56 bytes), locator (20 bytes) and a sane ordinary end record behind them
function _zip64(;
    z64sig=0x06064b50, disk=0, cdisk=0, here=1, total=1, loc_disk=0, loc_total=1
)
    z64 = vcat(
        _le(z64sig, 4), _le(44, 8), _le(45, 2), _le(45, 2), _le(disk, 4), _le(cdisk, 4),
        _le(here, 8), _le(total, 8), _le(_CD_LEN, 8), _le(_ENTRY_LEN, 8)
    )
    locator = vcat(
        _le(0x07064b50, 4), _le(loc_disk, 4), _le(_EOCD_POS, 8), _le(loc_total, 4)
    )
    return vcat(_local_entry(), _central_entry(), z64, locator, _eocd())
end

_mem(bytes::Vector{UInt8}) = LK.ZMemStream(bytes)
_open(bytes::Vector{UInt8}) = LK.unzOpen2_64(_mem(bytes), LK.ZMemSource())

# ── a source that fails a read, and one that reads short ────────────────────────────────────────────────────────────────────

struct _ErrSource <: LK.ZipSource{LK.ZMemStream} end
LK.zio_read(::_ErrSource, ::LK.ZMemStream, buf::Vector{UInt8}, size::UInt)::UInt = UInt(0)
LK.zio_error(::_ErrSource, ::LK.ZMemStream)::Int = 1

struct _ShortSource <: LK.ZipSource{LK.ZMemStream} end
LK.zio_read(::_ShortSource, ::LK.ZMemStream, buf::Vector{UInt8}, size::UInt)::UInt =
    size - 1
LK.zio_error(::_ShortSource, ::LK.ZMemStream)::Int = 0

@testset "zlib_crc32 and DEF_MEM_LEVEL (zlib.h crc32; zconf.h)" begin
    @test LK.DEF_MEM_LEVEL == 8
    @test LK.DEF_MEM_LEVEL isa Cint
    d = Vector{UInt8}("123456789")
    @test GC.@preserve(d, LK.zlib_crc32(UInt(0), pointer(d), UInt32(length(d)))) ==
        0xcbf43926
    @test _crc32_ref(d) == 0xcbf43926                      # the reference itself is the definition's check value
    # zero length leaves the running value alone (crc32 of nothing from 0 is 0)
    @test GC.@preserve(d, LK.zlib_crc32(UInt(0), pointer(d), UInt32(0))) == 0
    # a running CRC: two chunks equal the whole
    a = d[1:4]
    b = d[5:end]
    c1 = GC.@preserve a LK.zlib_crc32(UInt(0), pointer(a), UInt32(length(a)))
    c2 = GC.@preserve b LK.zlib_crc32(c1, pointer(b), UInt32(length(b)))
    @test c2 == 0xcbf43926
    @test GC.@preserve(_DATA, LK.zlib_crc32(UInt(0), pointer(_DATA), UInt32(5))) == _CRC
end

@testset "the memory region (pl-zip.c 326-443)" begin
    data = collect(UInt8, 1:10)
    ff = LK.ZFilefunc64_32(LK.ZMemSource())
    m = LK.ZOPEN64(
        ff, _mem(data), LK.ZLIB_FILEFUNC_MODE_READ | LK.ZLIB_FILEFUNC_MODE_EXISTING
    )
    @test m isa LK.ZMemStream
    @test LK.ZTELL64(ff, m) == 0
    # a read of 4 bytes: those bytes, the pointer moves by 4
    buf = zeros(UInt8, 4)
    @test LK.ZREAD64(ff, m, buf, 4) == 4
    @test buf == UInt8[1, 2, 3, 4]
    @test LK.ZTELL64(ff, m) == 4
    # a read past the end is clamped to what is left (here 6), then 0
    big = zeros(UInt8, 20)
    @test LK.ZREAD64(ff, m, big, 20) == 6
    @test big[1:6] == UInt8[5, 6, 7, 8, 9, 10]
    @test LK.ZTELL64(ff, m) == 10
    @test LK.ZREAD64(ff, m, big, 20) == 0
    # a read of exactly what is left is not clamped (the `>` of pl-zip.c:353)
    @test LK.ZSEEK64(ff, m, 5, LK.ZLIB_FILEFUNC_SEEK_SET) == 0
    @test LK.ZREAD64(ff, m, big, 5) == 5
    @test big[1:5] == UInt8[6, 7, 8, 9, 10]
    # seek: SET, CUR, END
    @test LK.ZSEEK64(ff, m, 3, LK.ZLIB_FILEFUNC_SEEK_SET) == 0
    @test LK.ZTELL64(ff, m) == 3
    @test LK.ZSEEK64(ff, m, 2, LK.ZLIB_FILEFUNC_SEEK_CUR) == 0
    @test LK.ZTELL64(ff, m) == 5
    @test LK.ZSEEK64(ff, m, 4, LK.ZLIB_FILEFUNC_SEEK_END) == 0       # the end minus 4 bytes
    @test LK.ZTELL64(ff, m) == 6
    @test LK.ZSEEK64(ff, m, 0, LK.ZLIB_FILEFUNC_SEEK_END) == 0
    @test LK.ZTELL64(ff, m) == 10
    # past the end is clamped to the end (pl-zip.c:397), the pointer is not an error
    @test LK.ZSEEK64(ff, m, 50, LK.ZLIB_FILEFUNC_SEEK_SET) == 0
    @test LK.ZTELL64(ff, m) == 10
    @test LK.ZSEEK64(ff, m, 5, LK.ZLIB_FILEFUNC_SEEK_SET) == 0
    @test LK.ZSEEK64(ff, m, 50, LK.ZLIB_FILEFUNC_SEEK_CUR) == 0
    @test LK.ZTELL64(ff, m) == 10
    # before the start: -1 with EINVAL (pl-zip.c:395); the pointer stays
    LK.ZSEEK64(ff, m, 5, LK.ZLIB_FILEFUNC_SEEK_SET)
    Libc.errno(0)
    @test LK.ZSEEK64(ff, m, 11, LK.ZLIB_FILEFUNC_SEEK_END) == -1
    @test Libc.errno() == Libc.EINVAL
    @test LK.ZTELL64(ff, m) == 5
    # the end minus the whole length is the start, not an error
    @test LK.ZSEEK64(ff, m, 10, LK.ZLIB_FILEFUNC_SEEK_END) == 0
    @test LK.ZTELL64(ff, m) == 0
    # the (ZPOS64_T)-1 guard of pl-zip.c:383, and an unknown origin (pl-zip.c:391)
    Libc.errno(0)
    @test LK.zio_seek(LK.ZMemSource(), m, typemax(UInt64), LK.ZLIB_FILEFUNC_SEEK_SET) == -1
    @test Libc.errno() == Libc.EINVAL
    Libc.errno(0)
    @test LK.zio_seek(LK.ZMemSource(), m, UInt64(1), 3) == -1
    @test Libc.errno() == Libc.EINVAL
    # write: refused, -1 as the uLong it is, errno EACCES (pl-zip.c:364-368)
    Libc.errno(0)
    @test LK.ZWRITE64(ff, m, UInt8[1, 2], 2) == typemax(UInt)
    @test Libc.errno() == Libc.EACCES
    # close and error: 0 (pl-zip.c:408-419); the open of a region rewinds it (pl-zip.c:343)
    @test LK.ZERROR64(ff, m) == 0
    @test LK.ZCLOSE64(ff, m) == 0
    LK.ZSEEK64(ff, m, 7, LK.ZLIB_FILEFUNC_SEEK_SET)
    m2 = LK.ZOPEN64(ff, m, LK.ZLIB_FILEFUNC_MODE_READ)
    @test m2 === m
    @test LK.ZTELL64(ff, m2) == 0
    # a region opened for creation is refused by the assertion of pl-zip.c:342
    @test_throws AssertionError LK.ZOPEN64(ff, m, LK.ZLIB_FILEFUNC_MODE_CREATE)
    # clone: the pointers are copied, the bytes are shared (pl-zip.c:421-431)
    LK.ZSEEK64(ff, m, 4, LK.ZLIB_FILEFUNC_SEEK_SET)
    c = LK.ZCLONE64(ff, m)
    @test c !== m
    @test c.data === m.data
    @test LK.ZTELL64(ff, c) == 4
    LK.ZSEEK64(ff, c, 9, LK.ZLIB_FILEFUNC_SEEK_SET)
    @test LK.ZTELL64(ff, m) == 4                                   # the original did not move
    @test LK.ZTELL64(ff, c) == 9
    # an empty region: every read is 0, the end is the start
    e = _mem(UInt8[])
    @test LK.ZREAD64(ff, e, buf, 4) == 0
    @test LK.ZSEEK64(ff, e, 0, LK.ZLIB_FILEFUNC_SEEK_END) == 0
    @test LK.ZTELL64(ff, e) == 0
    # which sources can clone (only the memory source names a zclone: pl-zip.c 433-443, 286-324)
    @test LK.zio_has_clone(LK.ZMemSource())
    @test !LK.zio_has_clone(LK.ZFileSource())
end

@testset "the file source (pl-zip.c 233-296)" begin
    dir = mktempdir()
    path = joinpath(dir, "f.bin")
    write(path, UInt8[10, 20, 30, 40, 50])
    ff = LK.ZFilefunc64_32(LK.ZFileSource())
    h = LK.ZOPEN64(ff, path, LK.ZLIB_FILEFUNC_MODE_READ | LK.ZLIB_FILEFUNC_MODE_EXISTING)
    @test h isa LK.IOSTREAM
    buf = zeros(UInt8, 3)
    @test LK.ZREAD64(ff, h, buf, 3) == 3
    @test buf == UInt8[10, 20, 30]
    @test LK.ZTELL64(ff, h) == 3
    @test LK.ZSEEK64(ff, h, 1, LK.ZLIB_FILEFUNC_SEEK_SET) == 0
    @test LK.ZTELL64(ff, h) == 1
    @test LK.ZSEEK64(ff, h, 0, LK.ZLIB_FILEFUNC_SEEK_END) == 0
    @test LK.ZTELL64(ff, h) == 5
    @test LK.ZREAD64(ff, h, buf, 3) == 0                            # at the end
    @test LK.ZERROR64(ff, h) == 0
    @test LK.ZCLOSE64(ff, h) == 0
    # a missing file: NULL and ENOENT in errno (DIVERGES 4 of ioapi.jl)
    Libc.errno(0)
    missing_path = joinpath(dir, "absent.bin")
    @test LK.ZOPEN64(ff, missing_path, LK.ZLIB_FILEFUNC_MODE_READ) === nothing
    @test Libc.errno() == Libc.ENOENT
    # create: a new file, written, closed, read back; a second create replaces the file (pl-zip.c:243-246) which was made read-only by `m444`
    out = joinpath(dir, "out.bin")
    mode = LK.ZLIB_FILEFUNC_MODE_WRITE | LK.ZLIB_FILEFUNC_MODE_CREATE
    w = LK.ZOPEN64(ff, out, mode)
    @test w isa LK.IOSTREAM
    @test LK.ZWRITE64(ff, w, UInt8[1, 2, 3], 3) == 3
    @test LK.ZCLOSE64(ff, w) == 0
    @test read(out) == UInt8[1, 2, 3]
    @test (filemode(out) & 0o777) == 0o444
    w2 = LK.ZOPEN64(ff, out, mode)
    @test w2 isa LK.IOSTREAM
    @test LK.ZWRITE64(ff, w2, UInt8[9, 8], 2) == 2
    @test LK.ZCLOSE64(ff, w2) == 0
    @test read(out) == UInt8[9, 8]
    # the file source is also what unzOpen2_64 reads: the plain archive on disk
    zpath = joinpath(dir, "a.zip")
    write(zpath, _plain())
    s = LK.unzOpen2_64(zpath, LK.ZFileSource())
    @test s !== nothing
    @test s.gi.number_entry == 1
    @test s.central_pos == _EOCD_POS
    # a file source does not clone (pl-zip.c: no zclone_file): NULL
    @test LK.unzClone(s) === nothing
    @test LK.unzClose(s) == LK.UNZ_OK
    @test LK.unzOpen2_64(missing_path, LK.ZFileSource()) === nothing
end

@testset "unz64local_getShort/Long/Long64 (unzip.c 233-294)" begin
    ff = LK.ZFilefunc64_32(LK.ZMemSource())
    bytes = collect(UInt8, 1:14)
    m = _mem(bytes)
    # little endian, in sequence: 2 bytes, 4 bytes, 8 bytes
    @test LK.unz64local_getShort(ff, m) == (LK.UNZ_OK, 0x0201)
    @test LK.unz64local_getLong(ff, m) == (LK.UNZ_OK, 0x06050403)
    @test LK.unz64local_getLong64(ff, m) == (LK.UNZ_OK, 0x0e0d0c0b0a090807)
    # at the end of the data: UNZ_EOF (0) and a zero value, no stream error
    @test LK.unz64local_getShort(ff, m) == (LK.UNZ_EOF, 0)
    @test LK.unz64local_getLong(ff, m) == (LK.UNZ_EOF, 0)
    @test LK.unz64local_getLong64(ff, m) == (LK.UNZ_EOF, 0)
    # high bytes are not sign-extended
    ones = _mem(fill(0xff, 14))
    @test LK.unz64local_getShort(ff, ones) == (LK.UNZ_OK, 0xffff)
    @test LK.unz64local_getLong(ff, ones) == (LK.UNZ_OK, 0xffffffff)
    @test LK.unz64local_getLong64(ff, ones) == (LK.UNZ_OK, typemax(UInt64))
    # a short read without a stream error is UNZ_EOF; with a stream error it is UNZ_ERRNO (-1)
    @test LK.unz64local_getShort(ff, _mem(UInt8[1])) == (LK.UNZ_EOF, 0)
    @test LK.unz64local_getLong(ff, _mem(UInt8[1, 2, 3])) == (LK.UNZ_EOF, 0)
    @test LK.unz64local_getLong64(ff, _mem(fill(0x01, 7))) == (LK.UNZ_EOF, 0)
    eff = LK.ZFilefunc64_32(_ErrSource())
    @test LK.unz64local_getShort(eff, _mem(bytes)) == (LK.UNZ_ERRNO, 0)
    @test LK.unz64local_getLong(eff, _mem(bytes)) == (LK.UNZ_ERRNO, 0)
    @test LK.unz64local_getLong64(eff, _mem(bytes)) == (LK.UNZ_ERRNO, 0)
    sff = LK.ZFilefunc64_32(_ShortSource())
    @test LK.unz64local_getShort(sff, _mem(bytes)) == (LK.UNZ_EOF, 0)
    @test LK.unz64local_getLong(sff, _mem(bytes)) == (LK.UNZ_EOF, 0)
    @test LK.unz64local_getLong64(sff, _mem(bytes)) == (LK.UNZ_EOF, 0)
    @test LK.UNZ_ERRNO == -1
    @test LK.UNZ_EOF == 0
end

@testset "the name compare (unzip.c 297-347)" begin
    cs(a, b) = LK.strcmpcasenosensitive_internal(Vector{UInt8}(a), Vector{UInt8}(b))
    @test cs("abc", "ABC") == 0
    @test cs("Abc", "aBC") == 0
    @test cs("abc", "abd") == -1
    @test cs("abd", "abc") == 1
    @test cs("ab", "abc") == -1                 # the shorter name sorts first
    @test cs("abc", "ab") == 1
    @test cs("", "") == 0
    @test cs("", "a") == -1
    @test cs("a", "") == 1
    @test cs("z", "Z") == 0                     # both ends of the folded range
    @test cs("a", "A") == 0
    # the characters next to the range are not folded: '`' (0x60) and '{' (0x7b) stay, '@' (0x40) and '[' (0x5b) are not changed
    @test cs("`", "@") == 1
    @test cs("{", "[") == 1
    @test cs("`", "\x40") != 0
    @test cs("m", "N") == -1                    # folded: M < N
    cmpn(a, b, cs_) =
        LK.unzStringFileNameCompare(Vector{UInt8}(a), Vector{UInt8}(b), cs_)
    @test cmpn("abc", "abc", 1) == 0
    @test cmpn("abc", "ABC", 1) != 0            # case sensitive
    @test cmpn("abc", "ABC", 2) == 0            # insensitive
    @test cmpn("abc", "ABC", 0) != 0            # 0 is the default, which is case sensitive on unix
    @test cmpn("a", "b", 1) < 0
    @test cmpn("b", "a", 1) > 0
    @test cmpn("a", "B", 2) < 0
    @test LK.CASESENSITIVITYDEFAULTVALUE == 1
end

@testset "SearchCentralDir finds the end record (unzip.c 361-414)" begin
    ff = LK.ZFilefunc64_32(LK.ZMemSource())
    search(bytes) = LK.unz64local_SearchCentralDir(ff, _mem(bytes))
    inv = LK.CENTRALDIRINVALID
    @test inv == typemax(UInt64)
    # the empty archive: the end record alone, at 0
    @test search(_eocd(; here=0, total=0, size=0, offset=0)) == 0
    # the plain archive: at its known position
    @test search(_plain()) == _EOCD_POS
    # a short comment, at the position
    @test search(_plain(; comment=Vector{UInt8}("hi"))) == _EOCD_POS
    # comments of every length around the 0x400-byte read blocks: found at the same place
    for clen in (1, 100, 1000, 1001, 1002, 1003, 1004, 1005, 1006, 1020, 1024, 1025,
        1026, 1028, 1029, 2000, 2047, 2048, 2049, 2052, 2053, 4096)
        bytes = _plain(; comment=fill(UInt8('x'), clen))
        @test search(bytes) == _EOCD_POS
    end
    # the scan reaches back 0xffff bytes: the record starts at most 0xffff from the end: a comment of 65513 bytes is found, 65514 is not
    far = _plain(; comment=fill(UInt8('x'), 65513))
    @test length(far) - _EOCD_POS == 0xffff
    @test search(far) == _EOCD_POS
    toofar = _plain(; comment=fill(UInt8('x'), 65514))
    @test length(toofar) - _EOCD_POS == 0x10000
    @test search(toofar) == inv
    # nothing: no record, a file of fewer than 22 bytes, an empty file
    @test search(fill(UInt8('x'), 100)) == inv
    @test search(UInt8[]) == inv
    # the scan starts 4 bytes back and loops while it is below the size (unzip.c:381): a 4-byte file is never scanned, a 5-byte one is
    @test search(UInt8[0x50, 0x4b, 0x05, 0x06]) == inv
    @test search(UInt8[0x50, 0x4b, 0x05, 0x06, 0x00]) == 0   # the signature at the start, found (the reader rejects the rest later)
    @test search(UInt8[0x50, 0x4b, 0x05]) == inv
    # a signature in the last 4 bytes (the scan starts at readSize-3, unzip.c:403)
    @test search(vcat(fill(UInt8('x'), 4), UInt8[0x50, 0x4b, 0x05, 0x06])) == 4
    # a signature one byte short of the end (3 bytes) is no record
    @test search(vcat(fill(UInt8('x'), 20), UInt8[0x50, 0x4b, 0x05, 0x07])) == inv
end

@testset "unzOpen2_64 on a plain archive (unzip.c 526-730)" begin
    s = _open(_plain())
    @test s !== nothing
    @test s.isZip64 == 0
    @test s.is64bitOpenFunction == 1
    @test s.gi.number_entry == 1
    @test s.gi.size_comment == 0
    @test s.size_central_dir == _CD_LEN
    @test s.offset_central_dir == _ENTRY_LEN
    @test s.central_pos == _EOCD_POS
    @test s.byte_before_the_zipfile == 0
    @test s.encrypted == 0
    @test s.pfile_in_zip_read === nothing
    # unzGoToFirstFile ran: the first entry of the central directory is current, number 0
    @test s.pos_in_central_dir == _ENTRY_LEN
    @test s.num_file == 0
    # the file-info reader (ZIP1-2) read the first central entry: a.txt, sizes 5/5, crc, method 0 stored, dos date: time 0, date 0x21
    @test s.current_file_ok == 1
    @test s.cur_file_info.size_filename == 5
    @test s.cur_file_info.compressed_size == 5
    @test s.cur_file_info.uncompressed_size == 5
    @test s.cur_file_info.crc == _CRC
    @test s.cur_file_info.compression_method == 0
    @test s.cur_file_info.dosDate == 0x210000
    @test s.cur_file_info_internal.offset_curfile == 0
    # the empty archive
    e = _open(_eocd(; here=0, total=0, size=0, offset=0))
    @test e !== nothing
    @test e.gi.number_entry == 0
    @test e.size_central_dir == 0
    @test e.central_pos == 0
    # a comment
    c = _open(_plain(; comment=Vector{UInt8}("hi")))
    @test c.gi.size_comment == 2
    @test c.central_pos == _EOCD_POS
    # a 2000-byte comment, past the first read block
    c2 = _open(_plain(; comment=fill(UInt8('x'), 2000)))
    @test c2.gi.size_comment == 2000
    @test c2.central_pos == _EOCD_POS
    @test c2.gi.number_entry == 1
    # the unsigned field values: 65535 entries on the disk and in total are read as 65535
    big = _open(_eocd(; here=0xffff, total=0xffff, size=0, offset=0))
    @test big !== nothing
    @test big.gi.number_entry == 0xffff
    # an archive behind other bytes (an sfx stub): the offsets are relative to the start of the zip data
    stub = fill(UInt8('s'), 7)
    sfx = _open(vcat(stub, _plain()))
    @test sfx !== nothing
    @test sfx.byte_before_the_zipfile == 7
    @test sfx.central_pos == _EOCD_POS + 7
    @test sfx.offset_central_dir == _ENTRY_LEN
    @test sfx.size_central_dir == _CD_LEN
end

@testset "unzOpen2_64 refuses a bad archive (unzip.c 526-703)" begin
    # no end record at all, and an empty file
    @test _open(fill(UInt8('x'), 100)) === nothing
    @test _open(UInt8[]) === nothing
    # the first of the two disk numbers, the second, and a total that disagrees with the count on this disk: UNZ_BADZIPFILE, not opened
    @test _open(_plain(; disk=1)) === nothing
    @test _open(_plain(; cdisk=1)) === nothing
    @test _open(_plain(; total=2)) === nothing
    @test _open(_plain(; here=2)) === nothing
    # the central directory must end at or before the end record: offset + size == central_pos is fine, one more byte is not
    @test _open(_plain(; offset=40)) !== nothing
    @test _open(_plain(; offset=41)) === nothing
    @test _open(_plain(; size=52)) === nothing
    @test _open(_plain(; size=50)) !== nothing                # a smaller directory leaves a gap that counts as bytes before the zip: accepted
    @test _open(_plain(; size=50)).byte_before_the_zipfile == 1
    # a record cut off after the signature. A signature alone (4 bytes) is not found: the scan needs more than 4 bytes behind it (unzip.c 361-414).
    @test _open(UInt8[0x50, 0x4b, 0x05, 0x06]) === nothing
    # A short read of a field is NOT an error in the C: unz64local_getShort/getLong answer UNZ_EOF when the read is short and the source reports no error,
    # and UNZ_EOF is (0) = UNZ_OK (unzip.h:77), so unzOpenInternal (unzip.c 640-675) sees UNZ_OK, the field is 0 and the open goes on. Only a source that
    # reports an error (ZERROR64 != 0, UNZ_ERRNO) refuses; the memory region never does (pl-zip.c zerror_mem answers 0). So the cut records open, every missing field 0.
    s5 = _open(UInt8[0x50, 0x4b, 0x05, 0x06, 0x00])
    @test s5 !== nothing
    @test s5.gi.number_entry == 0 && s5.size_central_dir == 0 &&
        s5.offset_central_dir == 0 && s5.gi.size_comment == 0
    @test s5.central_pos == 0 && s5.byte_before_the_zipfile == 0
    # the end record minus its last 3 bytes: the offset field is short (0), the comment length is missing (0): the size field 51 stays
    s3 = _open(vcat(_plain(), UInt8[])[1:(end - 3)])
    @test s3 !== nothing
    @test s3.size_central_dir == _CD_LEN && s3.offset_central_dir == 0 &&
        s3.gi.size_comment == 0
    @test s3.byte_before_the_zipfile == _EOCD_POS - _CD_LEN
    # unsigned: an offset of 0xffffffff plus the size does not wrap into acceptance
    @test _open(_plain(; offset=0xffffffff, size=0xffffffff)) === nothing
end

@testset "unzOpen2_64 on zip64 archives (unzip.c 421-515, 541-598)" begin
    z = _open(_zip64())
    @test z !== nothing
    @test z.isZip64 == 1
    @test z.gi.number_entry == 1
    @test z.gi.size_comment == 0
    @test z.size_central_dir == _CD_LEN
    @test z.offset_central_dir == _ENTRY_LEN
    @test z.central_pos == _EOCD_POS                 # the position of the zip64 end record, which the locator names
    @test z.byte_before_the_zipfile == 0
    @test z.pos_in_central_dir == _ENTRY_LEN
    # the zip64 record's own disk numbers and counts decide: 1 disk-number, the entry counts that disagree: refused
    @test _open(_zip64(; disk=1)) === nothing
    @test _open(_zip64(; cdisk=1)) === nothing
    @test _open(_zip64(; total=2)) === nothing
    # a bad locator (disk with the record not 0, total disks not 1) or a bad record signature: the search fails and
    # the ordinary record behind them is used: not zip64, the end record's position
    for kw in (
        (; loc_disk=1), (; loc_total=2), (; loc_total=0), (; z64sig=0xdeadbeef)
    )
        f = _open(_zip64(; kw...))
        @test f !== nothing
        @test f.isZip64 == 0
        @test f.central_pos == length(_zip64(; kw...)) - 22
        @test f.byte_before_the_zipfile == f.central_pos - (_ENTRY_LEN + _CD_LEN)
    end
    # the zip64 search by itself: the record's position, or invalid
    ff = LK.ZFilefunc64_32(LK.ZMemSource())
    @test LK.unz64local_SearchCentralDir64(ff, _mem(_zip64())) == _EOCD_POS
    @test LK.unz64local_SearchCentralDir64(ff, _mem(_plain())) == LK.CENTRALDIRINVALID
    @test LK.unz64local_SearchCentralDir64(ff, _mem(UInt8[])) == LK.CENTRALDIRINVALID
    @test LK.unz64local_SearchCentralDir64(ff, _mem(_zip64(; loc_total=2))) ==
        LK.CENTRALDIRINVALID
    # the zip64 scan reaches back 0xffff bytes as well: the locator starts 20 + 22 + comment bytes from the end, so a comment of 65493 bytes is found, 65494 is not
    edge = vcat(_zip64()[1:(end - 22)], _eocd(; comment=fill(UInt8('x'), 65493)))
    @test length(edge) - 147 == 0xffff
    @test LK.unz64local_SearchCentralDir64(ff, _mem(edge)) == _EOCD_POS
    past = vcat(_zip64()[1:(end - 22)], _eocd(; comment=fill(UInt8('x'), 65494)))
    @test length(past) - 147 == 0x10000
    @test LK.unz64local_SearchCentralDir64(ff, _mem(past)) == LK.CENTRALDIRINVALID
    # a locator behind a long comment is still found across the read blocks
    longz = vcat(_zip64()[1:(end - 22)], _eocd(; comment=fill(UInt8('x'), 2000)))
    @test LK.unz64local_SearchCentralDir64(ff, _mem(longz)) == _EOCD_POS
end

@testset "unzGoToFirstFile, unzClone, unzClose (unzip.c 210-227, 745-757, 1095-1108)" begin
    @test LK.unzGoToFirstFile(nothing) == LK.UNZ_PARAMERROR
    @test LK.unzClone(nothing) === nothing
    @test LK.unzClose(nothing) == LK.UNZ_PARAMERROR
    @test LK.UNZ_PARAMERROR == -102

    s = _open(_plain())
    # GoToFirstFile resets the position and the number, and sets current_file_ok from the answer
    s.pos_in_central_dir = 999
    s.num_file = 5
    err = LK.unzGoToFirstFile(s)
    @test s.pos_in_central_dir == _ENTRY_LEN
    @test s.num_file == 0
    @test err == LK.UNZ_OK
    @test s.current_file_ok == 1

    # clone of a memory source: an independent reader on the same bytes
    LK.ZSEEK64(s.z_filefunc, s.filestream, 3, LK.ZLIB_FILEFUNC_SEEK_SET)   # the stream has a position
    c = LK.unzClone(s)
    @test c !== nothing
    @test c !== s
    @test c.filestream !== s.filestream
    @test c.filestream.data === s.filestream.data
    @test LK.ZTELL64(c.z_filefunc, c.filestream) == LK.ZTELL64(s.z_filefunc, s.filestream)
    @test c.gi !== s.gi
    @test c.gi.number_entry == s.gi.number_entry
    @test c.cur_file_info !== s.cur_file_info
    @test c.cur_file_info_internal !== s.cur_file_info_internal
    @test c.size_central_dir == s.size_central_dir
    @test c.offset_central_dir == s.offset_central_dir
    @test c.central_pos == s.central_pos
    @test c.num_file == s.num_file
    @test c.isZip64 == s.isZip64
    LK.ZSEEK64(c.z_filefunc, c.filestream, 20, LK.ZLIB_FILEFUNC_SEEK_SET)
    @test LK.ZTELL64(s.z_filefunc, s.filestream) == 3          # the original did not move
    # changing the clone's counters leaves the original's
    c.num_file = 9
    c.gi.number_entry = 77
    @test s.num_file == 0
    @test s.gi.number_entry == 1
    @test LK.unzClose(c) == LK.UNZ_OK

    # an open entry: unzClone answers NULL (unzip.c: pfile_in_zip_read != NULL). The entry reader is put there by hand (ZIP1-2 opens real ones).
    ff = s.z_filefunc
    rd = LK.file_in_zip64_read_info_s{LK.ZMemStream, LK.ZMemSource}(
        UInt8[], C_NULL, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, ff, s.filestream, 0, 0, Cint(0)
    )
    s.pfile_in_zip_read = rd
    @test LK.unzClone(s) === nothing
    # unzClose with an entry open closes the entry first, then the stream, and answers UNZ_OK
    @test LK.unzClose(s) == LK.UNZ_OK
    @test s.pfile_in_zip_read === nothing
    @test isempty(rd.read_buffer)
    @test LK.UNZ_OK == 0
end

# ═══ ZIP1-2: the entry info, the walk, unzLocateFile, unzCloseCurrentFile ════════════════════════════════════════════════════

_b(s::String) = Vector{UInt8}(s)

# central directory header (46 bytes) + name + extra + comment; every field a keyword
function _cdh(
    name::Vector{UInt8}; extra=UInt8[], comment=UInt8[], flag=0, method=0, time=0,
    date=0x21, crc=_CRC, csize=5, usize=5, disk=0, ifa=0, efa=0, offset=0
)
    return vcat(
        _le(0x02014b50, 4), _le(20, 2), _le(10, 2), _le(flag, 2), _le(method, 2),
        _le(time, 2), _le(date, 2), _le(crc, 4), _le(csize, 4), _le(usize, 4),
        _le(length(name), 2), _le(length(extra), 2), _le(length(comment), 2), _le(disk, 2),
        _le(ifa, 2), _le(efa, 4), _le(offset, 4), name, extra, comment
    )
end

# an archive of central entries only (the reader opens it: the end record is found, the entries are read from offset 0)
_cd_archive(cds::Vector{UInt8}, n::Integer; kw...) =
    vcat(cds, _eocd(; here=n, total=n, size=length(cds), offset=0, kw...))

# an extra field: id, size, data
_xf(id::Integer, data::Vector{UInt8}) = vcat(_le(id, 2), _le(length(data), 2), data)

# the call under test with the three optional buffers (filled with 0xee: the NUL a name or comment gets shows)
function _getinfo(s; nb=nothing, eb=nothing, cb=nothing)
    fi = LK.unz_file_info64()
    len(x) = x === nothing ? UInt(0) : UInt(length(x))
    err = LK.unzGetCurrentFileInfo64(s, fi, nb, len(nb), eb, len(eb), cb, len(cb))
    return (err, fi)
end
_buf(n::Int) = fill(0xee, n)

const _X1 = _xf(0xcafe, UInt8[1, 2, 3])                                   # a foreign extra field, 7 bytes
# the zip64 extra field of the C's order: uncompressed size, compressed size, offset, disk number (4 bytes)
const _Z64 = _xf(
    0x0001,
    vcat(_le(0x100000005, 8), _le(0x100000003, 8), _le(0x100000010, 8), _le(0x10007, 4))
)
const _DDATE = ((2023 - 1980) << 9) | (11 << 5) | 25
const _DTIME = (21 << 11) | (45 << 5) | 21

# E1: flags, method 8, every field distinct, an extra field and a comment; E2: the foreign field then the zip64 field (every 32-bit value is the
# marker) and a comment; E3: plain
_E1() = _cdh(
    _b("one"); extra=_X1, comment=_b("xy"), flag=6, method=8, time=_DTIME, date=_DDATE,
    crc=0x11223344, csize=3, usize=9, disk=2, ifa=1, efa=0x81a40000, offset=0x28
)
_E2() = _cdh(
    _b("Two"); extra=vcat(_X1, _Z64), comment=_b("cmt"), csize=0xffffffff,
    usize=0xffffffff, offset=0xffffffff, disk=0xffff
)
_E3() = _cdh(_b("three"); crc=0x55667788, csize=1, usize=2, offset=0x99)
_walk3() = _cd_archive(vcat(_E1(), _E2(), _E3()), 3)

@testset "unz64local_DosDateToTmuDate (unzip.c 786-796)" begin
    tm = LK.tm_unz()
    LK.unz64local_DosDateToTmuDate(UInt((_DDATE << 16) | _DTIME), tm)
    # year 2023, month 11 -> tm_mon 10 (the C's -1), day 25, 21:45:42
    @test (tm.tm_year, tm.tm_mon, tm.tm_mday, tm.tm_hour, tm.tm_min, tm.tm_sec) ==
        (2023, 10, 25, 21, 45, 42)
    # the zero date: 1980, month field 0 -> -1 (the unsigned wrap cast to int), day 0
    LK.unz64local_DosDateToTmuDate(UInt(0), tm)
    @test (tm.tm_year, tm.tm_mon, tm.tm_mday, tm.tm_hour, tm.tm_min, tm.tm_sec) ==
        (1980, -1, 0, 0, 0, 0)
    # the largest fields: 2107-12-31 23:59:58
    LK.unz64local_DosDateToTmuDate(
        UInt(((127 << 9 | 12 << 5 | 31) << 16) | (23 << 11 | 59 << 5 | 29)), tm
    )
    @test (tm.tm_year, tm.tm_mon, tm.tm_mday, tm.tm_hour, tm.tm_min, tm.tm_sec) ==
        (2107, 11, 31, 23, 59, 58)
end

@testset "unzGetCurrentFileInfo64: the first entry of the plain archive (unzip.c 801-1052)" begin
    s = _open(_plain())
    nb = _buf(16)
    (err, fi) = _getinfo(s; nb=nb)
    @test err == LK.UNZ_OK
    @test fi.version == 20
    @test fi.version_needed == 10
    @test fi.flag == 0
    @test fi.compression_method == 0
    @test fi.dosDate == 0x210000
    @test fi.crc == _CRC
    @test fi.compressed_size == 5
    @test fi.uncompressed_size == 5
    @test fi.size_filename == 5
    @test fi.size_file_extra == 0
    @test fi.size_file_comment == 0
    @test fi.disk_num_start == 0
    @test fi.internal_fa == 0
    @test fi.external_fa == 0
    # the date 0x0021: day 1 (0x21 & 0x1F), month field 1 ((0x21 & 0x1E0) / 0x20), year 1980, time 0: tm_mon = 1 - 1 = 0 (unzip.c 8-bit date)
    @test (fi.tmu_date.tm_year, fi.tmu_date.tm_mon, fi.tmu_date.tm_mday) == (1980, 0, 1)
    @test (fi.tmu_date.tm_hour, fi.tmu_date.tm_min, fi.tmu_date.tm_sec) == (0, 0, 0)
    @test nb[1:5] == _NAME
    @test nb[6] == 0x00                       # the name fits: NUL behind it
    @test nb[7] == 0xee                       # nothing else written
    # a buffer of exactly the name's size: no NUL, the whole name
    nb5 = _buf(5)
    @test _getinfo(s; nb=nb5)[1] == LK.UNZ_OK
    @test nb5 == _NAME
    # a smaller buffer: the first bytes
    nb3 = _buf(3)
    @test _getinfo(s; nb=nb3)[1] == LK.UNZ_OK
    @test nb3 == _b("a.t")
    # a zero-size buffer is not read into
    nb0 = _buf(2)
    err0 = LK.unzGetCurrentFileInfo64(
        s, nothing, nb0, UInt(0), nothing, UInt(0), nothing, UInt(0)
    )
    @test err0 == LK.UNZ_OK
    @test nb0 == _buf(2)
    # no info record, no buffers
    @test LK.unzGetCurrentFileInfo64(
        s, nothing, nothing, UInt(0), nothing, UInt(0), nothing, UInt(0)
    ) == LK.UNZ_OK
    # NULL
    @test LK.unzGetCurrentFileInfo64(
        nothing, nothing, nothing, UInt(0), nothing, UInt(0), nothing, UInt(0)
    ) == LK.UNZ_PARAMERROR
    # an archive behind an sfx stub: the entry is found through byte_before_the_zipfile
    sfx = _open(vcat(fill(UInt8('s'), 7), _plain()))
    @test sfx.current_file_ok == 1
    nbs = _buf(8)
    @test _getinfo(sfx; nb=nbs)[1] == LK.UNZ_OK
    @test nbs[1:5] == _NAME
end

@testset "unzGetCurrentFileInfo64: extra field, comment, zip64 (unzip.c 889-1034)" begin
    s = _open(_walk3())
    @test s.current_file_ok == 1
    # E1 with the three buffers
    nb, eb, cb = _buf(8), _buf(16), _buf(8)
    (err, fi) = _getinfo(s; nb=nb, eb=eb, cb=cb)
    @test err == LK.UNZ_OK
    @test (fi.flag, fi.compression_method) == (6, 8)
    @test fi.crc == 0x11223344
    @test (fi.compressed_size, fi.uncompressed_size) == (3, 9)
    @test (fi.size_filename, fi.size_file_extra, fi.size_file_comment) == (3, 7, 2)
    @test (fi.disk_num_start, fi.internal_fa, fi.external_fa) == (2, 1, 0x81a40000)
    @test fi.dosDate == (_DDATE << 16) | _DTIME
    @test (fi.tmu_date.tm_year, fi.tmu_date.tm_mon, fi.tmu_date.tm_mday) == (2023, 10, 25)
    @test (fi.tmu_date.tm_hour, fi.tmu_date.tm_min, fi.tmu_date.tm_sec) == (21, 45, 42)
    @test nb[1:4] == vcat(_b("one"), 0x00)
    @test eb[1:7] == _X1
    @test eb[8] == 0xee
    @test cb[1:3] == vcat(_b("xy"), 0x00)
    @test s.cur_file_info_internal.offset_curfile == 0x28
    # every combination of the optional buffers reaches the same fields (the seek bookkeeping differs)
    for (n, e, c) in
        ((false, false, true), (false, true, false), (true, false, false),
        (true, true, false),
        (false, true, true), (true, false, true), (false, false, false))
        nb2, eb2, cb2 = _buf(8), _buf(16), _buf(8)
        (err, fi2) = _getinfo(
            s; nb=n ? nb2 : nothing, eb=e ? eb2 : nothing, cb=c ? cb2 : nothing
        )
        @test err == LK.UNZ_OK
        @test fi2.crc == 0x11223344
        n && @test nb2[1:3] == _b("one")
        e && @test eb2[1:7] == _X1
        c && @test cb2[1:2] == _b("xy")
    end
    # exact-size buffers: the extra field and the comment get no NUL
    eb7, cb2 = _buf(7), _buf(2)
    @test _getinfo(s; eb=eb7, cb=cb2)[1] == LK.UNZ_OK
    @test eb7 == _X1
    @test cb2 == _b("xy")
    # a short extra buffer: its first bytes, the comment still right
    eb4, cb8 = _buf(4), _buf(8)
    @test _getinfo(s; eb=eb4, cb=cb8)[1] == LK.UNZ_OK
    @test eb4 == _X1[1:4]
    @test cb8[1:2] == _b("xy")
    # a short comment buffer
    cb1 = _buf(1)
    @test _getinfo(s; cb=cb1)[1] == LK.UNZ_OK
    @test cb1 == _b("x")

    # E2: the zip64 field replaces the three 32-bit markers and the disk number
    @test LK.unzGoToNextFile(s) == LK.UNZ_OK
    nb, eb, cb = _buf(8), _buf(64), _buf(8)
    (err, fi) = _getinfo(s; nb=nb, eb=eb, cb=cb)
    @test err == LK.UNZ_OK
    @test fi.uncompressed_size == 0x100000005
    @test fi.compressed_size == 0x100000003
    @test fi.disk_num_start == 0x10007
    @test (fi.size_filename, fi.size_file_extra, fi.size_file_comment) == (3, 39, 3)
    @test s.cur_file_info_internal.offset_curfile == 0x100000010
    @test nb[1:4] == vcat(_b("Two"), 0x00)
    @test eb[1:39] == vcat(_X1, _Z64)
    @test cb[1:4] == vcat(_b("cmt"), 0x00)
    # without the extra buffer the field is parsed as well, and the comment is still found
    cb = _buf(8)
    (err, fi) = _getinfo(s; cb=cb)
    @test err == LK.UNZ_OK
    @test fi.uncompressed_size == 0x100000005
    @test cb[1:4] == vcat(_b("cmt"), 0x00)

    # only the uncompressed size is a marker: the zip64 field holds that one value, nothing else changes
    one = _cdh(
        _b("p"); extra=_xf(1, _le(0x100000007, 8)), usize=0xffffffff, csize=4, offset=0x30,
        disk=3
    )
    sp = _open(_cd_archive(one, 1))
    (err, fi) = _getinfo(sp)
    @test err == LK.UNZ_OK
    @test fi.uncompressed_size == 0x100000007
    @test fi.compressed_size == 4
    @test fi.disk_num_start == 3
    @test sp.cur_file_info_internal.offset_curfile == 0x30
    # only the compressed size and the offset
    two = _cdh(
        _b("q"); extra=_xf(1, vcat(_le(0x200000001, 8), _le(0x200000002, 8))),
        csize=0xffffffff, offset=0xffffffff, usize=6
    )
    sq = _open(_cd_archive(two, 1))
    (err, fi) = _getinfo(sq)
    @test err == LK.UNZ_OK
    @test fi.uncompressed_size == 6
    @test fi.compressed_size == 0x200000001
    @test sq.cur_file_info_internal.offset_curfile == 0x200000002
end

# a source whose seek fails, over the memory region
struct _BadSeekSource <: LK.ZipSource{LK.ZMemStream} end
LK.zio_read(::_BadSeekSource, m::LK.ZMemStream, buf::Vector{UInt8}, size::UInt)::UInt =
    LK.zio_read(LK.ZMemSource(), m, buf, size)
LK.zio_error(::_BadSeekSource, ::LK.ZMemStream)::Int = 0
LK.zio_seek(::_BadSeekSource, ::LK.ZMemStream, ::UInt64, ::Int)::Int = -1
LK.zio_seek(::_ErrSource, ::LK.ZMemStream, ::UInt64, ::Int)::Int = 0

@testset "unzGetCurrentFileInfo64 error paths (unzip.c 826-1034)" begin
    # a wrong magic: UNZ_BADZIPFILE, the caller's records untouched, the usable flag false
    bad = _plain()
    bad[_ENTRY_LEN + 1] = 0x00                       # the central header's first byte
    sb = _open(bad)
    @test sb.current_file_ok == 0
    fi = LK.unz_file_info64()
    fi.version = 99
    inner = LK.unz_file_info64_internal(77)
    @test LK.unz64local_GetCurrentFileInfoInternal(
        sb, fi, inner, nothing, UInt(0), nothing, UInt(0), nothing, UInt(0)
    ) == LK.UNZ_BADZIPFILE
    @test fi.version == 99
    @test inner.offset_curfile == 77
    @test LK.unzGetCurrentFileInfo64(
        sb, fi, nothing, UInt(0), nothing, UInt(0), nothing, UInt(0)
    ) == LK.UNZ_BADZIPFILE
    @test LK.unzGoToNextFile(sb) == LK.UNZ_END_OF_LIST_OF_FILE
    # the same call on a good archive fills both records
    sg = _open(_plain())
    fi = LK.unz_file_info64()
    inner = LK.unz_file_info64_internal(77)
    fi.version = 99
    @test LK.unz64local_GetCurrentFileInfoInternal(
        sg, fi, inner, nothing, UInt(0), nothing, UInt(0), nothing, UInt(0)
    ) == LK.UNZ_OK
    @test fi.version == 20
    @test inner.offset_curfile == 0
    # a read error in every field: UNZ_ERRNO
    se = LK.unz64_s(LK.ZFilefunc64_32(_ErrSource()), Cint(1), _mem(UInt8[]))
    @test LK.unz64local_GetCurrentFileInfoInternal(
        se, nothing, nothing, nothing, UInt(0), nothing, UInt(0), nothing, UInt(0)
    ) == LK.UNZ_ERRNO
    # the central header at the very end of the file: the short magic read is not an error (UNZ_EOF is 0), the magic is 0: BADZIPFILE
    sg.pos_in_central_dir = length(_plain()) - 2
    @test LK.unz64local_GetCurrentFileInfoInternal(
        sg, nothing, nothing, nothing, UInt(0), nothing, UInt(0), nothing, UInt(0)
    ) == LK.UNZ_BADZIPFILE
    # a failing seek: UNZ_ERRNO although the bytes behind it are the right ones
    sk = LK.unz64_s(LK.ZFilefunc64_32(_BadSeekSource()), Cint(1), _mem(_plain()))
    sk.pos_in_central_dir = _ENTRY_LEN
    @test LK.unz64local_GetCurrentFileInfoInternal(
        sk, nothing, nothing, nothing, UInt(0), nothing, UInt(0), nothing, UInt(0)
    ) == LK.UNZ_ERRNO
end

@testset "unzGoToNextFile walks the central directory (unzip.c 1115-1136)" begin
    @test LK.unzGoToNextFile(nothing) == LK.UNZ_PARAMERROR
    s = _open(_walk3())
    @test (s.num_file, s.current_file_ok) == (0, 1)
    @test s.pos_in_central_dir == 0
    @test s.cur_file_info.size_filename == 3
    # E1 has name 3, extra 7, comment 2: the next header is 46 + 12 bytes on
    @test LK.unzGoToNextFile(s) == LK.UNZ_OK
    @test (s.num_file, s.current_file_ok) == (1, 1)
    @test s.pos_in_central_dir == 46 + 3 + 7 + 2
    @test s.cur_file_info.size_filename == 3
    @test s.cur_file_info.size_file_extra == 39
    @test s.cur_file_info.size_file_comment == 3
    @test LK.unzGoToNextFile(s) == LK.UNZ_OK
    @test s.num_file == 2
    @test s.pos_in_central_dir == 46 + 12 + 46 + 3 + 39 + 3
    @test s.cur_file_info.size_filename == 5
    @test s.cur_file_info.crc == 0x55667788
    @test s.cur_file_info_internal.offset_curfile == 0x99
    # the last file: the end of the list, the state stays
    pos = s.pos_in_central_dir
    @test LK.unzGoToNextFile(s) == LK.UNZ_END_OF_LIST_OF_FILE
    @test s.num_file == 2
    @test s.pos_in_central_dir == pos
    @test s.current_file_ok == 1
    # GoToFirstFile starts over
    @test LK.unzGoToFirstFile(s) == LK.UNZ_OK
    @test (s.num_file, s.pos_in_central_dir, s.cur_file_info.crc) == (0, 0, 0x11223344)
    # an unusable current file ends the walk before any read
    s.current_file_ok = 0
    @test LK.unzGoToNextFile(s) == LK.UNZ_END_OF_LIST_OF_FILE
    @test s.num_file == 0
    # 0xffff entries declared (the overflow hack): the count is not compared, the walk runs into the end record
    h = _open(_cd_archive(vcat(_E1(), _E3()), 0xffff))
    @test h.gi.number_entry == 0xffff
    @test LK.unzGoToNextFile(h) == LK.UNZ_OK
    @test h.cur_file_info.size_filename == 5
    @test LK.unzGoToNextFile(h) == LK.UNZ_BADZIPFILE
    @test h.current_file_ok == 0
    @test LK.unzGoToNextFile(h) == LK.UNZ_END_OF_LIST_OF_FILE
    # the next entry's flag follows the answer
    g = _open(_walk3())
    @test LK.unzGoToNextFile(g) == LK.UNZ_OK
    @test g.current_file_ok == 1
end

@testset "unzLocateFile (unzip.c 1147-1201)" begin
    @test LK.unzLocateFile(nothing, _b("one"), 1) == LK.UNZ_PARAMERROR
    s = _open(_walk3())
    @test LK.unzLocateFile(s, _b("three"), 1) == LK.UNZ_OK
    @test s.num_file == 2
    @test s.cur_file_info.size_filename == 5
    @test s.cur_file_info_internal.offset_curfile == 0x99
    @test LK.unzLocateFile(s, _b("one"), 1) == LK.UNZ_OK
    @test s.num_file == 0
    @test s.cur_file_info.crc == 0x11223344
    # case: 1 = sensitive, 2 = insensitive, 0 = the platform default (sensitive)
    @test LK.unzLocateFile(s, _b("TWO"), 2) == LK.UNZ_OK
    @test s.num_file == 1
    @test s.cur_file_info.size_file_comment == 3
    @test LK.unzLocateFile(s, _b("two"), 1) == LK.UNZ_END_OF_LIST_OF_FILE
    @test LK.unzLocateFile(s, _b("two"), 0) == LK.UNZ_END_OF_LIST_OF_FILE
    @test LK.unzLocateFile(s, _b("Two"), 0) == LK.UNZ_OK
    # a miss restores the state of the current file: here E2 stays current
    @test LK.unzLocateFile(s, _b("Two"), 1) == LK.UNZ_OK
    pos, num = s.pos_in_central_dir, s.num_file
    @test LK.unzLocateFile(s, _b("none"), 1) == LK.UNZ_END_OF_LIST_OF_FILE
    @test (s.num_file, s.pos_in_central_dir) == (num, pos)
    @test s.cur_file_info.size_filename == 3
    @test s.cur_file_info.size_file_extra == 39
    @test s.cur_file_info.uncompressed_size == 0x100000005
    @test s.cur_file_info_internal.offset_curfile == 0x100000010
    @test s.current_file_ok == 1
    # a miss from the first file
    @test LK.unzGoToFirstFile(s) == LK.UNZ_OK
    @test LK.unzLocateFile(s, _b("zzz"), 1) == LK.UNZ_END_OF_LIST_OF_FILE
    @test (s.num_file, s.pos_in_central_dir) == (0, 0)
    @test s.cur_file_info.crc == 0x11223344
    @test s.cur_file_info.size_filename == 3
    @test s.cur_file_info_internal.offset_curfile == 0x28
    # a prefix is not a match
    @test LK.unzLocateFile(s, _b("thre"), 1) == LK.UNZ_END_OF_LIST_OF_FILE
    @test LK.unzLocateFile(s, _b("threee"), 1) == LK.UNZ_END_OF_LIST_OF_FILE
    # a name of 256 bytes or more: UNZ_PARAMERROR, 255 is searched
    @test LK.unzLocateFile(s, fill(UInt8('x'), 256), 1) == LK.UNZ_PARAMERROR
    @test LK.unzLocateFile(s, fill(UInt8('x'), 255), 1) == LK.UNZ_END_OF_LIST_OF_FILE
    # no usable current file: the end of the list without a search
    s.current_file_ok = 0
    @test LK.unzLocateFile(s, _b("one"), 1) == LK.UNZ_END_OF_LIST_OF_FILE
    @test s.num_file == 0
    # an entry whose name is 255 bytes is found by that name (the buffer holds 256)
    long = fill(UInt8('y'), 255)
    sl = _open(_cd_archive(_cdh(long), 1))
    @test LK.unzLocateFile(sl, long, 1) == LK.UNZ_OK
    # the plain archive: a.txt
    sp = _open(_plain())
    @test LK.unzLocateFile(sp, _NAME, 1) == LK.UNZ_OK
    @test LK.unzLocateFile(sp, _b("A.TXT"), 2) == LK.UNZ_OK
    @test LK.unzLocateFile(sp, _b("A.TXT"), 1) == LK.UNZ_END_OF_LIST_OF_FILE
end

@testset "unzCloseCurrentFile (unzip.c 1904-1942)" begin
    @test LK.unzCloseCurrentFile(nothing) == LK.UNZ_PARAMERROR
    s = _open(_plain())
    # no entry open
    @test LK.unzCloseCurrentFile(s) == LK.UNZ_PARAMERROR
    ff = s.z_filefunc
    function reader(; crc=0, wait=0, restu=0, raw=0, init=0, strm=C_NULL)
        return LK.file_in_zip64_read_info_s{LK.ZMemStream, LK.ZMemSource}(
            UInt8[1, 2, 3], strm, 0, init, 0, 0, 0, 0, crc, wait, 0, restu, ff,
            s.filestream,
            0, 0, Cint(raw)
        )
    end
    # all read, the CRC matches: UNZ_OK; the entry is released
    rd = reader(; crc=0x1234, wait=0x1234)
    s.pfile_in_zip_read = rd
    @test LK.unzCloseCurrentFile(s) == LK.UNZ_OK
    @test s.pfile_in_zip_read === nothing
    @test isempty(rd.read_buffer)
    @test rd.stream_initialised == 0
    # all read, the CRC differs: UNZ_CRCERROR, the entry is released all the same
    rd = reader(; crc=0x1234, wait=0x1235)
    s.pfile_in_zip_read = rd
    @test LK.unzCloseCurrentFile(s) == LK.UNZ_CRCERROR
    @test s.pfile_in_zip_read === nothing
    # not all read: the CRC is not compared
    rd = reader(; crc=0x1234, wait=0x1235, restu=1)
    s.pfile_in_zip_read = rd
    @test LK.unzCloseCurrentFile(s) == LK.UNZ_OK
    @test s.pfile_in_zip_read === nothing
    # raw: the CRC is not compared
    rd = reader(; crc=0x1234, wait=0x1235, raw=1)
    s.pfile_in_zip_read = rd
    @test LK.unzCloseCurrentFile(s) == LK.UNZ_OK
    # a running inflater is ended: the record is released (the pointer is cleared), the flag reset
    strm = LK.z_stream_alloc()
    @test LK.zlib_inflate_init2!(strm, Cint(-LK.MAX_WBITS)) == LK.Z_OK
    rd = reader(; init=LK.Z_DEFLATED, strm=strm)
    s.pfile_in_zip_read = rd
    @test LK.unzCloseCurrentFile(s) == LK.UNZ_OK
    @test rd.stream_initialised == 0
    @test rd.stream == C_NULL
    @test s.pfile_in_zip_read === nothing
    # closed twice: the second close has no entry
    @test LK.unzCloseCurrentFile(s) == LK.UNZ_PARAMERROR
    # unzClose closes an open entry first and does not report its CRC error
    rd = reader(; crc=1, wait=2)
    s.pfile_in_zip_read = rd
    @test LK.unzClose(s) == LK.UNZ_OK
    @test s.pfile_in_zip_read === nothing
    @test isempty(rd.read_buffer)
end

# ── ZIP1-2c: the local header check and unzOpenCurrentFile3 ──────────────────────────────────────────────────────────────────

# a local file header (30 bytes) + name + extra + data; every field a keyword
_lh(
    name::Vector{UInt8}; flag=0, method=0, time=0, date=0x21, crc=_CRC, csize=5, usize=5,
    extra=UInt8[], magic=0x04034b50, data=_DATA
) = vcat(
    _le(magic, 4), _le(10, 2), _le(flag, 2), _le(method, 2), _le(time, 2), _le(date, 2),
    _le(crc, 4), _le(csize, 4), _le(usize, 4), _le(length(name), 2),
    _le(length(extra), 2),
    name, extra, data
)

# an archive of one local entry, its central entry and an end record; `prefix` bytes in front of it (a self-extracting archive)
function _arch1(loc::Vector{UInt8}, cd::Vector{UInt8}; prefix=UInt8[])
    return vcat(prefix, loc, cd, _eocd(; size=length(cd), offset=length(loc)))
end

# the raw deflate stream of `data`, made by zlib through src/zlib4pl.jl (deflateInit2 with -MAX_WBITS, Z_FINISH)
function _rawdeflate(data::Vector{UInt8})::Vector{UInt8}
    strm = LK.z_stream_alloc()
    rc = LK.zlib_deflate_init2!(
        strm, Cint(-1), LK.Z_DEFLATED, Cint(-LK.MAX_WBITS), Cint(8), Cint(0)
    )
    @assert rc == LK.Z_OK
    out = Vector{UInt8}(undef, length(data) + 64 + div(length(data), 50))
    n = 0
    GC.@preserve data out begin
        LK.z_stream_set_next_in!(strm, pointer(data))
        LK.z_stream_set_avail_in!(strm, UInt32(length(data)))
        LK.z_stream_set_next_out!(strm, pointer(out))
        LK.z_stream_set_avail_out!(strm, UInt32(length(out)))
        @assert LK.zlib_deflate!(strm, LK.Z_FINISH) == LK.Z_STREAM_END
        n = Int(unsafe_load(Ptr{UInt}(strm + LK.Z_STREAM_OFF_TOTAL_OUT)))
    end
    LK.zlib_deflate_end!(strm)
    LK.z_stream_free(strm)
    return out[1:n]
end

const _DD = Vector{UInt8}(repeat("hello world ", 20))          # 240 bytes, compresses well
const _DDCRC = _crc32_ref(_DD)
_DDC() = _rawdeflate(_DD)
# a deflate archive: method 8 in both headers
_defl_arch(; kw...) = _arch1(
    _lh(_NAME; method=8, crc=_DDCRC, csize=length(_DDC()), usize=length(_DD), data=_DDC()),
    _cdh(_NAME; method=8, crc=_DDCRC, csize=length(_DDC()), usize=length(_DD)); kw...
)

_coh(bytes) = LK.unz64local_CheckCurrentFileCoherencyHeader(_open(bytes))

@testset "unz64local_CheckCurrentFileCoherencyHeader (unzip.c 1291-1371)" begin
    # the plain entry: UNZ_OK, the name (5) + extra (0) of the local header, the extra field at 30 + 5, its size 0
    @test _coh(_plain()) == (LK.UNZ_OK, Cuint(5), UInt64(35), Cuint(0))
    # a local extra field (the central header has none: the two may differ): sizes 5 + 7, offset 35, size 7
    a = _arch1(_lh(_NAME; extra=_X1), _cdh(_NAME))
    @test _coh(a) == (LK.UNZ_OK, Cuint(12), UInt64(35), Cuint(7))
    # a self-extracting prefix: the header is found behind it, the offset is relative to the archive
    a = _arch1(_lh(_NAME), _cdh(_NAME); prefix=fill(0x00, 7))
    s = _open(a)
    @test s.byte_before_the_zipfile == 7
    @test LK.unz64local_CheckCurrentFileCoherencyHeader(s) ==
        (LK.UNZ_OK, Cuint(5), UInt64(35), Cuint(0))
    # the entry's offset is followed: a header at the wrong place has the wrong magic
    s = _open(_plain())
    s.cur_file_info_internal.offset_curfile = 1
    @test LK.unz64local_CheckCurrentFileCoherencyHeader(s)[1] == LK.UNZ_BADZIPFILE
    # the magic
    @test _coh(_arch1(_lh(_NAME; magic=0x04034b51), _cdh(_NAME)))[1] == LK.UNZ_BADZIPFILE
    # the method of the local header must be the central one
    @test _coh(_arch1(_lh(_NAME; method=8), _cdh(_NAME)))[1] == LK.UNZ_BADZIPFILE
    @test _coh(_arch1(_lh(_NAME), _cdh(_NAME; method=8)))[1] == LK.UNZ_BADZIPFILE
    # the methods stored (0), bzip2 (12) and deflate (8) are known, 99 is not
    @test _coh(_arch1(_lh(_NAME; method=8), _cdh(_NAME; method=8)))[1] == LK.UNZ_OK
    @test _coh(_arch1(_lh(_NAME; method=12), _cdh(_NAME; method=12)))[1] == LK.UNZ_OK
    @test _coh(_arch1(_lh(_NAME; method=99), _cdh(_NAME; method=99)))[1] ==
        LK.UNZ_BADZIPFILE
    # the crc, the compressed size and the uncompressed size must be the central ones, unless bit 3 of the local flags says they follow the data
    @test _coh(_arch1(_lh(_NAME; crc=1), _cdh(_NAME)))[1] == LK.UNZ_BADZIPFILE
    @test _coh(_arch1(_lh(_NAME; csize=4), _cdh(_NAME)))[1] == LK.UNZ_BADZIPFILE
    @test _coh(_arch1(_lh(_NAME; usize=4), _cdh(_NAME)))[1] == LK.UNZ_BADZIPFILE
    @test _coh(_arch1(_lh(_NAME; flag=8, crc=0, csize=0, usize=0), _cdh(_NAME)))[1] ==
        LK.UNZ_OK
    @test _coh(_arch1(_lh(_NAME; flag=8, crc=1), _cdh(_NAME)))[1] == LK.UNZ_OK
    @test _coh(_arch1(_lh(_NAME; flag=8, csize=4), _cdh(_NAME)))[1] == LK.UNZ_OK
    @test _coh(_arch1(_lh(_NAME; flag=8, usize=4), _cdh(_NAME)))[1] == LK.UNZ_OK
    @test _coh(_arch1(_lh(_NAME; flag=1, crc=1), _cdh(_NAME)))[1] == LK.UNZ_BADZIPFILE
    # the 0xFFFFFFFF marker of a zip64 local header is accepted for each size
    @test _coh(_arch1(_lh(_NAME; csize=0xffffffff), _cdh(_NAME)))[1] == LK.UNZ_OK
    @test _coh(_arch1(_lh(_NAME; usize=0xffffffff), _cdh(_NAME)))[1] == LK.UNZ_OK
    # the name length: refused, and the sizes are still computed (the C adds them before it returns): 4 + 0, offset 30 + 4
    @test _coh(_arch1(_lh(_b("a.tx"); data=_DATA), _cdh(_NAME))) ==
        (LK.UNZ_BADZIPFILE, Cuint(4), UInt64(34), Cuint(0))
    # a failing seek: UNZ_ERRNO and the sizes zero
    sk = LK.unz64_s(LK.ZFilefunc64_32(_BadSeekSource()), Cint(1), _mem(_plain()))
    @test LK.unz64local_CheckCurrentFileCoherencyHeader(sk) ==
        (LK.UNZ_ERRNO, Cuint(0), UInt64(0), Cuint(0))
    # a read error in every field: UNZ_ERRNO, the extra field offset 0 + 30 + 0
    se = LK.unz64_s(LK.ZFilefunc64_32(_ErrSource()), Cint(1), _mem(UInt8[]))
    @test LK.unz64local_CheckCurrentFileCoherencyHeader(se) ==
        (LK.UNZ_ERRNO, Cuint(0), UInt64(30), Cuint(0))
end

@testset "unzOpenCurrentFile3 on a stored entry (unzip.c 1377-1545)" begin
    ro(s) = s.pfile_in_zip_read
    # no archive, a password (NOUNCRYPT), no usable entry
    @test LK.unzOpenCurrentFile3(nothing, nothing, nothing, Cint(0), nothing) ==
        LK.UNZ_PARAMERROR
    @test LK.unzOpenCurrentFile(nothing) == LK.UNZ_PARAMERROR
    s = _open(_plain())
    @test s.current_file_ok == 1
    @test LK.unzOpenCurrentFile3(s, nothing, nothing, Cint(0), _b("pw")) ==
        LK.UNZ_PARAMERROR
    @test ro(s) === nothing
    s.current_file_ok = 0
    @test LK.unzOpenCurrentFile(s) == LK.UNZ_PARAMERROR
    @test ro(s) === nothing
    s.current_file_ok = 1
    # the open entry, with method and level
    method = Ref(Cint(-1))
    level = Ref(Cint(-1))
    s.encrypted = 1
    @test LK.unzOpenCurrentFile3(s, method, level, Cint(0), nothing) == LK.UNZ_OK
    @test method[] == 0
    @test level[] == 6
    @test s.encrypted == 0
    rd = ro(s)
    @test rd !== nothing
    @test length(rd.read_buffer) == LK.UNZ_BUFSIZE
    @test rd.stream != C_NULL
    @test rd.stream_initialised == 0
    @test rd.raw == 0
    @test rd.compression_method == 0
    @test rd.pos_in_zipfile == 35
    @test rd.offset_local_extrafield == 35
    @test rd.size_local_extrafield == 0
    @test rd.pos_local_extrafield == 0
    @test rd.total_out_64 == 0
    @test rd.crc32 == 0
    @test rd.crc32_wait == _CRC
    @test rd.rest_read_compressed == 5
    @test rd.rest_read_uncompressed == 5
    @test rd.byte_before_the_zipfile == 0
    @test rd.filestream === s.filestream
    @test unsafe_load(Ptr{Cuint}(rd.stream + LK.Z_STREAM_OFF_AVAIL_IN)) == 0
    @test unsafe_load(Ptr{UInt}(rd.stream + LK.Z_STREAM_OFF_TOTAL_OUT)) == 0
    # a second open without a close closes the first entry (the C's `unzCloseCurrentFile`) and opens a new record
    @test LK.unzOpenCurrentFile(s) == LK.UNZ_OK
    rd2 = ro(s)
    @test rd2 !== rd
    @test isempty(rd.read_buffer)
    @test rd.stream == C_NULL
    @test rd2.stream != C_NULL
    # a failing coherency check: the first entry is closed all the same, nothing is open, UNZ_BADZIPFILE
    s.cur_file_info.crc = 1
    @test LK.unzOpenCurrentFile(s) == LK.UNZ_BADZIPFILE
    @test ro(s) === nothing
    @test isempty(rd2.read_buffer)
    @test LK.unzClose(s) == LK.UNZ_OK
    # raw: the flag is kept for a stored entry
    s = _open(_plain())
    @test LK.unzOpenCurrentFile3(s, nothing, nothing, Cint(1), nothing) == LK.UNZ_OK
    @test ro(s).raw == 1
    @test ro(s).stream_initialised == 0
    @test LK.unzCloseCurrentFile(s) == LK.UNZ_OK
    # the local extra field moves the data: 30 + 5 + 7
    s = _open(_arch1(_lh(_NAME; extra=_X1), _cdh(_NAME)))
    @test LK.unzOpenCurrentFile(s) == LK.UNZ_OK
    @test ro(s).pos_in_zipfile == 42
    @test ro(s).offset_local_extrafield == 35
    @test ro(s).size_local_extrafield == 7
    @test LK.unzClose(s) == LK.UNZ_OK
    # a self-extracting prefix is carried into the record
    s = _open(_arch1(_lh(_NAME), _cdh(_NAME); prefix=fill(0x00, 7)))
    @test LK.unzOpenCurrentFile(s) == LK.UNZ_OK
    @test ro(s).byte_before_the_zipfile == 7
    @test ro(s).pos_in_zipfile == 35
    @test LK.unzClose(s) == LK.UNZ_OK
    # the level from the central flags (bits 1 and 2): 0 -> 6, 2 -> 9, 4 -> 2, 6 -> 1; the other bits are not read
    for (flag, want) in ((0, 6), (2, 9), (4, 2), (6, 1), (8, 6), (1, 6), (0x0f, 1))
        sl = _open(_arch1(_lh(_NAME), _cdh(_NAME; flag=flag)))
        lv = Ref(Cint(-1))
        @test LK.unzOpenCurrentFile3(sl, nothing, lv, Cint(0), nothing) == LK.UNZ_OK
        @test lv[] == want
    end
    # the unknown method 99 (both headers agree): refused by the coherency check
    s = _open(_arch1(_lh(_NAME; method=99), _cdh(_NAME; method=99)))
    @test LK.unzOpenCurrentFile(s) == LK.UNZ_BADZIPFILE
    @test ro(s) === nothing
    # bzip2 (12) is read raw without HAVE_BZIP2, whatever `raw` says, and reports its method
    for raw in (0, 1)
        sb = _open(_arch1(_lh(_NAME; method=12), _cdh(_NAME; method=12)))
        m = Ref(Cint(-1))
        @test LK.unzOpenCurrentFile3(sb, m, nothing, Cint(raw), nothing) == LK.UNZ_OK
        @test m[] == 12
        @test ro(sb).raw == 1
        @test ro(sb).stream_initialised == 0
        @test ro(sb).compression_method == 12
        @test LK.unzClose(sb) == LK.UNZ_OK
    end
end

@testset "unzOpenCurrentFile3 on a deflate entry (unzip.c 1377-1545)" begin
    D, DC = _DD, _DDC()
    # the stored bytes are what zlib made: a real deflate stream, shorter than the data
    @test length(DC) < length(D)
    s = _open(_defl_arch())
    @test s.current_file_ok == 1
    m = Ref(Cint(-1))
    @test LK.unzOpenCurrentFile3(s, m, nothing, Cint(0), nothing) == LK.UNZ_OK
    @test m[] == 8
    rd = s.pfile_in_zip_read
    @test rd.stream_initialised == LK.Z_DEFLATED
    @test rd.raw == 0
    @test rd.compression_method == 8
    @test rd.rest_read_compressed == length(DC)
    @test rd.rest_read_uncompressed == length(D)
    @test rd.crc32_wait == _DDCRC
    @test rd.crc32 == 0
    @test rd.pos_in_zipfile == 35
    # the inflater is raw (no zlib header): it inflates the stored bytes to the data
    out = Vector{UInt8}(undef, 300)
    rc = 0
    GC.@preserve DC out begin
        LK.z_stream_set_next_in!(rd.stream, pointer(DC))
        LK.z_stream_set_avail_in!(rd.stream, UInt32(length(DC)))
        LK.z_stream_set_next_out!(rd.stream, pointer(out))
        LK.z_stream_set_avail_out!(rd.stream, UInt32(length(out)))
        rc = LK.zlib_inflate!(rd.stream, LK.Z_NO_FLUSH)
    end
    @test rc in (LK.Z_OK, LK.Z_STREAM_END)
    @test unsafe_load(Ptr{UInt}(rd.stream + LK.Z_STREAM_OFF_TOTAL_OUT)) == length(D)
    @test out[1:length(D)] == D
    # closing before the data was all read: no CRC comparison, the inflater is ended
    @test LK.unzCloseCurrentFile(s) == LK.UNZ_OK
    @test rd.stream == C_NULL
    # raw: no inflater, the compressed bytes are what is read; the method is still 8
    m = Ref(Cint(-1))
    @test LK.unzOpenCurrentFile3(s, m, nothing, Cint(1), nothing) == LK.UNZ_OK
    @test m[] == 8
    @test s.pfile_in_zip_read.raw == 1
    @test s.pfile_in_zip_read.stream_initialised == 0
    @test s.pfile_in_zip_read.rest_read_compressed == length(DC)
    @test LK.unzClose(s) == LK.UNZ_OK
    # the header-less open is `unzOpenCurrentFile`
    s = _open(_defl_arch())
    @test LK.unzOpenCurrentFile(s) == LK.UNZ_OK
    @test s.pfile_in_zip_read.stream_initialised == LK.Z_DEFLATED
    @test LK.unzClose(s) == LK.UNZ_OK
end

# ═══ ZIP1-3b: unzReadCurrentFile, unzGetOffset64, unzSetOffset64 ═════════════════════════════════════════════════════════════

# read the open entry in calls of `chunk` bytes until a call answers 0 or less: (the bytes, the last answer, the size of each answer)
function _readchunks(s, chunk::Int)
    out = UInt8[]
    sizes = Int[]
    buf = Vector{UInt8}(undef, chunk)
    last = Cint(-99)
    for _ in 1:200000
        n = LK.unzReadCurrentFile(s, buf, UInt(chunk))
        last = n
        n <= 0 && break
        push!(sizes, Int(n))
        append!(out, view(buf, 1:Int(n)))
    end
    return (out, last, sizes)
end

# a stored entry of `data` (name a.txt), and a deflate entry of it
function _stored_arch(data::Vector{UInt8}; crc=_crc32_ref(data), usize=length(data))
    n = length(data)
    return _arch1(
        _lh(_NAME; crc=crc, csize=n, usize=usize, data=data),
        _cdh(_NAME; crc=crc, csize=n, usize=usize)
    )
end
function _defl_of(
    data::Vector{UInt8}; crc=_crc32_ref(data), usize=length(data), z=_rawdeflate(data)
)
    return _arch1(
        _lh(_NAME; method=8, crc=crc, csize=length(z), usize=usize, data=z),
        _cdh(_NAME; method=8, crc=crc, csize=length(z), usize=usize)
    )
end
# `n` bytes of a linear congruential generator: they do not compress
function _rnd(n::Int)
    x = UInt32(12345)
    out = UInt8[]
    for _ in 1:n
        x = x * UInt32(1664525) + UInt32(1013904223)
        push!(out, UInt8(x >> 24))
    end
    return out
end

# an archive handle over `src` with an entry record whose source is `src` (the entry is built by hand: no open went through `src`)
function _errreader(
    src; read_buffer=Vector{UInt8}(undef, LK.UNZ_BUFSIZE), restc=5, restu=5, method=0, raw=0
)
    e = LK.unz64_s(LK.ZFilefunc64_32(src), Cint(1), _mem(_plain()))
    rd = LK.file_in_zip64_read_info_s{LK.ZMemStream, typeof(src)}(
        read_buffer, LK.z_stream_alloc(), 0, 0, 0, 0, 0, 0, 0, 0, restc, restu,
        e.z_filefunc, e.filestream, method, 0, Cint(raw)
    )
    e.pfile_in_zip_read = rd
    return (e, rd)
end
LK.zio_seek(::_ShortSource, ::LK.ZMemStream, ::UInt64, ::Int)::Int = 0

@testset "unzReadCurrentFile on a stored entry (unzip.c 1586-1791)" begin
    buf = Vector{UInt8}(undef, 100)
    # no archive, no entry open
    @test LK.unzReadCurrentFile(nothing, buf, UInt(1)) == LK.UNZ_PARAMERROR
    s = _open(_plain())
    @test LK.unzReadCurrentFile(s, buf, UInt(1)) == LK.UNZ_PARAMERROR
    @test LK.unzOpenCurrentFile(s) == LK.UNZ_OK
    rd = s.pfile_in_zip_read
    # a zero length reads nothing and changes nothing
    @test LK.unzReadCurrentFile(s, buf, UInt(0)) == 0
    @test rd.rest_read_uncompressed == 5
    @test rd.rest_read_compressed == 5
    @test rd.pos_in_zipfile == 35
    # a length beyond the buffer is refused (the C overruns it)
    @test_throws AssertionError LK.unzReadCurrentFile(s, buf, UInt(101))
    # the whole entry in one call asking for more than there is
    fill!(buf, 0xee)
    @test LK.unzReadCurrentFile(s, buf, UInt(100)) == 5
    @test buf[1:5] == _DATA
    @test buf[6] == 0xee
    @test rd.crc32 == _CRC
    @test rd.rest_read_uncompressed == 0
    @test rd.rest_read_compressed == 0
    @test rd.total_out_64 == 5
    @test rd.pos_in_zipfile == 40
    @test LK.z_stream_total_out(rd.stream) == 5
    @test LK.z_stream_avail_in(rd.stream) == 0
    @test LK.z_stream_avail_out(rd.stream) == 0                 # 100 asked, cut to the 5 left, all copied
    # past the end: UNZ_EOF, nothing is added
    @test LK.unzReadCurrentFile(s, buf, UInt(100)) == LK.UNZ_EOF
    @test LK.unzReadCurrentFile(s, buf, UInt(1)) == 0
    @test rd.total_out_64 == 5
    @test rd.crc32 == _CRC
    @test LK.unzCloseCurrentFile(s) == LK.UNZ_OK
    # the entry is gone after the close
    @test LK.unzReadCurrentFile(s, buf, UInt(1)) == LK.UNZ_PARAMERROR
    # chunks of 1, 2 and 5 bytes: every answer is the chunk, the last one the rest
    for (chunk, want) in ((1, fill(1, 5)), (2, [2, 2, 1]), (5, [5]))
        sc = _open(_plain())
        @test LK.unzOpenCurrentFile(sc) == LK.UNZ_OK
        (out, last, sizes) = _readchunks(sc, chunk)
        @test out == _DATA
        @test last == LK.UNZ_EOF
        @test sizes == want
        @test sc.pfile_in_zip_read.crc32 == _CRC
        @test LK.unzCloseCurrentFile(sc) == LK.UNZ_OK
    end
    # 240 bytes: chunks of 1, 7, 240 and 1000
    for chunk in (1, 7, 240, 1000)
        sc = _open(_stored_arch(_DD))
        @test LK.unzOpenCurrentFile(sc) == LK.UNZ_OK
        (out, last, sizes) = _readchunks(sc, chunk)
        @test out == _DD
        @test last == LK.UNZ_EOF
        @test all(<=(chunk), sizes)
        @test all(==(chunk), sizes[1:(end - 1)])
        @test sum(sizes) == 240
        @test sc.pfile_in_zip_read.crc32 == _DDCRC
        @test sc.pfile_in_zip_read.total_out_64 == 240
        @test LK.unzCloseCurrentFile(sc) == LK.UNZ_OK
    end
    # more than one buffer of compressed data: the source is read again in UNZ_BUFSIZE blocks, the last one short
    N = 2 * LK.UNZ_BUFSIZE + 100
    big = UInt8[UInt8((i * 7 + 3) % 251) for i in 0:(N - 1)]
    bcrc = _crc32_ref(big)
    for chunk in (5000, LK.UNZ_BUFSIZE, N, N + 1000)
        sc = _open(_stored_arch(big))
        @test LK.unzOpenCurrentFile(sc) == LK.UNZ_OK
        brd = sc.pfile_in_zip_read
        (out, last, sizes) = _readchunks(sc, chunk)
        @test out == big
        @test last == LK.UNZ_EOF
        @test brd.crc32 == bcrc
        @test brd.pos_in_zipfile == 35 + N
        @test brd.rest_read_compressed == 0
        @test brd.total_out_64 == N
        @test LK.unzCloseCurrentFile(sc) == LK.UNZ_OK
    end
    # the data is found behind a self-extracting prefix and a local extra field
    s = _open(_arch1(_lh(_NAME; extra=_X1), _cdh(_NAME); prefix=fill(0x55, 7)))
    @test LK.unzOpenCurrentFile(s) == LK.UNZ_OK
    @test _readchunks(s, 100)[1] == _DATA
    @test LK.unzClose(s) == LK.UNZ_OK
    # an entry whose uncompressed size is below its compressed size is cut at the uncompressed size (not raw)
    s = _open(_stored_arch(_DATA; usize=3, crc=0))
    @test LK.unzOpenCurrentFile(s) == LK.UNZ_OK
    @test LK.unzReadCurrentFile(s, buf, UInt(100)) == 3
    @test buf[1:3] == _DATA[1:3]
    @test s.pfile_in_zip_read.rest_read_uncompressed == 0
    @test s.pfile_in_zip_read.rest_read_compressed == 0
    @test s.pfile_in_zip_read.crc32 == _crc32_ref(_DATA[1:3])
    @test LK.unzReadCurrentFile(s, buf, UInt(100)) == 0
    @test LK.unzClose(s) == LK.UNZ_OK
    # an entry whose uncompressed size is above its compressed size: the 5 bytes there are, then UNZ_EOF (no input left)
    s = _open(_stored_arch(_DATA; usize=9, crc=0))
    @test LK.unzOpenCurrentFile(s) == LK.UNZ_OK
    @test LK.unzReadCurrentFile(s, buf, UInt(100)) == 5
    @test buf[1:5] == _DATA
    @test s.pfile_in_zip_read.rest_read_uncompressed == 4
    @test LK.unzReadCurrentFile(s, buf, UInt(100)) == LK.UNZ_EOF
    @test s.pfile_in_zip_read.total_out_64 == 5
    @test LK.unzClose(s) == LK.UNZ_OK
    # the CRC is checked at the close, when everything was read
    s = _open(_stored_arch(_DATA; crc=_CRC + 1))
    @test LK.unzOpenCurrentFile(s) == LK.UNZ_OK
    @test LK.unzReadCurrentFile(s, buf, UInt(5)) == 5
    @test s.pfile_in_zip_read.crc32 == _CRC
    @test LK.unzCloseCurrentFile(s) == LK.UNZ_CRCERROR
    s = _open(_stored_arch(_DATA; crc=_CRC + 1))
    @test LK.unzOpenCurrentFile(s) == LK.UNZ_OK
    @test LK.unzReadCurrentFile(s, buf, UInt(4)) == 4
    @test LK.unzCloseCurrentFile(s) == LK.UNZ_OK              # not all read: no comparison
    # an empty entry: UNZ_EOF at once, the CRC of nothing is 0
    s = _open(_stored_arch(UInt8[]))
    @test LK.unzOpenCurrentFile(s) == LK.UNZ_OK
    @test LK.unzReadCurrentFile(s, buf, UInt(10)) == LK.UNZ_EOF
    @test LK.unzCloseCurrentFile(s) == LK.UNZ_OK
end

@testset "unzReadCurrentFile on a deflate entry (unzip.c 1586-1791)" begin
    D, DC = _DD, _DDC()
    buf = Vector{UInt8}(undef, 1000)
    # the whole entry in one call
    s = _open(_defl_arch())
    @test LK.unzOpenCurrentFile(s) == LK.UNZ_OK
    rd = s.pfile_in_zip_read
    fill!(buf, 0xee)
    n = LK.unzReadCurrentFile(s, buf, UInt(1000))
    @test n == 240
    @test buf[1:240] == D
    @test buf[241] == 0xee
    @test rd.crc32 == _DDCRC
    @test rd.total_out_64 == 240
    @test rd.rest_read_uncompressed == 0
    @test rd.rest_read_compressed == 0
    @test rd.pos_in_zipfile == 35 + length(DC)
    @test LK.z_stream_total_out(rd.stream) == 240
    # past the end: UNZ_EOF
    @test LK.unzReadCurrentFile(s, buf, UInt(1000)) == LK.UNZ_EOF
    @test LK.unzReadCurrentFile(s, buf, UInt(1)) == 0
    @test rd.total_out_64 == 240
    @test LK.unzCloseCurrentFile(s) == LK.UNZ_OK
    # chunks of 1, 7, 240 and 1000: every answer is the chunk, the last one the rest
    for chunk in (1, 7, 240, 1000)
        sc = _open(_defl_arch())
        @test LK.unzOpenCurrentFile(sc) == LK.UNZ_OK
        (out, last, sizes) = _readchunks(sc, chunk)
        @test out == D
        @test last == LK.UNZ_EOF
        @test all(<=(chunk), sizes)
        @test all(==(chunk), sizes[1:(end - 1)])
        @test sum(sizes) == 240
        @test sc.pfile_in_zip_read.crc32 == _DDCRC
        @test sc.pfile_in_zip_read.total_out_64 == 240
        @test LK.z_stream_total_out(sc.pfile_in_zip_read.stream) == 240
        @test LK.unzCloseCurrentFile(sc) == LK.UNZ_OK
    end
    # compressed data over several UNZ_BUFSIZE blocks (the bytes do not compress)
    R = _rnd(50000)
    Z = _rawdeflate(R)
    @test length(Z) > 2 * LK.UNZ_BUFSIZE
    for chunk in (4096, 7919, 50000)
        sc = _open(_defl_of(R; z=Z))
        @test LK.unzOpenCurrentFile(sc) == LK.UNZ_OK
        rr = sc.pfile_in_zip_read
        (out, last, sizes) = _readchunks(sc, chunk)
        @test out == R
        @test last == LK.UNZ_EOF
        @test rr.crc32 == _crc32_ref(R)
        @test rr.total_out_64 == 50000
        @test rr.rest_read_compressed == 0
        @test rr.pos_in_zipfile == 35 + length(Z)
        @test LK.unzCloseCurrentFile(sc) == LK.UNZ_OK
    end
    # raw: the compressed bytes are what is read, in one call asking for more, and in chunks of 7
    for chunk in (7, 1000)
        sr = _open(_defl_arch())
        @test LK.unzOpenCurrentFile3(sr, nothing, nothing, Cint(1), nothing) == LK.UNZ_OK
        rrd = sr.pfile_in_zip_read
        (out, last, sizes) = _readchunks(sr, chunk)
        @test out == DC
        @test last == LK.UNZ_EOF
        @test sum(sizes) == length(DC)
        @test all(==(chunk), sizes[1:(end - 1)])
        @test rrd.total_out_64 == length(DC)
        @test rrd.crc32 == _crc32_ref(DC)
        @test rrd.rest_read_compressed == 0
        @test LK.unzCloseCurrentFile(sr) == LK.UNZ_OK         # raw: no CRC comparison
    end
    # an entry whose uncompressed size is below the real one is cut at it
    s = _open(_defl_of(D; usize=100))
    @test LK.unzOpenCurrentFile(s) == LK.UNZ_OK
    @test LK.unzReadCurrentFile(s, buf, UInt(1000)) == 100
    @test buf[1:100] == D[1:100]
    @test s.pfile_in_zip_read.rest_read_uncompressed == 0
    @test LK.unzReadCurrentFile(s, buf, UInt(1000)) == 0
    @test LK.unzClose(s) == LK.UNZ_OK
    # the CRC is checked at the close
    s = _open(_defl_of(D; crc=_DDCRC + 1))
    @test LK.unzOpenCurrentFile(s) == LK.UNZ_OK
    @test LK.unzReadCurrentFile(s, buf, UInt(1000)) == 240
    @test LK.unzCloseCurrentFile(s) == LK.UNZ_CRCERROR
    # a reserved block type (BFINAL 1, BTYPE 11: RFC 1951 3.2.3) is zlib's Z_DATA_ERROR, answered as it is
    s = _open(
        _arch1(
            _lh(_NAME; method=8, csize=5, usize=10, crc=0, data=UInt8[0x07, 0, 0, 0, 0]),
            _cdh(_NAME; method=8, csize=5, usize=10, crc=0)
        )
    )
    @test LK.unzOpenCurrentFile(s) == LK.UNZ_OK
    @test LK.unzReadCurrentFile(s, buf, UInt(10)) == LK.Z_DATA_ERROR
    @test LK.unzClose(s) == LK.UNZ_OK
    # half of the compressed bytes: the inflater runs out of input before the data is complete (no progress: Z_BUF_ERROR)
    half = DC[1:div(length(DC), 2)]
    s = _open(_defl_of(D; z=half))
    @test LK.unzOpenCurrentFile(s) == LK.UNZ_OK
    @test LK.unzReadCurrentFile(s, buf, UInt(1000)) == LK.Z_BUF_ERROR
    hrd = s.pfile_in_zip_read
    @test hrd.total_out_64 == LK.z_stream_total_out(hrd.stream)     # what was inflated is counted, the failed call added nothing
    @test hrd.total_out_64 < 240
    @test hrd.rest_read_uncompressed == 240 - hrd.total_out_64
    @test hrd.crc32 == _crc32_ref(D[1:Int(hrd.total_out_64)])
    @test LK.unzClose(s) == LK.UNZ_OK
end

@testset "unzReadCurrentFile error paths (unzip.c 1586-1650)" begin
    buf = Vector{UInt8}(undef, 100)
    # the entry's buffer is gone: the end of the list answer, whatever the length
    (e, rd) = _errreader(_ErrSource(); read_buffer=UInt8[])
    @test LK.unzReadCurrentFile(e, buf, UInt(5)) == LK.UNZ_END_OF_LIST_OF_FILE
    @test LK.unzReadCurrentFile(e, buf, UInt(0)) == LK.UNZ_END_OF_LIST_OF_FILE
    LK.z_stream_free(rd.stream)
    # a source that cannot seek, one that reads nothing, one that reads short: UNZ_ERRNO, the position not advanced
    for src in (_BadSeekSource(), _ErrSource(), _ShortSource())
        (e, rd) = _errreader(src)
        @test LK.unzReadCurrentFile(e, buf, UInt(5)) == LK.UNZ_ERRNO
        @test rd.pos_in_zipfile == 0
        @test rd.rest_read_compressed == 5
        @test rd.total_out_64 == 0
        @test LK.unzCloseCurrentFile(e) == LK.UNZ_OK
    end
    # a stored entry with compressed bytes left but no uncompressed ones asked: nothing is read from the source
    (e, rd) = _errreader(_ErrSource(); restu=0)
    @test LK.unzReadCurrentFile(e, buf, UInt(5)) == 0
    @test LK.unzCloseCurrentFile(e) == LK.UNZ_OK
    # a stored entry with no compressed bytes left and no input: UNZ_EOF at once
    (e, rd) = _errreader(_ErrSource(); restc=0)
    @test LK.unzReadCurrentFile(e, buf, UInt(5)) == LK.UNZ_EOF
    @test LK.unzCloseCurrentFile(e) == LK.UNZ_OK
end

# a two-entry archive: the entries, their central headers and the end record
function _two()
    n1, n2 = _b("one.txt"), _b("two.txt")
    d1, d2 = _b("first"), _b("second!")
    l1 = _lh(n1; crc=_crc32_ref(d1), csize=5, usize=5, data=d1)
    l2 = _lh(n2; crc=_crc32_ref(d2), csize=7, usize=7, data=d2)
    c1 = _cdh(n1; crc=_crc32_ref(d1), csize=5, usize=5, offset=0)
    c2 = _cdh(n2; crc=_crc32_ref(d2), csize=7, usize=7, offset=length(l1))
    eocd = _eocd(;
        here=2, total=2, size=length(c1) + length(c2), offset=length(l1) + length(l2)
    )
    return (
        vcat(l1, l2, c1, c2, eocd), length(l1), length(l1) + length(l2), 46 + length(n1)
    )
end

@testset "unzGetOffset64, unzSetOffset64 (unzip.c 1977-2015)" begin
    (bytes, l1len, cdpos, step) = _two()
    @test l1len == 42
    @test cdpos == 86
    @test step == 53
    @test LK.unzGetOffset64(nothing) == 0
    @test LK.unzSetOffset64(nothing, UInt64(5)) == LK.UNZ_PARAMERROR
    s = _open(bytes)
    # the first entry's header is where the central directory starts, the second one a header further
    o1 = LK.unzGetOffset64(s)
    @test o1 == cdpos
    @test LK.unzGoToNextFile(s) == LK.UNZ_OK
    o2 = LK.unzGetOffset64(s)
    @test o2 == cdpos + step
    # at the last entry the walk stops and the offset stays
    @test LK.unzGoToNextFile(s) == LK.UNZ_END_OF_LIST_OF_FILE
    @test LK.unzGetOffset64(s) == o2
    # back to the first entry
    @test LK.unzSetOffset64(s, o1) == LK.UNZ_OK
    @test s.current_file_ok == 1
    @test s.pos_in_central_dir == o1
    @test s.cur_file_info.size_filename == 7
    @test s.cur_file_info_internal.offset_curfile == 0
    @test s.cur_file_info.compressed_size == 5
    nb = _buf(8)
    fi = LK.unz_file_info64()
    @test LK.unzGetCurrentFileInfo64(
        s, fi, nb, UInt(8), nothing, UInt(0), nothing, UInt(0)
    ) ==
        LK.UNZ_OK
    @test nb[1:7] == _b("one.txt")
    # the C's "hack": the entry counter is set to the entry count, so the offset reads 0 until the walk moves on
    @test s.num_file == 2
    @test LK.unzGetOffset64(s) == 0
    # the entry reads
    @test LK.unzOpenCurrentFile(s) == LK.UNZ_OK
    @test _readchunks(s, 100)[1] == _b("first")
    @test LK.unzCloseCurrentFile(s) == LK.UNZ_OK
    # and forward to the second entry
    @test LK.unzSetOffset64(s, o2) == LK.UNZ_OK
    @test s.cur_file_info.size_filename == 7
    @test s.cur_file_info.compressed_size == 7
    @test s.cur_file_info_internal.offset_curfile == l1len
    @test LK.unzGetCurrentFileInfo64(
        s, fi, nb, UInt(8), nothing, UInt(0), nothing, UInt(0)
    ) ==
        LK.UNZ_OK
    @test nb[1:7] == _b("two.txt")
    @test LK.unzOpenCurrentFile(s) == LK.UNZ_OK
    (out, last, sizes) = _readchunks(s, 3)
    @test out == _b("second!")
    @test sizes == [3, 3, 1]
    @test LK.unzCloseCurrentFile(s) == LK.UNZ_OK
    # the walk from a restored entry: the counter is at the entry count, so the end test (num_file + 1 == number_entry) does not fire: the next
    # entry is read, and the walk after it runs onto the end record (its signature is no central header)
    @test LK.unzSetOffset64(s, o1) == LK.UNZ_OK
    @test LK.unzGoToNextFile(s) == LK.UNZ_OK
    @test s.pos_in_central_dir == o2
    @test s.cur_file_info.size_filename == 7
    @test s.cur_file_info_internal.offset_curfile == l1len
    @test LK.unzGoToNextFile(s) == LK.UNZ_BADZIPFILE
    @test s.current_file_ok == 0
    # an offset that is no central header: the local header's signature is the wrong one, the entry is not usable
    @test LK.unzSetOffset64(s, UInt64(0)) == LK.UNZ_BADZIPFILE
    @test s.current_file_ok == 0
    @test s.pos_in_central_dir == 0
    @test LK.unzGetOffset64(s) == 0
    @test LK.unzOpenCurrentFile(s) == LK.UNZ_PARAMERROR
    # an offset past the end of the archive: the memory seek CLAMPS to the end and answers 0 (pl-zip.c:397-399), so it does not fail; the magic read at the
    # end is short, unz64local_getLong answers UNZ_EOF = (0) = UNZ_OK (unzip.h:77) with the value 0, and 0 is not 0x02014b50: UNZ_BADZIPFILE (unzip.c 828-836)
    @test LK.unzSetOffset64(s, UInt64(100000)) == LK.UNZ_BADZIPFILE
    @test s.current_file_ok == 0
    @test LK.unzGetOffset64(s) == 0
    # a good offset again makes the entry usable
    @test LK.unzSetOffset64(s, o2) == LK.UNZ_OK
    @test s.current_file_ok == 1
    # the offset is the position of the entry unless the walk is past the last one; number_entry 0 and 0xffff are never "past"
    s.num_file = 1
    @test LK.unzGetOffset64(s) == o2
    s.num_file = 2
    @test LK.unzGetOffset64(s) == 0
    s.gi.number_entry = 0
    s.num_file = 0
    @test LK.unzGetOffset64(s) == o2
    s.gi.number_entry = 0xffff
    s.num_file = 0xffff
    @test LK.unzGetOffset64(s) == o2
    s.current_file_ok = 0
    @test LK.unzGetOffset64(s) == 0
    @test LK.unzClose(s) == LK.UNZ_OK
end
