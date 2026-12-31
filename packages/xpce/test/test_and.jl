# ORIGINAL: test of packages/xpce/src/msg/and.jl. The expected values are read from and.c (no xpce runs here).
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

@testset "and.c" begin
    clear()
    @test X.executeCode(new("and"))
    @test X.executeCode(new("and", set(int(1)), set(int(2)))) && value() == int(2)
    clear()
    @test !X.executeCode(new("and", new("or"), set(int(1)))) && X.isNil(value())    # the first failure ends it
end
