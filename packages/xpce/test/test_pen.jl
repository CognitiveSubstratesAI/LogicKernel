# ORIGINAL: test of packages/xpce/src/gra/pen.jl. The expected values are read from pen.c (no xpce runs here).
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
int(i) = X.toInt(i)

@testset "pen.c" begin
    p = X.Pen(new(:ClassPen))
    @test p.thickness == int(1) && p.texture == X.NAME_none && X.isDefault(p.colour)
    p = X.Pen(new(:ClassPen, int(3), X.NAME_dotted))
    @test p.thickness == int(3) && p.texture == X.NAME_dotted
    @test X.getConvertPen(X.GD.ClassPen, int(4)).thickness == int(4)
end
