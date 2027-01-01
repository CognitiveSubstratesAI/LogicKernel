# ORIGINAL: test of packages/xpce/src/sdl/sdlframe.jl. The expected values are worked out from sdlframe.c.
include("booted_sdl.jl")
fakeable(:SDL_GetTicksNS, :SDL_RenderPresent, :render_frame)          # first: ws_draw_frame() as it is calls these
fakeable(
    :RedrawDisplayManager, :SDL_CreateProperties, :SDL_CreateRenderer,
    :SDL_CreateWindowWithProperties,
    :SDL_DestroyProperties, :SDL_DestroyRenderer, :SDL_DestroyTexture, :SDL_DestroyWindow,
    :SDL_GetCurrentVideoDriver, :SDL_GetKeyboardFocus, :SDL_GetWindowFlags,
    :SDL_GetWindowID,
    :SDL_GetWindowParent, :SDL_GetWindowPosition, :SDL_IsMainThread, :SDL_PushEvent,
    :SDL_RaiseWindow,
    :SDL_SetBooleanProperty, :SDL_SetNumberProperty,
    :SDL_SetPointerProperty,
    :SDL_SetStringProperty, :SDL_ShowWindow, :getRedrawing, :sdl_frame_free_textures,
    :ws_draw_frame, :ws_event_destroyed_target
)

const REAL_DRAW = FAKES[:ws_draw_frame]

const SCREEN = a_display(100, 50, 800, 600)
managing(SCREEN)
isdefined(X.GD, :ChangedFrames) || (X.GD.ChangedFrames = new(:ClassChain))

@testset "sdl_frame, wsid_to_frame (sdlframe.c:54-79, 580-608)" begin
    fr = a_frame(SCREEN, 0, 0, 10, 10)
    @test X.sdl_frame(fr, false) === nothing && !X.ws_created_frame(fr)
    f = X.sdl_frame(fr, true)
    @test X.sdl_frame(fr, false) === f && !X.ws_created_frame(fr)
    f.ws_window = Ptr{X.SDL_Window}(16)
    @test X.ws_created_frame(fr)
    f.ws_id = 3
    @test X.wsid_to_frame(3) == fr && X.wsid_to_frame(4) === nothing
    X.setFlag(fr, X.F_FREEING)
    @test X.wsid_to_frame(3) === nothing
end

@testset "constrain_to_display, positions (sdlframe.c:238-286, 418-437)" begin
    w, h = Ref(900), Ref(600)
    @test X.constrain_to_display(SCREEN, w, h) && (w[], h[]) == (800, 600)
    @test !X.constrain_to_display(SCREEN, w, h)
    h[] = 601
    @test X.constrain_to_display(SCREEN, w, h) && h[] == 600
    w[] = 900
    @test !X.constrain_to_display(X.NIL, w, h) && !X.constrain_to_display(nothing, w, h) &&
        w[] == 900

    fr = a_frame(SCREEN, 0, 0, 10, 10)
    X.set_frame_position(fr, 130, 70)
    @test numbers(fr.area)[1:2] == (30, 20)
    # window 2 is a popup of window 1; window 3 has no position
    fake(:SDL_GetWindowPosition, (p, x, y) -> begin
        at = Dict(1 => (100, 200), 2 => (5, 6))
        haskey(at, Int(p)) || return false
        x[], y[] = at[Int(p)]
        return true
    end)
    fake(
        :SDL_GetWindowFlags,
        p -> Int(p) == 2 ? X.SDL_WINDOW_POPUP_MENU : zero(X.SDL_WINDOW_POPUP_MENU)
    )
    fake(:SDL_GetWindowParent, p -> Ptr{X.SDL_Window}(1))
    x, y = Ref(0), Ref(0)
    @test X.sdl_window_screen_position(Ptr{X.SDL_Window}(2), x, y) &&
        (x[], y[]) == (105, 206)
    @test X.sdl_window_screen_position(Ptr{X.SDL_Window}(1), x, y) &&
        (x[], y[]) == (100, 200)
    @test !X.sdl_window_screen_position(Ptr{X.SDL_Window}(3), x, y) &&
        (x[], y[]) == (100, 200)
    X.sync_frame_position(fr, Ptr{X.SDL_Window}(2))        # a popup: xpce keeps its position
    @test numbers(fr.area)[1:2] == (30, 20)
    X.sync_frame_position(fr, Ptr{X.SDL_Window}(1))
    @test numbers(fr.area)[1:2] == (0, 150)
end

const WAYLAND, OTHER = "wayland", "dummy"
@testset "popups, focus (sdlframe.c:124-142, 358-409)" begin
    if Sys.islinux()
        state = X.S_sdlframe
        for (drv, value) in ((WAYLAND, 1), (OTHER, 0))
            state.popups_transparent = -1
            fake(:SDL_GetCurrentVideoDriver, () -> Base.unsafe_convert(Cstring, drv))
            @test !X.ws_rounded_popups(nothing) && state.popups_transparent == -1  # nobody to ask
            @test X.ws_rounded_popups(a_frame(SCREEN, 0, 0, 1, 1; win=16)) == (value == 1)
            @test state.popups_transparent == value
        end
        @test !X.transparent_popups(Ptr{X.SDL_Window}(16))   # known now
        owner = a_frame(SCREEN, 0, 0, 1, 1)
        fr = a_frame(SCREEN, 0, 0, 1, 1)
        fr.transient_for = owner
        fr.kind = X.NAME_transient
        @test X.focus_successor(fr) === nothing            # the owner has no window
        X.sdl_frame(owner, true).ws_window = Ptr{X.SDL_Window}(48)
        @test X.focus_successor(fr) == owner
        fakenote(:SDL_RaiseWindow, true)
        fake(:SDL_GetKeyboardFocus, () -> Ptr{X.SDL_Window}(16))
        X.ws_pass_on_input_focus(fr)
        @test isempty(drawn())
        fake(:SDL_GetKeyboardFocus, () -> Ptr{X.SDL_Window}(0))
        X.ws_pass_on_input_focus(fr)
        @test drawn() == [(:SDL_RaiseWindow, Ptr{X.SDL_Window}(48))]
        frp = Ref{X.PceAny}(X.NIL)
        @test X.sdl_parent_window(fr, frp) == Ptr{X.SDL_Window}(48) && frp[] == owner
        fr.kind = X.NAME_toplevel
        @test X.focus_successor(fr) === nothing
        fr.transient_for = X.NIL
        @test X.sdl_parent_window(fr, nothing) == C_NULL
    end
end

@testset "ws_create_frame (sdlframe.c:446-570)" begin
    for f in (
        :SDL_SetNumberProperty, :SDL_SetBooleanProperty, :SDL_SetStringProperty,
        :SDL_SetPointerProperty,
        :SDL_DestroyProperties, :SDL_RenderPresent, :SDL_ShowWindow, :SDL_RaiseWindow,
        :ws_draw_frame
    )
        fakenote(f, true)
    end
    fake(:SDL_CreateProperties, () -> UInt32(1))
    fake(:SDL_CreateWindowWithProperties, props -> Ptr{X.SDL_Window}(16))
    fake(:SDL_CreateRenderer, (win, name) -> Ptr{X.SDL_Renderer}(32))
    fake(:SDL_GetWindowID, win -> UInt32(9))
    numbers_set() = Dict(s[3] => s[4] for s in drawn() if s[1] == :SDL_SetNumberProperty)

    fr = a_frame(SCREEN, 7, 8, 900, 100)
    drawn()
    @test X.ws_create_frame(fr)
    set = numbers_set()
    @test set[X.SDL_PROP_WINDOW_CREATE_WIDTH_NUMBER] == 800 &&
        numbers(fr.area)[3:4] == (800, 100)
    @test set[X.SDL_PROP_WINDOW_CREATE_X_NUMBER] == 100 &&
        set[X.SDL_PROP_WINDOW_CREATE_Y_NUMBER] == 50 + 250
    @test X.ws_created_frame(fr) && fr.ws_ref.ws_id == 9

    fr = a_frame(SCREEN, 7, 8, 90, 100)
    fr.placed = X.ON
    @test X.ws_create_frame(fr)
    seen = drawn()
    @test (:SDL_RaiseWindow, Ptr{X.SDL_Window}(16)) in seen
    foreach(s -> push!(DRAWN, s), seen)
    set = numbers_set()
    if !Sys.iswindows()
        @test set[X.SDL_PROP_WINDOW_CREATE_X_NUMBER] == 107 &&
            set[X.SDL_PROP_WINDOW_CREATE_Y_NUMBER] == 58
    end

    popup = a_frame(SCREEN, 1, 2, 900, 30)
    popup.kind = X.NAME_popup
    popup.transient_for = fr
    X.S_sdlframe.popups_transparent = 1
    @test X.ws_create_frame(popup)
    seen = drawn()
    @test !any(s -> s[1] == :SDL_RaiseWindow, seen)        # not focusable
    @test numbers(popup.area)[3] == 900                    # not limited to the display

    for f in (
        :SDL_DestroyRenderer,
        :SDL_DestroyWindow,
        :sdl_frame_free_textures,
        :ws_event_destroyed_target
    )
        fakenote(f)
    end
    fake(:SDL_GetKeyboardFocus, () -> Ptr{X.SDL_Window}(0))
    X.appendChain(X.GD.ChangedFrames, fr)
    X.ws_uncreate_frame(fr)
    @test fr.ws_ref === nothing && isempty(elements(X.GD.ChangedFrames))
    @test first.(drawn()) ==
        [
        :sdl_frame_free_textures,
        :SDL_DestroyRenderer,
        :SDL_DestroyWindow,
        :ws_event_destroyed_target
    ]
    X.ws_uncreate_frame(fr)
    @test first.(drawn()) == [:ws_event_destroyed_target]
end

@testset "a frame that is not placed is centred (sdlframe.c:446-570)" begin
    fr = a_frame(SCREEN, 7, 8, 90, 100)                  # the display area is 800x600 at 100,50
    drawn()
    @test X.ws_create_frame(fr)
    set = Dict(s[3] => s[4] for s in drawn() if s[1] == :SDL_SetNumberProperty)
    @test set[X.SDL_PROP_WINDOW_CREATE_X_NUMBER] == 100 + 355 &&
        set[X.SDL_PROP_WINDOW_CREATE_Y_NUMBER] == 50 + 250
    X.ws_uncreate_frame(fr)
end

@testset "a position that is not found is not changed (sdlframe.c:855-868)" begin
    fr, other = a_frame(SCREEN, 0, 0, 100, 100), a_frame(SCREEN, 0, 0, 100, 100)
    dw = a_window(5, 6, 50, 60; T=X.WindowDecorator, class=:ClassWindowDecorator,
        frame=other)
    pane = a_window(3, 4, 30, 40)
    dw.window = pane
    pane.device = dw                                     # the pane's offset is added first
    x, y = Ref(1.0f0), Ref(2.0f0)
    @test !X.ws_window_frame_position(pane, fr, x, y) && (x[], y[]) == (1, 2)
end

@testset "where a window is (sdlframe.c:660-750, 855-905)" begin
    fr, other = a_frame(SCREEN, 0, 0, 100, 100), a_frame(SCREEN, 0, 0, 100, 100)
    sw = a_window(10, 20, 30, 40; frame=fr)
    x, y = Ref(1.0f0), Ref(2.0f0)
    @test X.ws_window_frame_position(sw, fr, x, y) && (x[], y[]) == (11, 22)
    @test !X.ws_window_frame_position(sw, other, x, y) && (x[], y[]) == (11, 22)
    @test X.ws_window_frame_position(fr, fr, x, y) &&
        !X.ws_window_frame_position(other, fr, x, y)

    dw = a_window(5, 6, 50, 60; T=X.WindowDecorator, class=:ClassWindowDecorator, frame=fr)
    pane = a_window(3, 4, 30, 40)
    dw.window = pane
    pane.device = dw
    x[] = y[] = 0
    @test X.ws_window_frame_position(pane, fr, x, y) && (x[], y[]) == (8, 10)
    @test X.window_group_opacity(pane) == 1
    pane.opacity, dw.opacity = X.toNum(0.5), X.toNum(0.25)
    @test X.window_group_opacity(pane) == 0.5 && X.window_group_opacity(dw) == 0.125
end

@testset "a graphical in its frame: the offsets are added as floats (graphical.c:1571-1575)" begin
    fr = a_frame(SCREEN, 0, 0, 100, 100)
    sw = a_window(0, 0, 30, 40; frame=fr)
    sw.area.x, sw.area.y = X.toNum(0.999999), X.toNum(0.5)
    sw.scroll_offset = new(:ClassPoint, int(100), int(0))
    gr = placed(X.Graphical, :ClassGraphical)
    gr.area, gr.device, gr.request_compute = area(2, 3, 5, 5), sw, X.NIL
    place(o) = (p=X.getFramePositionGraphical(o); (X.valInt(p.x), X.valInt(p.y)))
    @test place(gr) == (103, 3)                            # 100 + 0.999999f0 is 101.0f0
    @test place(sw) == (0, 0)
end

@testset "separators (sdlframe.c:775-792)" begin
    at = map(int, (10, 5, 4, 20))
    @test frect(X.separator_rect(true, 1.0f0, 1.0f0, at...)) == (12, 5, 1, 20)     # 11.5 to the even number
    @test frect(X.separator_rect(true, 2.0f0, 2.0f0, at...)) == (22, 10, 4, 40)
    @test frect(X.separator_rect(true, 0.2f0, 1.0f0, at...))[3] == 1
    @test frect(X.separator_rect(false, 2.0f0, 1.0f0, at...)) == (10, 14, 4, 2)
    r = X.scaleFRect(X.Area2FRect(area(1, 2, 3, 4)), 2.0f0)
    @test frect(r) == (2, 4, 6, 8)
end

@testset "textures, changed frames (sdlframe.c:994-1042, 1130-1177)" begin
    sw, wsw = backed(10, 10)
    wsw.texture = Ptr{X.SDL_Texture}(64)
    wsw.ndirty = 0
    fakenote(:SDL_DestroyTexture)
    drawn()
    X.reset_texture_window(sw)
    @test wsw.texture == C_NULL && wsw.ndirty == 1 &&
        drawn() == [(:SDL_DestroyTexture, Ptr{X.SDL_Texture}(64))]

    fr = a_frame(SCREEN, 0, 0, 10, 10)
    pushed = X.SDL_Event[]
    fake(:SDL_PushEvent, ev -> (push!(pushed, ev[]); true))
    before = X.instance(fr).references
    @test X.flash_end_callback(X.object_pointer(fr), UInt32(1), UInt32(5)) == 0
    # the reference was taken when the flash was scheduled (xpce 0baa5a6df)
    @test X.event_type(only(pushed)) == X.MY_EVENT_FLASH_END &&
        X.instance(fr).references == before

    a, b = a_frame(SCREEN, 0, 0, 10, 10), a_frame(SCREEN, 0, 0, 10, 10)
    foreach(f -> X.appendChain(X.GD.ChangedFrames, f), (a, b))
    fakenote(:ws_draw_frame, true)
    X.ws_redraw_changed_frames()
    Sys.iswindows() || @test drawn() == [(:ws_draw_frame, a), (:ws_draw_frame, b)]
    @test isempty(elements(X.GD.ChangedFrames))
end

# From here on also what sdlframe.c:1267-1984 calls. sdl_frame_event() itself becomes fakeable behind its own test sets.
fakeable(
    :SDL_AddTimer, :SDL_GetDisplayForWindow, :SDL_GetWindowPixelDensity, :SDL_GetWindowSize,
    :SDL_SetWindowFullscreen,
    :SDL_SetWindowPosition,
    :SDL_SetWindowSize, :SDL_SetWindowTitle, :SDL_StartTextInput, :SDL_StopTextInput,
    :SDL_TextInputActive,
    :acceleratorCuesFrame, :borderColourFrame, :checkType, :destroyCompleterFrame,
    :dsp_id_to_display,
    :focusLostCompleterFrame, :forwardReceiverCode, :frame_displayed, :gapColourFrame,
    :getClassVariableValueObject,
    :getFrameWindow, :getValueSheet, :innerAreaFrame, :pceColour2SDL_Color, :sendPCE,
    :subwindow_offset, :ws_busy_cursor,
    :ws_create_frame, :ws_grabbing_window, :ws_menubar_activate_frame,
    :ws_pointer_left_frame, :ws_reset_textures,
    :ws_set_busy_cursor, :ws_set_cursor, :ws_uncreate_frame
)
const REAL_SEND = FAKES[:sendPCE]
const SIZE = Ref((0, 0))                                              # that of every window
fake(:SDL_GetWindowSize, (win, w, h) -> ((w[], h[])=SIZE[]; true))
frame_event(type, id, data1=0, data2=0; ts=0) =
    X.event_of(X.SDL_WindowEvent(type, 0, ts, id, data1, data2))
"What was drawn or sent, without the arguments."
calls() = first.(drawn())

@testset "handled by the live resize (sdlframe.c:1262-1289)" begin
    fr = a_frame(SCREEN, 0, 0, 10, 10; win=16, id=80)
    @test X.MainWindow(fr) == fr
    sw = a_window(0, 0, 10, 10; frame=fr)
    X.appendChain(fr.members, sw)
    @test X.MainWindow(fr) == sw
    resized(ts) = frame_event(X.SDL_EVENT_WINDOW_RESIZED, 80; ts)
    @test !X.sdl_live_resize_handled(resized(0))                      # nothing was handled yet
    fr.ws_ref.live_ts = 500
    @test X.sdl_live_resize_handled(resized(500)) &&
        !X.sdl_live_resize_handled(resized(501))
    @test !X.sdl_live_resize_handled(frame_event(X.SDL_EVENT_WINDOW_MOVED, 80; ts=1))
    @test !X.sdl_live_resize_handled(frame_event(X.SDL_EVENT_WINDOW_RESIZED, 81; ts=1))
end

@testset "sdl_frame_event (sdlframe.c:1292-1412)" begin
    fr = a_frame(SCREEN, 30, 20, 200, 100; win=16, id=90)
    event(type, data1=0, data2=0) = X.sdl_frame_event(frame_event(type, 90, data1, data2))
    foreach(
        f -> fakenote(f, true),
        (
            :RedrawDisplayManager, :SDL_StartTextInput, :SDL_StopTextInput,
            :acceleratorCuesFrame, :focusLostCompleterFrame,
            :forwardReceiverCode, :frame_displayed, :sendPCE, :ws_draw_frame,
            :ws_menubar_activate_frame,
            :ws_pointer_left_frame, :ws_reset_textures
        )
    )
    drawn()
    @test X.sdl_frame_event(user_event(X.SDL_EVENT_RENDER_TARGETS_RESET)) &&
        calls() == [:ws_reset_textures]
    @test X.sdl_frame_event(user_event(X.SDL_EVENT_RENDER_DEVICE_RESET)) &&
        calls() == [:ws_reset_textures]
    @test !X.sdl_frame_event(frame_event(X.SDL_EVENT_WINDOW_MOUSE_LEAVE, 91)) &&
        isempty(drawn())    # no such frame

    # the user closes the window
    message = Ref{Any}(nothing)
    fake(
        :getValueSheet,
        (sheet, key) ->
            key == X.NAME_WM_DELETE_WINDOW ? message[] : error("another protocol")
    )
    fake(:checkType, (value, type, ctx) -> value)
    fake(:destroyCompleterFrame, f -> true)
    @test event(X.SDL_EVENT_WINDOW_CLOSE_REQUESTED) && isempty(drawn())
    fake(:destroyCompleterFrame, f -> false)
    @test event(X.SDL_EVENT_WINDOW_CLOSE_REQUESTED) &&
        drawn() == [(:sendPCE, fr, X.NAME_destroy)]
    message[] = name("close")
    @test event(X.SDL_EVENT_WINDOW_CLOSE_REQUESTED) &&
        drawn() == [(:forwardReceiverCode, message[], fr, fr)]

    # shown on another display: that one, and the position on it
    second = a_display(1000, 0, 640, 480)
    fake(:SDL_GetDisplayForWindow, w -> UInt32(2))
    fake(:dsp_id_to_display, id -> id == 2 ? second : nothing)
    fake(:SDL_GetWindowFlags, w -> zero(X.SDL_WINDOW_POPUP_MENU))
    fake(:SDL_GetWindowPosition, (w, x, y) -> (x[]=1010; y[]=5; true))
    @test event(X.SDL_EVENT_WINDOW_SHOWN) && drawn() == [(:frame_displayed, fr, X.ON)]
    @test fr.display == second && numbers(fr.area) == (10, 5, 200, 100)
    @test event(X.SDL_EVENT_WINDOW_HIDDEN) && isempty(drawn())
    @test event(X.SDL_EVENT_WINDOW_EXPOSED) &&
        calls() == [:RedrawDisplayManager, :ws_draw_frame]
    X.appendChain(X.GD.ChangedFrames, fr)                              # xpce be0404a32: painted once
    @test event(X.SDL_EVENT_WINDOW_EXPOSED) && isempty(elements(X.GD.ChangedFrames))
    drawn()
    @test event(X.SDL_EVENT_WINDOW_MOVED, 1100, 50) &&
        numbers(fr.area) == (100, 50, 200, 100) && isempty(drawn())
    # the size is that of the window, not the one in the event (sdlframe.c:1356 of 11.0.4)
    fake(:SDL_GetTicksNS, () -> UInt64(5))
    SIZE[] = (200, 100)
    @test event(X.SDL_EVENT_WINDOW_RESIZED, 1, 1) && isempty(drawn())                                 # its own size
    SIZE[] = (200, 90)
    @test event(X.SDL_EVENT_WINDOW_RESIZED, 1, 1) &&
        drawn() == [(:sendPCE, fr, X.NAME_resize)]
    SIZE[] = (210, 90)
    @test event(X.SDL_EVENT_WINDOW_RESIZED, 1, 1) &&
        numbers(fr.area) == (100, 50, 210, 90)
    drawn()
    @test event(X.SDL_EVENT_WINDOW_MOUSE_LEAVE) && calls() == [:ws_pointer_left_frame]
    @test event(X.SDL_EVENT_WINDOW_DISPLAY_CHANGED, 3) && isempty(drawn())                            # unknown
    @test event(X.SDL_EVENT_WINDOW_DISPLAY_CHANGED, 2) &&
        drawn() == [(:sendPCE, fr, X.NAME_display, second)]
    @test !event(Cint(0x209))                                          # SDL_EVENT_WINDOW_MINIMIZED: not ours

    # the focus: a window of another frame may hold the grab
    fake(:SDL_TextInputActive, w -> false)
    fr.ws_ref.text_input = true
    grab, holder = Ref{Any}(nothing), Ref{Any}(fr)
    fake(:ws_grabbing_window, () -> grab[])
    fake(:getFrameWindow, (sw, create) -> holder[])
    gained, lost = X.SDL_EVENT_WINDOW_FOCUS_GAINED, X.SDL_EVENT_WINDOW_FOCUS_LOST
    @test event(gained) &&
        calls() == [:ws_menubar_activate_frame, :sendPCE, :SDL_StartTextInput]
    @test event(lost) &&
        drawn()[[1, 3]] ==
          [(:acceleratorCuesFrame, fr, false), (:sendPCE, fr, X.NAME_inputFocus, X.OFF)]
    grab[] = a_window(0, 0, 1, 1)                                                                     # of this frame
    fr.ws_ref.text_input = false
    @test event(gained) && drawn()[2:end] == [(:sendPCE, fr, X.NAME_inputFocus, X.ON)]
    @test event(lost) &&
        calls() == [:acceleratorCuesFrame, :focusLostCompleterFrame, :sendPCE]
    holder[] = a_frame(SCREEN, 0, 0, 1, 1)
    @test event(gained) && calls() == [:ws_menubar_activate_frame, :SDL_StartTextInput]
    @test event(lost) &&
        calls() == [:acceleratorCuesFrame, :focusLostCompleterFrame, :SDL_StopTextInput]
end

@testset "raise, focus, cursor, text input (sdlframe.c:1420-1530)" begin
    bare_, fr = a_frame(SCREEN, 1, 2, 3, 4), a_frame(SCREEN, 1, 2, 3, 4; win=16)
    foreach(
        f -> fakenote(f, true),
        (
            :SDL_RaiseWindow,
            :SDL_StartTextInput,
            :SDL_StopTextInput,
            :ws_set_cursor,
            :ws_set_busy_cursor
        )
    )
    drawn()
    X.ws_raise_frame(bare_)
    @test isempty(drawn())
    X.ws_raise_frame(fr)
    @test drawn() == [(:SDL_RaiseWindow, Ptr{X.SDL_Window}(16))]

    fake(:SDL_IsMainThread, () -> true)
    fake(:SDL_GetKeyboardFocus, () -> Ptr{X.SDL_Window}(16))
    @test X.ws_frame_has_input_focus(fr) && !X.ws_frame_has_input_focus(bare_)
    fake(:SDL_IsMainThread, () -> false)
    @test !X.ws_frame_has_input_focus(fr)
    fake(:SDL_IsMainThread, () -> true)
    fake(:SDL_GetKeyboardFocus, () -> Ptr{X.SDL_Window}(17))
    @test !X.ws_frame_has_input_focus(fr)

    fake(:ws_busy_cursor, () -> true)
    X.ws_frame_cursor(fr, X.NIL)
    @test isempty(drawn())
    fake(:ws_busy_cursor, () -> false)
    X.ws_frame_cursor(fr, X.NIL)
    @test drawn() == [(:ws_set_cursor, X.NIL)]
    fake(
        :getClassVariableValueObject,
        (o, var) -> var == X.NAME_busyCursor ? name("watch") : error("another variable")
    )
    X.ws_busy_cursor_frame(fr, X.NIL)
    X.ws_busy_cursor_frame(fr, X.DEFAULT)
    @test drawn() == [(:ws_set_busy_cursor, X.NIL), (:ws_set_busy_cursor, name("watch"))]

    for (wanted, active, call) in
        ((true, true, []), (false, false, []), (true, false, [:SDL_StartTextInput]),
        (false, true, [:SDL_StopTextInput]))
        fr.ws_ref.text_input = wanted
        fake(:SDL_TextInputActive, w -> active)
        X.ws_restore_text_input(fr)
        @test calls() == call
    end
    X.ws_restore_text_input(bare_)
    @test isempty(drawn())
    box = ntuple(_ -> Ref(0), 4)
    @test X.ws_frame_bb(fr, box...) && getindex.(box) == (1, 2, 3, 4)
end

@testset "a geometry specification (sdlframe.c:1569-1684)" begin
    scan(s) = (
        w=Ref(-1);
        h=Ref(-1);
        sx=Ref("");
        x=Ref(-1);
        (X.geometry_scan(s, w, 'x', h, sx, x), w[], h[], sx[], x[])
    )
    @test scan("30x40") == (2, 30, 40, "", -1) && scan("30") == (1, 30, -1, "", -1) &&
        scan("x") == (0, -1, -1, "", -1)
    @test scan("-3x 4+-5") == (4, -3, 4, "+-", 5) && scan("30x40+") == (3, 30, 40, "+", -1)

    second = a_display(1000, 0, 640, 480; number=int(2))
    SCREEN.number = int(1)
    managing(SCREEN, second)
    fr = a_frame(SCREEN, 130, 70, 200, 100)
    asked = []
    fake(
        :sendPCE,
        (o, sel, args...) -> (
            push!(asked, (o, sel, map(a -> X.isInteger(a) ? X.valInt(a) : a, args)...));
            true
        )
    )
    set(spec, dsp=SCREEN) = (X.ws_x_geometry_frame(fr, name(spec), dsp); pop!(asked)[3:end])
    D = X.DEFAULT
    @test set("300x150") == (D, D, 300, 150, SCREEN) && fr.placed == X.OFF      # no position
    @test set("300x150+10+20") == (10, 20, 300, 150, SCREEN) && fr.placed == X.ON
    @test set("300x150-10-20") == (490, 430, 300, 150, SCREEN)                  # from the right and from below
    @test set("300x150+-10--20") == (1, 470, 300, 150, SCREEN)                  # -10 is left of the screen
    @test set("-10-20") == (590, 480, D, D, SCREEN)                             # with its own 200x100
    @test set("+900+700") == (768, 568, D, D, SCREEN)                           # MIN_VISIBLE
    @test set("10+20") == (10, 20, D, D, SCREEN)
    @test set("10-20") == (10, 480, D, D, SCREEN)
    @test set("nothing") == (30, 20, 200, 100, SCREEN)                          # what it has, on the display
    @test set("300x150@2", D) == (D, D, 300, 150, second)
    @test set("300x150-10-20@2", D) == (330, 310, 300, 150, second)
    @test set("300x150", D) == (D, D, 300, 150, SCREEN)                         # display 1
    fr.display = second
    @test set("300x150@7", D) == (D, D, 300, 150, second)                       # no such display: its own
    managing(SCREEN)
end

@testset "size, status and title (sdlframe.c:1697-1808)" begin
    foreach(
        f -> fakenote(f, true),
        (
            :SDL_SetWindowFullscreen, :SDL_SetWindowPosition, :SDL_SetWindowSize,
            :SDL_SetWindowTitle, :ws_create_frame,
            :ws_uncreate_frame
        )
    )
    D, W = X.DEFAULT, Ptr{X.SDL_Window}(16)
    bare_, fr = a_frame(SCREEN, 1, 2, 3, 4), a_frame(SCREEN, 30, 20, 200, 100; win=16)
    drawn()
    @test X.ws_geometry_frame(bare_, int(1), int(1), int(1), int(1), D) && isempty(drawn())
    @test X.ws_geometry_frame(fr, D, D, D, D, SCREEN) && isempty(drawn())
    @test X.ws_geometry_frame(fr, D, D, int(900), D, D) &&
        drawn() == [(:SDL_SetWindowSize, W, 800, 100)]
    @test X.ws_geometry_frame(fr, D, D, D, int(50), SCREEN) &&
        drawn() == [(:SDL_SetWindowSize, W, 200, 50)]
    @test X.ws_geometry_frame(fr, int(10), D, D, D, D) &&
        drawn() == [(:SDL_SetWindowPosition, W, 10, 20)]
    @test X.ws_geometry_frame(fr, D, int(5), D, D, SCREEN) &&
        drawn() == [(:SDL_SetWindowPosition, W, 130, 55)]

    for status in (X.NAME_unmapped, X.NAME_hidden)
        X.ws_status_frame(fr, status)
        @test drawn() == [(:ws_uncreate_frame, fr)]
    end
    X.ws_status_frame(fr, X.NAME_fullScreen)
    X.ws_status_frame(fr, X.NAME_window)
    @test drawn() ==
        [(:SDL_SetWindowFullscreen, W, true), (:SDL_SetWindowFullscreen, W, false)]
    X.ws_status_frame(fr, X.NAME_iconic)
    @test isempty(drawn())
    X.ws_status_frame(bare_, X.NAME_fullScreen)
    @test drawn() == [(:ws_create_frame, bare_)] && bare_.status == X.NAME_fullScreen
    X.ws_set_label_frame(bare_)
    X.ws_set_label_frame(fr)
    @test drawn() == [(:SDL_SetWindowTitle, W, "Label")]
end

"A window with a backing of one colour, ARGB, premultiplied, `scale` device pixels for a pixel."
function painted(x, y, w, h, argb; scale=1, kws...)
    sw = a_window(x, y, w, h; kws...)
    sw.background = X.NIL
    ws = X.ws_window()
    s = X.cairo_image_surface_create(X.CAIRO_FORMAT_ARGB32, w * scale, h * scale)
    cr = X.cairo_create(s)
    part(shift) = ((argb >> shift) & 0xff) / 255
    X.cairo_set_source_rgba(cr, part(16), part(8), part(0), part(24))
    X.cairo_rectangle(cr, 0, 0, w * scale, h * scale)
    X.cairo_fill(cr)
    X.cairo_destroy(cr)
    ws.backing, ws.w, ws.h = s, w * scale, h * scale
    sw.ws_ref = ws
    return sw
end
"The pixels of an image, one string of letters a row: r, g, b, `.` for a clear one, `?` for another."
function letters(image)
    s = X.ws_pointer(X.cairo_surface_t, image.ws_ref)
    X.cairo_surface_flush(s)
    w, h = X.valInt(image.size.w), X.valInt(image.size.h)
    p, stride = Ptr{UInt8}(X.cairo_image_surface_get_data(s)),
    Int(X.cairo_image_surface_get_stride(s))
    known = Dict(0xffff0000 => 'r', 0xff00ff00 => 'g', 0xff0000ff => 'b', 0x00000000 => '.')
    return [
        join(get(known, unsafe_load(Ptr{UInt32}(p + y * stride), x), '?') for x in 1:w) for
        y in 0:(h - 1)
    ]
end
const RED, GREEN, BLUE = 0xffff0000, 0xff00ff00, 0xff0000ff

@testset "images of a frame and a window (sdlframe.c:1808-1984)" begin
    fake(:sendPCE, REAL_SEND)
    density = Ref(1.0f0)
    fake(:SDL_GetWindowPixelDensity, w -> density[])
    fake(:borderColourFrame, f -> X.NIL)                               # NIL leaves the surface clear
    fake(:innerAreaFrame, (f, x, y, w, h) -> false)
    @test X.ws_image_of_frame(a_frame(SCREEN, 0, 0, 4, 3)) === nothing # it has no window
    fr = a_frame(SCREEN, 0, 0, 5, 3; win=16)
    fake(:getFrameWindow, (sw, create) -> fr)
    red = painted(1, 1, 2, 2, RED)
    X.appendChain(fr.members, red)
    image = X.ws_image_of_frame(fr)
    @test image.kind == X.NAME_pixmap && letters(image) == [".....", ".rr..", ".rr.."]
    fake(:innerAreaFrame, (f, x, y, w, h) -> (x[]=0; y[]=0; w[]=4; h[]=2; true))
    fake(:gapColourFrame, f -> X.NIL)
    fake(:pceColour2SDL_Color, c -> X.SDL_Color(0, 0, 255, 255))
    @test letters(X.ws_image_of_frame(fr)) == ["bbbb.", "brrb.", ".rr.."]
    fake(:innerAreaFrame, (f, x, y, w, h) -> false)

    # a window inside another, faded with it
    green = painted(0, 0, 1, 1, GREEN)
    red.subwindows = new(:ClassChain)
    X.appendChain(red.subwindows, green)
    fake(:subwindow_offset, (sw, sub, x, y) -> (x[]=1; y[]=0; true))
    @test letters(X.ws_image_of_frame(fr)) == [".....", ".rg..", ".rr.."]
    @test letters(X.ws_image_of_window(red)) == ["rg", "rr"]           # at the origin, its own size
    red.opacity = X.toNum(0.5)
    @test letters(X.ws_image_of_frame(fr)) == [".....", ".??..", ".??.."]
    @test letters(X.ws_image_of_window(red)) == ["rg", "rr"]           # not faded itself
    red.opacity = int(1)
    fake(:subwindow_offset, (sw, sub, x, y) -> false)                  # a stray window
    @test letters(X.ws_image_of_frame(fr)) == [".....", ".rr..", ".rr.."]
    red.area.h = int(0)                                                # nothing to show
    @test letters(X.ws_image_of_frame(fr)) == [".....", ".....", "....."]

    # a decorator: its window lies inside it, and its opacity counts too
    outer = painted(1, 0, 3, 2, GREEN; T=X.WindowDecorator, class=:ClassWindowDecorator)
    outer.window = painted(1, 1, 1, 1, BLUE)
    fr.members = new(:ClassChain)
    X.appendChain(fr.members, outer)
    @test letters(X.ws_image_of_frame(fr)) == [".ggg.", ".gbg.", "....."]
    @test letters(X.ws_image_of_window(outer)) == ["ggg", "gbg"]
    outer.window.opacity = X.toNum(0.5)
    @test letters(X.ws_image_of_frame(fr))[1] == ".???."

    density[] = 2.0f0                                                  # two device pixels for a pixel
    fr.members = new(:ClassChain)
    X.appendChain(fr.members, painted(1, 1, 1, 1, RED; scale=2))
    @test letters(X.ws_image_of_frame(fr)) == [
        "..........", "..........", "..rr......", "..rr......", "..........", ".........."
    ]
    fake(:getFrameWindow, (sw, create) -> nothing)
    @test X.ws_image_of_window(red) === nothing
end

# SYNC 11.0.4: b8013101f
@testset "a size that comes too soon is put off (sdlframe.c:1321-1437 of 11.0.4)" begin
    fr = a_frame(SCREEN, 0, 0, 200, 100; win=16, id=95)
    f = fr.ws_ref
    now, pushed = Ref(UInt64(0)), X.SDL_Event[]
    ms(n) = UInt64(n) * 1000000
    size() = numbers(fr.area)[3:4]
    resized(w, h) = (
        SIZE[]=(w, h);
        X.sdl_frame_event(frame_event(X.SDL_EVENT_WINDOW_RESIZED, 95, w, h))
    )
    fake(:SDL_GetTicksNS, () -> now[])
    fake(:SDL_PushEvent, ev -> (push!(pushed, ev[]); true))
    foreach(f -> fakenote(f, true), (:SDL_RenderPresent, :render_frame, :sendPCE))
    fake(:SDL_AddTimer, (t, callback, p) -> (push!(DRAWN, (:SDL_AddTimer, Int(t), p)); 7))
    before = X.instance(fr).references
    drawn()

    now[] = ms(100)
    @test resized(210, 100) && size() == (210, 100) && f.resized_ns == ms(100)
    @test calls() == [:sendPCE] && f.resize_cost_ns == 0
    now[] = ms(101)
    @test resized(220, 100) && size() == (220, 100) && f.resized_ns == ms(101)       # not painted yet: applied
    now[] = ms(131)
    drawn()
    @test REAL_DRAW(fr) && calls() == [:render_frame, :SDL_RenderPresent]
    @test f.resize_cost_ns == ms(30) + 1
    now[] = ms(140)
    @test REAL_DRAW(fr) && f.resize_cost_ns == ms(30) + 1               # the first paint counts
    @test X.S_terminal.UpdatingFrame === nothing                        # xpce d4049f59b
    drawn()

    # 101 + 2*30 ms is 21 ms and a bit away: 22 ms
    @test resized(230, 100) && size() == (220, 100) && f.resize_timer
    @test drawn() == [(:SDL_AddTimer, 22, X.object_pointer(fr))]
    @test X.instance(fr).references != before
    @test resized(240, 110) && size() == (220, 100) && isempty(drawn()) # the timer will apply it
    @test X.resize_timer_callback(X.object_pointer(fr), UInt32(7), UInt32(22)) == 0
    @test X.event_type(only(pushed)) == X.MY_EVENT_RESIZE
    now[] = ms(163)
    X.sdl_deferred_resize(fr)
    @test size() == (240, 110) && !f.resize_timer && f.resized_ns == ms(163) &&
        calls() == [:sendPCE]
    @test X.instance(fr).references == before

    f.resize_cost_ns = ms(10)
    now[] = ms(183)                                                     # twice the time has passed
    @test resized(250, 110) && size() == (250, 110) && f.resized_ns == ms(183)
    f.resize_cost_ns = ms(10)
    X.S_sdlframe.in_live_resize = 1                                     # not in a modal loop
    @test resized(260, 110) && size() == (260, 110)
    X.S_sdlframe.in_live_resize = 0
    f.resize_cost_ns = ms(10)
    fake(:SDL_AddTimer, (t, callback, p) -> UInt32(0))                  # no timer: applied
    @test resized(270, 110) && size() == (270, 110) && !f.resize_timer
    @test X.instance(fr).references == before

    f.ws_window = C_NULL                                                # the window is gone
    SIZE[] = (1, 1)
    @test X.apply_window_size(fr) && size() == (270, 110)
    X.addCodeReference(fr)
    X.setFlag(fr, X.F_FREEING)
    f.ws_window, f.resize_timer = Ptr{X.SDL_Window}(16), true
    X.sdl_deferred_resize(fr)
    @test size() == (270, 110) && f.resize_timer
    X.clearFlag(fr, X.F_FREEING)
end

fakeable(:sdl_frame_event)
@testset "live resize (sdlframe.c:1180-1265)" begin
    @test X.live_resize_event(user_event(X.SDL_EVENT_WINDOW_RESIZED))
    @test X.live_resize_event(user_event(X.SDL_EVENT_WINDOW_EXPOSED))
    @test !X.live_resize_event(user_event(X.MY_EVENT_TIMER))
    dm = X.DisplayManager(X.TheDisplayManager())
    dm.test_queue = X.ON
    fr = a_frame(SCREEN, 0, 0, 10, 10; win=16, id=77)
    ev = Ref(
        X.event_of(
            X.SDL_UserEvent(X.SDL_EVENT_WINDOW_RESIZED, 0, 1234, 77, 0, C_NULL, C_NULL)
        )
    )
    watch() = GC.@preserve ev X.live_resize_watch(
        C_NULL, Base.unsafe_convert(Ptr{X.SDL_Event}, ev)
    )
    fake(:SDL_IsMainThread, () -> true)
    fakenote(:sdl_frame_event, true)
    fake(
        :RedrawDisplayManager,
        m -> (push!(DRAWN, (:redraw, X.DisplayManager(m).test_queue)); true)
    )
    fake(:getRedrawing, () -> true)
    drawn()
    @test watch() && isempty(drawn()) && fr.ws_ref.live_ts == 0     # while painting: left to the queue
    fake(:getRedrawing, () -> false)
    X.S_sdlframe.in_live_resize = 1
    @test watch() && isempty(drawn())
    X.S_sdlframe.in_live_resize = 0
    mt = X.GD.XPCE_mt                                               # we hold the lock: xpce is busy (xpce 30aaf69f2)
    X.GD.XPCE_mt = true
    X.pceMTLock()
    @test X.pceMTOwnsLock() && watch() && isempty(drawn()) && fr.ws_ref.live_ts == 0
    X.pceMTUnlock()
    X.GD.XPCE_mt = mt
    @test watch() && fr.ws_ref.live_ts == 1234 && X.S_sdlframe.in_live_resize == 0
    seen = drawn()
    @test first.(seen) == [:sdl_frame_event, :redraw, :ws_draw_frame]
    @test seen[2][2] == X.OFF && dm.test_queue == X.ON
end

# the last one: it takes the transformation of the figures away
@testset "a point of a zoomed graphical on its frame (graphical.c:1558-1588 of 11.0.4, d303d8666)" begin
    fr = a_frame(SCREEN, 0, 0, 100, 100)
    sw = a_window(0, 0, 30, 40; frame=fr)
    sw.scroll_offset = new(:ClassPoint, int(100), int(0))
    gr = placed(X.Graphical, :ClassGraphical)
    gr.area, gr.device, gr.request_compute = area(2, 3, 5, 5), sw, X.NIL
    place() = (p=X.getFramePositionPointGraphical(gr, new(:ClassPoint, int(4), int(5)));
        (X.valInt(p.x), X.valInt(p.y)))
    standin(:deviceChainHasTransform, g -> false)
    base = place()
    @test base == (106, 8)                                 # 2 + 4 + 100, 3 + 5
    standin(:deviceChainHasTransform, g -> true)
    standin(
        :graphicalToWindowCoord, (g, x, y, wx, wy) -> (wx[]=2x + 0.5; wy[]=2y + 0.25; true)
    )
    @test place() == (109, 10)                             # floor(8.5 + 100 + 0.5), floor(10.25 + 0.5)
    standin(:graphicalToWindowCoord, (args...) -> false)
    @test place() == base
end
