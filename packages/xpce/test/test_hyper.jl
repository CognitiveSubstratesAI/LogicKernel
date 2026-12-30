# ORIGINAL: test of packages/xpce/src/rel/hyper.jl. The expected values are read from hyper.c (no xpce runs here).
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
int(i) = X.toInt(i)

@testset "hyper.c" begin
    a, b = new(:ClassPoint), new(:ClassPoint)
    h = X.Hyper(new(:ClassHyper, a, b))
    @test h.from == a && h.to == b
    @test h.forward_name == X.NAME_hypered && h.backward_name == X.NAME_hypered
    @test X.onFlag(a, X.F_HYPER) && X.onFlag(b, X.F_HYPER)

    g = X.Hyper(new(:ClassHyper, a, b, X.NAME_parent))
    @test g.forward_name == X.NAME_parent && g.backward_name == X.NAME_parent
    g = X.Hyper(new(:ClassHyper, a, b, X.NAME_parent, X.NAME_member))
    @test g.forward_name == X.NAME_parent && g.backward_name == X.NAME_member

    # freeing one side frees the relation (unlinkHypersObject); a chain_hyper takes the other side along, from either side
    for (class, takes) in ((:ClassChainHyper, true), (:ClassHyper, false)), side in 1:2
        p = (new(:ClassPoint), new(:ClassPoint))
        h = new(class, p...)
        foreach(X.addCodeReference, (p..., h))          # the records stay
        @test X.freeObject(p[side])
        @test X.isFreedObj(h) && X.isFreedObj(p[side])
        @test X.isFreedObj(p[3 - side]) == takes
    end
    @test length(X.hyper_decls.send_methods) == 5
end
