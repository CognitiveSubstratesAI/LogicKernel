# ORIGINAL: test of packages/xpce/src/men/intitem.jl. The expected values are read from intitem.c (no xpce runs here).
include("booted_items.jl")
# txt/keybinding.c: the key is typed into the field
standin(:KeyBindingTextItem, () -> nothing)
standin(:typedKeyBinding, (kb, id, ti) -> X.displayedValueTextItem(ti, id))

item(args...) = X.IntItem(new(:ClassIntItem, args...))
value(ii) = str(ii.value_text.string)
range(ii) = (X.valInt(X.getLowIntItem(ii)), X.valInt(X.getHighIntItem(ii)))

@testset "create" begin
    ii = item()
    @test str(ii.name) == "integer" && value(ii) == "" && ii.style == X.NAME_stepper &&
        ii.type == X.GD.TypeInt
    @test range(ii) == (X.PCE_MIN_INT, X.PCE_MAX_INT)
    ii = item(name("apple"), int(5), X.NIL, int(1), int(10))
    @test value(ii) == "5" && range(ii) == (1, 10) && ii.type.kind == X.NAME_intRange &&
        ii.hor_stretch == X.ZERO
    # the wider of 1 and 10, two borders of 4, 5, and the buttons
    @test ii.value_width == int(2 * 8 + 2 * 4 + 5 + 30)
    @test X.width_text(FONT, "1234") == 32
end

@testset "range" begin
    ii = item(name("apple"), int(5))
    @test X.rangeIntItem(ii, int(-3), X.DEFAULT) && range(ii) == (-3, X.PCE_MAX_INT)
    @test ii.value_width == int(8 * ndigits(X.PCE_MAX_INT) + 43)
    @test X.rangeIntItem(ii, X.DEFAULT, int(7)) && range(ii) == (X.PCE_MIN_INT, 7)
    @test X.typeIntItem(ii, X.nameToType(name("2..4"))) && range(ii) == (2, 4)
    @test X.typeIntItem(ii, X.GD.TypeInt) && range(ii) == (X.PCE_MIN_INT, X.PCE_MAX_INT)
end

@testset "step" begin
    ii = item(name("apple"), int(5), X.NIL, int(1), int(10))
    @test X.incrementIntItem(ii, X.DEFAULT) && value(ii) == "6"
    @test X.incrementIntItem(ii, int(3)) && value(ii) == "9"
    @test X.incrementIntItem(ii, int(3)) && value(ii) == "10"
    @test X.decrementIntItem(ii, X.DEFAULT) && value(ii) == "9"
    @test X.decrementIntItem(ii, int(20)) && value(ii) == "1"
    @test X.stepTextItem(ii, X.NAME_cursorUp) && value(ii) == "2"
    @test X.stepTextItem(ii, X.NAME_pageUp) && value(ii) == "10"
    @test X.stepTextItem(ii, X.NAME_pageDown) && value(ii) == "1"
    X.clearTextItem(ii)
    @test X.incrementIntItem(ii, X.DEFAULT) && value(ii) == "1"
    X.editableTextItem(ii, X.OFF)
    @test !X.stepTextItem(ii, X.NAME_cursorUp) && value(ii) == "1"
end

@testset "typed" begin
    ii = item(name("apple"), int(5), X.NIL, int(1), int(10))
    @test X.typedIntItem(ii, name("7")) && value(ii) == "7"
    @test !X.typedIntItem(ii, name("7x")) && value(ii) == "7"                # no integer: the old text again
    @test X.typedIntItem(ii, name("")) && value(ii) == ""
end
