# ORIGINAL: evt/modifier.c: modifiers from their letters. Expected values are worked out from the C.
include("bare_records.jl")

X.GD.ClassModifier = Other_
X.GD.ClassHashTable = Other_
const KNOWN = Dict{Any, Any}()
define_function(:getMemberHashTable, (t, k) -> get(KNOWN, X.rawptr(k), nothing))
define_function(:appendHashTable, (t, k, v) -> (KNOWN[X.rawptr(k)]=X.rawptr(v); true))
function modifier(shift, control, meta, gui=X.DEFAULT)
    m = bare(X.Modifier, Other_)
    X.initialiseModifier(m, shift, control, meta, gui)
    return m
end
define_function(:answerObject, (class, args...) -> modifier(args...))
replace_function(:protectObject)
replace_function(:declareClass)
replace_function(
    :globalObject,
    (name, class, args...) ->
        isempty(args) ? bare(X.HashTable, Other_) : modifier(args...)
)
const UP, DOWN = X.NAME_up, X.NAME_down
slots(m) = (m.shift, m.control, m.meta, m.gui)

@testset "make the class" begin
    calls()
    @test X.makeClassModifier(Other_)
    @test first.(calls()) ==
        [:declareClass, :globalObject, :globalObject, :globalObject, :globalObject]
    @test slots(X.GD.MODIFIER_shift) == (DOWN, UP, UP, X.DEFAULT)
    @test slots(X.GD.MODIFIER_control) == (UP, DOWN, UP, X.DEFAULT)
    @test slots(X.GD.MODIFIER_allup) == (UP, UP, UP, X.DEFAULT)
end

"A built-in name with its size, which initNamesPass1() gives it in a started xpce (name.c)."
function sized_name(s)
    n = X.BUILTIN_NAME(s)
    n.data.s_size = sizeof(s)
    return n
end

@testset "from a name" begin
    from(s) = X.getConvertModifier(Other_, sized_name(s))
    @test slots(from("s")) == (DOWN, UP, UP, UP) && slots(from("c")) == (UP, DOWN, UP, UP)
    @test slots(from("m")) == (UP, UP, DOWN, UP) && slots(from("g")) == (UP, UP, UP, DOWN)
    @test slots(from("")) == (UP, UP, UP, UP) &&
        slots(from("GmCs")) == (DOWN, DOWN, DOWN, DOWN)
    @test from("x") === nothing && from("sx") === nothing
    name = sized_name("sm")
    calls()
    m = X.getConvertModifier(Other_, name)
    @test calls() == [(:protectObject, m)]
    @test X.getConvertModifier(Other_, name) == m && isempty(calls())           # the same one again
end
