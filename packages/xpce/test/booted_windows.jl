# ORIGINAL: what the tests of win/ share: booted_menus.jl, in place of the window system functions that note their arguments.
include("booted_menus.jl")

"The windows the window system has a window for."
const CREATED = X.PceWindow[]
"What `ws_grabbing_window` and `getKeyboardFocusFrame` answer."
const GRABBING = Ref{Any}(nothing)
const KEY_WINDOW = Ref{Any}(nothing)
standin(:ws_created_window, sw -> any(==(X.PceWindow(sw)), CREATED))
standin(:ws_grabbing_window, () -> GRABBING[])
standin(:ws_create_window, (sw, parent) -> (push!(CREATED, X.PceWindow(sw)); true))
standin(:ws_uncreate_window, sw -> (filter!(!=(X.PceWindow(sw)), CREATED); nothing))
for f in (
    :ws_geometry_window, :ws_grab_pointer_window, :ws_window_cursor, :ws_move_pointer,
    :ws_flash_window, :ws_flash_area_window, :d_offset, :d_done, :r_offset,
    :generateEventGraphical
)
    note(f)
end
for f in (:d_window, :d_pdf, :d_svg)
    note(f, true)
end
standin(:ws_last_display_from_event, () -> nothing)
# the tests of win/ but those of frame.c replace what they ask of a frame; booted_frames.jl keeps the port's functions
if !(@isdefined REAL_FRAMES)
    for f in (:AppendFrame, :DeleteFrame, :eventFrame)
        note(f, true)
    end
    standin(:createdFrame, fr -> true)
    standin(:focusFollowsMouseFrame, fr -> false)
    standin(:getKeyboardFocusFrame, fr -> KEY_WINDOW[])
    standin(:menuBarKeyFrame, (fr, ev) -> false)
end

size_(w, h) = held(X.Size(new(:ClassSize, int(w), int(h))))
area(x, y, w, h) = held(X.Area(new(:ClassArea, int(x), int(y), int(w), int(h))))
point(x, y) = held(X.Point(new(:ClassPoint, int(x), int(y))))
for (class, var, value) in (
    (:ClassWindow, X.NAME_background, X.DEFAULT), (:ClassWindow, X.NAME_cursor, X.NIL),
    (:ClassWindow, X.NAME_pen, int(1)),
    (:ClassWindowDecorator, X.NAME_background, X.DEFAULT),
    (:ClassWindowDecorator, X.NAME_labelFont, FONT),
    (:ClassDialog, X.NAME_background, X.DEFAULT), (:ClassDialog, X.NAME_colour, X.DEFAULT),
    (:ClassDialog, X.NAME_gap, size_(10, 8)),
    (:ClassTile, X.NAME_gapColour, name("c_gap")),
    (:ClassTile, X.NAME_borderColour, name("c_border"))
)
    classvar(class, var, value)
end

"A window of 200 x 100 with a pen of 1 that is on no frame."
plain_window() = held(X.PceWindow(new(:ClassWindow, X.DEFAULT, size_(200, 100))))
"A displayed box at this place."
function box(x, y, w, h)
    b = held(X.Graphical(new(:ClassBox, int(w), int(h))))
    X.setArea(b.area, int(x), int(y), X.DEFAULT, X.DEFAULT)
    b.displayed = X.ON
    return b
end
"A frame at this place, as far as the functions of window.c read it."
function frame(x, y)
    fr = record(X.FrameObj, :ClassFrame)
    fr.area = area(x, y, 300, 300)
    fr.members = held(new(:ClassChain))
    fr.status = X.NAME_unmapped
    fr.application = X.NIL
    return fr
end
"What was drawn or asked of the window system by functions with this prefix."
noted(prefix) = filter(d -> startswith(String(d[1]), prefix), drawn())
