# ORIGINAL: test of packages/xpce/src/men/slider.jl. The expected values are worked out from slider.c (no xpce runs here).
include("booted_groups.jl")

real(v) = held(X.CtoReal(v))
layout_of(s) = refs((r...) -> X.compute_slider(s, r...), 9)
shown(s) = X.convert_value(s.displayed_value)

@testset "make" begin                                      # slider.c initialiseSlider
    s = slider(int(0), int(100), int(25), X.NIL)
    @test s.selection == int(25) && s.displayed_value == int(25) &&
        X.getWidthSlider(s) == int(200)
    @test s.drag == X.OFF && X.isDefault(s.step) && X.isDefault(s.page_step) &&
        X.isDefault(s.format)
end

@testset "numbers" begin                                   # slider.c convert_value to format_value
    s = slider(int(0), int(100), int(25), X.NIL)
    @test X.convert_value(int(3)) == 3.0 && X.convert_value(real(0.25)) == 0.25
    @test X.convert_value(X.NIL) == 0.0
    @test X.int_slider(s) && X.getTypeSlider(s) == X.GD.TypeInt
    @test X.format_value(s, 100, int(25)) == "25" &&
        X.format_value(s, 100, X.toNum(2.5)) == "3"
    @test X.format_value(s, 3, int(100)) == "10"           # what fits in the buffer
    X.@assign s format name("%03d")
    @test X.format_value(s, 100, int(25)) == "025"
    s = slider(int(0), real(1.0), real(0.5), X.NIL)
    @test !X.int_slider(s) && X.getTypeSlider(s) == X.GD.TypeReal
    @test X.format_value(s, 100, real(0.126)) == "0.13" &&
        X.format_value(s, 100, int(1)) == "1.00"
    @test !X.int_slider(slider(X.toNum(0.5), int(3), int(1), X.NIL))
end

@testset "layout" begin                                    # slider.c compute_slider to labelWidthSlider
    s = slider(int(0), int(100), int(25), X.NIL)
    v = label_room(s)
    lx = v + 5 * 8 + 4                                     # room for [100]
    sx = lx + 8 + 4                                        # and for 0
    @test layout_of(s) == (2, v, 2, lx, 2, sx, 0, sx + 200 + 4, 2)
    @test computed(s)[3:4] == (sx + 204 + 3 * 8, 20)
    p = X.getReferenceSlider(s)
    @test (X.valInt(p.x), X.valInt(p.y)) == (0, 12 + 2)
    @test X.getLabelWidthSlider(s) == int(v)
    @test X.geometrySlider(s, X.DEFAULT, X.DEFAULT, int(sx + 228 + 100), X.DEFAULT)
    @test s.width == int(300)
    @test X.geometrySlider(s, X.DEFAULT, X.DEFAULT, int(10), X.DEFAULT) &&
        s.width == int(20)
    X.@assign s width int(200)
    @test X.labelWidthSlider(s, int(v + 10)) && X.getLabelWidthSlider(s) == int(v + 10)
    @test X.showLabelSlider(s, X.OFF) && X.showValueSlider(s, X.OFF)
    @test layout_of(s) == (10, 0, 10, 0, 10, 0, 0, 200, 10) && computed(s)[3:4] == (200, 20)
    @test X.valInt(X.getReferenceSlider(s).y) == 0 + 10 + div(12 - 4, 2)
    X.showValueSlider(s, X.ON)
    @test X.lowSlider(s, int(-5)) && X.highSlider(s, int(5))
    @test layout_of(s)[4:2:6] == (4 * 8 + 4, 36 + 2 * 8 + 4)               # [-5] is wider than [5]
end

@testset "drawing" begin                                   # slider.c RedrawAreaSlider
    s = slider(int(0), int(100), int(25), X.NIL)
    X.showLabelSlider(s, X.OFF)
    computed(s)
    show_it() = (drawn(); X.RedrawAreaSlider(s, area(0, 0, 500, 100)); drawn())
    knob_at(x) = (:r_arc, x, 0, 20, 20, 0, 360, X.NAME_chord, X.GD.WHITE_COLOUR)
    seen = show_it()
    sx = 44 + 12
    @test knob_at(sx + 45) in seen                         # a quarter of 200 - 20
    @test (:r_box, sx, 7, 45 + 10, 5, 10, X.GD.BLUE_COLOUR) in seen
    @test (:r_box, sx + 45 + 10, 7, 135 + 10, 5, 10, X.GD.GREY50_COLOUR) in seen
    @test [d[2] for d in seen if d[1] === :str_label] == ["[25]", "0", "100"]
    s.displayed_value = int(500)                           # beyond the end
    @test knob_at(sx + 180) in show_it()
    s.active = X.OFF
    X.showValueSlider(s, X.OFF)
    seen = show_it()
    @test (:r_push_group,) in seen && (:r_pop_group_with_alpha, 0.4) in seen
    @test !any(d -> d[1] === :str_label, seen)
end

@testset "selection" begin                                 # slider.c selectionSlider, getSelectionSlider to applySlider
    s = slider(int(0), int(100), int(25), X.NIL)
    @test X.selectionSlider(s, int(30)) && s.selection == int(30) &&
        s.displayed_value == int(30)
    X.displayedValueSlider(s, int(40))
    @test X.getModifiedSlider(s) == X.ON && X.modifiedSlider(s, X.OFF) && shown(s) == 30
    X.displayedValueSlider(s, int(40))
    @test X.getSelectionSlider(s) == int(40) && X.getModifiedSlider(s) == X.OFF
    @test X.restoreSlider(s) && s.selection == int(25)
    @test X.defaultSlider(s, int(7)) && s.selection == int(7) &&
        X.getDefaultSlider(s) == int(7)
    @test !X.applySlider(s, X.ON)                          # no message
    X.@assign s message done_message(s)
    @test !X.applySlider(s, X.DEFAULT) && !is_done(s)
    @test X.applySlider(s, X.ON) && is_done(s)
end

@testset "keys" begin                                      # slider.c keyValueSlider, keySlider
    g = group("size", X.NAME_group)
    s = show!(g, slider(int(0), int(100), int(25), X.NIL))
    press(id; buttons=0) = (X.keySlider(s, event(id; buttons)), shown(s))
    @test press(X.NAME_cursorRight) == (true, 26.0) &&
        press(X.NAME_cursorUp) == (true, 27.0)
    @test press(X.NAME_cursorLeft) == (true, 26.0) &&
        press(X.NAME_cursorDown) == (true, 25.0)
    @test press(X.NAME_pageUp) == (true, 35.0) && press(X.NAME_pageDown) == (true, 25.0)
    @test press(X.NAME_end) == (true, 100.0) && press(X.NAME_cursorRight) == (true, 100.0)
    @test press(X.NAME_cursorHome) == (true, 0.0)
    @test press(X.NAME_end; buttons=X.BUTTON_control) == (false, 0.0) &&
        press(int(65)) == (false, 0.0)
    X.@assign s step int(5)
    X.@assign s page_step int(20)
    @test press(X.NAME_cursorRight) == (true, 5.0) && press(X.NAME_pageUp) == (true, 25.0)
    X.@assign s message done_message(s)
    @test X.keyValueSlider(s, 25.0) && !is_done(s)         # no change
    @test X.keyValueSlider(s, 26.0) && is_done(s) && s.selection == int(26)
    s = show!(g, slider(int(0), real(1.0), real(0.2), X.NIL))
    @test press(X.NAME_cursorRight) == (true, 0.21) && press(X.NAME_pageUp) == (true, 0.31)
end

@testset "dragging" begin                                  # slider.c eventSlider
    g = group("size", X.NAME_group)
    s = show!(g, slider(int(0), int(100), int(25), X.NIL))
    sx = layout_of(s)[6]
    up(s, x) = (X.eventSlider(s, event(X.NAME_msLeftUp; x=x)), shown(s))
    @test up(s, sx + 100) == (false, 50.0) && up(s, sx + 199) == (false, 99.0)
    @test up(s, 0) == (false, 0.0) && up(s, sx + 900) == (false, 100.0)
    X.@assign s message done_message(s)
    up(s, sx + 100)
    @test is_done(s) && s.selection == int(50)
    s.active = X.OFF
    @test up(s, sx) == (false, 50.0)
    s = show!(g, slider(int(0), real(1.0), real(0.5), X.NIL))
    @test up(s, layout_of(s)[6] + 20) == (false, Float64(0.1f0))           # C computes it in float
end
