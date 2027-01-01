# ORIGINAL: gra/transform.c, the 2D affine transform. Expected values are worked out from the C.
include("bare_records.jl")

const Transform_ = bareclass(10, 11)
const Tuple_ = bareclass(12, 13)
const Point_ = bareclass(14, 15)
const Area_ = bareclass(16, 17)
X.GD.ClassTransform = Transform_
X.GD.ClassTuple = Tuple_
X.GD.ClassPoint = Point_
X.GD.ClassArea = Area_
X.GD.TypeNum = bare(X.PceType, Other_)

matrix(xx, xy, yx, yy, tx, ty) = bare(
    X.Transform, Transform_;
    xx=X.toNum(xx), xy=X.toNum(xy), yx=X.toNum(yx), yy=X.toNum(yy), tx=X.toNum(tx),
    ty=X.toNum(ty)
)
"xx, xy, yx, yy, tx, ty"
six(t) = X.valNum.((t.xx, t.xy, t.yx, t.yy, t.tx, t.ty))
near(a, b) = all(abs.(a .- b) .< 1.0e-12)
num(d) = X.toNum(Float64(d))
quarter() = matrix(0.0, -1.0, 1.0, 0.0, 0.0, 0.0)            # (x, y) -> (-y, x)

# ker/type.c: every number passes, everything else fails
replace_function(:checkType, (v, _, _) -> X.isInteger(v) ? v : nothing)
replace_function(:errorPce, false)
replace_function(
    :answerObject,
    function (class, args...)
        class == Transform_ && return bare(X.Transform, Transform_)
        class == Point_ && return bare(X.Point, Point_; x=args[1], y=args[2])
        return bare(X.Area, Area_; x=args[1], y=args[2], w=args[3], h=args[4])
    end
)

@testset "transformSnapInt" begin
    @test X.transformSnapInt(3.0 - 1.0e-10) === 3.0
    @test X.transformSnapInt(2.99) === 2.99
    @test X.transformSnapInt(-0.5) === -0.5
    @test X.transformSnapInt(-7.0 + 1.0e-10) === -7.0
    # the distance allowed grows with the number: 1e-9 * |v|
    @test X.transformSnapInt(1.0e6 + 5.0e-4) === 1.0e6
    @test X.transformSnapInt(1.0e5 + 5.0e-4) === 1.0e5 + 5.0e-4
end

@testset "operations are applied to the point first" begin
    t = matrix(9.0, 9.0, 9.0, 9.0, 9.0, 9.0)
    @test X.identityTransform(t) && six(t) == (1.0, 0.0, 0.0, 1.0, 0.0, 0.0)
    @test X.scaleTransform(t, num(2), num(4)) && six(t) == (2.0, 0.0, 0.0, 4.0, 0.0, 0.0)
    @test X.translateTransform(t, num(10), num(20)) &&
        six(t) == (2.0, 0.0, 0.0, 4.0, 20.0, 80.0)
    @test X.scaleTransform(t, num(3), X.DEFAULT) &&
        six(t) == (6.0, 0.0, 0.0, 12.0, 20.0, 80.0)

    @test X.setTransform(t, num(2), num(0), num(0), num(4), num(5), num(7))
    @test X.shearTransform(t, num(2), num(3)) && six(t) == (2.0, 4.0, 12.0, 4.0, 5.0, 7.0)

    X.identityTransform(t)
    @test X.rotateTransform(t, num(90)) && near(six(t), (0.0, -1.0, 1.0, 0.0, 0.0, 0.0))
    X.setTransform(t, num(2), num(3), num(4), num(5), num(6), num(7))
    @test X.rotateTransform(t, num(90)) && near(six(t), (3.0, -2.0, 5.0, -4.0, 6.0, 7.0))
end

@testset "compose and invert" begin
    t = quarter()
    @test X.composeTransform(t, matrix(1.0, 0.0, 0.0, 1.0, 10.0, 20.0))
    @test six(t) == (0.0, -1.0, 1.0, 0.0, -20.0, 10.0)
    t = matrix(1.0, 0.0, 0.0, 1.0, 10.0, 20.0)
    @test X.composeTransform(t, quarter()) && six(t) == (0.0, -1.0, 1.0, 0.0, 10.0, 20.0)
    t = matrix(1.0, 2.0, 3.0, 4.0, 5.0, 6.0)
    @test X.composeTransform(t, matrix(7.0, 8.0, 9.0, 10.0, 11.0, 12.0))
    @test six(t) == (25.0, 28.0, 57.0, 64.0, 40.0, 87.0)

    t = matrix(2.0, 0.0, 0.0, 4.0, 5.0, 7.0)
    @test X.determinantTransform(t) === 8.0
    @test X.invertTransform(t) && six(t) == (0.5, 0.0, 0.0, 0.25, -2.5, -1.75)
    t = matrix(1.0, 2.0, 3.0, 4.0, 5.0, 6.0)
    @test X.determinantTransform(t) === -2.0
    @test X.invertTransform(t) && six(t) == (-2.0, 1.0, 1.5, -0.5, 4.0, -4.5)
    t = matrix(1.0, 2.0, 2.0, 4.0, 5.0, 6.0)
    @test !X.invertTransform(t) && six(t) == (1.0, 2.0, 2.0, 4.0, 5.0, 6.0)
    @test X.getInverseTransform(t) === nothing

    t = matrix(2.0, 0.0, 0.0, 4.0, 5.0, 7.0)
    i = X.getInverseTransform(t)
    @test six(i) == (0.5, 0.0, 0.0, 0.25, -2.5, -1.75) &&
        six(t) == (2.0, 0.0, 0.0, 4.0, 5.0, 7.0)
    @test X.copyTransform(t, i) && six(t) == six(i)
end

@testset "initialise: scale, rotate, shear, in this order" begin
    pair(a, b) = bare(X.PceTuple, Tuple_; first=a, second=b)
    t = bare(X.Transform, Transform_)
    @test X.initialiseTransform(t, X.DEFAULT, X.DEFAULT, X.DEFAULT)
    @test X.transformIsIdentity(t)
    @test X.initialiseTransform(t, num(90), pair(num(2), num(3)), X.DEFAULT)
    @test near(six(t), (0.0, -2.0, 3.0, 0.0, 0.0, 0.0))
    @test X.initialiseTransform(t, X.DEFAULT, num(3), pair(num(2), num(5)))
    @test six(t) == (3.0, 6.0, 15.0, 3.0, 0.0, 0.0)
    calls()
    p = pair(num(2), X.NIL)
    @test !X.initialiseTransform(t, X.DEFAULT, p, X.DEFAULT)
    @test last(calls()) == (:errorPce, X.NIL, X.NAME_unexpectedType, X.GD.TypeNum)
end

@testset "points" begin
    t = matrix(2.0, 0.0, 0.0, 4.0, 5.0, 7.0)
    x, y = Ref(0.0), Ref(0.0)
    X.transformPoint(t, 1.0, 2.0, x, y)
    @test (x[], y[]) == (7.0, 15.0)
    X.transformPoint(quarter(), 1.0, 2.0, x, y)
    @test (x[], y[]) == (-2.0, 1.0)

    @test X.transformIsIdentity(matrix(1.0, 0.0, 0.0, 1.0, 0.0, 0.0))
    for i in 1:6
        v = [1.0, 0.0, 0.0, 1.0, 0.0, 0.0]
        v[i] += 0.5
        @test !X.transformIsIdentity(matrix(v...))
    end
end

@testset "bounding box of an area" begin
    function box(t, a)
        out = area(0, 0, 0, 0)
        X.transformAreaToIntAABB(t, a, out)
        return numbers(out)
    end
    @test box(quarter(), area(1, 2, 3, 4)) == (-6, 1, 4, 3)
    @test box(matrix(-1.0, 0.0, 0.0, 1.0, 0.0, 0.0), area(1, 2, 3, 4)) == (-4, 2, 3, 4)
    # rounded outward: 0.5 .. 1.5
    @test box(matrix(0.5, 0.0, 0.0, 0.5, 0.0, 0.0), area(1, 1, 2, 2)) == (0, 0, 2, 2)
    # sin(180 degrees) is 1.2e-16: without the snap the height would be 2
    half = matrix(1.0, 0.0, 0.0, 1.0, 0.0, 0.0)
    X.rotateTransform(half, num(180))
    @test box(half, area(0, 0, 3, 1)) == (-3, -1, 3, 1)
    a = area(1, 2, 3, 4)
    X.transformAreaToIntAABB(quarter(), a, a)
    @test numbers(a) == (-6, 1, 4, 3)
end

@testset "<-apply" begin
    p = bare(X.Point, Point_; x=int(1), y=int(2))
    q = X.Point(X.getApplyTransform(matrix(0.5, 0.0, 0.0, 0.5, 0.0, 0.0), p))
    @test (X.valInt(q.x), X.valInt(q.y)) == (1, 1)            # 0.5 and 1.0: a half goes up
    a = bare(X.Area, Area_; x=int(1), y=int(2), w=int(3), h=int(4))
    @test numbers(X.Area(X.getApplyTransform(quarter(), a))) == (-6, 1, 4, 3)
    @test X.getApplyTransform(quarter(), int(3)) === nothing
end

@testset "declaration" begin
    @test [r.name for r in X.var_transform] ==
        [X.NAME_xx, X.NAME_xy, X.NAME_yx, X.NAME_yy, X.NAME_tx, X.NAME_ty]
    @test all(r.flags == X.IV_BOTH for r in X.var_transform)
    @test all(r.arity == (
        if r.types isa Vector
            length(r.types)
        elseif r.types === nothing
            0
        else
            1
        end
    )
              for r in X.send_transform)
end
