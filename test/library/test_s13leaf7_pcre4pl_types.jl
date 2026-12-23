# ORIGINAL: S13LEAF7 — white-box test of packages/pcre/pcre4pl_types.jl. No terms: term-free.

using Test, LogicKernel
const LK = LogicKernel

@testset "pcre4pl records" begin
    # pcre4pl.c enum cap_type
    @test (
        LK.CAP_DEFAULT,
        LK.CAP_STRING,
        LK.CAP_ATOM,
        LK.CAP_INTEGER,
        LK.CAP_FLOAT,
        LK.CAP_NUMBER,
        LK.CAP_TERM,
        LK.CAP_RANGE
    ) ==
        (0, 1, 2, 3, 4, 5, 6, 7)
    f = LK.re_options_flags()
    @test f.seen == 0x0 && f.flags == 0x0
    c = LK.re_cap_how()
    @test c.name === nothing && c.type == LK.CAP_DEFAULT
    flags = [LK.re_options_flags() for _ in 1:9]
    re = LK.re_data("a", 0, flags..., UInt32(0), LK.re_cap_how[], C_NULL, LK.word(0))
    @test re.compile_options_flags === flags[1] && re.start_flags === flags[9]
    @test isempty(re.capture_names) && re.code == C_NULL
    @test re.symbol === LK.word(0)                              # its blob is made later
end
