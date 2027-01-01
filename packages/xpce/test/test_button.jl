# ORIGINAL: test of packages/xpce/src/men/button.jl. The expected values are read from button.c (no xpce runs here).
include("booted_items.jl")

c(s) = name("c_" * s)
message(receiver, args...) = new(:ClassMessage, receiver, args...)
"Something that is not @nil in the slot of the popup: class popup comes with men/popup.c."
const POPUP = X.PopupObj(X.instance(name("popup")))
size_of(b) =
    (X.requestComputeGraphical(b, X.DEFAULT); X.ComputeGraphical(b); numbers(b.area)[3:4])
function box(b, border, pen, fill; w=54, h=22)
    return [
        (:r_colour, border),
        (:r_dash, X.NAME_none),
        (:r_thickness, pen),
        (:r_smooth_box, 0, 0, w, h, 4, fill)
    ]
end
const AFTER = [(:r_thickness, 1), (:r_colour, OLD)]
face(b, defb, focus) =
    (X.draw_generic_button_face(b, 0, 0, 54, 22, true, defb, focus); drawn())

@testset "create and size" begin
    b = button("apple", X.NIL, name("s"))
    @test str(b.accelerator) == "\\es" && b.accelerator_fixed == X.ON && X.isNil(b.message)
    b = button("apple", X.NIL)
    @test b.default_button == X.OFF && b.danger == X.OFF && b.show_focus_border == X.ON
    @test X.isDefault(b.accelerator) && b.accelerator_fixed == X.OFF
    @test size_of(b) == (40 + 10 + 4, 16 + 6)
    p = X.getReferenceButton(b)
    @test (X.valInt(p.x), X.valInt(p.y)) == (0, div(22 - 16, 2) + 12)
    @test size_of(button("ok", X.NIL)) == (50, 22)                           # class variable size
    b.popup = POPUP
    @test X.popup_marker_width(b) == 20 && size_of(b) == (74, 22)
    X.@assign b message message(b, X.NAME_reset)
    @test size_of(b) == (82, 22)                 # room between the label and the separator
    X.@assign b popup_image image(10, 10)
    @test X.popup_marker_width(b) == 18
    b.popup = X.NIL
    img = image(30, 12)
    @test X.labelButton(b, img) && size_of(b) == (34, 16)
    @test b.radius == X.ZERO && b.show_focus_border == X.OFF &&
        X.getReferenceButton(b) === nothing
    @test X.labelButton(b, name("Pear")) && b.radius == int(4) &&
        b.show_focus_border == X.ON
    @test str(X.getSelectionButton(b)) == "Pear"
end

@testset "underlined letter" begin
    s = name("\\es")
    @test X.accelerator_key(s) == Int('s') && X.accelerator_key(name("x")) == Int('x')
    @test X.accelerator_key(name("7")) == 0 && X.accelerator_key(name("\\e7")) == 0
    @test X.accelerator_key(name("\\esx")) == 0 && X.accelerator_key(X.NIL) == 0
    @test X.accelerator_cues() == X.NAME_alt && X.accelerator_code(s) == 0
    @test X.acceleratorCuesFrame(nothing, true) && X.accelerator_code(s) == Int('s')
    classvar(:ClassDialogItem, X.NAME_acceleratorCues, X.NAME_never)
    @test X.accelerator_code(s) == 0
    X.acceleratorCuesFrame(nothing, false)
    classvar(:ClassDialogItem, X.NAME_acceleratorCues, name("always"))
    @test X.accelerator_code(s) == Int('s')
    classvar(:ClassDialogItem, X.NAME_acceleratorCues, X.NAME_alt)
    @test X.accelerator_code(s) == 0
end

@testset "the face" begin
    b = button("apple", X.NIL)
    size_of(b)
    drawn()
    @test face(b, false, false) == [box(b, c("border"), 1, c("face")); AFTER]
    @test face(b, false, true) == [box(b, c("accent"), 2, c("face")); AFTER]
    @test face(b, true, false) == [box(b, c("accent"), 1, c("accent")); AFTER]
    ring = [
        (:r_colour, c("selected_fg")),
        (:r_thickness, 1),
        (:r_smooth_box, 2, 2, 50, 18, 2, X.NIL)
    ]
    @test face(b, true, true) == [box(b, c("accent"), 1, c("accent")); ring; AFTER]
    X.@assign b danger X.ON
    @test face(b, false, false) == [box(b, c("danger"), 1, c("face")); AFTER]
    @test face(b, true, false) == [box(b, c("danger"), 1, c("danger")); AFTER]
    @test X.label_colour(b, true) == c("danger_fg") &&
        X.label_colour(b, false) == c("danger")
    X.@assign b danger X.OFF
    @test X.label_colour(b, true) == c("selected_fg") &&
        X.label_colour(b, false) === nothing
    X.@assign b status X.NAME_preview
    @test X.is_pressed(b) &&
        face(b, true, false) == [box(b, c("border"), 1, c("pressed")); AFTER]
    X.@assign b status X.NAME_inactive
    X.@assign b active X.OFF
    @test face(b, true, false) == [
        (:r_push_group,); box(b, c("border"), 1, c("face")); (:r_pop_group_with_alpha, 0.4);
        AFTER
    ]
end

@testset "draw" begin
    b = button("apple", X.NIL)
    size_of(b)
    drawn()
    text(w, flags=0) =
        (:str_label, "Apple", 0, FONT, 0, 0, w, 22, X.NAME_center, X.NAME_center, flags)
    @test X.RedrawAreaButton(b, b.area) &&
        drawn() == [box(b, c("border"), 1, c("face")); AFTER; text(54)]
    X.defaultButtonButton(b, X.DEFAULT)
    @test b.default_button == X.ON
    X.RedrawAreaButton(b, b.area)
    @test drawn() == [
        box(b, c("accent"), 1, c("accent")); AFTER; (:r_colour, c("selected_fg")); text(54);
        (:r_colour, OLD)
    ]
    # the marker of the popup: a chevron, and a line if the button has a message too
    b.popup = POPUP
    @test X.draw_button_popup_indicator(b, 0, 0, 54, 22, true) == 20
    seen = drawn()
    @test first.(seen) == [:r_thickness, :r_dash, :r_polygon, :r_thickness] &&
        seen[1][2] ≈ 1.6
    @test seen[3][2][1].x ≈ 38.0 && seen[3][2][1].y ≈ 9.2 && seen[3][2][3].x ≈ 45.2
    X.@assign b message message(b, X.NAME_reset)
    X.draw_button_popup_indicator(b, 0, 0, 54, 22, true)
    seen = drawn()
    @test seen[3][2][1].x ≈ 40.4
    @test seen[5:8] == [
        (:r_colour, c("separator")), (:r_thickness, 1), (:r_line, 34, 5.5, 34, 16.5),
        (:r_colour, OLD)
    ]
    img = image(10, 10)
    X.@assign b popup_image img
    @test X.draw_button_popup_indicator(b, 0, 0, 54, 22, true) == 18
    @test drawn() == [(:r_image, img, 0, 0, 36, 6, 10, 10)]
    b.popup = X.NIL
end

@testset "press" begin
    other = button("pear", X.NIL)
    rename(s) = message(other, X.NAME_name, name(s))
    b = button("cancel", rename("one"))
    X.@assign b accelerator name("\\ex")
    @test X.keyButton(b, name("\\e")) && str(other.name) == "one" &&
        b.status == X.NAME_inactive
    X.@assign b message rename("two")
    @test X.keyButton(b, name("\\ex")) && str(other.name) == "two"
    @test !X.keyButton(b, name("RET")) && !X.keyButton(b, name("\\ey"))
    X.defaultButtonButton(b, X.ON)
    X.@assign b message rename("three")
    @test X.keyButton(b, name("RET")) && str(other.name) == "three"
    X.@assign b message rename("four")
    X.@assign b active X.OFF
    @test !X.keyButton(b, name("RET")) && !X.eventButton(b, event(X.NAME_msLeftDown)) &&
        str(other.name) == "three"
    @test !X.WantsKeyboardFocusButton(b)
    X.@assign b active X.ON
    @test X.WantsKeyboardFocusButton(b) && X.executeButton(b) && str(other.name) == "four"
    X.@assign b message X.NIL
    @test X.executeButton(b) && X.forwardButton(b)

    # Return on the button with the focus; Control-Return is not for it
    X.@assign b message rename("five")
    w = window(b)
    b.device = w
    @test !X.advanceEventDialogItem(b, event(int(13)))
    b.device = X.NIL

    @test X.isApplyButton(button("apply", X.NIL)) && !X.isApplyButton(b)
    X.@assign b message message(other, X.NAME_apply)
    @test X.isApplyButton(b)
end

@testset "the popup marker" begin
    b = button("apple", X.NIL)
    size_of(b)
    at(x) = X.on_popup_marker(b, event(X.NAME_msLeftDown; x=x))
    @test !at(50) && X.getPopupButton(b, X.OFF) == X.NIL
    b.popup = POPUP
    @test at(1)                                  # no message: all of it is the marker
    X.@assign b message message(b, X.NAME_reset)
    @test at(34) && !at(33)
    @test X.getPopupButton(b, X.ON) == POPUP
    b.popup = X.NIL
    @test X.makeButtonGesture()
    g = X.GD.GESTURE_button
    @test X.makeButtonGesture() && X.GD.GESTURE_button == g
    @test g.button == X.NAME_left
end
