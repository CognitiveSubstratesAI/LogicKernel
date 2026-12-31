# ORIGINAL: test of packages/xpce/src/men/menuitem.jl. The expected values are read from menuitem.c (no xpce runs here).
include("booted_menus.jl")

@testset "create" begin                                    # menuitem.c:42 initialiseMenuItem
    mi = item("apple")
    @test str(mi.value) == "apple" && str(mi.label) == "Apple" && X.isNil(mi.message)
    @test mi.active == X.ON && mi.selected == X.OFF && mi.end_group == X.OFF
    @test X.isDefault(mi.font) && X.isDefault(mi.colour) && X.isNil(mi.condition)
    @test X.isDefault(mi.mnemonic) && mi.mnemonic_fixed == X.OFF && X.isNil(mi.menu)
    mi = item("save", name("Save as"), X.ON, X.NIL, name("Ctrl-S"), name("S"))
    @test str(mi.label) == "Save as" && mi.end_group == X.ON
    @test str(mi.accelerator) == "Ctrl-S"                  # shown as it is
    @test str(mi.mnemonic) == "\\es" && mi.mnemonic_fixed == X.ON
    @test X.mnemonicMenuItem(mi, X.DEFAULT) && X.isDefault(mi.mnemonic) &&
        mi.mnemonic_fixed == X.OFF
    @test X.mnemonicMenuItem(mi, X.NIL) && X.isNil(mi.mnemonic) && mi.mnemonic_fixed == X.ON
    @test length(X.var_menuItem) == 15 && length(X.menuItem_termnames) == 7
end

@testset "convert" begin                                   # menuitem.c:121 getConvertMenuItem
    mi = X.getConvertMenuItem(X.GD.ClassMenuItem, name("pear"))
    @test str(mi.value) == "pear" && X.isNil(mi.popup)
    p = popup("more")
    mi = X.getConvertMenuItem(X.GD.ClassMenuItem, p)
    @test mi.popup == p && p.context == mi && str(mi.value) == "more"
end

@testset "value and label" begin                           # menuitem.c:163 valueMenuItem, 289 hasValueMenuItem
    mi = item("apple")
    @test X.valueMenuItem(mi, name("pear"), X.DEFAULT) && str(mi.label) == "Pear"
    @test X.valueMenuItem(mi, int(7), name("seven")) && str(mi.label) == "seven"
    @test X.hasValueMenuItem(mi, int(7)) && X.hasValueMenuItem(mi, name("7"))
    @test !X.hasValueMenuItem(mi, name("8"))
    @test X.labelMenuItem(mi, name("Seven")) && str(mi.label) == "Seven" &&
        mi.value == int(7)
end

@testset "a change asks the menu for a new layout" begin   # menuitem.c:150 labelMenuItem, 241 popupMenuItem
    m = menu(X.NAME_marked, "apple", "pear")
    layout(m)
    @test X.isNil(m.request_compute) && X.valInt(m.item_size.w) == 68
    X.labelMenuItem(member(m, 1), name("Strawberry"))
    @test (X.ComputeGraphical(m); X.valInt(m.item_size.w)) == 68 + 5 * 8
    mi = member(m, 2)
    @test X.offMenuItem(mi) && mi.active == X.OFF && X.onMenuItem(mi) && mi.active == X.ON
    @test X.endGroupMenuItem(mi, X.ON) && mi.end_group == X.ON
end

@testset "message and pull-right" begin                    # menuitem.c:272 messageMenuItem, 282 getMessageMenuItem
    mi, p = item("more"), popup("sub", "one")
    first, second = message(mi, X.NAME_on), message(mi, X.NAME_off)
    @test X.messageMenuItem(mi, first) && X.getMessageMenuItem(mi) == first
    @test X.popupMenuItem(mi, p) && mi.popup == p && p.context == mi
    @test X.isNil(X.getMessageMenuItem(mi))                # that of the popup
    @test X.messageMenuItem(mi, second) && p.message == second && mi.message == second
end

@testset "unlink" begin                                    # menuitem.c:98 unlinkMenuItem
    m = menu(X.NAME_marked, "apple", "more")
    mine, other = member(m, 2), popup("other", "one")
    X.popupMenuItem(mine, popup("sub", "one"))
    @test X.unlinkMenuItem(mine) && texts(m) == ["apple"]
    @test X.isNil(mine.menu) && X.isNil(mine.popup)        # its own pull-right goes too
    mi = member(m, 1)
    X.popupMenuItem(mi, other)
    X.@assign other context name("else")
    @test X.unlinkMenuItem(mi) && mi.popup == other        # one that hangs elsewhere stays
end
