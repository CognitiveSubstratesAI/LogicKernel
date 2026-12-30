# ORIGINAL: test of packages/xpce/src/adt/constant.jl. No xpce runs beside this one: every expected value is worked out from
# adt/constant.c at 8d0882112972. xpce's objects hold no terms.
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
int(i) = X.toInt(i)
num(x) = x === nothing ? nothing : X.valInt(x)

X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])
new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)

@testset "constant.c" begin
    for (o, name, summary) in (
        (X.NIL, X.NAME_nil, "Representation of not-filled, nothing"),
        (X.DEFAULT, X.NAME_default, "Representation of default/optional"),
        (X.CLASSDEFAULT, X.NAME_classDefault, "Use class-variable value")
    )
        c = X.Constant(o)
        @test c.name == name && X.equalCharArray(c.summary, X.CtoName(summary), X.OFF)
        @test X.classOfObject(c) == X.GD.ClassConstant && X.isProtectedObj(c) &&
            !X.isCreatingObj(c)
        @test X.getObjectAssoc(name) == c                   # newAssoc: @nil, @default, @class_default
    end
    c = X.Constant(new(:ClassConstant, X.NAME_x, X.CtoString("a letter")))        # constant.c:75: summary=string is needed
    @test c.name == X.NAME_x && X.isProtectedObj(c)
end
