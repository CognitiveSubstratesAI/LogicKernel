# ORIGINAL: test of packages/xpce/src/msg/when.jl. The expected values are read from when.c (no xpce runs here).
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

@testset "when.c" begin
    @test X.getExecuteFunction(new("when", new("and"), int(1), int(2))) == int(1)
    @test X.getExecuteFunction(new("when", new("or"), int(1), int(2))) == int(2)
    @test X.When(new("when", new("and"), int(1), int(2))).else_branch == int(2)
end
