# ORIGINAL: test of packages/xpce/src/rel/spatial.jl. The expected values are read from spatial.c (no xpce runs here).
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
int(i) = X.toInt(i)

@testset "spatial.c" begin
    xref, x, w = X.GD.VarXref, X.GD.VarX, X.GD.VarW
    half = new(:ClassPlus, x, new(:ClassDivide, w, int(2)))
    e = X.Equation(new(:ClassEquation, xref, half))
    @test X.getVar(e, xref, x, int(10), w, int(20)) == int(20)
    @test X.getVar(e, x, xref, int(20), w, int(20)) == int(10)
    @test X.getVar(e, xref, x, int(10), w, int(5)) == int(12)       # rfloat: (int)(12.5 + 0.4999999)

    X.assignVar(w, int(6), X.NAME_global)                            # the variables end at a NULL: @w keeps its own value
    @test X.getVar(e, xref, x, int(10), nothing, w, int(20)) == int(13)

    s = X.Spatial(new(:ClassSpatial, e))
    @test s.xFrom == e
    @test all(X.isNil, (s.yFrom, s.xTo, s.yTo, s.wTo, s.hTo))
    @test X.createSpatial(s, X.NIL, X.NIL)
    @test X.spatial_decls.term_arity == 6 && length(X.spatial_termnames) == 6
end
