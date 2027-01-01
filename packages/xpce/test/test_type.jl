# ORIGINAL: S13X02's test of packages/xpce/src/ker/type.jl. No xpce runs beside this one, so every expected value is worked
# out from ker/type.c at 8d0882112972; the numbers in the comments are its lines. xpce's objects hold no terms.
#
# The first sets need only h/ and ker/type.jl; those named "after the boot" need all of xpce (ker/self.c: pceInitialise).
using Test

isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE

"A record for the struct behind `T` in fresh memory, without a class."
fresh(::Type{T}) where {T} = T(X.instance(UInt(0), UInt(0), UInt(0x1000), X.slotcount(T)))

"A type as `kindType` leaves it, without the boot."
function handtype(validate::Int; context=X.NIL, supers=X.NIL)
    t = fresh(X.PceType)
    t.validate_function = validate
    t.context = context
    t.supers = supers
    return t
end

function handtuple(first, second)
    tp = fresh(X.PceTuple)
    tp.first = first
    tp.second = second
    return tp
end

function handchain(values...)
    ch = fresh(X.Chain)
    c = X.NILCell
    for v in reverse(values)
        c = X.cell(c, X.instance(v))
    end
    ch.head = c
    return ch
end

pcestring(s::String) =
    X.PceString(ncodeunits(s), false, false, 0, Vector{UInt8}(codeunits(s)))

"The text of a type as `nameToType` starts with it."
function parsed(s::String)
    str = X.str_part()
    @test X.init_string(str, pcestring(s))
    return str
end
rest(str) = String(Char.(X.part_text(str, str.start)))

int(i) = X.toInt(i)
valid(t, v) = X.validateType(t, v, X.NIL)

@testset "validateType: numbers and characters" begin
    @test valid(handtype(X.TV_INT), int(3))
    @test !valid(handtype(X.TV_INT), X.NIL)
    @test valid(handtype(X.TV_NUM), X.toNum(1.5))
    @test !valid(handtype(X.TV_NUM), X.DEFAULT)

    # 543: isCharCode(), 0 to 0x10ffff
    char = handtype(X.TV_CHAR)
    @test valid(char, int(0))
    @test valid(char, int(0x10ffff))
    @test !valid(char, int(0x110000))
    @test !valid(char, int(-1))
end

@testset "validateType: ranges" begin
    range = handtype(X.TV_INTRANGE; context=handtuple(int(0), int(10)))
    @test valid(range, int(0))
    @test valid(range, int(10))
    @test !valid(range, int(-1))
    @test !valid(range, int(11))
    @test !valid(range, X.NIL)
    @test valid(range, int(2^32 + 5))           # `int i = valInt(val)`: the lower 32 bits

    # a missing limit is NIL
    low = handtype(X.TV_REALRANGE; context=handtuple(X.toNum(0.5), X.NIL))
    @test valid(low, X.toNum(0.5))
    @test valid(low, X.toNum(1.0e9))
    @test !valid(low, X.toNum(0.25))
    high = handtype(X.TV_REALRANGE; context=handtuple(X.NIL, X.toNum(1.5)))
    @test valid(high, X.toNum(-1.0e9))
    @test valid(high, X.toNum(1.5))
    @test !valid(high, X.toNum(1.75))
end

@testset "validateType: any value, one value, aliases, super-types" begin
    @test valid(handtype(X.TV_UNCHECKED), X.NIL)
    @test valid(handtype(X.TV_ALIEN), X.NIL)
    @test !valid(handtype(X.TV_COMPOUND), int(1))
    @test valid(handtype(X.TV_ANY), int(1))

    default = handtype(X.TV_VALUE; context=X.DEFAULT)
    @test valid(default, X.DEFAULT)
    @test !valid(default, X.NIL)

    # an alias of an alias: `goto again`
    inttype = handtype(X.TV_INT)
    alias = handtype(X.TV_ALIAS; context=handtype(X.TV_ALIAS; context=inttype))
    @test valid(alias, int(3))
    @test !valid(alias, X.NIL)

    # `[int]*`: an int, or one of the super-types
    niltype = handtype(X.TV_VALUE; context=X.NIL)
    both = handtype(X.TV_INT; supers=handchain(niltype, default))
    @test valid(both, int(3))
    @test valid(both, X.NIL)
    @test valid(both, X.DEFAULT)
    @test !valid(both, X.CLASSDEFAULT)

    # an alias with super-types: its own context first, then they
    aliassup = handtype(X.TV_ALIAS; context=inttype, supers=handchain(default))
    @test valid(aliassup, int(3))
    @test valid(aliassup, X.DEFAULT)
    @test !valid(aliassup, X.NIL)

    @test X.pceCheckIntType(both, 7)
    @test !X.pceCheckIntType(default, 7)
end

@testset "the character a string describes" begin
    c(s) = X.charpToChar(Vector{UInt8}(codeunits(s)))
    @test c("a") == Int('a')
    @test c("\xe9") == -23                      # a `char`, which is signed
    @test c("\\n") == 10
    @test c("\\t") == 9
    @test c("\\f") == 12
    @test c("\\b") == 8
    @test c("\\r") == 13
    @test c("\\\\") == Int('\\')
    @test c("\\q") == -1
    @test c("^a") == 1                          # toupper('a') - '@'
    @test c("^[") == 27
    @test c("\\C-x") == 24
    @test c("\\C-xy") == -1
    @test c("ab") == -1
    @test c("") == -1
end

@testset "the text of a type" begin
    str = parsed("  int  ")
    @test (str.start, str.end_, rest(str)) == (2, 4, "int")

    # suffix_string(): something non-blank before it, blanks behind that go too
    str = parsed("int *")
    @test X.suffix_string(str, "*")
    @test rest(str) == "int"
    @test !X.suffix_string(str, "*")
    str = parsed("int ...")
    @test X.suffix_string(str, "...")
    @test rest(str) == "int"
    str = parsed("*")
    @test !X.suffix_string(str, "*")
    @test rest(str) == "*"

    str = parsed("alien: Func")
    @test !X.prefix_string(str, "alien;")
    @test rest(str) == "alien: Func"
    @test X.prefix_string(str, "alien:")
    @test rest(str) == "Func"

    # nothing left
    str = parsed("   ")
    @test str.end_ < str.start
    @test rest(str) == ""

    @test !X.init_string(X.str_part(), pcestring("x"^X.LINESIZE))
    @test X.init_string(X.str_part(), pcestring("x"^(X.LINESIZE - 1)))
end

@testset "numbers in the text of a type" begin
    tol(s, i=0) = X.part_tol(parsed(s), i)
    @test tol("12ab") == (12, 2)
    @test tol("-7") == (-7, 2)
    @test tol("+7") == (7, 2)
    @test tol("x7") == (0, 0)
    @test tol("\t5") == (5, 2)
    @test tol("\xa05") == (0, 0)                # iswspace(): no blank without a line break
    @test tol("0..10", 3) == (10, 5)
    @test tol("99999999999999999999") == (typemax(Int), 20)
    @test tol("-99999999999999999999") == (typemin(Int), 21)
end

# ── after the boot ───────────────────────────────────────────────────────────────────────────────────────────────

X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])
const GD = X.GD

typ(s::String) = X.CtoType(s)
name(s::String) = X.CtoName(s)
"The values of a chain."
function values(ch)
    v = X.PceAny[]
    c = X.Chain(X.instance(ch)).head
    while X.notNil(c)
        push!(v, c.value)
        c = c.next
    end
    return v
end

@testset "after the boot: the syntax of types" begin
    @test typ("int") == GD.TypeInt              # in the table of types

    # 1528: `var`, `def` and `arg` add @nil, @default and function, in this order
    t = typ("[int]*")
    @test t.kind == X.NAME_int
    @test t.fullname == name("[int]*")
    @test values(t.supers) == [X.instance(GD.TypeNil), X.instance(GD.TypeDefault)]
    @test values(typ("int?").supers) == [X.instance(GD.TypeArg)]
    @test typ("[int]*") == t                    # one type per name

    t = typ("int ...")
    @test t.kind == X.NAME_int
    @test t.vector == X.ON
    @test typ("int").vector == X.OFF

    t = typ("0..10")
    @test t.kind == X.NAME_intRange
    @test X.PceTuple(t.context).first == int(0)
    @test X.PceTuple(t.context).second == int(10)
    @test X.PceTuple(typ("..5").context).first == int(X.PCE_MIN_INT)
    @test X.PceTuple(typ("3..").context).second == int(X.PCE_MAX_INT)

    t = typ("0.0..1.5")
    @test t.kind == X.NAME_realRange
    @test X.PceTuple(t.context).first == X.toNum(0.0)
    @test X.PceTuple(t.context).second == X.toNum(1.5)

    t = typ("{a, b}")
    @test t.kind == X.NAME_nameOf
    @test values(X.Chain(t.context)) == [X.instance(name("a")), X.instance(name("b"))]

    t = typ("chain|name")
    @test t.kind == X.NAME_class
    @test t.context == GD.ClassChain
    @test values(t.supers) == [X.instance(GD.TypeName)]

    t = typ("alien:Func")
    @test t.kind == X.NAME_alien
    @test t.context == name("Func")

    t = typ("count=int")
    @test t.kind == X.NAME_alias
    @test t.context == GD.TypeInt
    @test t.argument_name == name("count")
    @test X.getNameType(t) == name("int")
    @test X.getNameType(GD.TypeInt) == name("int")

    t = typ("member:point")
    @test t.kind == X.NAME_member
    @test t.context == typ("point")
end

@testset "after the boot: a name before a type" begin
    t = X.named_type(parsed("s13xrd5 =int"))
    @test t.kind == X.NAME_alias && t.argument_name == name("s13xrd5")
    @test X.named_type(parsed("s13xrd5\xa0=int")) === nothing    # iswspace(), as above
end

@testset "after the boot: relations between types" begin
    @test X.specialisedType(typ("0..4"), GD.TypeInt)
    @test !X.specialisedType(GD.TypeInt, typ("0..4"))
    @test X.specialisedType(typ("box"), typ("graphical"))
    @test !X.specialisedType(typ("graphical"), typ("box"))
    @test X.pceIncludesType(typ("graphical"), typ("box"))
    @test X.specialisedType(typ("{a,b}"), GD.TypeName)
    @test X.specialisedType(GD.TypeInt, typ("[int]"))

    @test X.equalType(typ("n=int"), GD.TypeInt)
    @test !X.equalType(GD.TypeInt, GD.TypeNum)
    @test X.includesType(typ("[int]"), GD.TypeDefault)
    @test !X.includesType(GD.TypeInt, GD.TypeDefault)

    @test X.isClassType(typ("chain"))
    @test X.isClassType(GD.TypeObject)
    @test !X.isClassType(GD.TypeInt)

    # the values of a type: fewer than 10 apart (319), or none
    @test values(X.getValueSetType(typ("1..3"), X.NIL)) == [int(1), int(2), int(3)]
    @test X.getValueSetType(typ("0..10"), X.NIL) === nothing
    @test values(X.getValueSetType(GD.TypeBool, X.NIL)) ==
        [X.instance(X.ON), X.instance(X.OFF)]
end

@testset "after the boot: conversion" begin
    conv(t, v) = X.getTranslateType(t, v, X.NIL)
    @test conv(GD.TypeInt, name("42")) == int(42)
    @test conv(GD.TypeInt, name("x")) === nothing
    @test conv(GD.TypeNum, name("1.5")) == X.toNum(1.5)
    @test conv(GD.TypeChar, name("a")) == int(Int('a'))
    @test conv(GD.TypeChar, name("^a")) == int(1)
    @test conv(typ("0..10"), name("7")) == int(7)
    @test conv(typ("0..10"), name("11")) === nothing
    @test conv(GD.TypeAny, X.NIL) === nothing   # getFailType()
    @test X.S_type.translate_type_nesting == 0

    @test X.pceCheckNameType(GD.TypeName, "x")
    @test !X.pceCheckNameType(GD.TypeInt, "x")
    @test X.pceCheckNameType(typ("{a,b}"), "b")
    @test !X.pceCheckNameType(typ("{a,b}"), "c")
    @test X.pceCheckFloatType(GD.TypeNum, 1.5)
    @test X.pceCheckFloatType(GD.TypeReal, 1.5) # by the real of the function
    @test !X.pceCheckFloatType(GD.TypeName, 1.5)

    S = X.S_type
    S.translate_type_nesting = 3
    X.resetTypes()
    @test S.translate_type_nesting == 0
end
