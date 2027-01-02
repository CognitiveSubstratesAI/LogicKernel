# ORIGINAL: white-box rows of `wctobuffer` (pl-text.c) and of the clause vectors of `loadPredicate` (pl-qlf.c): the C's scratch
# arrays are on its stack or reused, so a C caller sees no allocation and no call of swipl can ask for one.
using Test, LogicKernel
const LK = LogicKernel

@testset "wctobuffer appends the multibyte sequence in place" begin
    LK.ansi_locale_init()
    mbs = zeros(UInt8, LK.MBSTATE_BYTES)
    buf = UInt8[0x78]
    @test LK.wctobuffer(Int('a'), mbs, buf)
    @test buf == UInt8[0x78, 0x61]
    @test LK.wctobuffer(0, mbs, buf)                        # the shift sequence and the NUL
    @test buf == UInt8[0x78, 0x61, 0x00]
    @test !LK.wctobuffer(Int(0xD800), mbs, buf)             # a surrogate has no multibyte form: `buf` stays
    @test buf == UInt8[0x78, 0x61, 0x00]
end

# one call a character: upstream's `char b[MB_LEN_MAX]` is no heap allocation
function _s13qlfread_fill!(mbs::Vector{UInt8}, buf::Vector{UInt8})::Int
    for _ in 1:1000
        empty!(buf)
        LK.wctobuffer(Int('a'), mbs, buf)
    end
    return length(buf)
end

@testset "wctobuffer allocates nothing where the buffer has room" begin
    mbs = zeros(UInt8, LK.MBSTATE_BYTES)
    buf = sizehint!(UInt8[], 64)
    @test _s13qlfread_fill!(mbs, buf) == 1
    @test @allocated(_s13qlfread_fill!(mbs, buf)) == 0
end
