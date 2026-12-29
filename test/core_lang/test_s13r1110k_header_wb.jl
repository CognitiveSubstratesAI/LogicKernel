# ORIGINAL: S13R1110K, a white box test of `clear_header_cells!`'s one record (src/pl-gcdriver.jl). Upstream writes the struct of a
# frame, a choice point, a foreign frame or a query over the words of an older call: exactly its own words, none behind it (there the
# first cell of a new frame's arguments lies). Nothing is booted here: a word too many also corrupts the running of the boot files.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — no term is built

@testset "_clear_header!: the words of the header and none beyond" begin
    old = typemax(LK.word)
    slots = fill(old, 12)
    LK._clear_header!(slots, 2, 4, 10)
    @test slots == [i in 3:6 ? LK.word(0) : old for i in 1:12]
    fill!(slots, old)
    LK._clear_header!(slots, 6, 4, 10)                          # the header ends at lTop: cleared, and no word above
    @test slots == [i in 7:10 ? LK.word(0) : old for i in 1:12]
    fill!(slots, old)
    LK._clear_header!(slots, 8, 4, 10)                          # a header that reaches above lTop is left
    @test all(==(old), slots)
end
