# ORIGINAL: test of packages/xpce/src/box/boxes.jl. The expected values are boxes.c's table (no xpce runs here).
include("booted_boxes.jl")

@testset "the classes" begin                               # boxes.c boxdefs, initBoxes
    for (class, super, text) in (
        (:ClassRubber, :ClassObject, "rubber"), (:ClassHBox, :ClassObject, "hbox"),
        (:ClassTBox, :ClassHBox, "tbox"), (:ClassGrBox, :ClassHBox, "grbox"),
        (:ClassParBox, :ClassDevice, "parbox"), (:ClassLBox, :ClassDevice, "lbox")
    )
        cl = X.Class(getproperty(X.GD, class))
        @test str(cl.name) == text && cl.super_class == getproperty(X.GD, super)
    end
    @test length(X.boxdefs) == 6
end
