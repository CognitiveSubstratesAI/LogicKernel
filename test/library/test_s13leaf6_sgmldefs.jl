# ORIGINAL: S13LEAF6 — the limits and the character type of packages/sgml/sgmldefs.h. Expected values are the `#define`s
# and the `typedef wchar_t ichar` of the header at the pin 8161f403ecdb (wchar_t: 32 bits on Linux). NOT RUN when written.
# Term-free: integers and buffers of code points only, no term type is involved.

using Test, LogicKernel
const LK = LogicKernel

@testset "S13LEAF6 sgmldefs.h" begin
    @test LK.ichar === UInt32
    @test LK.INPUT_CHARSET_SIZE == 256
    @test LK.SYMBOLHASHSIZE == 256
    @test LK.MAXSTRINGLEN == 4096
    @test LK.MAXNMLEN == 256
    @test LK.MAXDECL == 10240
    @test LK.MAXATTELEM == 256
    @test LK.MAXNAMEGROUP == 256
    @test LK.MAXMAPLEN == 32
    @test LK.SHORTENTITYFILE == 100
    @test LK.SHORTMAP_SIZE == 256
    @test LK.LF == 10
    @test LK.CR == 13
    s = UInt32[0x61, 0x62, 0x63]
    @test s isa LK.ichars
    @test LK.sgml_at(s, 1) === UInt32(0x61)
    @test LK.sgml_at(s, 3) === UInt32(0x63)
    @test LK.sgml_at(s, 4) === UInt32(0)
    v = @view s[2:end]                      # the C pointer `s + 1`
    @test v isa LK.ichars
    @test LK.sgml_at(v, 1) === UInt32(0x62)
    @test LK.sgml_at(v, 2) === UInt32(0x63)
    @test LK.sgml_at(v, 3) === UInt32(0)
    @test LK.sgml_at(UInt32[], 1) === UInt32(0)
end
