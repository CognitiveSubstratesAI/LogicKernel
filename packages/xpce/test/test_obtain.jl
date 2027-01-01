# ORIGINAL: test of packages/xpce/src/msg/obtain.jl. The expected values are read from obtain.c (no xpce runs here).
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

@testset "obtain.c" begin
    p = new("point", int(1), int(2))
    @test X.getExecuteFunction(new("?", p, X.NAME_x)) == int(1)
    d = X.getExecuteFunction(new("?", p, X.NAME_distance, new("point", int(1), int(12))))
    @test d == int(10)
end
