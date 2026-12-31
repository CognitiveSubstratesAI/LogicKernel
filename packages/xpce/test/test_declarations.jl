# ORIGINAL: S13X03's test of packages/xpce/src/ker/declarations.jl. No xpce runs beside this one, so every expected value is worked
# out from ker/declarations.c at 8d0882112972; the numbers in the comments are its lines. xpce's objects hold no terms.
#
# The first set needs only h/ and ker/declarations.jl; the one named "after the boot" needs all of xpce.
using Test

isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE

row(n) = only(d for d in X.classdefs if d.name == n)

@testset "classdefs: the table" begin
    @test length(X.classdefs) == 204
    @test X.classdefs[1].name == X.NAME_and
    @test X.classdefs[1].super == X.NAME_code
    @test getfield(X.classdefs[1], :global) === :ClassAnd
    @test X.classdefs[1].summary == "Logical connective: and"
    @test X.classdefs[end].name == X.NAME_tableCell
    @test X.classdefs[end].super == X.NAME_layoutInterface

    # the root is the one class without a super-class
    @test X.isNil(row(X.NAME_object).super)
    @test count(d -> X.isNil(d.super), X.classdefs) == 1

    # every other super-class is a class of the table, and no class is there twice
    names = Set(X.instance(d.name) for d in X.classdefs)
    @test length(names) == 204
    @test all(d -> X.isNil(d.super) || X.rawptr(d.super) in names, X.classdefs)

    # the C's `&ClassX` is a field of GD
    @test all(d -> hasfield(X.PceState, getfield(d, :global)), X.classdefs)
    @test allunique(getfield(d, :global) for d in X.classdefs)
end

@testset "type_aliases" begin
    @test [a.alias for a in X.type_aliases] == ["button_name", "texture_name", "geometry"]
    @test X.type_aliases[1].description == "{left,middle,right}"
end

# ── after the boot ──────────────────────────────────────────────────────────

X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])
const GD = X.GD
name(s::String) = X.CtoName(s)
"The text of a name or string."
text(x) = X.strName(x)

@testset "after the boot: classes and aliases" begin
    @test all(d -> isdefined(GD, getfield(d, :global)), X.classdefs)
    # the classes named by an operator (initClassDefs)
    @test GD.ClassTimes.name == name("*")
    @test GD.ClassNonEqual.name == name("\\==")
    @test GD.ClassAssoc.super_class == GD.ClassCode
    @test GD.ClassBinding.super_class == GD.ClassObject
    @test X.nameToType(name("button_name")).kind == X.NAME_nameOf
end
