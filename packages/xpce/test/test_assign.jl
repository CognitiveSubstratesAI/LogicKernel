# ORIGINAL: test of packages/xpce/src/msg/assign.jl. The expected values are read from assign.c (no xpce runs here).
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

@testset "assign.c" begin
    clear()
    a = X.Assignment(new("assign", v, int(1)))
    @test a.scope == X.NAME_local
    @test X.executeCode(a) && value() == int(1)                     # no environment: the global value
    clear()
    @test X.executeCode(new("and", a)) && value() == int(1)
end
