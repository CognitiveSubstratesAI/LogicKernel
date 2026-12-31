# ORIGINAL: test of packages/xpce/src/box/rubber.jl. The expected values are worked out from rubber.c (no xpce runs here).
include("booted_boxes.jl")

four(r) = map(X.valInt, (r.level, r.stretch, r.shrink))

@testset "make" begin                                      # rubber.c initialiseRubber
    r = rubber()
    @test four(r) == (1, 0, 0) && X.isNil(r.linebreak) && X.isDefault(r.natural)
    r = rubber(int(3), int(20), int(5), X.NAME_force)
    @test four(r) == (3, 20, 5) && r.linebreak == X.NAME_force
    @test rubber(X.DEFAULT, int(7)).stretch == int(7)
end

@testset "@space_rubber" begin                             # rubber.c makeClassRubber
    r = X.Rubber(X.findGlobal(X.NAME_spaceRubber))
    @test four(r) == (1, 100, 1) && r.linebreak == X.NAME_allow
end
