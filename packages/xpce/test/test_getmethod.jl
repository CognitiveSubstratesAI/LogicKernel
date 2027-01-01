# ORIGINAL: S13X01's test of packages/xpce/src/ker/getmethod.jl. No xpce runs beside this one, so every expected value is worked
# out from ker/getmethod.c and createMethod() of ker/method.c at 8d0882112972. All of it needs the boot (ker/self.c:
# pceInitialise). xpce's objects hold no terms.
using Test

isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
const GD = X.GD

GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

@testset "make a get method" begin
    types = X.PceVector(X.newObject(GD.ClassVector, GD.TypeInt))
    f = X.GetFunc((receiver, i) -> X.toInt(X.valInt(i) + 1))
    m = X.createGetMethod(X.NAME_member, GD.TypeInt, types, X.NIL, f)
    @test X.classOfObject(m) == GD.ClassGetMethod
    @test !X.isCreatingObj(m)
    @test m.name == X.NAME_member
    @test m.return_type == GD.TypeInt
    @test m.types == types
    @test m.function === f
    @test all(X.isNil, (m.context, m.summary, m.source, m.message))

    # <-get: receiver and arguments
    area = X.newObject(GD.ClassArea)
    @test X.getPCE(m, X.NAME_get, area, X.toInt(3)) === X.toInt(4)
end

@testset "initialise" begin
    f = X.newObject(GD.ClassQuoteFunction, X.newObject(GD.ClassProgn))
    m = X.GetMethod(X.newObject(GD.ClassGetMethod, X.NAME_x, X.DEFAULT, X.DEFAULT, f))
    @test m.return_type == GD.TypeUnchecked     # @default
    @test X.valInt(m.types.size) == 0
    m = X.GetMethod(X.newObject(GD.ClassGetMethod, X.NAME_x, GD.TypeInt, X.DEFAULT, f))
    @test m.return_type == GD.TypeInt
end

@testset "class get_method" begin
    class = GD.ClassGetMethod
    X.realiseClass(class)
    @test class.super_class == GD.ClassMethod
    @test X.valInt(class.instance_size) == X.structsize(X.GetMethod)
    terms = class.term_names
    names = [X.Name(terms.elements[i]) for i in 1:X.valInt(terms.size)]
    @test names == [X.NAME_name, X.NAME_returnType, X.NAME_types, X.NAME_summary]
end
