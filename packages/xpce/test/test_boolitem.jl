# ORIGINAL: test of packages/xpce/src/men/boolitem.jl. The expected values are worked out from boolitem.c (no xpce runs here).
include("booted_groups.jl")

knob(b) = X.valInt(b.knob_position)
"What obtainClassVariablesObject() makes of a name booted_groups.jl gives a class variable."
colour(s) = X.getConvertColour(X.GD.ClassColour, c(s))

@testset "make" begin                                      # boolitem.c initialiseBoolItem
    b = bool_item(X.ON, X.NIL)
    @test b.selection == X.ON && b.displayed_value == X.ON && knob(b) == 100
    @test b.show_label == X.ON && X.isNil(b.timer)
    b = bool_item(X.DEFAULT, X.NIL)
    @test b.selection == X.OFF && b.displayed_value == X.OFF && knob(b) == 0
    @test b.default_value == X.OFF
    @test str(held(X.BoolItem(new(:ClassBoolItem))).name) == "value"
end

@testset "layout" begin                                    # boolitem.c compute_bool_item, computeBoolItem
    @test (X.knob_pad(10), X.knob_pad(22), X.knob_pad(50)) == (2, 2, 5) &&
        X.focus_margin(50) == 7
    b = bool_item(X.ON, X.NIL)
    lw = label_room(b)
    layout_of(b) = refs((r...) -> X.compute_bool_item(b, r...), 5)
    @test layout_of(b) == (div(30 - 16, 2), lw + 4, 4, 40, 22)
    @test computed(b)[3:4] == (lw + 4 + 40 + 4, 22 + 2 * 4)
    p = X.getReferenceBoolItem(b)
    @test (X.valInt(p.x), X.valInt(p.y)) == (0, 12 + 7)
    @test X.getLabelWidthBoolItem(b) == int(lw)
    @test X.labelWidthBoolItem(b, int(lw + 50)) &&
        X.getLabelWidthBoolItem(b) == int(lw + 50)
    @test X.showLabelBoolItem(b, X.OFF) && layout_of(b) == (7, 4, 4, 40, 22)
    @test computed(b)[3:4] == (48, 30) && X.getLabelWidthBoolItem(b) == int(0)
    @test X.labelWidthBoolItem(b, int(9)) && b.label_width == int(lw + 50)     # not without a label
    @test X.switchSizeBoolItem(b, size_(60, 50)) &&
        computed(b)[3:4] == (7 + 60 + 7, 50 + 14)
end

@testset "drawing" begin                                   # boolitem.c RedrawAreaBoolItem
    b = bool_item(X.ON, X.NIL)
    X.showLabelBoolItem(b, X.OFF)
    computed(b)
    show_it() = (drawn(); X.RedrawAreaBoolItem(b, area(0, 0, 100, 100)); drawn())
    knob_at(x) = (:r_arc, x, 4 + 2, 18, 18, 0, 360, X.NAME_none, colour("knob"))
    seen = show_it()
    @test (:r_clear, 0, 0, 48, 30) in seen && knob_at(4 + 2 + 18) in seen
    @test (:r_box, 4 + 11, 4, 40 - 22, 22, 0, colour("on")) in seen             # the track
    @test !any(d -> d[1] in (:r_push_group, :str_label), seen)
    b.knob_position = int(50)
    @test knob_at(6 + 9) in show_it() &&
        (:r_box, 15, 4, 18, 22, 0, colour("on")) in show_it()
    b.knob_position = int(49)
    @test knob_at(6 + 8) in show_it() &&
        (:r_box, 15, 4, 18, 22, 0, colour("off")) in show_it()
    b.active = X.OFF
    seen = show_it()
    @test (:r_push_group,) in seen && (:r_pop_group_with_alpha, 0.4) in seen
end

@testset "the knob" begin                                  # boolitem.c animateBoolItem, move_knob
    b = bool_item(X.ON, X.NIL)
    @test X.knob_target(b) == 100
    @test X.displayedValueBoolItem(b, X.OFF) && knob(b) == 0 && X.isNil(b.timer)      # not displayed: at once
    @test X.knob_target(b) == 0
    b.displayed_value = X.ON
    @test [(X.animateBoolItem(b); knob(b)) for _ in 1:5] == [25, 50, 75, 100, 100]
    b.displayed_value = X.OFF
    b.knob_position = int(30)
    @test [(X.animateBoolItem(b); knob(b)) for _ in 1:3] == [5, 0, 0]
end

@testset "selection" begin                                 # boolitem.c selectionBoolItem to applyBoolItem
    b = bool_item(X.ON, X.NIL)
    @test X.getModifiedBoolItem(b) == X.OFF
    X.displayedValueBoolItem(b, X.OFF)
    @test X.getModifiedBoolItem(b) == X.ON && b.selection == X.ON
    @test X.modifiedBoolItem(b, X.ON) && b.displayed_value == X.OFF
    @test X.modifiedBoolItem(b, X.OFF) && b.displayed_value == X.ON        # back to the selection
    X.displayedValueBoolItem(b, X.OFF)
    @test X.getSelectionBoolItem(b) == X.OFF && X.getModifiedBoolItem(b) == X.OFF
    @test X.restoreBoolItem(b) && b.selection == X.ON
    @test X.defaultBoolItem(b, X.OFF) && b.selection == X.OFF &&
        X.getDefaultBoolItem(b) == X.OFF
    @test !X.applyBoolItem(b, X.ON)                        # no message
    X.@assign b message done_message(b)
    @test !X.applyBoolItem(b, X.DEFAULT) && !is_done(b)    # not modified
    @test X.applyBoolItem(b, X.ON) && is_done(b)
end

@testset "toggle" begin                                    # boolitem.c toggleBoolItem to eventBoolItem
    g = group("size", X.NAME_group)
    b = show!(g, bool_item(X.OFF, X.NIL))
    X.@assign b message done_message(b)
    @test X.toggleBoolItem(b) && b.displayed_value == X.ON && is_done(b)   # nobody took ->modified_item
    X.@assign b accelerator name("\\ew")
    @test !X.keyBoolItem(b, name("\\ex")) && b.displayed_value == X.ON
    @test X.keyBoolItem(b, name("\\ew")) && b.displayed_value == X.OFF
    @test X.WantsKeyboardFocusBoolItem(b)
    @test X.eventBoolItem(b, event(X.NAME_msLeftUp)) && b.displayed_value == X.ON
    @test !X.eventBoolItem(b, event(int(32))) && b.displayed_value == X.ON # it has not the focus
    b.active = X.OFF
    @test !X.keyBoolItem(b, name("\\ew")) && !X.eventBoolItem(b, event(X.NAME_msLeftUp))
    @test b.displayed_value == X.ON && !X.WantsKeyboardFocusBoolItem(b)
end
