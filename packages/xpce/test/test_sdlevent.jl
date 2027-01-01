# ORIGINAL: test of packages/xpce/src/sdl/sdlevent.jl. The expected values are worked out from sdlevent.c.
include("booted_sdl.jl")
const HANDLERS = (
    :sdl_call_event, :sdl_display_event, :sdl_gamepad_hotplug_event, :sdl_audio_event,
    :sdl_camera_event, :sdl_tray_event,
    :sdl_frame_event, :sdl_timer_event, :sdl_stream_event
)
fakeable(
    HANDLERS..., :SDL_GetDisplayForWindow, :SDL_GetKeyFromScancode, :SDL_GetModState,
    :SDL_GetMouseState,
    :SDL_GetScancodeFromKey, :SDL_GetScancodeFromName, :SDL_GetTicksNS,
    :SDL_GetWindowFromID, :SDL_GetWindowID,
    :SDL_IsMainThread, :SDL_PushEvent, :SDL_AddTimer, :SDL_RemoveTimer,
    :SDL_TextInputActive,
    :acceleratorCuesFrame,
    :dispatch_sdl_event, :postNamedEvent, :sdl_window_screen_position, :ws_created_window,
    :ws_dispatch, :wsid_to_frame,
    :SDL_GetTicks, :is_service_window, :ws_draw_frame
)
foreach(f -> fake(f, ev -> false), HANDLERS)
const PUSHED = X.SDL_Event[]
fake(:SDL_PushEvent, ev -> (push!(PUSHED, ev[]); true))
fake(:ws_created_window, sw -> true)
fake(:postNamedEvent, (args...) -> true)
fake(:SDL_GetWindowFromID, id -> Ptr{X.SDL_Window}(Int(id)))
fake(:SDL_TextInputActive, w -> false)
fake(:SDL_GetKeyFromScancode, (sc, mod, ev) -> UInt32(sc))
fake(:SDL_GetMouseState, (x, y) -> UInt32(0))
fake(:SDL_GetModState, () -> UInt16(0))
fake(:SDL_GetDisplayForWindow, w -> UInt32(4))

make(T; fields...) = X.event_with(X.event_as(T, X.SDL_Event()); fields...)
keydown(; fields...) =
    X.event_of(make(X.SDL_KeyboardEvent; type=X.SDL_EVENT_KEY_DOWN, fields...))
num(x) = X.valNum(x)

@testset "the window under the pointer (sdlevent.c:63-133)" begin
    a = area(10, 20, 30, 40)
    @test X.xy_in_area(a, 10, 20) && X.xy_in_area(a, 40, 60)       # both edges count
    @test !X.xy_in_area(a, 9, 30) && !X.xy_in_area(a, 41, 30) && !X.xy_in_area(a, 20, 19) &&
        !X.xy_in_area(a, 20, 61)
    fr = a_frame(a_display(0, 0, 100, 100), 0, 0, 100, 100)
    sw = a_window(5, 6, 50, 40; frame=fr)
    X.appendChain(fr.members, sw)
    target, x, y = Ref{X.PceAny}(fr), Ref(10.5f0), Ref(20.0f0)
    X.event_window(target, x, y)
    @test target[] == sw && (x[], y[]) == (5.5f0, 14.0f0)
    target, x, y = Ref{X.PceAny}(fr), Ref(80.0f0), Ref(20.0f0)
    X.event_window(target, x, y)
    @test target[] == fr && (x[], y[]) == (80.0f0, 20.0f0)
end

@testset "buttons (sdlevent.c:135-174)" begin
    @test X.button_to_name(true, 1) == X.NAME_msLeftDown &&
        X.button_to_name(false, 3) == X.NAME_msRightUp
    @test X.button_to_name(true, 5) == X.NAME_msButton5Down &&
        X.button_to_name(true, 6) === nothing
    @test X.valInt(X.state_to_buttons(X.SDL_BUTTON_LMASK, X.SDL_KMOD_RSHIFT)) ==
        X.BUTTON_ms_left | X.BUTTON_shift
    @test X.valInt(
        X.state_to_buttons(X.SDL_BUTTON_X2MASK, X.SDL_KMOD_RALT | X.SDL_KMOD_GUI)
    ) ==
        X.BUTTON_ms_button5 | X.BUTTON_meta | X.BUTTON_gui
end

@testset "keys (sdlevent.c:176-374)" begin
    key(; fields...) = X.keycode_to_name(keydown(; fields...))
    @test key(key=UInt32('a'), mod=X.SDL_KMOD_LCTRL) == int(1)
    @test key(key=UInt32('6'), mod=X.SDL_KMOD_LCTRL) == int('6')
    @test key(key=UInt32('-'), scancode=95, mod=X.SDL_KMOD_LCTRL | X.SDL_KMOD_LSHIFT) ==
        int(31)       # ^_
    @test key(key=UInt32('x'), mod=X.SDL_KMOD_LALT) == int('x')
    @test key(key=UInt32('a'), scancode=65, mod=X.SDL_KMOD_LSHIFT) == int('A')
    fake(:SDL_TextInputActive, w -> true)
    @test key(key=UInt32('a'), scancode=65, windowID=3) === nothing
    fake(:SDL_TextInputActive, w -> false)
    @test key(key=X.SDLK_RETURN) == X.NAME_RET && key(key=X.SDLK_F24) == X.NAME_f24
    @test key(key=X.SDLK_APPLICATION) == X.NAME_menu &&
        key(key=X.SDLK_KP_PERIOD) == X.NAME_DEL
    @test key(key=X.SDLK_LALT) === nothing
    @test X.is_printable_key(32) && !X.is_printable_key(31) && !X.is_printable_key(127) &&
        !X.is_printable_key(X.SDLK_UP)
    @test X.is_cue_alt_key(X.SDLK_LALT) && X.is_cue_alt_key(X.SDLK_RALT) == Sys.isapple()
end

# What only Windows asks is defined everywhere, but for the question for the layout. Upstream has no test of it.
fakeable(:layout_has_alt_gr)
@testset "AltGr and Alt with the keypad on Windows (sdlevent.c:354-416 of 11.0.4)" begin
    L, R = X.SDL_KMOD_LCTRL, X.SDL_KMOD_RALT
    kept(mod) = X.without_altgr_control(mod % X.SDL_Keymod)
    Sys.iswindows() || @test kept(L | R) == L | R          # no such layout: as it was
    fake(:layout_has_alt_gr, () -> true)
    @test kept(L | R) === R % X.SDL_Keymod
    @test kept(L | R | X.SDL_KMOD_LSHIFT) == R | X.SDL_KMOD_LSHIFT
    @test kept(L) == L && kept(R) == R && kept(X.SDL_KMOD_RCTRL | R) == X.SDL_KMOD_RCTRL | R

    # a key-down, its text and its release
    S = X.S_sdlevent
    fake(:SDL_TextInputActive, w -> true)
    fake(:SDL_AddTimer, (ms, callback, userdata) -> X.SDL_TimerID(1))   # the key waits for its text: no SDL in CI
    fake(:SDL_RemoveTimer, id -> true)
    bracket = (key=UInt32(']'), scancode=48, windowID=3, mod=(L | R) % X.SDL_Keymod)
    @test X.CtoEvent(keydown(; bracket...)) === nothing
    # right Alt is of MetaMask, so C's keycode_to_name() names the key (sdlevent.c:219): the key-down is not text_keydown but is
    # held back for its text (sdlevent.c:1606-1612)
    @test S.lastmod == R && !S.text_keydown_valid && S.keyboard_timer == 1
    @test X.event_as(X.SDL_KeyboardEvent, S.keydown_event).mod == R
    S.lastmod, S.keyboard_timer = 0, 0
    X.CtoEvent(
        X.event_of(make(X.SDL_KeyboardEvent; type=X.SDL_EVENT_KEY_UP, bracket...))
    )
    @test S.lastmod == R
    fake(:layout_has_alt_gr, () -> false)
    X.CtoEvent(
        X.event_of(make(X.SDL_KeyboardEvent; type=X.SDL_EVENT_KEY_UP, bracket...))
    )
    @test S.lastmod == L | R
    S.lastmod = 0
    fake(:SDL_TextInputActive, w -> false)

    pad(scancode, mod) = X.is_alt_numpad_key(
        make(X.SDL_KeyboardEvent; scancode=scancode, mod=mod % X.SDL_Keymod)
    )
    A = X.SDL_KMOD_LALT
    @test [pad(c, A) for c in (88, 89, 98, 99)] == [false, true, true, false]     # Enter, 1, 0, the period
    @test pad(90, X.SDL_KMOD_RALT) && !pad(90, X.SDL_KMOD_NONE)
    @test !pad(90, A | X.SDL_KMOD_LCTRL) && !pad(90, A | X.SDL_KMOD_GUI) &&
        pad(90, A | X.SDL_KMOD_LSHIFT)
end

@testset "the keys that are down (sdlevent.c:417-450)" begin
    down = X.S_sdlevent.keys_down
    foreach(i -> X.remember_key_down(Cint(i), name("k$i")), 1:32)
    X.remember_key_down(Cint(5), name("again"))
    @test length(down) == 32
    X.remember_key_down(Cint(33), name("k33"))                     # the oldest goes
    @test length(down) == 32 && X.forget_key_down(Cint(1)) === nothing
    @test X.forget_key_down(Cint(5)) == name("again") &&
        X.forget_key_down(Cint(5)) === nothing
    @test length(down) == 31
    empty!(down)
end

@testset "the timer of a key-down (sdlevent.c:560-579, 640-665)" begin
    S = X.S_sdlevent
    S.keydown_event = keydown(timestamp=UInt64(100))
    S.keyboard_timer = 9
    S.keyinput_time = 100
    @test X.tm_keyboard_timeout(C_NULL, UInt32(9), UInt32(10)) == 0 &&
        S.keyboard_timer == 0 && isempty(PUSHED)
    S.keyinput_time = 99
    X.tm_keyboard_timeout(C_NULL, UInt32(9), UInt32(10))
    @test X.event_type(pop!(PUSHED)) == X.MY_EVENT_KEYDOWN_TIMEOUT
    @test X.isOptionPrintCharacter(32) && X.isOptionPrintCharacter(126)
    S.macOSOptionCharacters = X.NIL
    @test !X.isOptionPrintCharacter(127) && !X.isOptionPrintCharacter(31)
end

@testset "grabs hold a reference (sdlevent.c:706-774)" begin
    references(o) = X.instance(o).references
    sw = a_window(0, 0, 10, 10)
    before = references(sw)
    X.ev_event_grab_window(sw)
    X.ev_event_grab_window(sw)                                     # no second reference
    @test X.ws_grabbing_window() == sw && references(sw) == before + X.ONE_CODE_REF
    X.set_drop_tracking_window(sw)
    X.ws_event_destroyed_target(sw)
    @test X.ws_grabbing_window() === nothing && references(sw) == before
    @test X.S_sdlevent.drop_tracking_window == X.NIL
end

@testset "an event is freed when it is handled (sdlevent.c dispatch_event, xpce e61f2f2e8)" begin
    sw = a_window(0, 0, 10, 10)
    fake(:is_service_window, w -> false)
    for kept in (false, true)
        ev = event(X.NAME_locMove)
        X.@assign ev window sw
        kept && X.addRefObj(ev)                                    # something holds on to it
        @test X.dispatch_event(ev) && X.isFreedObj(ev) == !kept
    end
end

fakeable(:sdl_deferred_resize)
@testset "a size that was put off (sdlevent.c CtoEvent, xpce b8013101f)" begin
    fr = a_frame(a_display(0, 0, 100, 100), 0, 0, 10, 10; win=16)
    fakenote(:sdl_deferred_resize)
    put_off(p) =
        X.CtoEvent(X.event_of(X.SDL_UserEvent(X.MY_EVENT_RESIZE, 0, 0, 0, 0, p, C_NULL)))
    drawn()
    @test put_off(X.object_pointer(fr)) === nothing &&
        drawn() == [(:sdl_deferred_resize, fr)]
    @test put_off(C_NULL) === nothing && isempty(drawn())          # a frame that is gone
end

@testset "the end of a flash (sdlevent.c CtoEvent, xpce 0baa5a6df)" begin
    fr = a_frame(a_display(0, 0, 100, 100), 0, 0, 10, 10; win=16)
    fakenote(:ws_draw_frame, true)
    before = X.instance(fr).references
    function ended(now)
        X.addCodeReference(fr)                                     # that of ws_flash_area_window()
        fake(:SDL_GetTicks, () -> UInt64(now))
        X.CtoEvent(
            X.event_of(
                X.SDL_UserEvent(
                    X.MY_EVENT_FLASH_END, 0, 0, 0, 0, X.object_pointer(fr), C_NULL
                )
            )
        )
        return fr.ws_ref.flash_end_ms
    end
    fr.ws_ref.flash_end_ms = 200
    drawn()
    @test ended(100) == 200 && isempty(drawn())                    # a newer flash is running
    @test ended(200) == 0 && first.(drawn()) == [:ws_draw_frame]
    @test X.instance(fr).references == before
end

@testset "wheel (sdlevent.c:1008-1057)" begin
    sp = X.sdl_pointer(X.mouse_device())
    sp.wheel_dx, sp.wheel_dy = 0.5f0, 1.25f0
    sw = a_window(0, 0, 10, 10)
    sw.smooth_scroll = X.OFF
    wheel(x, y) =
        X.event_of(make(X.SDL_MouseWheelEvent; type=X.SDL_EVENT_MOUSE_WHEEL, x, y))
    n, r, d = Ref{X.PceAny}(X.NAME_wheel), Ref{X.PceInt}(nothing), Ref{X.PceAny}(X.NIL)
    @test !X.wheel_event(wheel(0, 0.25), sp, sw, n, r, d) && sp.wheel_dy == 1.25f0
    r[] = int(15)
    @test X.wheel_event(wheel(0, 0.25), sp, sw, n, r, d) && r[] == int(15) &&
        (sp.wheel_dx, sp.wheel_dy) == (0, 0)
    sw.smooth_scroll = X.ON
    @test X.wheel_event(wheel(0.5, -0.5), sp, sw, n, r, d) && n[] == X.NAME_wheel &&
        num(r[]) == -7.5
    @test X.wheel_event(wheel(0.5, 0.25), sp, sw, n, r, d) &&
        n[] == X.NAME_horizontalWheel && num(r[]) == 7.5
    @test !X.wheel_event(wheel(0, 0), sp, sw, n, r, d)
end

@testset "pens and lost events (sdlevent.c:1069-1160)" begin
    @test X.pen_button_to_mouse_button.(1:5) == [3, 2, 4, 5, 0]
    @test X.pen_mouse_flags(X.SDL_PEN_INPUT_DOWN | X.SDL_PEN_INPUT_BUTTON_1) ==
        X.SDL_BUTTON_LMASK | X.SDL_BUTTON_RMASK
    @test X.pen_mouse_flags(X.SDL_PEN_INPUT_BUTTON_2 | X.SDL_PEN_INPUT_BUTTON_4) ==
        X.SDL_BUTTON_MMASK | X.SDL_BUTTON_X2MASK
    sp = X.sdl_pointer(X.mouse_device())
    motion(state) = X.event_of(
        make(
            X.SDL_MouseMotionEvent;
            type=X.SDL_EVENT_MOUSE_MOTION,
            state,
            x=3,
            y=4,
            windowID=8
        )
    )
    still, right = motion(0), motion(X.SDL_BUTTON_RMASK)           # a new event holds what the memory held: made once
    @test X.lost_mouse_up(sp, still) === still                     # no button is tracked
    sp.tracking_wid, sp.down_button = 8, 3
    @test X.lost_mouse_up(sp, right) === right
    up = X.event_as(X.SDL_MouseButtonEvent, X.lost_mouse_up(sp, motion(X.SDL_BUTTON_LMASK)))
    @test (up.type, up.button, up.down, up.x, up.y, up.windowID) ==
        (X.SDL_EVENT_MOUSE_BUTTON_UP, 3, false, 3, 4, 8)
end

@testset "redirect_to_tracking_frame (sdlevent.c:975-1000)" begin
    at = Dict(2 => (100, 50), 3 => (90, 70))
    fake(:sdl_window_screen_position, (w, x, y) -> ((x[], y[])=at[Int(w)]; true))
    wid, x, y = Ref(UInt32(2)), Ref(1.0f0), Ref(2.0f0)
    X.redirect_to_tracking_frame(wid, UInt32(3), x, y)
    @test wid[] == 3 && (x[], y[]) == (11.0f0, -18.0f0)
    X.redirect_to_tracking_frame(wid, UInt32(0), x, y)             # that window is gone
    @test wid[] == 3
end

@testset "CtoEvent: the mouse (sdlevent.c:1163-1730)" begin
    fr = a_frame(a_display(0, 0, 100, 100), 0, 0, 100, 100; win=16, id=2)
    sw = a_window(5, 6, 50, 40; frame=fr)
    X.appendChain(fr.members, sw)
    fake(:wsid_to_frame, id -> id == 2 ? fr : nothing)
    button(type, x, y; id=2) = X.event_of(
        make(
            X.SDL_MouseButtonEvent; type, down=type == X.SDL_EVENT_MOUSE_BUTTON_DOWN,
            button=1, x, y, windowID=id
        )
    )
    ev = X.CtoEvent(button(X.SDL_EVENT_MOUSE_BUTTON_DOWN, 15, 16))
    sp = X.sdl_pointer_state(X.GD.DEVICE_mouse)
    @test ev.id == X.NAME_msLeftDown && ev.window == sw &&
        (num(ev.x), num(ev.y)) == (10, 10)
    @test sp.tracking_window == sw && sp.tracking_wid == 2 && sp.pointer_window == sw
    @test X.S_sdlevent.last_display_id == 4
    ev = X.CtoEvent(button(X.SDL_EVENT_MOUSE_BUTTON_UP, 90, 90))   # outside, but this window has the button
    @test ev.id == X.NAME_msLeftUp && ev.window == sw && (num(ev.x), num(ev.y)) == (85, 84)
    @test sp.tracking_window == X.NIL && sp.tracking_wid == 0
    @test X.CtoEvent(button(X.SDL_EVENT_MOUSE_BUTTON_DOWN, 15, 16; id=9)) === nothing      # no frame
    sp.tracking_wid = 0
    emulated = X.event_of(
        make(
            X.SDL_MouseMotionEvent;
            type=X.SDL_EVENT_MOUSE_MOTION,
            which=X.SDL_PEN_MOUSEID,
            windowID=2
        )
    )
    @test X.CtoEvent(emulated) === nothing
    X.ws_forget_pointer(X.GD.DEVICE_mouse)
    @test isempty(X.S_sdlevent.sdl_pointers)
end

@testset "CtoEvent: older versions of SDL (sdlevent.c:1140-1155, 1186-1191)" begin
    fake(:wsid_to_frame, id -> nothing)                            # no event comes out: what counts is the state
    S = X.S_sdlevent
    S.dxf = S.dyf = 0.0
    turn(x, y) = X.CtoEvent(
        X.event_of(
            make(
                X.SDL_MouseWheelEvent; type=X.SDL_EVENT_MOUSE_WHEEL, x, y, integer_x=0,
                integer_y=0, windowID=9
            )
        )
    )
    X.S_versions.sdl = 3002012
    @test turn(0.75, 0.75) === nothing && (S.dxf, S.dyf) == (0.0, 0.0)     # SDL counts the notches
    X.S_versions.sdl = 3002010
    turn(0.75, -0.75)
    @test (S.dxf, S.dyf) == (0.75, -0.75)
    turn(0.0, -0.75)
    @test (S.dxf, S.dyf) == (0.75, -0.5)                                   # one whole notch is taken off
    turn(2.5, 0.0)
    @test (S.dxf, S.dyf) == (0.25, -0.5)

    pen(type, pen_state) = X.CtoEvent(
        X.event_of(make(X.SDL_PenProximityEvent; type, which=7, windowID=9, pen_state))
    )
    down = X.SDL_PEN_INPUT_DOWN
    X.S_versions.sdl = 3004016
    pen(X.SDL_EVENT_PEN_PROXIMITY_IN, down)
    sp = X.sdl_pointer_state(X.findInputDevice(X.NAME_pen, 7, nothing))
    @test sp.pen_state == down
    X.S_versions.sdl = 3004000                                             # the event has no pen_state
    pen(X.SDL_EVENT_PEN_PROXIMITY_IN, X.SDL_PEN_INPUT_BUTTON_1)
    @test sp.pen_state == down
    pen(X.SDL_EVENT_PEN_PROXIMITY_OUT, down)
    @test sp.pen_state == 0
    X.S_versions.sdl = 0                                                   # ask the library again
end

@testset "consoles and held events (sdlevent.c:1816-1905)" begin
    handles = X.waitable_t.(101:117)
    @test all(h -> X.pceRegisterConsole(h, X.CON_DRAIN_NONE), handles[1:16])
    @test !X.pceRegisterConsole(handles[17], X.CON_DRAIN_NONE)
    @test X.pceUnregisterConsole(handles[2]) && !X.pceUnregisterConsole(handles[2])
    @test X.pceRegisterConsole(handles[17], X.CON_DRAIN_NONE)
    foreach(X.pceUnregisterConsole, handles)
    held = X.S_sdlevent.held_events
    up = X.event_of(make(X.SDL_MouseButtonEvent; type=X.SDL_EVENT_MOUSE_BUTTON_UP))
    @test all(_ -> X.hold_user_input(up), 1:17) && length(held) == 16
    @test X.hold_user_input(keydown()) &&
        !X.hold_user_input(user_event(X.MY_EVENT_TIMER)) && length(held) == 16
    calls = Ref(0)
    fake(:ws_dispatch, (input, timeout) -> (calls[] += 1; true))
    X.sdl_dispatch_without_input(c -> c[] == 3, calls)
    @test calls[] == 3 && length(PUSHED) == 16 && isempty(held) &&
        X.S_sdlevent.input_blocked == 0
    empty!(PUSHED)
end

@testset "key_scancode (sdlevent.c:1955-1981)" begin
    fake(:SDL_GetScancodeFromKey, (key, mods) -> Cint(key & 0xff))
    fake(:SDL_GetScancodeFromName, s -> Cint(-1))
    @test X.key_scancode("RET") == 13 && X.key_scancode("A") == Int('a')
    @test X.key_scancode("f1") == 58 && X.key_scancode("f12") == 69 &&
        X.key_scancode("f13") == 104
    @test X.key_scancode("f24") == 115 && X.key_scancode("f25") == -1 &&
        X.key_scancode("f1x") == -1
end

@testset "timeout_ms (sdlevent.c:2310-2321)" begin
    @test X.timeout_ms(X.NIL) == -1 && X.timeout_ms(X.DEFAULT) == 250
    @test X.timeout_ms(X.toNum(0.0019)) == 1 && X.timeout_ms(X.toNum(-0.5)) == -1 &&
        X.timeout_ms(int(0)) == 0
end

@testset "ws_test_event (sdlevent.c:2070-2235)" begin
    seen = X.SDL_Event[]
    fake(:dispatch_sdl_event, ev -> (push!(seen, ev); nothing))
    fake(:SDL_GetWindowID, w -> UInt32(2))
    fake(:SDL_GetTicksNS, () -> UInt64(77))
    fr = a_frame(a_display(0, 0, 100, 100), 0, 0, 100, 100; win=16, id=2)
    fields = new(:ClassSheet)
    X.sendPCE(fields, X.NAME_value, name("which"), int(-2))
    X.sendPCE(fields, X.NAME_value, name("x"), X.toNum(1.5))
    X.sendPCE(fields, X.NAME_value, name("eraser"), X.ON)
    X.sendPCE(fields, X.NAME_value, name("char"), int(0xe9))
    @test X.ws_test_event(fr, name("mouse_motion"), fields)
    ev = X.event_as(X.SDL_MouseMotionEvent, pop!(seen))
    @test (ev.which, ev.x, ev.y, ev.windowID, ev.timestamp) ==
        (X.SDL_PEN_MOUSEID, 1.5f0, 0.0f0, 2, 77)
    X.sendPCE(fields, X.NAME_value, name("x"), new(:ClassReal, X.toNum(2.5)))      # whatever converts to a num (xpce 55372cd92)
    X.sendPCE(fields, X.NAME_value, name("y"), new(:ClassNumber, int(7)))
    @test X.field(fields, "x") == 2.5f0 && X.field(fields, "y") == 7.0f0
    @test X.field(fields, "eraser") == 1.0f0 && X.field(fields, "z") == 0.0f0
    @test X.ws_test_event(fr, name("pen_down"), fields)
    ev = X.event_as(X.SDL_PenTouchEvent, pop!(seen))
    @test ev.eraser && ev.down && ev.type == X.SDL_EVENT_PEN_DOWN
    @test X.ws_test_event(fr, name("text_input"), fields)
    @test unsafe_string(X.event_as(X.SDL_TextInputEvent, pop!(seen)).text) == "é"
    @test !X.ws_test_event(
        a_frame(a_display(0, 0, 9, 9), 0, 0, 9, 9), name("pen_down"), fields
    ) && isempty(seen)
    X.S_versions.sdl = 3004000                                     # the pinch events came with SDL 3.4
    @test X.ws_test_event(fr, name("pinch_end"), fields) &&
        X.event_type(pop!(seen)) == X.SDL_EVENT_PINCH_END
    X.S_versions.sdl = 0
end

@testset "grabbing the grabbed window again drops no reference (sdlevent.c:706-718)" begin
    sw = a_window(0, 0, 10, 10)
    @test X.instance(sw).references == 0
    X.ev_event_grab_window(sw)
    X.setFlag(sw, X.F_FREED)                   # freed while grabbed: only the grab keeps it
    deferred = X.GD.deferredUnalloced
    X.ev_event_grab_window(sw)
    @test X.GD.deferredUnalloced == deferred   # not unallocated and taken again
    X.clearFlag(sw, X.F_FREED)
    X.ev_event_grab_window(X.NIL)
end
