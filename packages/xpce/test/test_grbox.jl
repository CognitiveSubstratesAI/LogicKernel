# ORIGINAL: test of packages/xpce/src/box/grbox.jl. The expected values are worked out from grbox.c (no xpce runs here).
include("booted_boxes.jl")

@testset "make" begin                                      # grbox.c initialiseGrBox, computeAscentDescentGrBox
    b = box(0, 0, 30, 21)
    g = grbox(b)                                           # a box has no <-ascent
    @test g.graphical == b && g.alignment == X.NAME_center && X.isNil(g.rubber)
    @test dims(g) == (30, 10, 11)
    @test dims(grbox(b, X.NAME_top)) == (30, 0, 21)
    @test dims(grbox(b, X.NAME_bottom)) == (30, 21, 0)
    @test dims(grbox(b, X.NAME_baseline)) == (30, 0, 21)   # no ascent counts as 0
    @test dims(grbox(b, X.NAME_left)) == (30, 10, 11)
end

@testset "alignment" begin                                 # grbox.c alignmentGrBox
    g = grbox(box(0, 0, 30, 21))
    @test X.alignmentGrBox(g, X.NAME_top) && g.alignment == X.NAME_top &&
        dims(g) == (30, 0, 21)
    @test !X.computeAscentDescentGrBox(g)                  # it fails when nothing changed
    @test X.alignmentGrBox(g, X.NAME_bottom) && dims(g) == (30, 21, 0)
end

@testset "compute" begin                                   # grbox.c computeGrBox
    b = box(0, 0, 30, 21)
    plain_, still = grbox(b), grbox(b, X.DEFAULT, rubber(int(1), int(0), int(0)))
    easy = grbox(b, X.DEFAULT, rubber(int(1), int(10), int(0)))
    X.setArea(b.area, X.DEFAULT, X.DEFAULT, int(50), int(40))
    @test all(X.computeGrBox, (plain_, still, easy))
    @test dims(plain_) == dims(still) == (50, 20, 20)
    @test dims(easy) == (30, 20, 20)                       # what stretches keeps its width
end
