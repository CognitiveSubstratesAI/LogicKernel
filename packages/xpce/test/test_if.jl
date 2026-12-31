# ORIGINAL: test of packages/xpce/src/msg/if.jl. The expected values are read from if.c (no xpce runs here).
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

@testset "if.c" begin
    yes, no = new("and"), new("or")
    clear()
    @test X.executeCode(new("if", yes)) && X.executeCode(new("if", no))             # a missing branch succeeds
    @test X.executeCode(new("if", yes, set(int(1)), set(int(2)))) && value() == int(1)
    @test X.executeCode(new("if", no, set(int(1)), set(int(2)))) && value() == int(2)
    @test !X.executeCode(new("if", yes, no)) && !X.executeCode(new("if", no, yes, no))
end
