# UPSTREAM: swipl-devel packages/xpce/src/sdl/sdlgamepad.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# Gamepads (game controllers).  The SDL gamepad subsystem is started by ws_init_gamepads(), which display<-gamepads calls:
# starting it may be slow and, on some systems, ask the user for permission, so we only do so if the application wants gamepads.
#
# Controls are named after their position, as the SDL enum constants: `south` is the bottom face button, labelled A on an Xbox
# controller and with a cross on a PlayStation controller.

mutable struct sdlgamepad_state
    gamepads_initialised::Bool
    test_gamepad_id::SDL_JoystickID
    test_gamepad::Ptr{SDL_Joystick}
    test_output::Vector{Float64}       # low, high, red, green, blue
end
const S_sdlgamepad = sdlgamepad_state(false, 0, C_NULL, zeros(5))

# PORT: sdlgamepad.c button_names
const button_names = (
    "south", "east", "west", "north",
    "back", "guide", "start",
    "left_stick", "right_stick",
    "left_shoulder", "right_shoulder",
    "dpad_up", "dpad_down", "dpad_left", "dpad_right",
    "misc1",
    "right_paddle1", "left_paddle1", "right_paddle2", "left_paddle2",
    "touchpad",
    "misc2", "misc3", "misc4", "misc5", "misc6"
)

# PORT: sdlgamepad.c axis_names
const axis_names = (
    "left_x", "left_y", "right_x", "right_y", "left_trigger", "right_trigger"
)

# PORT: sdlgamepad.c NBUTTONS
const NBUTTONS = length(button_names)
# PORT: sdlgamepad.c NAXES
const NAXES = length(axis_names)

# PORT: sdlgamepad.c button_name
function button_name(button::Integer)::Union{Nothing, Name}
    0 <= button < NBUTTONS && return CtoName(button_names[button + 1])

    return nothing
end

# PORT: sdlgamepad.c button_index
@pce function button_index(name::Name)::Int
    for i in 0:(NBUTTONS - 1)
        strName(name) == button_names[i + 1] && return i
    end

    return -1
end

# PORT: sdlgamepad.c axis_name
function axis_name(axis::Integer)::Union{Nothing, Name}
    0 <= axis < NAXES && return CtoName(axis_names[axis + 1])

    return nothing
end

# PORT: sdlgamepad.c axis_index
@pce function axis_index(name::Name)::Int
    for i in 0:(NAXES - 1)
        strName(name) == axis_names[i + 1] && return i
    end

    return -1
end

# PORT: sdlgamepad.c axis_value
"Sticks are -1..1, triggers 0..1"
function axis_value(v::Int16)::Float64
    d = Float64(v) / 32767.0

    return d < -1.0 ? -1.0 : d
end

"The SDL_Gamepad in `ws_ref`, or NULL."
sdl_gamepad(g::Gamepad)::Ptr{SDL_Gamepad} = ws_pointer(SDL_Gamepad, g.ws_ref)

# PORT: sdlgamepad.c open_gamepad
function open_gamepad(id::SDL_JoystickID)::Union{Nothing, Gamepad}
    s = SDL_GetGamepadNameForID(id)
    d = findInputDevice(NAME_gamepad, Int(id), s == C_NULL ? nothing : unsafe_string(s))
    d === nothing && return nothing
    g = Gamepad(d)

    if g.ws_ref === nothing
        p = SDL_OpenGamepad(id)
        if p != C_NULL
            g.ws_ref = WsPointer{SDL_Gamepad}(p)
        else
            Cprintf(
                "Could not open gamepad %d: %s\n", Int(id), unsafe_string(SDL_GetError())
            )
        end
    end

    return g
end

# PORT: sdlgamepad.c ws_init_gamepads
function ws_init_gamepads()::Nothing
    S_sdlgamepad.gamepads_initialised && return nothing

    if !SDL_InitSubSystem(SDL_INIT_GAMEPAD)
        Cprintf("Could not initialise gamepads: %s\n", unsafe_string(SDL_GetError()))
        return nothing
    end
    S_sdlgamepad.gamepads_initialised = true

    count = Ref{Cint}(0)
    ids = SDL_GetGamepads(count)
    for i in 1:count[]
        open_gamepad(unsafe_load(ids, i))
    end
    SDL_free(ids)
    return nothing
end

# PORT: sdlgamepad.c ws_input_device_removed
@pce function ws_input_device_removed(d::InputDevice)::Nothing
    if instanceOfObject(d, GD.ClassGamepad)
        g = Gamepad(d)

        if g.ws_ref !== nothing
            SDL_CloseGamepad(sdl_gamepad(g))
            g.ws_ref = nothing
        end
    end
    ws_forget_pointer(d)
end

# ── EVENTS ──────────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlgamepad.c sdl_gamepad_hotplug_event
"Gamepads that are added or removed.  Returns true if `event` was handled here."
function sdl_gamepad_hotplug_event(event::SDL_Event)::Bool
    type = event_type(event)
    if type == SDL_EVENT_GAMEPAD_ADDED
        g = open_gamepad(event_as(SDL_GamepadDeviceEvent, event).which)

        g !== nothing && sdl_post_device_event(NAME_deviceAdded, g)
        return true
    elseif type == SDL_EVENT_GAMEPAD_REMOVED
        d = findInputDevice(
            NAME_gamepad, Int(event_as(SDL_GamepadDeviceEvent, event).which), nothing
        )

        if d !== nothing
            addCodeReference(d)
            removeInputDevice(d)
            sdl_post_device_event(NAME_deviceRemoved, d)
            delCodeReference(d)
            freeableObj(d)
        end
        return true
    else
        return false
    end
end

# PORT: sdlgamepad.c sdl_gamepad_input_event
"""
Translate the button and axis events of a gamepad.  Fails if this is not such an event or it cannot be translated.
"""
function sdl_gamepad_input_event(
    event::SDL_Event, device::Ref{PceAny}, name::Ref{PceAny}, detail::Ref{PceAny},
    time::Ref{UInt}
)::Bool
    type = event_type(event)
    if type == SDL_EVENT_GAMEPAD_BUTTON_DOWN || type == SDL_EVENT_GAMEPAD_BUTTON_UP
        gbutton = event_as(SDL_GamepadButtonEvent, event)
        control = button_name(gbutton.button)
        control === nothing && return false
        value = gbutton.down ? 1.0 : 0.0
        which = gbutton.which
        time[] = ns_to_ms(gbutton.timestamp)
        name[] = gbutton.down ? NAME_gamepadButtonDown : NAME_gamepadButtonUp
    elseif type == SDL_EVENT_GAMEPAD_AXIS_MOTION
        gaxis = event_as(SDL_GamepadAxisEvent, event)
        control = axis_name(gaxis.axis)
        control === nothing && return false
        value = axis_value(gaxis.value)
        which = gaxis.which
        time[] = ns_to_ms(gaxis.timestamp)
        name[] = NAME_gamepadAxis
    else
        return false
    end

    g = open_gamepad(which)
    device[] = g === nothing ? nothing : convert(PceAny, g)
    g === nothing && return false
    detail[] = answerObject(GD.ClassGamepadInput, control, toNum(value))

    return true
end

# ── POLLING & OUTPUT ────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlgamepad.c ws_gamepad_button
@pce function ws_gamepad_button(g::Gamepad, button::Name, down::Ref{Bool})::Bool
    i = button_index(button)

    (g.ws_ref === nothing || i < 0) && return false
    down[] = SDL_GetGamepadButton(sdl_gamepad(g), i)

    return true
end

# PORT: sdlgamepad.c ws_gamepad_axis
@pce function ws_gamepad_axis(g::Gamepad, axis::Name, value::Ref{Float64})::Bool
    i = axis_index(axis)

    (g.ws_ref === nothing || i < 0) && return false
    value[] = axis_value(SDL_GetGamepadAxis(sdl_gamepad(g), i))

    return true
end

# PORT: sdlgamepad.c ws_gamepad_type
@pce function ws_gamepad_type(g::Gamepad)::Name
    if g.ws_ref !== nothing
        s = SDL_GetGamepadStringForType(SDL_GetGamepadType(sdl_gamepad(g)))
        s != C_NULL && return CtoName(unsafe_string(s))
    end

    return NAME_unknown
end

# PORT: sdlgamepad.c ws_gamepad_player_index
@pce function ws_gamepad_player_index(g::Gamepad)::Int
    return g.ws_ref !== nothing ? Int(SDL_GetGamepadPlayerIndex(sdl_gamepad(g))) : -1
end

# PORT: sdlgamepad.c motor
motor(v::Float64)::UInt16 = trunc(Int, v * 65535.0 + 0.5) % UInt16

# PORT: sdlgamepad.c ws_gamepad_rumble
@pce function ws_gamepad_rumble(g::Gamepad, low::Float64, high::Float64, ms::Int)::Bool
    return g.ws_ref !== nothing &&
           SDL_RumbleGamepad(sdl_gamepad(g), motor(low), motor(high), ms % UInt32)
end

# PORT: sdlgamepad.c ws_gamepad_rumble_triggers
@pce function ws_gamepad_rumble_triggers(
    g::Gamepad, left::Float64, right::Float64, ms::Int
)::Bool
    return g.ws_ref !== nothing &&
           SDL_RumbleGamepadTriggers(sdl_gamepad(g), motor(left), motor(right), ms % UInt32)
end

# PORT: sdlgamepad.c ws_gamepad_led
@pce function ws_gamepad_led(g::Gamepad, r::Int, gr::Int, b::Int)::Bool
    return g.ws_ref !== nothing &&
           SDL_SetGamepadLED(sdl_gamepad(g), r % UInt8, gr % UInt8, b % UInt8)
end

# ── TESTING SUPPORT ─────────────────────────────────────────────────────────────────────────────────────

# A virtual gamepad for testing (see display->sdl_test_gamepad).  The events SDL generates for it are real gamepad events.  Rumble
# and LED output is recorded, so tests can check it.

# PORT: sdlgamepad.c test_rumble
function test_rumble(userdata::Ptr{Cvoid}, low::UInt16, high::UInt16)::Bool
    S_sdlgamepad.test_output[1] = low / 65535.0
    S_sdlgamepad.test_output[2] = high / 65535.0
    return true
end

# PORT: sdlgamepad.c test_set_led
function test_set_led(userdata::Ptr{Cvoid}, r::UInt8, g::UInt8, b::UInt8)::Bool
    S_sdlgamepad.test_output[3] = r
    S_sdlgamepad.test_output[4] = g
    S_sdlgamepad.test_output[5] = b
    return true
end

"What ws_test_gamepad() asks of SDL; `name` must stay alive while the answer is used."
function test_gamepad_desc(name::Cstring)::SDL_VirtualJoystickDesc
    return SDL_VirtualJoystickDesc(
        sizeof(SDL_VirtualJoystickDesc),       # version, set by SDL_INIT_INTERFACE()
        SDL_JOYSTICK_TYPE_GAMEPAD, 0, 0, 0, NAXES, NBUTTONS, 0, 0, 0, 0, (0, 0),
        ((UInt64(1) << NBUTTONS) - 1) % UInt32,
        ((UInt64(1) << NAXES) - 1) % UInt32,
        name, C_NULL, C_NULL, C_NULL, C_NULL, C_NULL,
        @cfunction(test_rumble, Bool, (Ptr{Cvoid}, UInt16, UInt16)),
        C_NULL,
        @cfunction(test_set_led, Bool, (Ptr{Cvoid}, UInt8, UInt8, UInt8)),
        C_NULL, C_NULL, C_NULL
    )
end

# PORT: sdlgamepad.c ws_test_gamepad
@pce function ws_test_gamepad(
    d::DisplayObj, action::Name, control::PceAny, value::PceInt
)::status
    S = S_sdlgamepad
    ws_init_gamepads()

    if action == NAME_attach
        S.test_gamepad != C_NULL && return true
        text = "xpce test gamepad"
        GC.@preserve text begin
            desc = Ref(test_gamepad_desc(Base.unsafe_convert(Cstring, text)))
            S.test_gamepad_id = SDL_AttachVirtualJoystick(desc)
        end
        if S.test_gamepad_id == 0 ||
            (S.test_gamepad = SDL_OpenJoystick(S.test_gamepad_id)) == C_NULL
            Cprintf("Could not attach virtual gamepad: %s\n", unsafe_string(SDL_GetError()))
            return false
        end
        fill!(S.test_output, 0.0)
        return true
    elseif action == NAME_detach
        if S.test_gamepad != C_NULL
            SDL_CloseJoystick(S.test_gamepad)
            SDL_DetachVirtualJoystick(S.test_gamepad_id)
            S.test_gamepad = C_NULL
            S.test_gamepad_id = 0
        end
        return true
    end

    (S.test_gamepad == C_NULL || isDefault(control)) && return false
    if action == NAME_button
        i = button_index(control)

        return i >= 0 && SDL_SetJoystickVirtualButton(
            S.test_gamepad, i, isDefault(value) || valNum(value) != 0
        )
    elseif action == NAME_axis
        i = axis_index(control)
        v = isDefault(value) ? 0.0 : valNum(value)

        return i >= 0 && SDL_SetJoystickVirtualAxis(
            S.test_gamepad, i, trunc(Int, v * 32767.0) % Int16
        )
    end

    return false
end

# PORT: sdlgamepad.c ws_test_gamepad_output
@pce function ws_test_gamepad_output(d::DisplayObj, what::Name)::PceInt
    names = ("rumble_low", "rumble_high", "red", "green", "blue")

    for i in 1:5
        strName(what) == names[i] && return toNum(S_sdlgamepad.test_output[i])
    end

    return nothing
end
