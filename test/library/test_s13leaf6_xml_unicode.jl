# ORIGINAL: S13LEAF6 — the character classes of packages/sgml/xml_unicode.c. The expected count, sum and number of ranges
# of each class over 0:0x11ffff were written by the C text at the pin 8161f403ecdb, compiled with gcc. NOT RUN when
# written. Term-free: code points only, no term type is involved.

using Test, LogicKernel
const LK = LogicKernel

# (number of codes, sum of the codes, number of maximal ranges) of the codes `c` with `f(c)`
function _xu_summary(f)
    n = 0
    s = 0
    r = 0
    inside = false
    for c in 0:0x11ffff
        if f(c)
            n += 1
            s += c
            r += !inside
            inside = true
        else
            inside = false
        end
    end
    return (n, s, r)
end

@testset "S13LEAF6 xml_unicode.c" begin
    @test _xu_summary(LK.xml_basechar) == (13602, 563985262, 201)
    @test _xu_summary(LK.xml_ideographic) == (20902, 635807487, 1)
    @test _xu_summary(LK.xml_combining_char) == (437, 1249894, 86)
    @test _xu_summary(LK.xml_digit) == (149, 408089, 15)
    @test _xu_summary(LK.xml_extender) == (18, 148065, 10)
    @test !LK.xml_basechar(-1)
    @test LK.xml_basechar(Int(0x41)) && !LK.xml_basechar(Int(0x40))
    @test LK.xml_basechar(Int(0x5a)) && !LK.xml_basechar(Int(0x5b))
    @test LK.xml_ideographic(Int(0x4e00)) && LK.xml_ideographic(Int(0x9fa5))
    @test !LK.xml_ideographic(Int(0x4dff)) && !LK.xml_ideographic(Int(0x9fa6))
    @test LK.xml_combining_char(Int(0x0300)) && !LK.xml_combining_char(Int(0x0346))
    @test LK.xml_digit(Int(0x30)) && !LK.xml_digit(Int(0x3a))
    @test LK.xml_extender(Int(0x00b7)) && !LK.xml_extender(Int(0x00b8))
end
