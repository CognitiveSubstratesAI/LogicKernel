# ORIGINAL: S13X01's test of packages/xpce/src/ker/behaviour.jl. No xpce runs beside this one, so every expected value is worked
# out from ker/behaviour.c at 8d0882112972. xpce's objects hold no terms. The set "after the boot" needs all of xpce.
using Test

isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
const GD = X.GD

"An object of a class that is in no table."
function made(::Type{T}) where {T}
    class = X.Class(X.instance(UInt(0), UInt(0), UInt(0x2000), X.slotcount(X.Class)))
    class.un_answer = X.OFF
    o = T(X.instance(UInt(0), UInt(0), UInt(0x1000), X.slotcount(T)))
    X.initHeaderObj(o, class)
    return o
end

@testset "initialise" begin
    b = made(X.Behaviour)
    @test X.initialiseBehaviour(b, X.NAME_append, X.DEFAULT)
    @test b.name == X.NAME_append
    @test b.context == X.NIL                    # @default is @nil
    @test b.dflags == UInt(1) | X.D_SYSTEM      # ->initialise of program_object

    b = made(X.Behaviour)
    context = made(X.Area)
    @test X.initialiseBehaviour(b, X.NAME_append, context)
    @test b.context == context
    @test X.refsObject(context) == 1
end

@testset "declaration" begin
    decls = X.behaviour_decls
    @test (decls.nvar, decls.nsend, decls.nget, decls.nclassvars) == (2, 1, 0, 0)
    @test decls.term_arity == 2
    @test decls.term_names == [X.NAME_name, X.NAME_context]
end

GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

@testset "after the boot: class behaviour" begin
    class = GD.ClassBehaviour
    X.realiseClass(class)
    @test class.super_class == GD.ClassProgramObject
    @test X.valInt(class.slots) == 3            # dflags, name, context
    # a clone keeps the class it belongs to
    @test X.getCloneStyleVariable(X.getInstanceVariableClass(class, X.NAME_context)) ==
        X.NAME_reference
    @test X.getCloneStyleVariable(X.getInstanceVariableClass(class, X.NAME_name)) ==
        X.NAME_recursive
end
