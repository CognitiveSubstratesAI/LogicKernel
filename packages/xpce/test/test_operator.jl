# ORIGINAL: test of packages/xpce/src/prg/operator.jl. The expected values are read from operator.c (no xpce runs here).
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
int(i) = X.toInt(i)

@testset "operator.c" begin
    name = X.CtoName("><")
    # kind => (left priority, right priority) at priority 700
    for (kind, left, right) in (
        (X.NAME_xf, 699, 0),
        (X.NAME_yf, 700, 0),
        (X.NAME_fx, 0, 699),
        (X.NAME_fy, 0, 700),
        (X.NAME_xfx, 699, 699),
        (X.NAME_xfy, 699, 700),
        (X.NAME_yfx, 700, 699)
    )
        o = X.Operator(new(:ClassOperator, name, int(700), kind))
        @test o.name == name && o.priority == int(700)
        @test o.left_priority == int(left) && o.right_priority == int(right)
        @test X.getKindOperator(o) == kind
    end
end
