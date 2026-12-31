# ORIGINAL: test of packages/xpce/src/ari/expression.jl. The expected values are read from expression.c (no xpce runs here).
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
int(i) = X.toInt(i)

function num(v)
    n = X.numeric_value()
    v isa Int ? (n.type=X.NV_INTEGER; n.value.i=v) : (n.type=X.NV_DOUBLE; n.value.f=v)
    return n
end
function ar(f, a, b)
    r = X.numeric_value()
    @test f(num(a), num(b), r)
    return r.type == X.NV_INTEGER ? r.value.i : r.value.f
end

@testset "expression.c: arithmetic" begin
    @test ar(X.ar_add, 3, 4) === 7
    @test ar(X.ar_add, typemax(Int), 1) === 2.0^63
    @test ar(X.ar_add, typemin(Int), -1) === -2.0^63
    @test ar(X.ar_add, 1, 0.5) === 1.5
    @test ar(X.ar_minus, 3, 4) === -1
    @test ar(X.ar_minus, typemin(Int), 1) === -2.0^63
    @test ar(X.ar_minus, typemax(Int), -1) === 2.0^63
    @test ar(X.ar_minus, 1.5, 1) === 0.5
    @test ar(X.ar_divide, 6, 3) === 2
    @test ar(X.ar_divide, 7, 2) === 3.5
    @test ar(X.ar_divide, 1, 0) === Inf
    @test ar(X.ar_int_divide, 7, 2) === 3
    @test ar(X.ar_int_divide, -7, 2) === -3
    @test ar(X.ar_int_divide, typemin(Int), -1) === 2.0^63
    @test ar(X.ar_int_divide, -7.5, 2) === -3.0
    @test ar(X.ar_times, 1 << 25, 1 << 25) === 1 << 50
    @test ar(X.ar_times, 1 << 26, 1 << 25) === 2.0^51       # not < PCE_MAX_INT
    @test ar(X.ar_times, 3, 0.5) === 1.5

    n = num(3)
    X.promoteToRealNumericValue(n)
    @test n.type == X.NV_DOUBLE && n.value.f === 3.0
end

@testset "expression.c: results" begin
    @test X.ar_result(num(7)) == int(7)
    @test X.ar_result(num(2.5)) == X.toNum(2.5)
    big = X.ar_result(num(1 << 51))                         # outside the tagged range
    @test X.instanceOfObject(big, X.GD.ClassNumber)
    @test X.PceNumber(big).value == 1 << 51
    @test X.ar_int_result(int(0), num(7)) == int(7)
    @test X.ar_int_result(int(0), num(2.4)) == int(2)
    @test X.ar_int_result(int(0), num(2.6)) == int(3)
    err = X.numeric_value()
    err.type = X.NV_ERROR
    @test X.ar_result(err) === nothing
    @test X.ar_int_result(int(0), err) === nothing
end

@testset "expression.c: objects" begin
    x, y = X.GD.VarX, X.GD.VarY
    val(o) = X.expandCodeArgument(o)

    @test val(new(:ClassPlus, int(1), new(:ClassTimes, int(2), int(3)))) == int(7)
    @test val(new(:ClassMinus, int(5))) == int(-5)          # unary: left becomes ZERO
    @test val(new(:ClassMinus, int(5), int(3))) == int(2)
    @test val(new(:ClassDivide, int(7), int(2))) == X.toNum(3.5)
    @test val(new(:ClassIntDivide, int(7), int(2))) == int(3)
    @test val(new(:ClassPlus, new(:ClassNumber, int(4)), int(1))) == int(5)
    @test val(new(:ClassRound, X.toNum(2.5))) == int(3)     # half away from zero
    @test val(new(:ClassRound, X.toNum(-2.5))) == int(-3)
    @test val(new(:ClassFloor, X.toNum(-2.5))) == int(-3)
    @test val(new(:ClassFloor, int(2))) == int(2)

    e = new(:ClassPlus, x, new(:ClassTimes, x, y))
    @test X.getVarInBinaryExpression(e, x) == int(2)
    @test X.getVarInBinaryExpression(e, y) == int(1)
    @test X.getVarInBinaryExpression(int(3), y) == int(0)

    @test X.getValueExpression(int(4)) == int(4)
    @test X.getValueExpression(e, x, int(3), y, int(4)) == int(15)
    @test X.getValueExpression(new(:ClassPlus, x, X.toNum(0.6)), x, int(3)) == int(4)
    @test X.getValueVar(x) == X.ZERO                        # the binding was local

    b = X.PceAny[new(:ClassEquation, x, int(3)), new(:ClassEquation, y, int(4))]
    @test X.getValueExpressionv(e, 2, b) == int(15)
    @test X.getValueExpressionv(e, 1, X.PceAny[new(:ClassEquation, int(1), int(2))]) ===
        nothing
end

# expression.c getValueExpression(): `for(argc = 0; (vars[argc] = va_arg(args, Var)) != NULL; argc++)`
@testset "expression.c: the variables of getValueExpression end at a NULL" begin
    x, w = X.GD.VarX, X.GD.VarW
    e = new(:ClassPlus, x, new(:ClassPlus, w, int(100)))
    X.assignVar(w, int(7), X.NAME_global)
    @test X.getValueExpression(e, x, int(10), w, int(20)) == int(130)
    @test X.getValueExpression(e, x, int(10), nothing, int(20)) == int(117)     # @w keeps its own value
    @test X.getValueExpression(e, x, int(10), nothing, w, int(20)) == int(117)
    @test X.getValueExpression(int(4), x, int(10)) == int(4)
end
