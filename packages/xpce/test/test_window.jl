# ORIGINAL: test of packages/xpce/src/win/window.jl. The expected values are worked out from window.c (no xpce runs here); every
# window has a pen of 1.
include("booted_windows.jl")

standin(:getDisplayGraphical, gr -> nothing)
scroll_offset(sw) = (X.valInt(sw.scroll_offset.x), X.valInt(sw.scroll_offset.y))
"The changed areas of a window as (x, y, w, h, clear, deleted), the last added first."
function changes(sw)
    r = NTuple{6, Int}[]
    u = sw.changes_data
    while u !== nothing
        push!(r, (u.area.x, u.area.y, u.area.w, u.area.h, u.clear, u.deleted))
        u = u.next
    end
    return r
end
fresh(sw) = (X.unlink_changes_data_window(sw); sw)
quad(a) = (a.x, a.y, a.w, a.h)

@testset "make" begin                                      # window.c:51 initialiseWindow
    sw = plain_window()
    @test numbers(sw.area) == (0, 0, 200, 100) && scroll_offset(sw) == (0, 0)
    @test X.valNum(sw.scale) == 1.0 && sw.pen == int(1)
    @test sw.input_focus == X.OFF && sw.has_pointer == X.OFF && sw.sensitive == X.ON
    @test isempty(values_of(sw.fixed_graphicals)) &&
        numbers(sw.bounding_box) == (0, 0, 0, 0)
    @test sw.changes_data === nothing && sw.ws_ref === nothing && !X.createdWindow(sw)
    # window.c rc_window: size(200,100), restrict_scroll @off
    @test numbers(X.PceWindow(held(new(:ClassWindow))).area)[3:4] == (200, 100)
    @test sw.restrict_scroll == X.OFF && sw.subpixel_events == X.OFF
end

@testset "areas" begin                                     # window.c union_iarea, inside_iarea, intersect_iarea
    c = X.iarea()
    X.union_iarea(c, X.iarea(0, 0, 10, 10), X.iarea(20, -5, 5, 5))
    @test quad(c) == (0, -5, 25, 15)
    @test X.inside_iarea(X.iarea(0, 0, 10, 10), X.iarea(5, 5, 5, 5))
    @test !X.inside_iarea(X.iarea(0, 0, 10, 10), X.iarea(5, 5, 6, 5))
    a = X.iarea(0, 0, 10, 10)
    @test X.intersect_iarea(a, X.iarea(5, 6, 10, 10)) && quad(a) == (5, 6, 5, 4)
    @test !X.intersect_iarea(a, X.iarea(50, 0, 5, 5)) && quad(a) == (5, 6, 5, 4)
    @test X.intersect_iarea(X.iarea(0, 0, 10, 10), X.iarea(10, 0, 5, 5))   # an empty part is no failure
end

@testset "changed areas" begin                             # window.c changed_window
    sw = fresh(plain_window())
    @test X.getChangesAreaWindow(sw) === nothing
    X.changed_window(sw, 0, 0, 10, 10, true)
    X.changed_window(sw, 2, 2, 3, 3, true)                 # inside: nothing new
    X.changed_window(sw, 3, 3, 2, 2, false)                # nor without clear
    X.changed_window(sw, 5, 5, 0, 10, true)                # empty
    @test changes(sw) == [(0, 0, 10, 10, 1, 0)]
    X.changed_window(sw, 0, 0, 20, 20, true)               # around it: replaced
    @test changes(sw) == [(0, 0, 20, 20, 1, 0)] && sw.changes_data.size == 400
    X.changed_window(sw, 20, 0, 20, 20, true)              # nok 0: combined, and the size stays
    @test changes(sw) == [(0, 0, 40, 20, 1, 0)] && sw.changes_data.size == 400
    X.changed_window(sw, 500, 500, 10, 10, true)           # nok 5192: on its own
    @test changes(sw) == [(500, 500, 10, 10, 1, 0), (0, 0, 40, 20, 1, 0)]
    @test numbers(X.getChangesAreaWindow(sw)) == (0, 0, 510, 510)
    X.changed_window(sw, -5, -5, 200, 200, true)           # the first it is around is replaced only
    @test changes(sw) == [(500, 500, 10, 10, 1, 0), (-5, -5, 200, 200, 1, 0)]
    X.changed_window(sw, -5, -5, 600, 600, true)
    X.combine_changes_window(sw)
    @test [d for (_, _, _, _, _, d) in changes(sw)] == [0, 1]
    fresh(sw)
    X.changed_window(sw, 0, 0, 10, 10, true)
    X.changed_window(sw, 20, 0, 10, 10, true)              # nok 10 * (300 - 200) / 200 = 5
    @test changes(sw) == [(0, 0, 30, 10, 1, 0)]
    fresh(sw)
    X.changed_window(sw, 10, 10, -5, 5, true)
    X.changed_window(sw, 11, 10, 5, 5, false)              # no clear: not combined
    @test changes(sw) == [(11, 10, 5, 5, 0, 0), (6, 10, 5, 5, 1, 0)]
end

@testset "scroll" begin                                    # window.c scrollWindow, visible_window
    sw = fresh(plain_window())
    @test X.scrollToWindow(sw, point(30, 40)) && scroll_offset(sw) == (-30, -40)
    @test numbers(X.getVisibleWindow(sw)) == (30, 40, 198, 98)
    @test changes(sw) == [(29, 39, 200, 100, 1, 0)]
    X.scrollWindow(sw, int(10), X.DEFAULT, X.OFF, X.OFF)
    @test scroll_offset(sw) == (-40, -40)
    x, y = Ref(0), Ref(0)
    X.offset_window(sw, x, y)
    @test (x[], y[]) == (-40, -40)

    X.scrollToWindow(sw, point(0, 0))
    X.setArea(sw.bounding_box, int(10), int(10), int(290), int(40))
    sw.restrict_scroll = X.ON
    X.scrollWindow(sw, int(500), int(20), X.OFF, X.OFF)    # 0 + 300 - 198 to the right; not down
    @test scroll_offset(sw) == (-102, 0)
    X.scrollWindow(sw, int(-500), X.DEFAULT, X.OFF, X.OFF)
    @test scroll_offset(sw) == (0, 0)
    X.scrollToWindow(sw, point(500, 0))                    # absolute: as asked
    @test scroll_offset(sw) == (-500, 0)
end

@testset "scroll by the bar" begin                         # window.c scrollVerticalWindow, scrollHorizontalWindow
    sw = plain_window()
    up(dir, unit, n, force=X.ON) = X.scrollVerticalWindow(sw, dir, unit, n, force)
    @test !up(X.NAME_forwards, X.NAME_page, int(500), X.DEFAULT) &&
        scroll_offset(sw) == (0, 0)
    @test up(X.NAME_forwards, X.NAME_page, int(500)) && scroll_offset(sw) == (0, -50)
    @test up(X.NAME_forwards, X.NAME_line, X.toNum(1.5)) && scroll_offset(sw) == (0, -80)
    @test up(X.NAME_backwards, X.NAME_line, X.toNum(0.125)) && scroll_offset(sw) == (0, -77)
    X.setArea(sw.bounding_box, int(20), int(10), int(600), int(300))
    @test up(X.NAME_goto, X.NAME_file, int(500)) && scroll_offset(sw) == (0, -110)
    @test !X.scrollHorizontalWindow(sw, X.NAME_goto, X.NAME_file, int(500), X.OFF)
    @test X.scrollHorizontalWindow(sw, X.NAME_goto, X.NAME_file, int(500), X.ON) &&
        scroll_offset(sw) == (-220, -110)
    @test X.scrollHorizontalWindow(sw, X.NAME_backwards, X.NAME_page, int(100), X.ON) &&
        scroll_offset(sw) == (-200, -110)
end

@testset "normalise" begin                                 # window.c normalise_window
    sw = plain_window()
    @test X.normaliseWindow(sw, area(250, 10, 20, 20), X.DEFAULT) &&
        scroll_offset(sw) == (-71, 0)
    @test X.normaliseWindow(sw, area(0, 200, 5, 5), X.NAME_x) &&
        scroll_offset(sw) == (-1, 0)
    @test X.normaliseWindow(sw, area(0, 200, 5, 5), X.NAME_y) &&
        scroll_offset(sw) == (-1, -106)
end

@testset "view_region" begin                               # window.c view_region
    @test X.view_region(0, 100, 10, 50) == 50 && X.view_region(20, 10, 10, 50) == 10
    @test X.view_region(0, 5, 10, 50) == 2
end

@testset "geometry" begin                                  # window.c geometryWindow, requestGeometryWindow, penWindow
    sw = plain_window()
    drawn()
    @test X.geometryWindow(sw, int(5), int(6), int(-10), int(30))
    @test numbers(sw.area) == (5, 6, 0, 30)
    @test noted("ws_geometry") == [(:ws_geometry_window, sw, 5, 6, 0, 30, 1)]
    @test X.requestGeometryWindow(sw, X.DEFAULT, X.DEFAULT, int(50), X.DEFAULT)
    @test numbers(sw.area) == (5, 6, 50, 30)
    X.tileWindow(sw, X.DEFAULT)
    tile = sw.tile
    @test tile.object == sw && X.getTileWindow(sw) == tile
    drawn()
    @test X.requestGeometryWindow(sw, X.DEFAULT, X.DEFAULT, int(70), X.DEFAULT)
    @test isempty(drawn()) && tile.idealWidth == int(72)   # the tile, with 2 * pen; it is not enforced
    @test numbers(sw.area) == (5, 6, 50, 30)
    @test X.penWindow(sw, int(3)) && sw.pen == int(3) && isempty(drawn())  # not created
end

@testset "content area" begin                              # window.c getContentAreaWindow
    sw = plain_window()
    bar = record(X.ScrollBar, :ClassScrollBar)
    bar.area, bar.orientation, bar.displayed = area(0, 0, 15, 98), X.NAME_vertical, X.ON
    X.appendChain(sw.graphicals, bar)
    @test numbers(X.getContentAreaWindow(sw)) == (0, 0, 183, 98)
    @test numbers(X.getVisibleWindow(sw)) == (0, 0, 198, 98)
    bar.orientation = X.NAME_horizontal
    @test numbers(X.getContentAreaWindow(sw)) == (0, 0, 198, 0)
    bar.displayed = X.OFF
    @test numbers(X.getContentAreaWindow(sw)) == (0, 0, 198, 98)
end

@testset "the fixed layer" begin                           # window.c displayFixedWindow, eraseWindow, getMemberWindow
    sw = plain_window()
    b, other = box(0, 0, 10, 10), box(0, 0, 10, 10)
    b.name = name("grip")
    X.appendChain(sw.graphicals, other)
    @test values_of(X.getContainsWindow(sw)) == [other]
    @test X.displayFixedWindow(sw, b, point(3, 4)) && b.device == sw
    @test numbers(b.area) == (3, 4, 10, 10) && values_of(sw.fixed_graphicals) == [b]
    @test values_of(X.getContainsWindow(sw)) == [other, b] &&
        values_of(sw.graphicals) == [other]
    @test X.getMemberWindow(sw, name("grip")) == b
    @test X.getMemberWindow(sw, name("nothing_here")) === nothing
    @test X.displayFixedWindow(sw, b, point(7, 8)) && numbers(b.area) == (7, 8, 10, 10) &&
        length(values_of(sw.fixed_graphicals)) == 1
    sw.keyboard_focus = b
    @test X.eraseWindow(sw, b) && X.isNil(b.device) &&
        isempty(values_of(sw.fixed_graphicals))
    @test X.isNil(sw.keyboard_focus)
    @test X.addFixedGraphicalsWindow(sw, nothing) === nothing
end

@testset "focus" begin                                     # window.c focusWindow, keyboardFocusWindow, inputFocusWindow
    sw = plain_window()
    a, b = box(0, 0, 10, 10), box(20, 0, 10, 10)
    event_(gr, id) = (:generateEventGraphical, gr, id)
    drawn()
    @test X.focusWindow(sw, a, X.DEFAULT, X.DEFAULT, X.NAME_left)
    @test sw.focus == a && X.isNil(sw.focus_recogniser) && sw.focus_button == X.NAME_left
    X.focusWindow(sw, b, X.NIL, X.NIL, X.DEFAULT)
    @test X.isDefault(sw.focus_button)
    X.focusWindow(sw, X.NIL, X.NIL, X.NIL, X.NIL)
    @test X.isNil(sw.focus) && X.isNil(sw.focus_button)
    @test drawn() == [
        event_(a, X.NAME_obtainFocus), event_(a, X.NAME_releaseFocus),
        event_(b, X.NAME_obtainFocus), event_(b, X.NAME_releaseFocus)
    ]
    X.keyboardFocusWindow(sw, a)
    X.inputFocusWindow(sw, X.ON)
    X.inputFocusWindow(sw, X.ON)
    X.keyboardFocusWindow(sw, b)
    X.inputFocusWindow(sw, X.OFF)
    @test drawn() == [
        event_(a, X.NAME_obtainKeyboardFocus), event_(a, X.NAME_activateKeyboardFocus),
        event_(a, X.NAME_releaseKeyboardFocus), event_(b, X.NAME_activateKeyboardFocus),
        event_(b, X.NAME_deactivateKeyboardFocus)
    ]
    @test sw.keyboard_focus == b && sw.input_focus == X.OFF
end

@testset "cursor" begin                                    # window.c getDisplayedCursorWindow, updateCursorWindow
    sw = plain_window()
    b, cursor = box(0, 0, 10, 10), record(X.CursorObj, :ClassCursor)
    drawn()
    @test X.focusCursorWindow(sw, cursor) && isempty(drawn())              # not created
    push!(CREATED, sw)
    @test X.updateCursorWindow(sw) && drawn() == [(:ws_window_cursor, sw, X.NIL)]
    sw.focus = b
    @test X.updateCursorWindow(sw) && drawn() == [(:ws_window_cursor, sw, cursor)]
    @test sw.displayed_cursor == cursor
    @test X.pointerWindow(sw, point(5, 6)) && drawn() == [(:ws_move_pointer, sw, 5, 6)]
end

@testset "windows in a frame" begin                        # window.c frame_offset_window, offset_windows
    w1, w2 = plain_window(), plain_window()
    f1, f2 = frame(100, 200), frame(50, 60)
    X.setArea(w1.area, int(10), int(20), X.DEFAULT, X.DEFAULT)
    X.setArea(w2.area, int(3), int(4), X.DEFAULT, X.DEFAULT)
    x, y = Ref(-1), Ref(-1)
    at(a, b) = (X.offset_windows(a, b, x, y); (x[], y[]))
    @test at(w1, w2) == (0, 0) && !X.get_display_position_window(w1, x, y)
    w1.frame = w2.frame = f1
    @test at(w1, w2) == (7, 16) && at(w1, w1) == (0, 0) && at(w1, f1) == (10, 20)
    w2.frame = f2
    @test at(w1, w2) == (57, 156)
    @test X.get_display_position_window(w1, x, y) && (x[], y[]) == (110, 220)
    @test X.getFrameWindow(w1, X.OFF) == f1 && X.getContainedInWindow(w1) == f1
    @test X.getTileManagerWindow(w1) == f1
    @test X.getTileManagerWindow(plain_window()) === nothing
end

@testset "link to a frame" begin                           # window.c frameWindow, mergeFramesWindow
    w1, w2 = plain_window(), plain_window()
    fr = frame(0, 0)
    drawn()
    @test X.frameWindow(w1, fr) && w1.frame == fr && w1.tile.object == w1
    @test drawn() == [(:AppendFrame, fr, w1)]
    @test X.mergeFramesWindow(w1, w2) && w2.frame == fr &&
        drawn() == [(:AppendFrame, fr, w2)]
    other = frame(0, 0)
    X.frameWindow(w2, other)
    @test drawn() == [(:DeleteFrame, fr, w2), (:AppendFrame, other, w2)]
end

@testset "service" begin                                   # window.c is_service_window
    fr = frame(0, 0)
    @test X.is_service_window(fr) == X.PCE_EXEC_USER
    fr.application = record(X.Application, :ClassApplication)
    fr.application.kind = X.NAME_service
    @test X.is_service_window(fr) == X.PCE_EXEC_SERVICE
    fr.application.kind = X.NAME_user
    @test X.is_service_window(fr) == X.PCE_EXEC_USER == X.is_service_window(X.NIL)
end

@testset "create as a part of a window" begin              # window.c createWindow, uncreateWindow
    parent, sw = plain_window(), plain_window()
    X.@assign parent background name("c_parent")
    push!(CREATED, parent)
    fresh(sw)
    @test X.createWindow(sw, parent) && X.createdWindow(sw) && sw.parent == parent
    @test values_of(parent.subwindows) == [sw] && sw.background == name("c_parent")
    @test changes(sw) == [(0, 0, 200, 100, 1, 0)]
    @test X.memberChain(X.GD.ChangedWindows, sw)
    @test X.uncreateWindow(sw) && !X.createdWindow(sw) && X.isNil(sw.parent)
    @test isempty(values_of(parent.subwindows)) && !X.memberChain(X.GD.ChangedWindows, sw)
end

@testset "draw" begin                                      # window.c pceRedrawWindow, RedrawAreaWindow
    sw = fresh(plain_window())
    X.changed_window(sw, -10, -10, 20, 25, true)
    drawn()
    @test X.RedrawAreaWindow(sw, X.iarea(1, 2, 3, 4), true) && isempty(noted("d_"))
    sw.displayed = X.ON
    push!(CREATED, sw)
    @test X.pceRedrawWindow(sw) && sw.changes_data === nothing             # cut to what is visible
    @test noted("d_") ==
        [(:d_offset, 0, 0), (:d_window, sw, 0, 0, 10, 15, 1, true), (:d_done,)]
    X.scrollToWindow(sw, point(30, 40))
    drawn()
    @test X.RedrawAreaWindow(sw, X.iarea(31, 42, 3, 4), 0)
    @test noted("d_") ==
        [(:d_offset, -30, -40), (:d_window, sw, 31, 42, 3, 4, 0, true), (:d_done,)]
    @test X.RedrawAreaWindow(sw, X.iarea(31, 42, 0, 4), 0) && isempty(noted("d_"))
end

@testset "save" begin                                      # window.c saveWindow: the bounding box, not the visible part
    sw = plain_window()
    X.setArea(sw.bounding_box, int(5), int(6), int(70), int(80))
    file = held(new(:ClassFile, name("/nowhere/window.pdf")))
    drawn()
    @test X.pdfWindow(sw, file, X.DEFAULT)
    @test noted("d_") ==
        [(:d_pdf, "/nowhere/window.pdf", 70, 80, 1.0), (:d_offset, -5, -6), (:d_done,)]
    @test X.svgWindow(sw, file, X.toNum(2.0)) &&
        noted("d_")[1] == (:d_svg, "/nowhere/window.pdf", 70, 80, 2.0)
end

@testset "flash" begin                                     # window.c flashWindow
    sw = plain_window()
    sw.displayed = X.ON
    drawn()
    @test X.flashWindow(sw, X.DEFAULT, X.toNum(0.5)) && isempty(drawn())
    push!(CREATED, sw)
    @test X.flashWindow(sw, X.DEFAULT, X.toNum(0.5)) &&
        drawn() == [(:ws_flash_window, sw, 500)]
    @test X.flashWindow(sw, area(10, 10, -5, 5), X.DEFAULT) &&
        drawn() == [(:ws_flash_area_window, sw, 6, 10, 5, 5, 200)]
end

@testset "on a menu bar" begin                             # window.c eventOnMenuBarWindow
    sw = plain_window()
    mb = held(X.MenuBar(new(:ClassMenuBar, name("bar"))))
    X.setArea(mb.area, int(0), int(0), int(50), int(20))
    mb.displayed = X.ON
    b = box(0, 50, 50, 20)
    foreach(g -> X.appendChain(sw.graphicals, g), (mb, b))
    at(x, y) = X.eventOnMenuBarWindow(sw, event(X.NAME_msLeftDown; x=x, y=y))
    @test at(20, 10) && !at(20, 60) && !at(150, 90)
end

@testset "post an event" begin                             # window.c postEventWindow; last, as it replaces postEvent
    note(:postEvent, true)
    sw, other, b = plain_window(), plain_window(), box(0, 0, 10, 10)
    fr = frame(0, 0)
    sw.frame = fr
    up = event(X.NAME_keyUp)
    KEY_WINDOW[] = other
    drawn()
    @test X.postEventWindow(sw, up) && drawn() == [(:eventFrame, fr, up)]
    @test X.isNil(sw.current_event)
    KEY_WINDOW[] = sw
    sw.keyboard_focus = b
    @test X.postEventWindow(sw, up) && drawn() == [(:postEvent, up, b, X.DEFAULT)]
    sw.current_event = up
    @test !X.postEventWindow(sw, up) && isempty(drawn())                   # no loops
    sw.current_event = X.NIL
    key = event(int(Int('a')))
    @test X.postEventWindow(sw, key) && drawn() == [(:postEvent, key, b, X.DEFAULT)]
    # a stay-up popup of this window has the pointer: the key goes there
    popup_ = box(0, 0, 5, 5)
    GRABBING[] = sw
    sw.focus = popup_
    sw.focus_button = X.NIL
    @test X.postEventWindow(sw, key) && drawn() == [(:postEvent, key, popup_, X.DEFAULT)]
    GRABBING[] = nothing
    # the end of a drag: the button that started it goes up
    sw.focus_button = X.NAME_left
    release = event(X.NAME_msLeftUp)
    @test X.postEventWindow(sw, release) && X.isNil(sw.focus)
    @test drawn() == [
        (:postEvent, release, popup_, X.DEFAULT),
        (:generateEventGraphical, popup_, X.NAME_releaseFocus)
    ]
end

# the last one: it takes a function of window.c away
const UPDATING = Any[]
standin(
    :combine_changes_window,
    sw -> (push!(UPDATING, X.S_terminal.UpdatingFrame); nothing)
)
# SYNC 11.0.4: d4049f59b
@testset "the frame that is updated (window.c pceRedrawWindow of 11.0.4)" begin
    sw, fr, other = fresh(plain_window()), frame(0, 0), frame(0, 0)
    sw.frame, sw.displayed = fr, X.ON
    push!(CREATED, sw)
    @test X.pceRedrawWindow(sw) && UPDATING == [fr] &&
        X.S_terminal.UpdatingFrame === nothing
    X.setUpdatingFrame(other)                              # one inside another: the outer one comes back
    @test X.pceRedrawWindow(sw) && UPDATING == [fr, fr] &&
        X.S_terminal.UpdatingFrame == other
    @test X.setUpdatingFrame(nothing) == other
end
