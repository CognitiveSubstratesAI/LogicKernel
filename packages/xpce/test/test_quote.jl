# ORIGINAL: test of packages/xpce/src/msg/quote.jl. The expected values are read from quote.c (no xpce runs here).
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

new(class::String, args...) = X.newObject(X.CtoName(class), args...)
int(i) = X.toInt(i)
const v = X.Arg(9)
"Code that gives `v` the global value `x`."
set(x) = new("assign", v, x, X.NAME_global)
clear() = X.assignVar(v, X.NIL, X.NAME_global)
value() = X.getValueVar(v)

@testset "quote.c" begin
    q = new("quote_function", v)
    # a quote_function is no function (declarations.c:479): it is read (type.c:379), never executed
    @test !X.isFunction(q) && X.QuoteFunction(q).function == v
end
