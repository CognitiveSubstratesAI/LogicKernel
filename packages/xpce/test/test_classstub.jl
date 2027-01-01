# ORIGINAL: S13X01's test of packages/xpce/src/ker/classstub.jl. Upstream does not build this file, so no class class_stub exists
# and the functions are called directly. Every expected value is worked out from ker/classstub.c at 8d0882112972. All of it needs
# the boot (ker/self.c: pceInitialise). xpce's objects hold no terms.
using Test

isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
const GD = X.GD

GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

"A stub without values; class program_object stands for the class it has no declaration of."
function newstub()
    stub = X.ClassStub(X.alloc(X.structsize(X.ClassStub)))
    X.initHeaderObj(stub, GD.ClassProgramObject)
    stub.sub_classes = X.NIL
    return stub
end
name(s::String) = X.CtoName(s)

@testset "make, find and describe a stub" begin
    n = name("stub_x01")
    stub = newstub()
    @test X.getConvertClassStub(GD.ClassClass, n) === nothing
    @test X.getLookupClassStub(GD.ClassClass, n, X.DEFAULT, X.DEFAULT) === nothing
    @test X.initialiseClassStub(stub, n, GD.ClassArea, X.DEFAULT)
    @test stub.name == n
    @test X.isNil(stub.summary)                 # @default is @nil
    @test stub.creator == X.NAME_host           # the boot is over
    @test stub.super_class == GD.ClassArea
    @test X.memberChain(GD.ClassArea.sub_classes, stub)

    @test X.getConvertClassStub(GD.ClassClass, n) == stub
    @test !X.initialiseClassStub(newstub(), n, GD.ClassArea, X.DEFAULT)     # the name is taken

    text = X.StringObj(X.newObject(GD.ClassString, name("about it")))
    @test X.getLookupClassStub(GD.ClassClass, n, GD.ClassArea, text) == stub
    @test stub.summary == text
    @test X.getLookupClassStub(GD.ClassClass, n, GD.ClassChain, X.DEFAULT) === nothing

    @test X.getManIdClass_classstub(stub) == name("C.stub_x01")
    @test X.getManIndicatorClass_classstub(stub) == name("C")
    @test X.getSubClassesClassStub(stub) === nothing
    @test X.getRealiseClassStub(stub) === nothing

    # without a class class_stub nothing is passed on
    argv = X.PceAny[X.NAME_name]
    @test !X.catchAllClassStubv(stub, 1, argv)
    @test X.getCatchAllClassStubv(stub, 1, argv) === nothing

    # for the test files behind this one in the same process: only classes in the table
    @test X.deleteHashTable(GD.classTable, n) &&
        X.deleteChain(GD.ClassArea.sub_classes, stub)
end

@testset "declaration" begin
    decls = X.classStub_decls
    @test (decls.nvar, decls.nsend, decls.nget, decls.nclassvars) == (5, 2, 7, 0)
    @test decls.term_names == [X.NAME_name, X.NAME_super, X.NAME_summary]
end
