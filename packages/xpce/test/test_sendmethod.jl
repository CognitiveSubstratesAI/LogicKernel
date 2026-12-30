# ORIGINAL: S13X01's test of packages/xpce/src/ker/sendmethod.jl. No xpce runs beside this one, so every expected value is worked
# out from ker/sendmethod.c and createMethod() of ker/method.c at 8d0882112972. All of it needs the boot (ker/self.c:
# pceInitialise). xpce's objects hold no terms.
using Test

isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
const GD = X.GD

GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

@testset "make a send method" begin
    types = X.PceVector(X.newObject(GD.ClassVector, GD.TypeInt))
    f = X.SendFunc((receiver, i) -> X.valInt(i) == 3)
    m = X.createSendMethod(X.NAME_append, types, X.NIL, f)
    @test X.classOfObject(m) == GD.ClassSendMethod
    @test X.isProperObject(m)
    @test !X.isCreatingObj(m)                   # createdObject()
    @test m.name == X.NAME_append
    @test m.types == types
    @test m.function === f
    @test all(X.isNil, (m.context, m.summary, m.source, m.message))
    @test X.onDFlag(m, X.D_SYSTEM)

    # ->send: receiver and arguments
    area = X.newObject(GD.ClassArea)
    @test X.sendPCE(m, X.NAME_send, area, X.toInt(3))
    @test !X.sendPCE(m, X.NAME_send, area, X.toInt(4))
end

@testset "class send_method" begin
    class = GD.ClassSendMethod
    X.realiseClass(class)
    @test class.super_class == GD.ClassMethod
    # a boot class: realiseBootClass (class.c:270-279, self.c:1667) puts @default over what makeClassSendMethod assigned
    @test X.isDefault(class.initialise_method)
    @test X.sendMethod_decls.term_arity == X.ARGC_INHERIT
    @test class.term_names == GD.ClassMethod.term_names
    @test X.valInt(class.instance_size) == X.structsize(X.SendMethod)
end
