# ORIGINAL: test of packages/xpce/src/prg/parser.jl. The expected values are read from parser.c (no xpce runs here).
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
int(i) = X.toInt(i)

op(name, pri, kind) = new(:ClassOperator, X.CtoName(name), int(pri), kind)
function parser(ops...)
    t = new(:ClassTokeniser, new(:ClassSyntaxTable))
    return X.Parser(new(:ClassParser, t, ops...))
end
parse_(p, s) = X.getParseParser(p, X.CtoString(s))
val(o) = X.expandCodeArgument(o)

@testset "parser.c: stack" begin
    s = X.stack()
    X.initStack(s)
    @test X.popStack(s) === nothing && X.peekStack(s) === nothing
    for i in 1:45
        X.pushStack(s, int(i))
    end
    @test s.size == 45 && X.peekStack(s) == int(45)
    @test [X.popStack(s) for _ in 1:45] == [int(i) for i in 45:-1:1]
    @test s.size == 0
end

@testset "parser.c: delimiterChain" begin
    names = [X.CtoName("d$i") for i in 1:12]
    ch = X.delimiterChain(names[1], names[2])
    @test ch.size == X.TWO && ch.head.value == names[1] && ch.tail.value == names[2]
    @test X.delimiterChain(names[1], names[2]) == ch
    for i in 1:11
        X.delimiterChain(names[i], names[i + 1])
    end
    @test length(X.S_parser.DelimiterChainCache) == X.DCHAINCACHESIZE
    @test X.delimiterChain(names[11], names[12]).head.value == names[11]
end

@testset "parser.c: terms" begin
    p = parser(
        op("+", 500, X.NAME_yfx),
        op("-", 500, X.NAME_yfx),
        op("-", 200, X.NAME_fy),
        op("*", 400, X.NAME_yfx)
    )
    @test parse_(p, "42") == int(42)
    # the value upstream gives, parser.c:275
    @test parse_(p, "1 + 2 * 3") === nothing
    t = parse_(p, "2 * 3 + 1")
    @test X.instanceOfObject(t, X.GD.ClassPlus) && val(t) == int(7)
    @test val(parse_(p, "9 - 3 - 2")) == int(4)             # yfx
    @test val(parse_(p, "- 3 + 1")) == int(-2)              # prefix binds tighter

    pt = parse_(p, "point(3, 4)")
    @test X.instanceOfObject(pt, X.GD.ClassPoint)
    @test X.Point(pt).x == int(3) && X.Point(pt).y == int(4)
    @test X.Point(parse_(p, "point(1 + 1, 4)")).x == int(2)

    # an operator alone is its name; the tokeniser is given back after the parse
    @test parse_(p, "+") == X.CtoName("+")
    @test X.isNil(p.active)
    @test X.activeParser(p, X.CtoName("@"), new(:ClassOr)) && X.notNil(p.active)
end

@testset "parser.c: operators by kind" begin
    ch = new(:ClassChain, op("-", 500, X.NAME_yfx), op("-", 200, X.NAME_fy))
    @test X.infix_op(ch).priority == int(500)
    @test X.prefix_op(ch).priority == int(200)
    @test X.postfix_op(ch) === nothing
end
