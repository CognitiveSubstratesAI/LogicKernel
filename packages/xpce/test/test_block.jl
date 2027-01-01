# ORIGINAL: test of packages/xpce/src/msg/block.jl. The expected values are read from block.c (no xpce runs here).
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

@testset "block.c" begin
    clear()
    a, b = new("var"), new("var")
    c = X.Block(new("block", a, b, set(new("+", a, b))))
    @test X.valInt(c.parameters.size) == 2 && X.valInt(c.members.size) == 1
    @test X.forwardCode(c, int(5), int(7)) && value() == int(12)
    @test X.isNil(X.Block(new("block", new("and"))).parameters)
end
