# ORIGINAL: test of packages/xpce/src/gra/shadow.jl. The expected values are read from shadow.c (no xpce runs here).
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
int(i) = X.toInt(i)

@testset "shadow.c" begin
    s = X.Shadow(new(:ClassShadow))                 # the class variables
    @test s.x_offset == int(0) && s.y_offset == int(3) && s.blur == int(8)
    @test s.spread == int(0) && s.colour.rgba == int(80 << 24)
    @test X.extentShadow(s) == 3 + 8 + 0 + 1

    c = X.getConvertShadow(X.NIL, int(4))           # 4 to the bottom right, blurred over 8
    @test (c.x_offset, c.y_offset, c.blur, c.spread) == (int(4), int(4), int(8), int(0))
    @test X.getConvertShadow(X.NIL, int(0)) === nothing

    @test X.toShadow(s) == s
    @test X.toShadow(int(5)).blur == int(10)
    @test X.toShadow(int(0)) === nothing && X.toShadow(X.NIL) === nothing

    s = X.Shadow(new(:ClassShadow, int(-6), int(2), int(1), X.DEFAULT, int(5)))
    @test X.extentShadow(s) == 6 + 1 + 5 + 1
    s = X.Shadow(new(:ClassShadow, int(1), int(-7), int(0), X.DEFAULT, int(-5)))
    @test X.extentShadow(s) == 7 + 0 + 0 + 1        # a negative spread does not count
end
