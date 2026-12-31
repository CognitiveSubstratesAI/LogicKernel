# ORIGINAL: S13X03's test of packages/xpce/src/ker/global.jl. No xpce runs beside this one, so every expected value is worked
# out from ker/global.c at 8d0882112972; the numbers in the comments are its lines. xpce's objects hold no terms.
#
# The first sets need only h/, txt/str.jl and ker/global.jl; those named "after the boot" need all of xpce.
using Test

isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE

"A record for the struct behind `T` in fresh memory, without a class."
fresh(::Type{T}) where {T} = T(X.instance(UInt(0), UInt(0), UInt(0x1000), X.slotcount(T)))
pcestring(s::String) =
    X.PceString(ncodeunits(s), false, false, 0, Vector{UInt8}(codeunits(s)))
"A name that is in no table."
function handname(s::String)
    n = fresh(X.Name)
    n.data = pcestring(s)
    return n
end

@testset "globals: the table" begin
    # 42 to 102
    @test length(X.globals) == 61
    @test X.globals[1].reference == X.NAME_display &&
        X.globals[1].classname == X.NAME_display
    @test X.globals[end].reference == X.NAME_spaceRubber
    @test X.globals[end].classname == X.NAME_rubber
    @test allunique(X.instance(g.reference) for g in X.globals)
    row = only(g for g in X.globals if g.reference == X.NAME_notObtained)
    @test row.classname == X.NAME_classVariable
end

@testset "isFontReference: two separators and a digit" begin
    # 139: the first and the last separator differ, a digit follows the last
    @test X.isFontReference(handname("helvetica_bold_12"))
    @test !X.isFontReference(handname("helvetica_12"))
    @test !X.isFontReference(handname("a_b_c"))
    @test !X.isFontReference(handname("display"))
end

# ── after the boot ──────────────────────────────────────────────────────────

X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])
const GD = X.GD
name(s::String) = X.CtoName(s)
"The text of a name or string."
text(x) = X.strName(x)

@testset "after the boot: findGlobal" begin
    @test X.findGlobal(name("pce")) == GD.PCE           # 152: known already
    # 155: the class variable machinery makes its two objects when class class_variable is realised
    @test X.realiseClassOfGlobal(X.NAME_notObtained)
    @test X.findGlobal(X.NAME_notObtained) == X.S_classvar.NotObtained
    @test !X.realiseClassOfGlobal(name("no_such_global"))
end
