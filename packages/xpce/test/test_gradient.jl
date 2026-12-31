# ORIGINAL: test of packages/xpce/src/gra/gradient.jl. The expected values are read from gradient.c (no xpce runs here).
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
int(i) = X.toInt(i)

@testset "gradient.c" begin
    p0, p1 = new(:ClassPoint, int(0), int(0)), new(:ClassPoint, int(10), int(0))
    g = X.Gradient(new(:ClassGradient, X.NAME_linear, p0, p1))
    @test g.kind == X.NAME_linear && g.p0 == p0 && g.p1 == p1
    @test X.isNil(g.r0) && X.isNil(g.r1)
    @test g.extend == X.NAME_pad && g.units == X.NAME_user
    @test g.stops.size == int(0)

    red = new(:ClassColour, X.DEFAULT, int(255), int(0), int(0))
    @test X.addStopGradient(g, X.toNum(0.5), red)
    @test g.stops.size == int(1)
    t = X.PceTuple(g.stops.head.value)
    @test t.first == X.toNum(0.5) && t.second == red

    stops = new(:ClassChain)
    g = X.Gradient(
        new(:ClassGradient, X.NAME_radial, p0, p1, int(1), int(2), stops, X.NAME_none)
    )
    @test g.r0 == int(1) && g.r1 == int(2) && g.stops == stops && g.extend == X.NAME_none
    @test !X.initialiseGradient(
        g, X.NAME_box, p0, p1, X.NIL, X.NIL, stops, X.NAME_pad, X.NAME_user
    )
    @test g.kind == X.NAME_radial
    var = X.getInstanceVariableClass(X.GD.ClassGradient, X.NAME_extend)
    @test X.initialiseNewSlotGradient(g, var) && g.extend == X.NAME_pad
end
