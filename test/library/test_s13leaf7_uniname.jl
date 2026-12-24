# ORIGINAL: S13LEAF7 — white-box test of packages/utf8proc/uniname.jl. The names are those upstream's
# packages/utf8proc/test_uniname.pl expects (this swipl has no library(uniname) to ask). No terms: term-free.

using Test, LogicKernel
const LK = LogicKernel

_uni7_name(cp, len=256) =
    (b=zeros(UInt8, 256); n=LK.uniname_get(UInt32(cp), b, len); String(b[1:n]))
_uni7_code(name) = LK.uniname_lookup(Vector{UInt8}(codeunits(name)))

const _UNI7_NAMES = (
    (0x41, "LATIN CAPITAL LETTER A"), (0xE9, "LATIN SMALL LETTER E WITH ACUTE"),
    (0x20AC, "EURO SIGN"),
    (0x27E8, "MATHEMATICAL LEFT ANGLE BRACKET"), (0x4E2D, "CJK UNIFIED IDEOGRAPH-4E2D"),
    (0xAC00, "HANGUL SYLLABLE GA"), (0xD55C, "HANGUL SYLLABLE HAN"),
    (0xF900, "CJK COMPATIBILITY IDEOGRAPH-F900"),
    (0x13000, "EGYPTIAN HIEROGLYPH A001"), (0x1F600, "GRINNING FACE"))

@testset "uniname: code point to name and back" begin
    for (cp, name) in _UNI7_NAMES
        @test _uni7_name(cp) == name
        @test _uni7_code(name) == UInt32(cp)
    end
    @test _uni7_name(0x0000) == ""
    @test _uni7_name(0x10FFFF) == ""
    @test _uni7_code("NO SUCH CHARACTER NAME") === nothing
    @test _uni7_code("EURO SIGN\0junk") == 0x20AC
    @test _uni7_code("CJK UNIFIED IDEOGRAPH-04E2D") === nothing      # not the canonical form
end

@testset "uniname: a short buffer" begin
    @test _uni7_name(0x20AC, 0) == ""
    @test _uni7_name(0x20AC, 9) == ""                                # no room for the whole name
    @test _uni7_name(0x4E2D, 26) == ""                               # an algorithmic name needs its length + 1
    @test _uni7_name(0x4E2D, 27) == "CJK UNIFIED IDEOGRAPH-4E2D"
end

@testset "uniname: enumeration" begin
    it = LK.uniname_iter()
    LK.uniname_iter_init(it)
    buf = zeros(UInt8, 256)
    (cp, n) = LK.uniname_iter_next(it, buf, length(buf))
    @test cp == 0x20 && String(buf[1:n]) == "SPACE"
    count, euro, han = 1, 0, 0
    while true
        r = LK.uniname_iter_next(it, buf, length(buf))
        r === nothing && break
        count += 1
        r[1] == 0x20AC && (euro += 1)
        r[1] == 0xD55C && (han += 1)
    end
    @test count > 100_000
    @test euro == 1 && han == 1
end

# UNI-u32 (`<< 7` for `<< 8`): the reader of the little-endian 32-bit numbers of `uniname_data.bin`, on four bytes that all differ
# (the second byte is what the mutant shifts wrong: it gives 0x04030101).
@testset "uniname: the little-endian 32-bit reader" begin
    @test LK._uniname_u32(UInt8[0x01, 0x02, 0x03, 0x04], 1) == 0x04030201
end
