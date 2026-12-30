# ORIGINAL: test of packages/xpce/src/msg/message.jl. The expected values are read from message.c (no xpce runs here).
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

@testset "message.c" begin
    p = new("point", int(1), int(2))
    m = X.Message(new("message", p, X.NAME_x, int(3)))
    @test m.arg_count == int(1) && m.arguments == int(3)            # one argument is in the slot itself
    @test X.executeCode(m) && X.Point(p).x == int(3)
    @test X.forwardCode(new("message", p, X.NAME_x, X.Arg(1)), int(8)) &&
        X.Point(p).x == int(8)
    m = X.Message(new("message", p, X.NAME_set, int(4), int(5)))
    @test m.arg_count == int(2) && X.valInt(X.PceVector(m.arguments).size) == 2
    @test X.executeCode(m) && X.Point(p).x == int(4) && X.Point(p).y == int(5)
    @test X.isNil(X.Message(new("message", p, X.NAME_x)).arguments)
end

# C reads its `...` up to the first NULL: code.c:188 and 203, function.c:97, self.c:470. An `@arg3` nobody sets keeps its value.
@testset "the arguments after a NULL are not passed" begin
    p = new("point", int(1), int(2))
    third = set(X.Arg(3))
    unset = X.getValueVar(X.Arg(3))
    @test unset != int(7)

    set(int(0))
    @test X.forwardCode(third, int(5), int(6), int(7)) && value() == int(7)
    @test X.forwardCode(third, int(5), nothing, int(7)) && value() == unset

    @test X.forwardReceiverCode(third, p, int(5), int(6), int(7)) && value() == int(7)
    @test X.forwardReceiverCode(third, p, int(5), nothing, int(7)) && value() == unset

    f = new("progn", third, X.Arg(1))
    @test X.getForwardReceiverFunction(f, p, int(5), int(6), int(7)) == int(5) &&
        value() == int(7)
    @test X.getForwardReceiverFunction(f, p, int(5), nothing, int(7)) == int(5) &&
        value() == unset

    pce = X.GD.PCE
    kind = X.CtoName("test_message_exception")
    X.valueSheet(pce.exception_handlers, kind, third)
    @test X.exceptionPce(pce, kind, int(5), int(6), int(7)) && value() == int(7)
    @test X.exceptionPce(pce, kind, int(5), nothing, int(7)) && value() == unset
    clear()
end
