# ORIGINAL: test of packages/xpce/src/gra/strokestyle.jl. The expected values are read from strokestyle.c (no xpce runs here).
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
int(i) = X.toInt(i)

@testset "strokestyle.c" begin
    s = X.StrokeStyle(new(:ClassStrokeStyle))
    @test s.cap == X.NAME_butt && s.join == X.NAME_miter
    @test s.miter_limit == X.toNum(10.0) && s.dash_offset == int(0)
    @test X.isNil(s.dash) && X.isNil(s.paint)

    vec(xs...) = new(:ClassVector, xs...)
    v = vec(int(4), int(0), X.toNum(1.5))
    @test X.dashStrokeStyle(s, v) && s.dash == v
    @test !X.dashStrokeStyle(s, vec(int(4), int(-1)))   # negative
    @test !X.dashStrokeStyle(s, vec(int(0), int(0)))    # all zero
    @test !X.dashStrokeStyle(s, vec(X.NAME_dotted))     # no number
    @test s.dash == v
    @test X.dashStrokeStyle(s, X.NAME_dotted) && s.dash == X.NAME_dotted

    b = X.Graphical(new(:ClassBox, int(10), int(10)))
    X.@assign b pen int(3)
    @test X.capExtentGraphical(b) == 0
    X.@assign b texture s
    @test X.capExtentGraphical(b) == 0              # butt
    X.@assign s cap X.NAME_round
    @test X.capExtentGraphical(b) == 2              # ceil(3/2)
end
