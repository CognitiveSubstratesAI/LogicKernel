# ORIGINAL: S13LEAF6 — the two character classes of packages/semweb/turtle_chars.c. The expected ranges were written by
# the C text at the pin 273ae2b588c1, compiled with gcc and evaluated over 0:0x11ffff. NOT RUN when written.
# Term-free: code points only, no term type is involved.

using Test, LogicKernel
const LK = LogicKernel

const _TC_BASE = [
    (65, 90), (97, 122), (192, 214), (216, 246), (248, 767), (880, 893), (895, 8191),
    (8204, 8205), (8304, 8591),
    (11264, 12271), (12289, 55295), (63744, 64975), (65008, 65533), (65536, 983039)
]
const _TC_EXTRA = [(45, 45), (48, 57), (183, 183), (768, 879), (8255, 8256)]

# the maximal ranges of the codes `c` in 0:0x11ffff with `f(c)`
function _tc_ranges(f)
    out = Tuple{Int, Int}[]
    for c in 0:0x11ffff
        f(c) || continue
        if !isempty(out) && out[end][2] == c - 1
            out[end] = (out[end][1], c)
        else
            push!(out, (c, c))
        end
    end
    return out
end

@testset "S13LEAF6 turtle_chars.c" begin
    @test _tc_ranges(LK.wcis_pn_chars_base) == _TC_BASE
    @test _tc_ranges(LK.wcis_pn_chars_extra) == _TC_EXTRA
    @test !LK.wcis_pn_chars_base(-1)
    @test !LK.wcis_pn_chars_extra(-1)
end
