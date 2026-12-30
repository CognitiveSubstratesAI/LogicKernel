# ORIGINAL: test of packages/xpce/src/box/hbox.jl. The expected values are worked out from hbox.c (no xpce runs here).
include("booted_boxes.jl")

@testset "make" begin                                      # hbox.c initialiseHBox
    hb = held(X.HBox(new(:ClassHBox)))
    @test dims(hb) == (0, 0, 0) && X.isNil(hb.rubber)
    r = rubber()
    hb = held(X.HBox(new(:ClassHBox, int(8), int(12), int(4), r)))
    @test dims(hb) == (8, 12, 4) && hb.rubber == r
end
