# ORIGINAL: test of packages/xpce/src/adt/attribute.jl. No xpce runs beside this one: every expected value is worked out from
# adt/attribute.c at 8d0882112972. xpce's objects hold no terms.
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
int(i) = X.toInt(i)
num(x) = x === nothing ? nothing : X.valInt(x)

X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])
new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)

@testset "attribute.c" begin
    a = X.Attribute(new(:ClassAttribute, X.NAME_x, int(3)))
    @test a.name == X.NAME_x && num(a.value) == 3
    # the object an attribute is read from or written for plays no part
    @test num(X.getAttribute(a, X.NIL)) == 3 && X.sendAttribute(a, X.NIL, int(4)) &&
        num(X.getAttribute(a, X.NIL)) == 4
    a = X.getConvertAttribute(X.GD.ClassAttribute, X.NAME_y)
    @test a.name == X.NAME_y && X.isNil(a.value)
    # one argument, of any type
    @test X.getArgumentTypeAttribute(a, X.DEFAULT) == X.GD.TypeAny &&
        X.getArgumentTypeAttribute(a, int(1)) == X.GD.TypeAny
    @test X.getArgumentTypeAttribute(a, int(2)) === nothing
    @test length(X.attribute_decls.send_methods) == 2 &&
        length(X.attribute_decls.get_methods) == 3
    @test X.attribute_decls.term_names == [X.NAME_name, X.NAME_value]
end
