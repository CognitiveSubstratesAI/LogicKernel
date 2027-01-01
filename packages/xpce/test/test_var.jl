# ORIGINAL: test of packages/xpce/src/msg/var.jl. The expected values are read from var.c (no xpce runs here).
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

@testset "var.c" begin
    a = X.Var(new("var", X.DEFAULT, X.DEFAULT, int(7)))
    @test X.getValueVar(a) == int(7)
    @test X.assignVar(a, int(8), X.NAME_global) && X.getValueVar(a) == int(8) &&
        a.global_value == int(8)
    @test X.var_decls.term_arity == 1
end

@testset "a binding gets another value" begin              # var.c valueVarBinding, xpce a037345d8
    old, now = X.instance(new("point", int(1), int(2))),
    X.instance(new("point", int(3), int(4)))
    X.addCodeReference(old)                                # the test's own
    before = (old.references, now.references)
    b = X.var_binding(v, X.NIL)
    X.valueVarBinding(b, old)
    @test old.references == before[1] + X.ONE_CODE_REF && b.value == old
    X.valueVarBinding(b, now)
    @test (old.references, now.references) == (before[1], before[2] + X.ONE_CODE_REF) &&
        b.value == now
end
