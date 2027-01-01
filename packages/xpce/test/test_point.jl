# ORIGINAL: test of packages/xpce/src/adt/point.jl. No xpce runs beside this one: every expected value is worked out from
# adt/point.c at 8d0882112972. xpce's objects hold no terms.
#
# The sets "by hand" need h/, ker/object.jl and this file only: records without a class that hold numbers, which have no
# references. The sets named "after the boot" need all of xpce.
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE

const ADDRESS = Ref(UInt(0x310000))
"A record for the struct behind `T` in fresh memory, without a class."
function fresh(::Type{T}) where {T}
    ADDRESS[] += 0x1000
    return T(X.instance(UInt(0), UInt(0), ADDRESS[], X.slotcount(T)))
end
int(i) = X.toInt(i)
function point(x::Int, y::Int)
    p = fresh(X.Point)
    X.initialisePoint(p, int(x), int(y))
    return p
end
xy(p) = (X.valInt(p.x), X.valInt(p.y))

@testset "by hand: points" begin
    p = fresh(X.Point)
    @test X.initialisePoint(p, X.DEFAULT, int(4)) && xy(p) == (0, 4)
    @test X.setPoint(p, int(3), X.DEFAULT) && xy(p) == (3, 4)
    @test X.offsetPoint(p, int(-1), int(1)) && xy(p) == (2, 5)
    @test X.plusPoint(p, point(1, 2)) && xy(p) == (3, 7) && X.minusPoint(p, point(0, 3)) &&
        xy(p) == (3, 4)
    q = point(0, 0)
    @test !X.equalPoint(p, q) && X.copyPoint(q, p) && X.equalPoint(p, q)
    @test X.mirrorPoint(q, X.DEFAULT) && xy(q) == (-3, -4)
    @test X.mirrorPoint(p, point(1, 1)) && xy(p) == (-2, -3)
    # the distance is cut to an integer: sqrt(2) is 1
    @test X.valInt(X.getDistancePoint(point(0, 0), point(3, 4))) == 5
    @test X.valInt(X.getDistancePoint(point(0, 0), point(1, 1))) == 1
    @test X.get_distance_point(point(0, 0), -3, -4) == 5 &&
        X.get_distance_point(point(0, 0), 1, 1) == 1
end

X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])
new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)

@testset "after the boot: new points" begin
    p, q = new(:ClassPoint, int(0), int(0)), new(:ClassPoint, int(3), int(-4))
    @test xy(X.getDifferencePoint(p, q)) == (-3, 4)
    # (a + b + 1) / 2, cut towards zero
    @test xy(X.getMidPoint(p, new(:ClassPoint, int(3), int(4)))) == (2, 2)
    @test xy(X.getMidPoint(p, new(:ClassPoint, int(-3), int(-4)))) == (-1, -1)
    @test xy(X.getPlusPoint(q, q)) == (6, -8) && xy(X.getMinusPoint(p, q)) == (-3, 4)
    @test xy(X.getMirrorPoint(q, X.DEFAULT)) == (-3, 4) && xy(X.Point(q)) == (3, -4)
    @test xy(X.getCopyPoint(q)) == (3, -4)
    @test X.strName(X.getPrintNamePoint(q)) == "3,-4"
    conv(s) = X.getConvertPoint(X.GD.ClassPoint, X.CtoName(s))
    @test xy(conv("10,20")) == (10, 20) && xy(conv(" -1, +2 tail")) == (-1, 2)
    @test conv("10 ,20") === nothing && conv("10") === nothing && conv("a,b") === nothing
    d = X.point_decls
    @test (d.nvar, d.nsend, d.nget, d.term_arity) == (2, 8, 9, 2) &&
        d.term_names == [X.NAME_x, X.NAME_y]
end
