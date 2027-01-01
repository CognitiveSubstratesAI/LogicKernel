# ORIGINAL: test of packages/xpce/src/rel/constraint.jl. The expected values are read from constraint.c (no xpce runs here).
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
int(i) = X.toInt(i)

@testset "constraint.c" begin
    a, b = new(:ClassPoint, int(1), int(2)), new(:ClassPoint, int(3), int(4))
    id = new(:ClassIdentity, X.NAME_x)
    c = X.Constraint(new(:ClassConstraint, a, b, id))

    @test c.from == a && c.to == b && c.locked == X.NAME_none
    @test X.Point(b).x == int(1)                    # forwardCreateConstraint
    X.Point(b).x = int(7)                           # C runs constraints in updateConstraintsObject only
    X.updateConstraintsObject(b)                    # backwards
    @test X.Point(a).x == int(7)
    X.Point(a).x = int(9)
    X.updateConstraintsObject(a)                    # forwards
    @test X.Point(b).x == int(9)

    # the lock names the side that may not be sent to
    @test X.lockConstraint(c, a) && c.locked == X.NAME_back
    @test !X.lockConstraint(c, b)
    @test !X.executeConstraint(c, b)
    @test X.unlockConstraint(c, b) && c.locked == X.NAME_back
    @test X.unlockConstraint(c, a) && c.locked == X.NAME_none
    @test X.lockConstraint(c, b) && c.locked == X.NAME_front
    @test !X.executeConstraint(c, a)
    @test X.unlockConstraint(c, b) && c.locked == X.NAME_none

    @test X.toConstraint(c, X.NIL) && X.isNil(c.to)
    @test !X.executeConstraint(c, a)
    X.Point(a).x = int(1)
    X.updateConstraintsObject(a)
    @test X.Point(b).x == int(9)

    # `only` keeps the direction it names: the other one is locked
    one(only) = X.Constraint(
        new(:ClassConstraint, new(:ClassPoint), new(:ClassPoint), id, only)
    ).locked
    @test one(X.NAME_forwards) == X.NAME_backwards
    @test one(X.NAME_backwards) == X.NAME_forwards
    @test X.constraint_decls.term_arity == 3
end
