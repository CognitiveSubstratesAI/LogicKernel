# CLASS: test
# ORIGINAL: white-box rows for ZIP1-UZ-218 and ZIP1-UZ-258 (tools/mutants/ZIP1B.py): no swipl-devel counterpart (swipl 10.1.20 cannot be
# asked for one call of unzReadCurrentFile).
# test/core_lang/test_minizip_read_wb.jl: minizip/unzip.c unzReadCurrentFile (1586-1791), one call at a time. The rows of test_minizip.jl read
# with a buffer of exactly `len` bytes and in a loop: under these two faults they write past the buffer, or do not end. Here the buffer is larger
# than `len` and every read is ONE call, so the fault is a failed check. The archives are built from the zip format (APPNOTE.TXT).
using Test, LogicKernel
const LK = LogicKernel

# the `n` low-order bytes of `x`, little endian
_mr_le(x::Integer, n::Int) = UInt8[UInt8((x >> (8 * i)) & 0xff) for i in 0:(n - 1)]

"An open archive of one entry `a.txt` of method 8 (deflate) whose stored bytes are `z`, with the CRC-32 `crc` and `usize` bytes of data."
function _mr_open(z::Vector{UInt8}, crc::Integer, usize::Int)
    name = Vector{UInt8}("a.txt")
    n = length(z)
    sizes = vcat(_mr_le(crc, 4), _mr_le(n, 4), _mr_le(usize, 4), _mr_le(length(name), 2))
    # version needed, flag, method, time, date (1 January 1980)
    head = vcat(_mr_le(20, 2), _mr_le(0, 2), _mr_le(8, 2), _mr_le(0, 2), _mr_le(0x21, 2))
    loc = vcat(_mr_le(0x04034b50, 4), head, sizes, _mr_le(0, 2), name, z)
    # extra and comment length, disk, attributes, the offset of the local header: all 0
    cd = vcat(_mr_le(0x02014b50, 4), _mr_le(20, 2), head, sizes, zeros(UInt8, 16), name)
    eocd = vcat(
        _mr_le(0x06054b50, 4), _mr_le(0, 4), _mr_le(1, 2), _mr_le(1, 2),
        _mr_le(length(cd), 4), _mr_le(length(loc), 4), _mr_le(0, 2)
    )
    return LK.unzOpen2_64(LK.ZMemStream(vcat(loc, cd, eocd)), LK.ZMemSource())
end

"`data` as a raw deflate stream (no zlib header)."
function _mr_deflate(data::Vector{UInt8})::Vector{UInt8}
    strm = LK.z_stream_alloc()
    @assert LK.zlib_deflate_init2!(
        strm, Cint(-1), LK.Z_DEFLATED, Cint(-LK.MAX_WBITS), Cint(8), Cint(0)
    ) == LK.Z_OK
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

@testset "a raw read is clipped to the bytes of the source and of the input together (ZIP1-UZ-218)" begin
    # unzip.c: `if ((len>rest_read_compressed+stream.avail_in) && (raw)) avail_out = (uInt)rest_read_compressed+stream.avail_in`
    z = UInt8.(1:40)
    s = _mr_open(z, 0, 100)
    @test s !== nothing
    @test LK.unzOpenCurrentFile3(s, nothing, nothing, Cint(1), nothing) == LK.UNZ_OK
    rd = s.pfile_in_zip_read
    buf = fill(0xee, 64)                                        # larger than every `len` below
    @test LK.unzReadCurrentFile(s, buf, UInt(10)) == 10
    @test buf[1:10] == z[1:10] && all(==(0xee), buf[11:64])
    @test rd.rest_read_compressed == 0                          # the whole entry is in the input now ...
    @test LK.z_stream_avail_in(rd.stream) == 30
    fill!(buf, 0xee)
    @test LK.unzReadCurrentFile(s, buf, UInt(10)) == 10         # ... and a call for 10 of its 30 bytes gives 10
    @test buf[1:10] == z[11:20] && all(==(0xee), buf[11:64])
    fill!(buf, 0xee)
    @test LK.unzReadCurrentFile(s, buf, UInt(30)) == 20         # more than is left: clipped to it
    @test buf[1:20] == z[21:40] && all(==(0xee), buf[21:64])
    @test LK.unzReadCurrentFile(s, buf, UInt(10)) == LK.UNZ_EOF
    @test LK.unzClose(s) == LK.UNZ_OK
end

@testset "one call inflates over several blocks of input (ZIP1-UZ-258)" begin
    # unzip.c: `if (err!=Z_OK) break;`: a good inflate goes on with the next UNZ_BUFSIZE bytes
    x = UInt32(12345)                                           # a linear congruential generator: its bytes do not compress
    data = UInt8[]
    for _ in 1:50000
        x = x * UInt32(1664525) + UInt32(1013904223)
        push!(data, UInt8(x >> 24))
    end
    z = _mr_deflate(data)
    @test length(z) > 2 * LK.UNZ_BUFSIZE
    crc = GC.@preserve data LK.zlib_crc32(UInt(0), pointer(data), UInt32(length(data)))
    s = _mr_open(z, crc, length(data))
    @test s !== nothing
    @test LK.unzOpenCurrentFile(s) == LK.UNZ_OK
    buf = Vector{UInt8}(undef, length(data))
    @test LK.unzReadCurrentFile(s, buf, UInt(length(data))) == length(data)
    @test buf == data
    @test LK.unzClose(s) == LK.UNZ_OK
end
