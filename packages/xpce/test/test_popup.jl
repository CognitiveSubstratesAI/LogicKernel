# ORIGINAL: test of packages/xpce/src/men/popup.jl. The expected values are read from popup.c (no xpce runs here).
include("booted_menus.jl")

@testset "create and size" begin                           # popup.c:42 initialisePopup and rc_popup
    p = popup("file", "open", "close")
    @test p.button == X.NAME_right && p.show_current == X.OFF && p.auto_align == X.OFF
    @test X.isNil(p.on_image) && X.isNil(p.off_image) && X.isNil(p.update_message)
    @test str(X.PopupObj(new(:ClassPopup)).name) == "options"
    # items 5 * 8 + 8 + 2 * 4 wide, at least 80 (value_width), a margin of 1; 16 + 2 * 4 high
    @test layout(p) == (82, 48)
    @test place(p, member(p, 2)) == (1, 24, 80, 24)
    X.popupMenuItem(member(p, 1), popup("recent", "one"))
    @test X.popup_indicator_width(p, member(p, 1)) == 12 && layout(p) == (82, 48)
    @test X.valInt(p.right_offset) == 16                   # ex + 4 and the border
    @test X.popupShadow(p, nothing) === nothing && X.popupShadowMargin(p, nothing) == 0
end

@testset "the item to start with" begin                    # popup.c:105 getDefaultMenuItemPopup
    p = popup("file", "open", "close", "quit")
    X.@assign member(p, 1) active X.OFF
    X.@assign member(p, 3) selected X.ON
    X.@assign p default_item X.NAME_first
    @test X.getDefaultMenuItemPopup(p) == member(p, 2)
    X.@assign p default_item X.NIL
    @test X.getDefaultMenuItemPopup(p) == member(p, 2)
    X.@assign p default_item X.NAME_selection
    @test X.getDefaultMenuItemPopup(p) == member(p, 3)
    X.@assign p default_item name("open")
    @test X.getDefaultMenuItemPopup(p) == member(p, 1)
    X.@assign p default_item name("none")
    @test X.getDefaultMenuItemPopup(p) === nothing
end

@testset "mnemonics" begin                                 # popup.c:305 mnemonic_key, 322 keyPopup
    mi = item("save", name("Save"), X.OFF, X.NIL, X.NIL, name("s"))
    @test X.mnemonic_key(mi, name("\\es"), false) && !X.mnemonic_key(mi, name("s"), false)
    @test X.mnemonic_key(mi, name("s"), true) && X.mnemonic_key(mi, name("S"), true)
    @test !X.mnemonic_key(mi, name("x"), true) && !X.mnemonic_key(mi, name("ss"), true)
    p, q = popup("file", "open"), popup("sub")
    X.appendMenu(q, mi)
    X.popupMenuItem(member(p, 1), q)
    X.@assign member(p, 1) mnemonic X.NIL
    @test X.keyPopup(p, name("\\es")) && p.selected_item == member(p, 1) &&
        q.selected_item == mi
    @test !X.keyPopup(p, name("\\ex"))
    X.@assign mi active X.OFF
    @test !X.mnemonic_key(mi, name("\\es"), true)
end

@testset "keys" begin                                      # popup.c:482 typedPopup, 456 kbdSelectPopup
    p = popup("file", "open", "close")
    foreach(i -> X.mnemonicMenuItem(member(p, i), X.NIL), 1:2)
    previewed() = X.isNil(p.preview) ? nothing : str(p.preview.value)
    @test !X.typedPopup(p, int(13)) && previewed() === nothing
    @test X.typedPopup(p, X.NAME_cursorDown) && previewed() == "open"
    @test X.typedPopup(p, X.NAME_cursorDown) && previewed() == "close"
    @test X.typedPopup(p, X.NAME_cursorDown) && previewed() == "open"          # round
    @test X.typedPopup(p, X.NAME_cursorUp) && previewed() == "close"
    @test !X.typedPopup(p, X.NAME_cursorRight) && !X.previewHasSubmenuPopup(p)
    @test X.typedPopup(p, int(13)) && p.selected_item == member(p, 2)
    @test X.typedPopup(p, int(27)) && X.isNil(p.selected_item)
    X.mnemonicMenuItem(member(p, 1), name("o"))
    @test X.typedPopup(p, int(Int('o'))) && p.selected_item == member(p, 1)
    X.popupMenuItem(member(p, 2), popup("sub", "one"))
    @test X.previewHasSubmenuPopup(p)
end

@testset "the pointer" begin                               # popup.c:535 eventPopup, 434 dragPopup
    p = popup("file", "open", "close")
    X.@assign member(p, 2) active X.OFF
    layout(p)
    @test X.dragPopup(p, event(X.NAME_msRightDrag; x=5, y=5), X.DEFAULT) &&
        p.preview == member(p, 1)
    @test X.dragPopup(p, event(X.NAME_msRightDrag; x=5, y=30), X.DEFAULT) &&
        X.isNil(p.preview)                                 # not active
    @test X.eventPopup(p, event(X.NAME_msLeftDown; x=5, y=5)) &&
        p.button == X.NAME_left && p.preview == member(p, 1)
    @test X.eventPopup(p, event(X.NAME_msLeftUp; x=5, y=5)) &&
        p.selected_item == member(p, 1)
end

@testset "execute" begin                                   # popup.c:346 executePopup
    got = new(:ClassChain)
    p, q = popup("file", "open", "more"), popup("sub", "one")
    X.@assign p message message(got, X.NAME_append, X.Arg(1))
    X.@assign p selected_item member(p, 1)
    X.@assign member(p, 1) message X.DEFAULT
    @test X.executePopup(p, X.NIL) && str.(values_of(got)) == ["open"]
    X.popupMenuItem(member(p, 2), q)                       # the message of the outer popup
    X.@assign q message X.DEFAULT
    X.@assign member(q, 1) message X.DEFAULT
    X.@assign q selected_item member(q, 1)
    X.@assign p selected_item q
    @test X.executePopup(p, X.NIL) && str.(values_of(got)) == ["open", "one"]
    X.@assign member(q, 1) message X.NIL                   # no message: nothing is sent
    @test X.executePopup(p, X.NIL) && length(values_of(got)) == 2
    X.@assign q multiple_selection X.ON
    X.@assign member(q, 1) selected X.OFF
    @test X.executePopup(p, X.NIL) && member(q, 1).selected == X.ON
end

@testset "items and images" begin                          # popup.c:665 appendPopup, 679 defaultPopupImages
    p = popup("file", "open")
    @test X.appendPopup(p, X.NAME_gap) && member(p, 1).end_group == X.ON
    @test X.appendPopup(p, item("close")) && texts(p) == ["open", "close"]
    @test X.showCurrentPopup(p, X.ON) && p.on_image == X.NAME_marked && X.isNil(p.off_image)
    @test X.showCurrentPopup(p, X.OFF) && X.isNil(p.on_image)
    @test !X.endGroupPopup(p, X.ON)                        # no context
    mi = item("more")
    X.popupMenuItem(mi, p)
    @test X.endGroupPopup(p, X.ON) && mi.end_group == X.ON
end
