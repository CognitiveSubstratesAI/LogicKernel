# ORIGINAL: test of packages/xpce/src/gra/elevation.jl. The expected values are read from elevation.c (no xpce runs here).
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
int(i) = X.toInt(i)

@testset "elevation.c" begin
    e = X.Elevation(new(:ClassElevation, X.NIL))    # the class variables
    @test X.isNil(e.name) && e.height == int(2) && e.kind == X.NAME_3d
    @test X.heightElevation(e, int(5)) && e.height == int(5)
    @test X.getModifyElevation(e, X.NAME_height, int(6)) == e && e.height == int(6)

    n = X.CtoName("test_elevation")
    e = X.Elevation(new(:ClassElevation, n, int(4)))
    @test e.height == int(4)
    lookup(name, height=X.DEFAULT, kind=X.DEFAULT) = X.getLookupElevation(
        X.NIL, name, height, X.DEFAULT, X.DEFAULT, X.DEFAULT, kind, X.DEFAULT
    )
    @test lookup(n) == e && lookup(n, int(4)) == e && lookup(n, int(5)) === nothing
    @test lookup(n, X.DEFAULT, X.NAME_shadow) === nothing
    # a named one is read only
    @test !X.heightElevation(e, int(5)) && e.height == int(4)
    m = X.getModifyElevation(e, X.NAME_height, int(9))
    @test m != e && X.isNil(m.name) && m.height == int(9) && m.kind == e.kind

    i = X.getConvertElevation(X.NIL, int(3))        # the number is the name and the height
    @test i.height == int(3) && X.getConvertElevation(X.NIL, int(3)) == i
    @test lookup(int(3)) == i && lookup(int(3), int(3)) === nothing

    @test X.unlinkElevation(e) && lookup(n) === nothing
end
