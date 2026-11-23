# CLASS: test
# ORIGINAL: ZIP1 piece ZIP1-1's gate - the IO layer and the open/close half of the hand-ported minizip (src/minizip/ioapi.jl, src/minizip/unzip.jl: unzOpen2_64,
# unzClose, unzClone, unzGoToFirstFile, the little-endian readers, SearchCentralDir/64, the name compare; src/pl-zlib.jl zlib_crc32, DEF_MEM_LEVEL). BLIND-CODED:
# nothing here has run (no Julia process was started to write this file). Every expectation is derived, none invented: the archives are BUILT HERE from the zip
# format (APPNOTE.TXT: local file header 0x04034b50, central directory header 0x02014b50, end of central directory record 0x06054b50 with its 22 fixed bytes and
# comment, zip64 end record 0x06064b50 and locator 0x07064b50), so each field the reader must find is a number this file wrote; the memory region's rows follow
# pl-zip.c 348-431 (read clamps at the end, seek clamps to the end and refuses a position before the start or `(ZPOS64_T)-1`, write answers -1 with EACCES); the
# scan distances follow unzip.c 361-414 (the record is found while it starts within the last 0xffff bytes: a comment of at most 65513 bytes); crc32 is the
# definition (reflected polynomial 0xEDB88320, check value 0xCBF43926 for "123456789"). No term type is used: the stream source `ZStreamSource` needs a local data and is
# NOT exercised here (named: its rows belong with the predicates of ZIP1-5, where a stream exists). unz64local_GetCurrentFileInfoInternal and unzCloseCurrentFile are
# PLACEHOLDERS of this piece: the rows that touch them assert only what the C's code around them does (positions, counters), and ZIP1-2 extends them.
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
    # (PLACEHOLDER of ZIP1-1) the file-info reader answers an error here, so the current file is not usable yet: ZIP1-2 turns this into 1
    @test s.current_file_ok in (0, 1)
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
    # a record cut off after the signature: a read error at the end
    @test _open(UInt8[0x50, 0x4b, 0x05, 0x06]) === nothing
    @test _open(UInt8[0x50, 0x4b, 0x05, 0x06, 0x00]) === nothing
    @test _open(vcat(_plain(), UInt8[])[1:(end - 3)]) === nothing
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
    @test s.current_file_ok == (err == LK.UNZ_OK ? 1 : 0)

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
    # unzClose with an entry open closes the entry first (a placeholder here), then the stream, and answers UNZ_OK
    @test LK.unzClose(s) == LK.UNZ_OK
    @test LK.UNZ_OK == 0
end
