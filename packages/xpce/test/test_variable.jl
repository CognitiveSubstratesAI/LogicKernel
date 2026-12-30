# ORIGINAL: S13X03's test of packages/xpce/src/ker/variable.jl. No xpce runs beside this one, so every expected value is worked
# out from ker/variable.c at 8d0882112972; the numbers in the comments are its lines. xpce's objects hold no terms.
#
# The first sets need only h/, ker/programobject.jl and ker/variable.jl; those named "after the boot" need all of xpce.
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
int(i) = X.toInt(i)

@testset "clone and save style" begin
    # 116 to 129 and 139 to 142: one flag per style
    var = fresh(X.Variable)
    for style in (
        X.NAME_recursive, X.NAME_reference, X.NAME_value, X.NAME_alien, X.NAME_nil,
        X.NAME_referenceChain
    )
        @test X.cloneStyleVariable(var, style)
        @test X.getCloneStyleVariable(var) == style
    end
    @test X.saveStyleVariable(var, X.NAME_nil)
    @test X.getSaveStyleVariable(var) == X.NAME_nil
    @test X.getCloneStyleVariable(var) == X.NAME_referenceChain     # the other flags stay
    @test X.saveStyleVariable(var, X.NAME_normal)
    @test X.getSaveStyleVariable(var) == X.NAME_normal

    # an unknown style fails, with the flags cleared first
    @test !X.cloneStyleVariable(var, X.NAME_normal)
    @test X.getCloneStyleVariable(var) === nothing
    @test !X.saveStyleVariable(var, X.NAME_value)
    @test X.getSaveStyleVariable(var) === nothing
end

@testset "access" begin
    var = fresh(X.Variable)
    type = fresh(X.PceType)
    var.type = type
    for (access, send, get) in (
        (X.NAME_both, true, true), (X.NAME_send, true, false), (X.NAME_get, false, true),
        (X.NAME_none, false, false)
    )
        var.access = access
        @test X.sendAccessVariable(var) == send
        @test X.getAccessVariable(var) == get
        @test (X.getReturnTypeVariable(var) == type) == get
        # the only argument is number 1, which is the default
        @test (X.getArgumentTypeVariable(var, X.DEFAULT) == type) == send
        @test (X.getArgumentTypeVariable(var, int(1)) == type) == send
        @test X.getArgumentTypeVariable(var, int(2)) === nothing
    end
end

@testset "the declaration" begin
    d = X.variable_decls
    @test (d.nvar, d.nsend, d.nget, d.nclassvars, d.term_arity) == (7, 8, 14, 0, 3)
    @test X.var_variable[3].context == X.SendFunc(X.typeVariable)
    @test X.var_variable[3].flags == X.IV_GET | X.IV_STORE
    @test X.T_send_variable == ["receiver=object", "value=unchecked"]
end

# ── after the boot ──────────────────────────────────────────────────────────

X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])
const GD = X.GD
name(s::String) = X.CtoName(s)
"The text of a name or string."
text(x) = X.strName(x)

@testset "after the boot: createVariable" begin
    v = X.createVariable(name("x"), GD.TypeInt, X.DEFAULT)
    @test v.access == X.NAME_both                       # the default access
    @test v.offset == int(0)
    @test X.isNil(v.alloc_value) && X.isNil(v.init_function)
    @test X.getCloneStyleVariable(v) == X.NAME_recursive
    @test X.getSaveStyleVariable(v) == X.NAME_normal
    @test X.getTypesVariable(v).size == int(1)

    # the context is @nil
    @test text(X.getContextNameVariable(v)) == "???"
    @test text(X.getPrintNameVariable(v)) == "??? <->x"
    @test text(X.getManIdVariable(v)) == "V.???.x"
    @test text(X.getAccessArrowVariable(v)) == "<->"

    # a type that takes @default and not @nil starts as @default
    v = X.createVariable(name("y"), X.CtoType("[int]"), X.NAME_get)
    @test X.isDefault(v.alloc_value)
    @test X.getTypesVariable(v).size == int(0)

    # an alien variable has no value to clone or allocate
    v = X.createVariable(name("z"), X.CtoType("alien:void *"), X.NAME_none)
    @test v.alloc_value === nothing
    @test X.getCloneStyleVariable(v) == X.NAME_alien
    @test X.getTypesVariable(v) === nothing
end

@testset "after the boot: a value is shared or made by a function" begin
    v = X.createVariable(name("x"), X.CtoType("any"), X.NAME_both)
    @test X.initialValueVariable(v, int(3))
    @test v.alloc_value == int(3) && X.isNil(v.init_function)
    s = X.CtoString("text")
    @test X.initialValueVariable(v, s)
    @test X.isNil(v.alloc_value) && v.init_function == s
end
