# ORIGINAL: test of packages/xpce/src/sdl/sdlgamepad.jl. The expected values are worked out from sdlgamepad.c. There is no gamepad:
# the SDL functions note their arguments.
include("booted_media.jl")
fakeable(
    :SDL_AttachVirtualJoystick, :SDL_CloseGamepad, :SDL_CloseJoystick,
    :SDL_DetachVirtualJoystick, :SDL_GetGamepadAxis,
    :SDL_GetGamepadButton, :SDL_GetGamepadPlayerIndex, :SDL_GetGamepadStringForType,
    :SDL_GetGamepadType, :SDL_OpenJoystick,
    :SDL_RumbleGamepad, :SDL_RumbleGamepadTriggers, :SDL_SetGamepadLED,
    :SDL_SetJoystickVirtualAxis,
    :SDL_SetJoystickVirtualButton, :open_gamepad, :ws_forget_pointer
)
const PAD = Ptr{X.SDL_Gamepad}(16)
function a_gamepad(; open=true)
    g = placed(X.Gamepad, :ClassGamepad)
    g.ws_ref = open ? X.WsPointer{X.SDL_Gamepad}(PAD) : nothing
    return g
end

@testset "names and values (sdlgamepad.c:46-116, 289-293)" begin
    @test str(X.button_name(0)) == "south" && str(X.button_name(25)) == "misc6"
    @test X.button_name(26) === nothing && X.button_name(-1) === nothing
    @test X.button_index(name("dpad_up")) == 11 && X.button_index(name("up")) == -1
    @test str(X.axis_name(5)) == "right_trigger" && X.axis_name(6) === nothing
    @test X.axis_index(name("left_y")) == 1 && X.axis_index(name("south")) == -1
    @test X.axis_value(Int16(32767)) == 1.0 && X.axis_value(typemin(Int16)) == -1.0 &&
        X.axis_value(Int16(0)) == 0.0
    @test (X.motor(0.0), X.motor(0.5), X.motor(1.0)) == (0, 32768, 65535)
end

@testset "events (sdlgamepad.c:204-243)" begin
    g = a_gamepad()
    asked = []
    fake(:open_gamepad, id -> (push!(asked, Int(id)); id == 3 ? g : nothing))
    out() = (
        Ref{X.PceAny}(nothing),
        Ref{X.PceAny}(nothing),
        Ref{X.PceAny}(nothing),
        Ref(UInt(0))
    )
    button(i, down, which=3) = X.event_of(
        X.SDL_GamepadButtonEvent(
            down ? X.SDL_EVENT_GAMEPAD_BUTTON_DOWN : X.SDL_EVENT_GAMEPAD_BUTTON_UP, 0,
            7_900_000, which, i, down, 0, 0)
    )
    device, kind, detail, time = o = out()
    @test X.sdl_gamepad_input_event(button(1, true), o...)
    @test X.Gamepad(device[]) == g && kind[] == X.NAME_gamepadButtonDown && time[] == 7 &&
        asked == [3]
    @test X.instanceOfObject(detail[], X.GD.ClassGamepadInput)
    @test X.sdl_gamepad_input_event(button(1, false), o...) &&
        kind[] == X.NAME_gamepadButtonUp
    @test !X.sdl_gamepad_input_event(button(26, true), o...) && asked == [3, 3]    # a button without a name
    @test !X.sdl_gamepad_input_event(button(1, true, 4), o...) && device[] === nothing
    axis(i) = X.event_of(
        X.SDL_GamepadAxisEvent(
            X.SDL_EVENT_GAMEPAD_AXIS_MOTION, 0, 0, 3, i, 0, 0, 0, -32768, 0
        )
    )
    @test X.sdl_gamepad_input_event(axis(0), o...) && kind[] == X.NAME_gamepadAxis
    @test !X.sdl_gamepad_input_event(axis(6), o...)
    @test !X.sdl_gamepad_input_event(user_event(X.SDL_EVENT_USER), o...)
    @test !X.sdl_gamepad_hotplug_event(user_event(X.SDL_EVENT_USER))
end

@testset "polling and output (sdlgamepad.c:246-316)" begin
    g, gone = a_gamepad(), a_gamepad(; open=false)
    fake(:SDL_GetGamepadButton, (p, i) -> p == PAD && i == 11)
    fake(:SDL_GetGamepadAxis, (p, i) -> i == 4 ? Int16(32767) : Int16(0))
    down, value = Ref(false), Ref(0.0)
    @test X.ws_gamepad_button(g, name("dpad_up"), down) && down[]
    @test !X.ws_gamepad_button(g, name("up"), down) &&
        !X.ws_gamepad_button(gone, name("dpad_up"), down)
    @test X.ws_gamepad_axis(g, name("left_trigger"), value) && value[] == 1.0
    @test !X.ws_gamepad_axis(g, name("dpad_up"), value) &&
        !X.ws_gamepad_axis(gone, name("left_x"), value)

    xbox = "xbox360"
    fake(:SDL_GetGamepadType, p -> 2)
    fake(:SDL_GetGamepadStringForType, t -> Base.unsafe_convert(Cstring, xbox))
    fake(:SDL_GetGamepadPlayerIndex, p -> Cint(1))
    @test str(X.ws_gamepad_type(g)) == xbox && X.ws_gamepad_type(gone) == X.NAME_unknown
    fake(:SDL_GetGamepadStringForType, t -> Cstring(C_NULL))
    @test X.ws_gamepad_type(g) == X.NAME_unknown
    @test X.ws_gamepad_player_index(g) == 1 && X.ws_gamepad_player_index(gone) == -1

    foreach(
        f -> fakenote(f, true),
        (:SDL_RumbleGamepad, :SDL_RumbleGamepadTriggers, :SDL_SetGamepadLED)
    )
    drawn()
    @test X.ws_gamepad_rumble(g, 0.0, 1.0, 250) &&
        X.ws_gamepad_rumble_triggers(g, 0.5, 0.0, 10) && X.ws_gamepad_led(g, 1, 2, 3)
    @test drawn() == [
        (:SDL_RumbleGamepad, PAD, 0, 65535, 250),
        (:SDL_RumbleGamepadTriggers, PAD, 32768, 0, 10),
        (:SDL_SetGamepadLED, PAD, 1, 2, 3)
    ]
    @test !X.ws_gamepad_rumble(gone, 0.0, 1.0, 250) && !X.ws_gamepad_led(gone, 1, 2, 3) &&
        isempty(drawn())

    foreach(fakenote, (:SDL_CloseGamepad, :ws_forget_pointer))
    X.ws_input_device_removed(g)
    @test g.ws_ref === nothing && first.(drawn()) == [:SDL_CloseGamepad, :ws_forget_pointer]
    X.ws_input_device_removed(g)
    @test first.(drawn()) == [:ws_forget_pointer]
end

@testset "the gamepad for tests (sdlgamepad.c:318-410)" begin
    S = X.S_sdlgamepad
    S.gamepads_initialised = true                                      # nothing to look for
    d = a_display(0, 0, 100, 100)
    stick = Ptr{X.SDL_Joystick}(32)
    fakenote(:SDL_AttachVirtualJoystick, X.SDL_JoystickID(9))
    fakenote(:SDL_OpenJoystick, stick)
    foreach(
        f -> fakenote(f, true),
        (
            :SDL_SetJoystickVirtualAxis,
            :SDL_SetJoystickVirtualButton,
            :SDL_DetachVirtualJoystick
        )
    )
    fakenote(:SDL_CloseJoystick)
    act(action, control=X.DEFAULT, value=X.DEFAULT) =
        X.ws_test_gamepad(d, action, control, value)
    drawn()
    @test !act(X.NAME_button, name("south")) && isempty(drawn())       # not attached
    @test act(X.NAME_attach) && act(X.NAME_attach) && S.test_gamepad_id == 9
    @test first.(drawn()) == [:SDL_AttachVirtualJoystick, :SDL_OpenJoystick]
    @test act(X.NAME_button, name("east")) && act(X.NAME_button, name("east"), int(0))
    @test act(X.NAME_axis, name("right_x"), X.toNum(-0.5)) &&
        act(X.NAME_axis, name("right_x"))
    @test drawn() == [
        (:SDL_SetJoystickVirtualButton, stick, 1, true),
        (:SDL_SetJoystickVirtualButton, stick, 1, false),
        (:SDL_SetJoystickVirtualAxis, stick, 2, -16383),
        (:SDL_SetJoystickVirtualAxis, stick, 2, 0)
    ]
    @test !act(X.NAME_button) && !act(X.NAME_button, name("up")) &&
        !act(X.NAME_axis, name("up")) && isempty(drawn())

    X.test_rumble(C_NULL, 0xffff, 0x0000)
    X.test_set_led(C_NULL, 0x01, 0x02, 0x03)
    output(what) = X.valNum(X.ws_test_gamepad_output(d, name(what)))
    @test map(output, ("rumble_low", "rumble_high", "red", "green", "blue")) ==
        (1.0, 0.0, 1.0, 2.0, 3.0)
    @test X.ws_test_gamepad_output(d, name("pink")) === nothing
    @test act(X.NAME_detach) && act(X.NAME_detach) && S.test_gamepad == C_NULL &&
        S.test_gamepad_id == 0
    @test drawn() == [(:SDL_CloseJoystick, stick), (:SDL_DetachVirtualJoystick, 9)]
end
