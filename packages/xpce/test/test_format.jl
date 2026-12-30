# ORIGINAL: test of packages/xpce/src/gra/format.jl. The expected values are read from format.c (no xpce runs here).
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
int(i) = X.toInt(i)

@testset "format.c" begin
    f = X.Format(new(:ClassFormat))
    @test f.direction == X.NAME_horizontal && f.width == int(1) && f.columns == X.ON
    @test f.column_sep == int(10) && f.row_sep == int(10) && X.isNil(f.adjustment)
    f = X.Format(new(:ClassFormat, X.NAME_vertical, int(7), X.OFF))
    @test f.direction == X.NAME_vertical && f.width == int(7) && f.columns == X.OFF
end
