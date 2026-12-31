# ORIGINAL: test of packages/xpce/src/rel/identity.jl. The expected values are read from identity.c (no xpce runs here).
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
int(i) = X.toInt(i)

@testset "identity.c" begin
    a, b = new(:ClassPoint, int(1), int(2)), new(:ClassPoint, int(3), int(4))
    id = X.Identity(new(:ClassIdentity, X.NAME_x))
    @test id.from == X.NAME_x && id.to == X.NAME_x
    xy = X.Identity(new(:ClassIdentity, X.NAME_x, X.NAME_y))
    @test xy.from == X.NAME_x && xy.to == X.NAME_y

    @test X.forwardsIdentity(xy, a, b)
    @test X.Point(b).y == int(1) && X.Point(b).x == int(3)
    @test X.backwardsIdentity(id, a, b)
    @test X.Point(a).x == int(3)
    @test X.createIdentity(id, X.NIL, b)            # nothing to do
    @test X.Point(b).x == int(3)
    X.Point(a).x = int(8)
    @test X.createIdentity(id, a, b) && X.Point(b).x == int(8)
end
