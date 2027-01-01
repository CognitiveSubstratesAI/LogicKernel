# ORIGINAL: test of packages/xpce/src/adt/area.jl. No xpce runs beside this one: every expected value is worked out from
# adt/area.c at 8d0882112972. xpce's objects hold no terms.
#
# The sets "by hand" need h/, ker/object.jl and this file only: records without a class that hold numbers, which have no
# references. The sets named "after the boot" need all of xpce.
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE

const ADDRESS = Ref(UInt(0x300000))
"A record for the struct behind `T` in fresh memory, without a class."
function fresh(::Type{T}) where {T}
    ADDRESS[] += 0x1000
    return T(X.instance(UInt(0), UInt(0), ADDRESS[], X.slotcount(T)))
end
int(i) = X.toInt(i)
function area(x::Int, y::Int, w::Int, h::Int)
    a = fresh(X.Area)
    X.initialiseArea(a, int(x), int(y), int(w), int(h))
    return a
end
function point(x::Int, y::Int)
    p = fresh(X.Point)
    X.initialisePoint(p, int(x), int(y))
    return p
end
xywh(a) = (X.valInt(a.x), X.valInt(a.y), X.valInt(a.w), X.valInt(a.h))

@testset "by hand: make, set, copy, compare" begin
    a = fresh(X.Area)
    @test X.initialiseArea(a, X.DEFAULT, int(2), X.DEFAULT, int(4)) &&
        xywh(a) == (0, 2, 0, 4)
    @test X.setArea(a, int(9), X.DEFAULT, int(7), X.DEFAULT) && xywh(a) == (9, 2, 7, 4)
    b = area(1, 1, 1, 1)
    @test X.copyArea(b, a) && xywh(b) == (9, 2, 7, 4)
    @test X.clearArea(b) && xywh(b) == (0, 0, 0, 0)
    # NormaliseArea: x += w+1, w = -w
    @test X.equalArea(area(10, 10, -5, -5), area(6, 6, 5, 5)) &&
        !X.equalArea(area(10, 10, -5, -5), area(5, 5, 5, 5))
    a = area(10, 20, -5, 3)
    @test X.normaliseArea(a) && xywh(a) == (6, 20, 5, 3)
    s = fresh(X.Size)
    X.initialiseSize(s, int(30), int(40))
    @test X.sizeArea(a, s) && xywh(a) == (6, 20, 30, 40)
    @test X.valInt(X.getMeasureArea(area(0, 0, -3, 4))) == 12
end

@testset "by hand: orientation" begin
    @test X.getOrientationArea(area(0, 0, 5, 5)) == X.NAME_northWest
    @test X.getOrientationArea(area(0, 0, 5, -5)) == X.NAME_southWest
    @test X.getOrientationArea(area(0, 0, -5, 5)) == X.NAME_northEast
    @test X.getOrientationArea(area(0, 0, -5, -5)) == X.NAME_southEast
    a = area(0, 0, 5, 5)
    @test X.orientationArea(a, X.NAME_southEast) && xywh(a) == (4, 4, -5, -5)
    @test X.orientationArea(a, X.NAME_northEast) && xywh(a) == (4, 0, -5, 5)
    @test X.orientationArea(a, X.NAME_southWest) && xywh(a) == (0, 4, 5, -5)
    @test X.orientationArea(a, X.NAME_northWest) && xywh(a) == (0, 0, 5, 5)
end

@testset "by hand: intersection and union" begin
    a = area(0, 0, 10, 10)
    @test X.intersectionArea(a, area(5, 6, 10, 10)) && xywh(a) == (5, 6, 5, 4)
    @test !X.intersectionArea(a, area(20, 20, 5, 5)) && xywh(a) == (5, 6, 5, 4)
    a = area(0, 0, 10, 10)
    @test X.intersectionArea(a, area(10, 0, 5, 10)) && xywh(a) == (10, 0, 0, 10)       # they touch
    a = area(9, 9, -10, -10)                                    # (0,0,10,10), origin south-east: it stays there
    @test X.intersectionArea(a, area(5, 6, 10, 10)) && xywh(a) == (9, 9, -5, -4)

    a = area(0, 0, 10, 10)
    @test X.unionArea(a, area(3, 3, 0, 0)) && xywh(a) == (0, 0, 10, 10)
    @test X.unionArea(a, area(20, 30, 5, 5)) && xywh(a) == (0, 0, 25, 35)
    a = area(0, 0, 0, 0)
    @test X.unionArea(a, area(10, 10, -5, -5)) && xywh(a) == (6, 6, 5, 5)
    a = area(9, 0, -10, 10)
    @test X.unionArea(a, area(20, 30, 5, 5)) && xywh(a) == (24, 0, -25, 35)
    a = area(0, 0, 10, 10)
    @test X.unionNormalisedArea(a, area(24, 34, -5, -5)) && xywh(a) == (0, 0, 25, 35)
    a = area(0, 0, 0, 0)
    @test X.unionNormalisedArea(a, area(10, 10, -5, -5)) && xywh(a) == (6, 6, 5, 5)
end

@testset "by hand: points and other areas" begin
    a = area(0, 0, 10, 10)
    @test X.pointInArea(a, point(10, 10)) && !X.pointInArea(a, point(11, 10)) &&
        !X.pointInArea(a, point(5, -1))
    @test !X.overlapArea(a, area(10, 0, 5, 5)) && X.overlapArea(a, area(9, 0, 5, 5))
    @test !X.overlapArea(a, area(0, 10, 5, 5)) && !X.overlapArea(a, area(0, -5, 5, 5))
    # C: bx+bw > ax+aw-1 fails, so an area is not inside itself
    @test X.insideArea(a, area(0, 0, 9, 9)) && !X.insideArea(a, a) &&
        !X.insideArea(a, area(-1, 0, 5, 5))
    a = area(1, 2, 3, 4)
    @test X.relativeMoveArea(a, point(3, 4)) && xywh(a) == (4, 6, 3, 4)
    @test X.relativeMoveBackArea(a, point(1, 1)) && xywh(a) == (3, 5, 3, 4)
    @test X.positionArea(a, point(8, 9)) && xywh(a) == (8, 9, 3, 4)
    a = area(0, 0, 10, 4)
    @test X.centerArea(a, point(20, 20)) && xywh(a) == (15, 18, 10, 4)
    # the corner is inside: one more than the difference, away from the origin
    a = area(0, 0, 1, 1)
    @test X.cornerArea(a, point(9, 4)) && xywh(a) == (0, 0, 10, 5)
    @test X.cornerArea(a, point(-3, -4)) && xywh(a) == (0, 0, -4, -5)
    a = area(10, 10, 5, -5)
    @test X.increaseArea(a, int(2)) && xywh(a) == (8, 12, 9, -9)
    @test X.decreaseArea(a, int(2)) && xywh(a) == (10, 10, 5, -5)
end

@testset "by hand: sides and distances" begin
    a = area(10, 10, -5, -4)
    @test X.valInt(X.getLeftSideArea(a)) == 5 && X.valInt(X.getRightSideArea(a)) == 10
    @test X.valInt(X.getTopSideArea(a)) == 6 && X.valInt(X.getBottomSideArea(a)) == 10
    a = area(10, 10, 5, 4)
    @test X.valInt(X.getLeftSideArea(a)) == 10 && X.valInt(X.getRightSideArea(a)) == 15
    @test X.valInt(X.getTopSideArea(a)) == 10 && X.valInt(X.getBottomSideArea(a)) == 14

    a = area(0, 0, 10, 10)
    dist(f, p, q) = X.valInt(f(p, q))
    @test dist(X.getDistanceXArea, a, area(15, 0, 5, 5)) == 5 &&
        dist(X.getDistanceXArea, area(15, 0, 5, 5), a) == 5
    @test dist(X.getDistanceXArea, a, area(9, 90, 5, 5)) == 0
    @test dist(X.getDistanceXArea, area(10, 0, -10, 5), area(15, 0, 5, 5)) == 5
    @test dist(X.getDistanceYArea, a, area(0, 17, 5, 5)) == 7 &&
        dist(X.getDistanceYArea, area(0, 17, 5, 5), a) == 7
    @test dist(X.getDistanceArea, a, area(5, 5, 50, 50)) == 0
    @test dist(X.getDistanceArea, a, area(0, 14, 5, 5)) == 4 &&
        dist(X.getDistanceArea, area(0, 14, 5, 5), a) == 4
    @test dist(X.getDistanceArea, a, area(13, 0, 5, 5)) == 3 &&
        dist(X.getDistanceArea, area(13, 0, 5, 5), a) == 3
    # corner to corner: (10,10) to (13,14)
    @test dist(X.getDistanceArea, a, area(13, 14, 5, 5)) == 5 &&
        dist(X.getDistanceArea, area(13, 14, 5, 5), a) == 5
end

@testset "by hand: the bit masks of sides" begin
    a = area(0, 0, 11, 11)                                      # top, center, bottom: 0, 5, 10
    sides(m) = X.valInt(m)
    @test sides(X.sameSidesArea(a, area(20, 0, 11, 11))) == 0o421
    @test sides(X.sameSidesArea(a, area(0, 20, 11, 11))) == 0o421000
    @test sides(X.getNearSidesArea(a, area(20, 1, 11, 11), int(1))) == 0o421
    @test sides(X.getNearSidesArea(a, area(20, 1, 11, 11), int(0))) == 0
    @test sides(X.getLessSidesArea(a, area(20, 0, 11, 11))) == 0o777046
end

X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])
new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)

@testset "after the boot: new areas" begin
    a = X.Area(new(:ClassArea, int(0), int(0), int(10), int(10)))
    b = X.Area(new(:ClassArea, int(5), int(6), int(10), int(10)))
    @test xywh(X.getIntersectionArea(a, b)) == (5, 6, 5, 4) &&
        xywh(X.getUnionArea(a, b)) == (0, 0, 15, 16)
    @test xywh(a) == (0, 0, 10, 10)
    @test X.getIntersectionArea(a, new(:ClassArea, int(20), int(20), int(5), int(5))) ===
        nothing
    c = X.getCopyArea(b)
    @test c != b && X.equalArea(c, b) && X.classOfObject(c) == X.GD.ClassArea
    n = X.getNormalisedArea(new(:ClassArea, int(10), int(10), int(-5), int(-5)))
    @test xywh(n) == (6, 6, 5, 5)
    xy(p) = (X.valInt(p.x), X.valInt(p.y))
    @test xy(X.getPositionArea(b)) == (5, 6) && xy(X.getCenterArea(b)) == (10, 11) &&
        xy(X.getCornerArea(b)) == (15, 16)
    s = X.getSizeArea(b)
    @test (X.valInt(s.w), X.valInt(s.h)) == (10, 10)
end

@testset "class declaration" begin
    d = X.area_decls
    @test (d.nvar, d.nsend, d.nget, d.nclassvars, d.term_arity) == (4, 19, 19, 0, 4)
    @test d.term_names == [X.NAME_x, X.NAME_y, X.NAME_width, X.NAME_height]
end
