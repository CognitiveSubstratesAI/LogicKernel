# ORIGINAL: test of packages/xpce/src/prg/tokeniser.jl. The expected values are read from tokeniser.c (no xpce runs here).
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
int(i) = X.toInt(i)

"The text of a name or string."
text(o) =
    (d=X.CharArray(o).data; String(Char[Char(X.str_fetch(d, i)) for i in 0:(d.s_size - 1)]))
function tokeniser(s, symbols...)
    t = X.Tokeniser(new(:ClassTokeniser, new(:ClassSyntaxTable)))
    for x in symbols
        X.symbolTokeniser(t, X.CtoName(x))
    end
    return X.getOpenTokeniser(t, X.CtoString(s))
end
next(t) = X.getTokenTokeniser(t)

@testset "tokeniser.c: text helpers" begin
    buf = zeros(UInt8, 8)
    buf[1:3] = codeunits("abc")
    @test X.buftext(buf, 4) == "abc"
    @test X.buftext(buf, 1) == ""
    @test X.buftext(buf, 7) == "abc"                    # up to the NUL
    @test X.strtol_end("42") == (42, 3)
    @test X.strtol_end("4x") == (4, 2)
    @test X.strtod_end("1.5e2") == (150.0, 6)
end

@testset "tokeniser.c: tokens" begin
    t = tokeniser("  foo(42, -7) 'a b'")
    @test text(next(t)) == "foo"
    @test X.getPeekTokeniser(t) == int(Int('('))
    @test text(next(t)) == "("
    @test next(t) == int(42)
    @test text(next(t)) == ","
    @test next(t) == int(-7)
    @test text(next(t)) == ")"
    @test text(next(t)) == "a b"
    @test next(t) == X.GD.EndOfFile

    # numbers: a real, an exponent, millimetres (96 pixels per inch) and what only looks like one
    t = tokeniser("1.5 2e3 2mm 3.x")
    v = X.numeric_value()
    @test X.evaluateExpression(next(t), v) && v.value.f === 1.5
    @test X.evaluateExpression(next(t), v) && X.valNum(X.ar_result(v)) == 2000.0
    @test next(t) == X.toNum(96.0 * 2.0 / 25.4)
    @test next(t) == int(3)
    @test text(next(t)) == "."
    @test text(next(t)) == "x"

    # punctuation is one character, unless a symbol was declared
    t = tokeniser("a==b")
    @test [text(next(t)) for _ in 1:4] == ["a", "=", "=", "b"]
    t = tokeniser("a==b", "==")
    @test [text(next(t)) for _ in 1:3] == ["a", "==", "b"]
end

@testset "tokeniser.c: state" begin
    t = tokeniser("a\nb")
    @test X.getLineTokeniser(t) == int(1) && X.getCaretTokeniser(t) == int(0)
    next(t)
    @test X.getLineTokeniser(t) == int(1) && X.getCaretTokeniser(t) == int(1)
    next(t)
    @test X.getLineTokeniser(t) == int(2) && X.getCaretTokeniser(t) == int(3)

    # push-back comes first
    X.tokenTokeniser(t, int(5))
    @test next(t) == int(5)

    # opening an open tokeniser makes a copy
    t2 = X.getOpenTokeniser(t, X.CtoString("c"))
    @test t2 != t && t2.syntax == t.syntax && t2.symbols == t.symbols
    @test text(next(t2)) == "c"
    @test X.closeTokeniser(t2) && X.isNil(t2.source) && t2.access == X.A_NONE
    @test X.getReportToTokeniser(t2) === nothing

    @test X.getCharacterTokeniser(tokeniser("a")) == int(Int('a'))
    @test X.getCharacterTokeniser(tokeniser("")) === nothing
end
