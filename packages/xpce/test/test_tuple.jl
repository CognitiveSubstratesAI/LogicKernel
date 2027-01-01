# ORIGINAL: test of packages/xpce/src/adt/tuple.jl. No xpce runs beside this one: every expected value is worked out from
# adt/tuple.c at 8d0882112972. xpce's objects hold no terms.
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
int(i) = X.toInt(i)
num(x) = x === nothing ? nothing : X.valInt(x)

X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])
new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)

@testset "tuple.c" begin
    t = X.PceTuple(new(:ClassTuple, int(1), X.NAME_x))
    @test num(t.first) == 1 && t.second == X.NAME_x
    @test X.initialiseTuple(t, X.NIL, int(2)) && X.isNil(t.first) && num(t.second) == 2
    @test [v.name for v in X.tuple_decls.variables] == [X.NAME_first, X.NAME_second]
    @test X.tuple_decls.term_arity == 2 &&
        X.tuple_decls.term_names == [X.NAME_first, X.NAME_second]
end
