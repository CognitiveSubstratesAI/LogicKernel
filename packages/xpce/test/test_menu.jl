# ORIGINAL: test of packages/xpce/src/men/menu.jl. The expected values are read from menu.c (no xpce runs here).
include("booted_menus.jl")

at(x, y) = event(X.NAME_msLeftDown; x=x, y=y)

@testset "size of the kinds" begin                         # menu.c:288 computeItemsMenu, 365 computeMenu
    m = menu(X.NAME_marked, "apple", "pear")
    # 5 * 8 + 8 for the text, a border of 2, a mark of max(10, 16 * 4 / 5) = 12 and 4 beside it
    @test X.indicator_size(m) == 12 && layout(m) == (2 * 68, 20)
    @test place(m, member(m, 2)) == (68, 0, 68, 20) && X.segment_radius(m) == 6
    m = menu(X.NAME_choice, "apple", "pear")
    @test layout(m) == (2 * 68, 24) && X.valInt(m.left_offset) == 8       # ex at both sides
    m = menu(X.NAME_cycle, "apple", "pear")
    # a border of 4, ex / 2 at the left, 2.5 * ex for the chevron
    @test X.cycle_marker_width(m) == 20 && layout(m) == (80, 28)
    @test place(m, member(m, 2)) == (0, 0, 80, 28)
    X.valueWidthMenu(m, int(100))
    @test layout(m) == (100, 28)
    m = menu(X.NAME_marked)
    @test layout(m) == (0, 0)
end

@testset "rows and columns" begin                          # menu.c:126 rows_and_cols, 157 area_menu_item
    m = menu(X.NAME_marked, "apple", "pear", "plum")
    X.columnsMenu(m, int(2))
    @test layout(m) == (2 * 68, 2 * 20) && place(m, member(m, 3)) == (0, 20, 68, 20)
    X.layoutMenu(m, X.NAME_vertical)
    @test layout(m) == (2 * 68, 2 * 20) && place(m, member(m, 3)) == (68, 0, 68, 20)
    @test X.getItemFromEventMenu(m, at(70, 5)) == member(m, 3)
    @test X.getItemFromEventMenu(m, at(5, 25)) == member(m, 2)
    @test X.getItemFromEventMenu(m, at(-1, 5)) === nothing
    X.gapMenu(m, new(:ClassSize, int(3), int(5)))
    @test layout(m) == (2 * 71, 2 * 25) && X.x_gap(m) == 3 && X.y_gap(m) == 5
end

@testset "kind" begin                                      # menu.c:2295 kindMenu, 2507 feedbackMenu
    m = menu(X.NAME_toggle, "apple")
    @test m.kind == X.NAME_marked && m.multiple_selection == X.ON
    @test X.getKindMenu(m) == X.NAME_toggle && m.on_image == X.NAME_marked
    @test X.feedbackMenu(m, X.NAME_box) && m.kind == X.NAME_choice &&
        m.multiple_selection == X.ON && X.isNil(m.on_image) && m.auto_value_align == X.OFF
    @test X.feedbackMenu(m, X.NAME_showSelectionOnly) && m.kind == X.NAME_cycle
    @test m.multiple_selection == X.OFF && !X.multipleSelectionMenu(m, X.ON)
    @test X.feedbackMenu(m, X.NAME_image) && X.getKindMenu(m) == X.NAME_marked &&
        m.auto_value_align == X.ON
end

@testset "selection" begin                                 # menu.c:1902 selectionMenu, 2004 getNextMenu, 2554 getModifiedMenu
    m = menu(X.NAME_marked, "apple", "pear", "plum")
    layout(m)
    @test selected(m) == ["apple"]                         # one is always selected
    @test X.selectionMenu(m, name("pear")) && selected(m) == ["pear"]
    @test str(X.getSelectionMenu(m)) == "pear" && X.getModifiedMenu(m) == X.OFF
    X.@assign member(m, 2) selected X.OFF
    X.@assign member(m, 3) selected X.ON
    @test X.getModifiedMenu(m) == X.ON
    @test X.nextMenu(m, X.NAME_up) && selected(m) == ["apple"]                 # round
    X.@assign member(m, 2) active X.OFF
    @test X.nextMenu(m, X.NAME_up) && selected(m) == ["plum"]
    @test X.nextMenu(m, X.NAME_down) && selected(m) == ["apple"]
    @test X.nextMenu(m, X.NAME_down) && selected(m) == ["plum"]
    @test X.neighbour_item(m, member(m, 1), X.NAME_forwards) == member(m, 3)
    @test X.neighbour_item(m, member(m, 3), X.NAME_backwards) == member(m, 1)
    @test X.neighbour_item(m, member(m, 3), X.NAME_forwards) === nothing
    @test X.defaultMenu(m, name("apple")) && selected(m) == ["apple"] &&
        str(X.getDefaultMenu(m)) == "apple"
end

@testset "several selected" begin                          # menu.c:1789 getSelectionMenu, 1994 toggleMenu
    m = menu(X.NAME_toggle, "apple", "pear", "plum")
    layout(m)
    @test isempty(selected(m)) && X.getItemSelectionMenu(m) === nothing
    @test X.selectionMenu(m, new(:ClassChain, name("plum"), name("apple")))
    @test selected(m) == ["apple", "plum"] && X.getModifiedMenu(m) == X.OFF
    @test str.(values_of(X.getSelectionMenu(m))) == ["apple", "plum"]
    @test X.toggleMenu(m, member(m, 2)) && X.getModifiedMenu(m) == X.ON
    @test X.toggleMenu(m, member(m, 2)) && X.getModifiedMenu(m) == X.OFF
    @test X.clearSelectionMenu(m) && isempty(selected(m))
    X.@assign m multiple_selection X.OFF
    X.@assign member(m, 2) selected X.ON
    X.@assign member(m, 3) selected X.ON
    @test X.ensureSingleSelectionMenu(m) && selected(m) == ["pear"]  # the first stays
end

@testset "members" begin                                   # menu.c:2065 append_menu, 1815 findMenuItemMenu, 2106 deleteMenu
    m = menu(X.NAME_marked, "apple", "pear")
    fig = item("fig")
    @test X.insertBeforeMenu(m, fig, name("pear")) && texts(m) == ["apple", "fig", "pear"]
    @test X.insertBeforeMenu(m, item("nut"), name("none")) && texts(m)[4] == "nut"
    @test X.prependMenu(m, item("kiwi")) && texts(m)[1] == "kiwi" && fig.menu == m
    @test X.findMenuItemMenu(m, fig) == fig
    @test X.findMenuItemMenu(m, item("fig")) === nothing
    @test X.index_item_menu(m, name("fig")) == 3 && X.index_item_menu(m, fig) == 3 &&
        X.index_item_menu(m, name("none")) == 0
    X.focusItemMenu(m, fig)
    @test X.getFocusItemMenu(m) == fig
    @test X.deleteMenu(m, name("fig")) && X.isNil(fig.menu) && X.isNil(m.focus_item)
    @test !X.deleteMenu(m, name("fig")) && !X.memberMenu(m, name("fig"))
    apple = member(m, 2)
    @test X.clearMenu(m) && isempty(texts(m)) && X.isNil(apple.menu)
end

@testset "active items" begin                              # menu.c:2197 activeItemMenu, 1300 getFocusItemMenu
    m = menu(X.NAME_marked, "apple", "pear")
    layout(m)
    @test X.offMenu(m, name("apple")) && X.isOffMenu(m, name("apple")) &&
        X.isOnMenu(m, name("pear"))
    @test !X.isOnMenu(m, name("fig")) && !X.isOffMenu(m, name("fig"))
    @test X.getFocusItemMenu(m) == member(m, 2) && X.WantsKeyboardFocusMenu(m)
    @test X.allOffMenu(m) && X.getFocusItemMenu(m) === nothing
    @test !X.WantsKeyboardFocusMenu(m)
    @test X.allOnMenu(m) && X.WantsKeyboardFocusMenu(m)
    @test !X.has_focus_ring(popup("file", "open")) && !X.has_focus_ring(menu(X.NAME_cycle))
end

"What str_ellipsize() makes of `s`, or false if it fits."
function shortened(s, w, at=X.NAME_end)
    buf = X.LocalString(true, length(s) + 1)
    X.str_ellipsize(X.CharArray(name(s)).data, FONT, w, at, buf) || return false
    return String(Char[Char(X.str_fetch(buf, i)) for i in 0:(buf.s_size - 1)])
end

@testset "a text with an ellipsis" begin                   # sdldraw.c str_ellipsized, str_ellipsize
    @test shortened("apple", 40.0) == false                # 5 * 8
    @test shortened("apple", 39.0) == "app…"               # four characters of 8
    @test shortened("a  pple", 32.0) == "a…"               # spaces before it go
    @test shortened("apple", 8.0) == "…"
    @test shortened("apple", 32.0, X.NAME_start) == "…ple"
    @test shortened("pea  r", 32.0, X.NAME_start) == "…r"  # spaces after it too
    @test shortened("apple", 32.0, X.NAME_middle) == "ap…e"
    @test shortened("abcdefgh", 40.0, X.NAME_middle) == "ab…gh"
end

@testset "a label that does not fit" begin                 # menu.c label_shown, label_room, combo_box_width_menu
    m = menu(X.NAME_cycle, "apple", "pear")
    layout(m)
    @test X.getEllipsizedLabelMenu(m) === nothing && X.combo_box_width_menu(m, 60) == 60
    X.maxValueWidthMenu(m, int(60))
    @test layout(m) == (60, 28) && X.label_room(m, member(m, 1), 60) == 60 - 24 - 8 - 8
    buf = X.LocalString(true, 6)
    @test X.label_shown(m, member(m, 1), buf) && buf.s_size == 2 &&
        X.str_fetch(buf, 1) == X.ELLIPSIS
    @test X.label_shown(m, member(m, 1), nothing) &&
        str(X.getEllipsizedLabelMenu(m)) == "Apple"
    @test X.combo_box_width_menu(m, 60) == 48 + 24 + 8
end

@testset "marks" begin                                     # menu.c:654 draw_indicator
    m, b = menu(X.NAME_marked, "apple"), menu(X.NAME_toggle, "apple")
    p = popup("file", "open")
    AFTER = [(:r_thickness, 1), (:r_colour, OLD)]
    mark(m, on, hot) = (drawn(); X.draw_indicator(m, 0, 0, 10, on, hot, c("fg")); drawn())
    @test mark(m, true, false) == [
        (:r_dash, X.NAME_none); (:r_thickness, 0);
        (:r_arc, 0, 0, 10, 10, 0, 360, X.NAME_none, c("accent"));
        (:r_arc, 3.0, 3.0, 4.0, 4.0, 0, 360, X.NAME_none, c("selected_fg")); AFTER
    ]
    ring(colour) = [
        (:r_dash, X.NAME_none); (:r_thickness, 1); (:r_colour, colour);
        (:r_arc, 0, 0, 10, 10, 0, 360, X.NAME_none, c("indicator_bg")); AFTER
    ]
    @test mark(m, false, false) == ring(c("indicator_border"))
    @test mark(m, false, true) == ring(c("accent"))
    @test mark(b, false, false)[4] == (:r_smooth_box, 0, 0, 10, 10, 2.0, c("indicator_bg"))
    @test mark(b, true, false)[3] == (:r_smooth_box, 0, 0, 10, 10, 2.0, c("accent"))
    @test mark(p, false, false) == [(:r_dash, X.NAME_none); AFTER]
    @test first.(mark(p, true, false)) ==
        [:r_dash, :r_colour, :r_thickness, :r_polygon, :r_thickness, :r_colour]
end

@testset "draw an item" begin                              # menu.c:783 RedrawMenuItem
    m = menu(X.NAME_marked, "apple", "pear")
    layout(m)
    drawn()
    @test X.RedrawMenuItem(m, member(m, 2), 0, 0, 68, 20)
    @test drawn() == [
        (:r_dash, X.NAME_none), (:r_thickness, 1), (:r_colour, c("indicator_border")),
        (:r_arc, 2, 4, 12, 12, 0, 360, X.NAME_none, c("indicator_bg")),
        (:r_thickness, 1), (:r_colour, OLD),
        (:str_label, "Pear", 0, FONT, 22, 2, 40, 16, X.NAME_left, X.NAME_center, 0),
        (:r_colour, OLD)
    ]
    m = menu(X.NAME_choice, "apple", "pear")
    layout(m)
    drawn()
    X.RedrawMenuItem(m, member(m, 1), 0, 0, 68, 24)        # selected: filled
    @test drawn()[1:3] == [
        (:r_thickness, 0), (:r_smooth_box, 2, 2, 64, 20, 5, c("accent")), (:r_thickness, 1)
    ]
    X.draw_choice_separator(m, member(m, 1), 0, 0, member(m, 2), 68, 0, 68, 24)
    @test isempty(drawn())                                 # none beside a filled one
    X.selectionMenu(m, nothing)
    drawn()
    X.draw_choice_separator(m, member(m, 1), 0, 0, member(m, 2), 68, 0, 68, 24)
    @test drawn()[4] == (:r_line, 68, 6, 68, 18)
end

@testset "draw the face and the frame" begin               # menu.c:603 draw_cycle_face, 1053 draw_popup_frame
    m = menu(X.NAME_cycle, "apple")
    layout(m)
    drawn()
    X.draw_cycle_face(m, 0, 0, 80, 28)
    @test drawn()[1:5] == [
        (:r_colour, c("choice_border")), (:r_thickness, 1), (:r_dash, X.NAME_none),
        (:r_smooth_box, 0, 0, 80, 28, 6, c("choice_bg")), (:r_colour, OLD)
    ]
    X.draw_popup_frame(popup("file", "open"), 0, 0, 82, 24)
    @test drawn() == [
        (:r_colour, X.DEFAULT), (:r_thickness, 1), (:r_dash, X.NAME_none),
        (:r_rounded_frame, 0, 0, 82, 24, 6, X.DEFAULT), (:r_colour, OLD)
    ]
end
