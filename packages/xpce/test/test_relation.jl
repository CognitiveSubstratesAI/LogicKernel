# ORIGINAL: test of packages/xpce/src/rel/relation.jl. The expected values are read from relation.c (no xpce runs here).
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
int(i) = X.toInt(i)

@testset "relation.c" begin
    a, b = new(:ClassPoint, int(1), int(2)), new(:ClassPoint, int(3), int(4))
    r = new(:ClassRelation)
    @test X.ignoreReleation(r, a, b)
    @test X.createRelation(r, a, b)                 # ->forwards, which does nothing here
    @test X.Point(b).x == int(3)
    # a subclass answers with its own ->forwards
    @test X.createRelation(new(:ClassIdentity, X.NAME_x), a, b)
    @test X.Point(b).x == int(1)
    @test [r.name for r in X.relation_decls.send_methods] ==
        [X.NAME_backwards, X.NAME_create, X.NAME_forwards]
end
