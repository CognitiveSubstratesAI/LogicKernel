# ORIGINAL: test of packages/xpce/src/msg/create.jl. The expected values are read from create.c (no xpce runs here).
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

new(class::String, args...) = X.newObject(X.CtoName(class), args...)
int(i) = X.toInt(i)
const v = X.Arg(9)
"Code that gives `v` the global value `x`."
set(x) = new("assign", v, x, X.NAME_global)
clear() = X.assignVar(v, X.NIL, X.NAME_global)
value() = X.getValueVar(v)

@testset "create.c" begin
    p = X.getExecuteFunction(new("create", X.CtoName("point"), int(3), int(4)))
    @test X.instanceOfObject(p, X.GD.ClassPoint) && X.Point(p).x == int(3) &&
        X.Point(p).y == int(4)
    c = X.getExecuteFunction(new("create", X.CtoName("chain")))
    @test X.instanceOfObject(c, X.GD.ClassChain) && X.valInt(X.Chain(c).size) == 0
end
