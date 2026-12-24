# ORIGINAL: S13LEAF6 — the collation table of packages/semweb/unicode_map.c. The expected values were written by the C
# text at the pin 273ae2b588c1, compiled with gcc: sort_point of every code below 128 * 256 (their sum, the number that
# are not `code << 8`, and a position-weighted sum) and of single codes. NOT RUN when written.
# Term-free: code points only, no term type is involved.

using Test, LogicKernel
const LK = LogicKernel

const _UM_ROWS = (
    (0x00000000, 0x00000000), (0x00000041, 0x00004100), (0x00000061, 0x00004180),
    (0x00000062, 0x00004280),
    (0x000000c0, 0x00004103), (0x000000e0, 0x00004183), (0x00000100, 0x00004107),
    (0x000003a3, 0x0003a300),
    (0x000003c3, 0x0003a380), (0x00000430, 0x00041080), (0x00000700, 0x00070000),
    (0x00007fff, 0x007fff00),
    (0x00008000, 0x00800000), (0x00010000, 0x01000000), (0x00ffffff, 0xffffff00),
    (0x01000000, 0x00000000),
    (0xffffffff, 0xffffff00)
)

@testset "S13LEAF6 unicode_map.c" begin
    @test LK.RDF_UNICODE_MAP_SIZE == 128
    @test ncodeunits(LK.ucoll_map) == 4 * 128 * 256
    total = 0
    nondefault = 0
    mix = Int128(0)
    for code in UInt32(0):UInt32(128 * 256 - 1)
        v = LK.sort_point(code)
        total += Int(v)
        nondefault += v != code << 8
        mix += Int128(code + 1) * Int128(v)
    end
    @test total == 136380131284
    @test nondefault == 1770
    @test mix % (Int128(1) << 61) == 2994456176962830
    for (code, want) in _UM_ROWS
        @test LK.sort_point(code) === want
    end
    for code in UInt32(0):UInt32(255)
        @test LK.sort_pointA(code) === LK.sort_point(code)
    end
end
