# ORIGINAL: test of packages/xpce/src/msg/progn.jl. The expected values are read from progn.c (no xpce runs here).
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

@testset "progn.c" begin
    X.assignVar(v, int(1), X.NAME_global)
    # an assignment is local to the progn; the last member is the value
    p = new("progn", new("assign", v, int(4)), v)
    @test X.getExecuteFunction(p) == int(4) && value() == int(1)
    @test X.getExecuteFunction(new("progn", new("or"), int(4))) === nothing
end
