# ORIGINAL: S13X02's test of packages/xpce/src/ker/method.jl. No xpce runs beside this one, so every expected value is
# worked out from ker/method.c and the class tables of adt/chain.c at 8d0882112972. All of it needs the boot (ker/self.c:
# pceInitialise). xpce's objects hold no terms.
using Test

isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
const GD = X.GD

GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

int(i) = X.toInt(i)
name(s::String) = X.CtoName(s)
text(n) = X.strName(n)

const append = X.PceMethod(X.getSendMethodClass(GD.ClassChain, X.NAME_append))
const nth1 = X.PceMethod(X.getGetMethodClass(GD.ClassChain, X.NAME_nth1))

@testset "names for the manual" begin
    @test text(X.getPrintNameMethod(append)) == "chain ->append"
    @test text(X.getPrintNameMethod(nth1)) == "chain <-nth1"
    @test text(X.getManIdMethod(append)) == "M.chain.S.append"
    @test text(X.getManIdMethod(nth1)) == "M.chain.G.nth1"
    @test text(X.getManIndicatorMethod(append)) == "M"
    @test text(X.getContextNameMethod(append)) == "chain"
    @test text(X.getAccessArrowMethod(append)) == "->"
    @test text(X.getAccessArrowMethod(nth1)) == "<-"
end

@testset "the types of the arguments" begin
    @test X.getArgumentCountMethod(append) == int(1)
    @test X.equalType(X.getArgumentTypeMethod(nth1, int(1)), GD.TypeInt)    # "index=int"
    @test X.getArgumentTypeMethod(nth1, int(2)) === nothing

    # "member=any ...": further arguments count for none, and it is the type of all behind it
    ini = X.PceMethod(X.getSendMethodClass(GD.ClassChain, X.NAME_initialise))
    @test X.getArgumentCountMethod(ini) == int(0)
    last = X.getArgumentTypeMethod(ini, int(1))
    @test last.vector == X.ON
    @test X.getArgumentTypeMethod(ini, int(5)) == last

    @test X.equalTypeVector(append.types, append.types)
    @test !X.equalTypeVector(append.types, ini.types)
end

@testset "a method made at run time" begin
    types = X.newObject(GD.ClassVector, name("int"), name("[name]"))
    message = X.newObject(GD.ClassMessage, X.NIL, X.NAME_x)
    m = X.SendMethod(X.newObject(GD.ClassSendMethod, name("twice"), types, message))
    @test m.message == message
    @test m.name == name("twice")
    @test m.function === nothing                # implemented by the message
    @test X.isNil(m.context)
    # typesMethod() turns the names into types
    @test m.types.elements[1] == GD.TypeInt
    @test X.PceType(m.types.elements[2]).fullname == name("[name]")
    @test text(X.getPrintNameMethod(m)) == "SELF ->twice"
    @test X.offDFlag(m, X.D_HOSTMETHOD)

    t = X.getInstantiateTemplateMethod(m)
    @test t != m
    @test X.onFlag(t, X.F_TEMPLATE_METHOD)
    @test X.isNil(t.context)
    @test t.name == name("twice")

    @test X.typesMethod(m, X.DEFAULT)           # an empty vector
    @test m.types.size == int(0)
end

@testset "the method of a function" begin
    m = X.getMethodFromFunction(X.appendChain)
    @test X.SendMethod(m).function.f === X.appendChain
    m = X.getMethodFromFunction(X.getNth1Chain)
    @test X.GetMethod(m).function.f === X.getNth1Chain
    @test X.getMethodFromFunction(sin) == X.NIL

    # a class_stub in the class table has no slot `realised`: it is passed over
    stub = X.static_instance(X.slotcount(X.ClassStub))
    stub.flags = X.F_PROTECTED | X.OBJ_MAGIC
    stub.references = 1
    X.appendHashTable(X.GD.classTable, name("stub_x00g"), stub)
    @test X.getMethodFromFunction(sin) == X.NIL
    X.deleteHashTable(X.GD.classTable, name("stub_x00g"))
end
