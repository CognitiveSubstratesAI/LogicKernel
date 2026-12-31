# ORIGINAL: test of packages/xpce/src/adt/bool.jl. No xpce runs beside this one: every expected value is worked out from
# adt/bool.c at 8d0882112972. xpce's objects hold no terms.
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
int(i) = X.toInt(i)
num(x) = x === nothing ? nothing : X.valInt(x)

X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])
new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)

@testset "bool.c" begin
    @test X.getNegateBool(X.ON) == X.OFF && X.getNegateBool(X.OFF) == X.ON
    @test X.ON.name == X.NAME_on && X.OFF.name == X.NAME_off
    @test X.classOfObject(X.ON) == X.GD.ClassBool &&
        X.classOfObject(X.OFF) == X.GD.ClassBool
    @test X.equalCharArray(X.ON.summary, X.CtoName("Boolean true"), X.OFF)
    @test X.equalCharArray(X.OFF.summary, X.CtoName("Boolean false"), X.OFF)
    @test X.getObjectAssoc(X.NAME_on) == X.ON && X.getObjectAssoc(X.NAME_off) == X.OFF
    @test X.getConvertBool(X.GD.ClassBool, X.CtoName("true")) == X.ON
    @test X.getConvertBool(X.GD.ClassBool, X.CtoName("off")) == X.OFF
    @test X.getConvertBool(X.GD.ClassBool, X.CtoName("maybe")) === nothing
    @test !X.unlinkBool(X.ON)
    @test length(X.bool_decls.send_methods) == 2 && length(X.bool_decls.get_methods) == 2 &&
        isempty(X.bool_decls.variables)
end
