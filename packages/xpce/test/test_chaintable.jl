# ORIGINAL: test of packages/xpce/src/adt/chaintable.jl. No xpce runs beside this one: every expected value is worked out from
# adt/chaintable.c at 8d0882112972. xpce's objects hold no terms.
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
int(i) = X.toInt(i)
num(x) = x === nothing ? nothing : X.valInt(x)

X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])
new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
function values_(ct, key)
    x = X.getMemberHashTable(ct, key)
    x === nothing && return nothing
    ch = X.Chain(x)
    return [num(X.getNth1Chain(ch, int(i))) for i in 1:num(ch.size)]
end

@testset "chaintable.c" begin
    ct = X.ChainTable(new(:ClassChainTable))
    k = X.NAME_x
    @test X.appendChainTable(ct, k, int(1)) && X.appendChainTable(ct, k, int(2)) &&
        values_(ct, k) == [1, 2]
    @test X.appendChainTable(ct, k, int(1)) && values_(ct, k) == [1, 2, 1]
    @test X.addChainTable(ct, k, int(2)) && values_(ct, k) == [1, 2, 1]             # is there
    @test X.addChainTable(ct, k, int(3)) && values_(ct, k) == [3, 1, 2, 1]          # else at the start
    @test X.prependChainTable(ct, k, int(3)) && values_(ct, k) == [3, 3, 1, 2, 1]
    @test X.addChainTable(ct, X.NAME_y, int(5)) &&
        X.prependChainTable(ct, X.NAME_width, int(6))
    @test values_(ct, X.NAME_y) == [5] && values_(ct, X.NAME_width) == [6] &&
        num(ct.size) == 3
    # one value, the last value with its key, all values
    @test X.deleteChainTable(ct, k, int(1)) && values_(ct, k) == [3, 3, 2, 1]
    @test !X.deleteChainTable(ct, k, int(9)) &&
        !X.deleteChainTable(ct, X.NAME_height, int(1))
    @test X.deleteChainTable(ct, X.NAME_y, int(5)) && values_(ct, X.NAME_y) === nothing &&
        num(ct.size) == 2
    @test X.deleteChainTable(ct, k, X.DEFAULT) && values_(ct, k) === nothing &&
        num(ct.size) == 1
    @test !X.deleteChainTable(ct, k, X.DEFAULT)
    @test length(X.chainTable_decls.send_methods) == 4 &&
        isempty(X.chainTable_decls.variables)
end
