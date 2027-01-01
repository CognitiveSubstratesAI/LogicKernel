# ORIGINAL: test of packages/xpce/src/adt/region.jl. No xpce runs beside this one: every expected value is worked out from
# adt/region.c at 8d0882112972. xpce's objects hold no terms.
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE

int(i) = X.toInt(i)

X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])
new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)

xywh(a) = (X.valInt(a.x), X.valInt(a.y), X.valInt(a.w), X.valInt(a.h))
point(x, y) = new(:ClassPoint, int(x), int(y))

@testset "after the boot: a region of an area" begin
    half = new(:ClassDivide, X.GD.VarH, int(2))
    # the lower half
    r = new(:ClassRegion, X.GD.VarX, new(:ClassPlus, X.GD.VarY, half), X.GD.VarW, half)
    a = new(:ClassArea, int(10), int(20), int(100), int(50))
    @test xywh(X.getAreaRegion(r, a)) == (10, 45, 100, 25)
    @test X.valInt(X.getAreaXRegion(r, a)) == 10 && X.valInt(X.getAreaYRegion(r, a)) == 45
    @test X.valInt(X.getAreaWRegion(r, a)) == 100 && X.valInt(X.getAreaHRegion(r, a)) == 25
    @test X.insideRegion(r, a, point(10, 45)) && X.insideRegion(r, a, point(110, 70))
    @test !X.insideRegion(r, a, point(111, 70)) && !X.insideRegion(r, a, point(9, 50))
    @test !X.insideRegion(r, a, point(50, 44)) && !X.insideRegion(r, a, point(50, 71))
    # a negative width and height reach to the other side
    r = new(:ClassRegion, int(100), int(100), int(-10), int(-10))
    @test X.insideRegion(r, a, point(95, 95)) && X.insideRegion(r, a, point(90, 100))
    @test !X.insideRegion(r, a, point(89, 95)) && !X.insideRegion(r, a, point(101, 95))
    @test !X.insideRegion(r, a, point(95, 89)) && !X.insideRegion(r, a, point(95, 101))
    d = X.region_decls
    @test (d.nvar, d.nsend, d.nget, d.term_arity) == (4, 2, 5, 4)
end
