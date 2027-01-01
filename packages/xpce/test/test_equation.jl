# ORIGINAL: test of packages/xpce/src/ari/equation.jl. The expected values are read from equation.c (no xpce runs here).
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
int(i) = X.toInt(i)

"The value of `var` in equation `e`."
value(e, var) = X.getVarEquationv(e, var, 0, X.PceAny[])

@testset "equation.c" begin
    x, y = X.GD.VarX, X.GD.VarY

    @test value(new(:ClassEquation, x, new(:ClassPlus, int(3), int(4))), x) == int(7)
    @test value(new(:ClassEquation, new(:ClassPlus, x, int(2)), int(10)), x) == int(8)
    @test value(new(:ClassEquation, new(:ClassPlus, int(2), x), int(10)), x) == int(8)
    @test value(new(:ClassEquation, new(:ClassMinus, x, int(2)), int(3)), x) == int(5)
    @test value(new(:ClassEquation, new(:ClassTimes, x, int(4)), int(10)), x) ==
        X.toNum(2.5)
    @test value(new(:ClassEquation, new(:ClassTimes, int(4), x), int(12)), x) == int(3)
    @test value(new(:ClassEquation, new(:ClassDivide, x, int(4)), int(3)), x) == int(12)
    # nested, and the variable on the right-hand side
    nested = new(:ClassPlus, new(:ClassTimes, x, int(2)), int(1))
    @test value(new(:ClassEquation, int(9), nested), x) == int(4)

    # get(e, var, x, y = 5): the bindings are set in a local environment
    e = new(:ClassEquation, x, new(:ClassPlus, y, int(1)))
    b = new(:ClassEquation, y, int(5))
    @test X.getVarEquationv(e, x, 1, X.PceAny[b]) == int(6)
    @test X.getVarEquationv(e, x, 0, X.PceAny[]) == int(1)      # y is ZERO again
    # a binding whose left side is no variable
    @test X.getVarEquationv(e, x, 1, X.PceAny[new(:ClassEquation, int(1), int(5))]) ===
        nothing
end

@testset "comparisons" begin
    holds(class, l, r) = X.executeCode(new(class, l, r))
    n = X.toNum(3.5)
    for (class, less, equal, greater) in (
        (:ClassLess, true, false, false),
        (:ClassLessEqual, true, true, false),
        (:ClassGreater, false, false, true),
        (:ClassGreaterEqual, false, true, true)
    )
        @test holds(class, int(3), int(4)) == less
        @test holds(class, int(4), int(4)) == equal
        @test holds(class, int(4), int(3)) == greater
        @test holds(class, int(3), n) == less           # integer against double
        @test holds(class, n, n) == equal
        @test holds(class, int(4), n) == greater
    end
    @test holds(:ClassEquation, int(3), int(3))
    @test holds(:ClassEquation, n, n)
end
