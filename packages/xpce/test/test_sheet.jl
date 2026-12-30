# ORIGINAL: test of packages/xpce/src/adt/sheet.jl. No xpce runs beside this one: every expected value is worked out from
# adt/sheet.c at 8d0882112972. xpce's objects hold no terms.
#
# The set "by hand" needs h/, ker/object.jl, adt/chain.jl and adt/sheet.jl only: a sheet without a class whose attributes have
# numbers for names and values. Those named "after the boot" need all of xpce.
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE

const ADDRESS = Ref(UInt(0x300000))
"A record for the struct behind `T` in fresh memory, without a class."
function fresh(::Type{T}) where {T}
    ADDRESS[] += 0x1000
    return T(X.instance(UInt(0), UInt(0), ADDRESS[], X.slotcount(T)))
end
int(i) = X.toInt(i)
num(x) = x === nothing ? nothing : X.valInt(x)
function attribute(name::Int, value::Int)
    a = fresh(X.Attribute)
    a.name, a.value = int(name), int(value)
    X.setProtectedObj(a)                        # assignField counts no references of protected objects
    return a
end
function sheet(pairs...)
    ch = fresh(X.Chain)
    X.initialiseChainv(ch, length(pairs), X.PceAny[attribute(p...) for p in pairs])
    sh = fresh(X.Sheet)
    sh.attributes = ch
    return sh
end
"Names and values in order."
function pairs_(x)
    sh = X.Sheet(x)
    atts = [X.Attribute(X.getArgSheet(sh, int(i))) for i in 1:num(X.getAritySheet(sh))]
    return [num(a.name) => num(a.value) for a in atts]
end

@testset "by hand: look up, set, append" begin
    sh = sheet(1 => 10, 2 => 20)
    @test pairs_(sh) == [1 => 10, 2 => 20] && num(X.getAritySheet(sh)) == 2
    @test X.isAttributeSheet(sh, int(2)) && !X.isAttributeSheet(sh, int(3))
    @test num(X.getValueSheet(sh, int(1))) == 10 && X.getValueSheet(sh, int(3)) === nothing
    @test num(X.getMemberSheet(sh, int(2)).value) == 20 &&
        X.getMemberSheet(sh, int(3)) === nothing
    @test X.valueSheet(sh, int(1), int(11)) && pairs_(sh) == [1 => 11, 2 => 20]
    # ->append of a name that is there sets its value; the attribute itself is not taken
    a = attribute(2, 21)
    @test X.appendSheet(sh, a) && pairs_(sh) == [1 => 11, 2 => 21] &&
        X.getMemberSheet(sh, int(2)) != a
    a = attribute(3, 30)
    @test X.appendSheet(sh, a) && pairs_(sh) == [1 => 11, 2 => 21, 3 => 30] &&
        X.getMemberSheet(sh, int(3)) == a
end

@testset "tables" begin
    @test length(X.sheet_decls.send_methods) == 8 && length(X.sheet_decls.get_methods) == 6
    # the variable has another name than the field
    @test X.sheet_decls.variables[1].name == X.NAME_members &&
        X.sheet_decls.term_arity == X.ARGC_UNKNOWN
end

X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])
new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)

@testset "after the boot" begin
    sh = X.Sheet(new(:ClassSheet, new(:ClassAttribute, int(1), int(10))))
    @test X.valueSheet(sh, int(2), int(20)) && pairs_(sh) == [1 => 10, 2 => 20]     # a new name
    names = X.getAttributeNamesSheet(sh)
    @test [num(X.getNth1Chain(names, int(i))) for i in 1:num(names.size)] == [1, 2]
    # the copy has a chain of its own with the same attributes
    c = X.getCopySheet(sh)
    @test c != sh && c.attributes != sh.attributes &&
        X.getMemberSheet(c, int(1)) == X.getMemberSheet(sh, int(1))
    @test X.deleteSheet(sh, int(1)) && !X.deleteSheet(sh, int(1)) && pairs_(sh) == [2 => 20]
    @test pairs_(c) == [1 => 10, 2 => 20]
    # a selector that is no method is a name
    @test X.catchAllSheet(sh, X.NAME_colour, int(5)) &&
        num(X.getCatchAllSheet(sh, X.NAME_colour)) == 5
    @test X.forAllSheet(sh, new(:ClassAnd)) && !X.forAllSheet(sh, new(:ClassOr)) &&
        X.forSomeSheet(sh, new(:ClassOr))
end
