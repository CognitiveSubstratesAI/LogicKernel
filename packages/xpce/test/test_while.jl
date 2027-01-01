# ORIGINAL: test of packages/xpce/src/msg/while.jl. The expected values are read from while.c (no xpce runs here).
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

@testset "while.c" begin
    X.assignVar(v, int(0), X.NAME_global)
    less = new("<", v, int(3))
    @test X.executeCode(
        new("while", less, new("assign", v, new("+", v, int(1)), X.NAME_global))
    )
    @test value() == int(3)
    @test X.executeCode(new("while", less)) && X.isNil(X.While(new("while", less)).body)
    X.assignVar(v, int(0), X.NAME_global)
    @test !X.executeCode(new("while", less, new("or"))) && value() == int(0)
end
