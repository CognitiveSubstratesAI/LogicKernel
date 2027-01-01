# ORIGINAL: what the tests of frame.c, application.c and displaymgr.c share: booted_windows.jl with the port's own frame
# functions, a display that is only a record, and in place of the window system functions of a frame ones that note.
const REAL_FRAMES = true
include("booted_windows.jl")

for f in (
    :ws_x_geometry_frame, :ws_status_frame, :ws_uncreate_frame, :ws_raise_frame,
    :ws_frame_cursor, :ws_busy_cursor_frame, :ws_set_label_frame, :sdl_alert
)
    note(f)
end
note(:sdl_send, true)
standin(:ws_created_frame, fr -> false)
standin(:ws_frame_has_input_focus, fr -> false)
for (var, value) in (
    (X.NAME_horizontalResizeCursor, name("c_hor")),
    (X.NAME_verticalResizeCursor, name("c_ver"))
)
    classvar(:ClassFrame, var, value)
end

"A display at 0, 0 of this size."
function a_display(w, h; number=1, primary=X.ON)
    d = record(X.DisplayObj, :ClassDisplay)
    d.name = name(string("display_", number))
    d.number = int(number)
    d.primary = primary
    d.removed = X.OFF
    d.area = area(0, 0, w, h)
    d.work_area = d.area
    d.frames = held(new(:ClassChain))
    return d
end
const DISPLAY = a_display(800, 600)
"A frame with this label on the display above, not created."
a_frame(label="Label") = held(X.FrameObj(new(:ClassFrame, name(label), X.DEFAULT, DISPLAY)))
an_application(s) = held(X.Application(new(:ClassApplication, name(s))))
