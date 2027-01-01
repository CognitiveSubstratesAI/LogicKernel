# UPSTREAM: swipl-devel packages/xpce/src/evt/inputdevice.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

mutable struct inputdevice_state
    InputDevices::Union{Nothing, Chain}
end
"""
An input_device describes the device that generated an event: the mouse, a pen, a touch screen, a gamepad or the keyboard.
Devices the window system reports are registered in `InputDevices`, so the same physical device is represented by the same
object. See `findInputDevice`.
"""
const S_inputdevice = inputdevice_state(nothing)

# PORT: inputdevice.c init_input_devices
@pce function init_input_devices()::Nothing
    S_inputdevice.InputDevices === nothing && realiseClass(GD.ClassInputDevice)
end

# PORT: inputdevice.c initialiseInputDevice
@pce function initialiseInputDevice(
    d::InputDevice, kind::Name, id::PceInt, name::Name
)::status
    @assign d kind kind
    @assign d id (isDefault(id) ? ZERO : id)
    @assign d name (isDefault(name) ? kind : name)
    d.pointer = nothing

    return SUCCEED
end

# PORT: inputdevice.c unlinkInputDevice
@pce function unlinkInputDevice(d::InputDevice)::status
    freePointerStateDevice(d)

    return SUCCEED
end

# PORT: inputdevice.c findInputDevice
"""
Find the registered device of `kind` with window system identifier `id`. If there is no such device, create and register
one, using `name` (UTF-8, may be NULL) as its name.
"""
@pce function findInputDevice(
    kind::Name, id::Int, name::Union{Nothing, String}
)::Union{Nothing, InputDevice}
    iid = toInt(id)

    init_input_devices()
    @for_cell cell S_inputdevice.InputDevices begin
        d = InputDevice(cell.value)

        d.kind == kind && d.id == iid && return d
    end

    class = if kind == NAME_gamepad
        GD.ClassGamepad
    elseif kind == NAME_keyboard
        GD.ClassKeyboard
    else
        GD.ClassInputDevice
    end
    d = newObject(class, kind, iid, name !== nothing ? UTF8ToName(name) : DEFAULT)
    d !== nothing && appendChain(S_inputdevice.InputDevices, d)

    return d
end

# PORT: inputdevice.c removeInputDevice
"""
The window system reported that `d` was removed. Remove it from the registry. The object remains valid for as long as it is
referenced, e.g., by an event, but no longer generates events.
"""
@pce function removeInputDevice(d::InputDevice)::Nothing
    init_input_devices()
    addCodeReference(d)
    deleteChain(S_inputdevice.InputDevices, d)
    freePointerStateDevice(d)
    ws_input_device_removed(d)
    delCodeReference(d)
end

# PORT: inputdevice.c getInputDevicesDisplay
@pce function getInputDevicesDisplay(d::DisplayObj)::Chain
    init_input_devices()

    return S_inputdevice.InputDevices
end

# ── class input_device ────────────────────────────────

# PORT: inputdevice.c T_initialise as T_initialise_inputdevice
const T_initialise_inputdevice = [
    "kind={mouse,pen,touch,gamepad,keyboard}", "id=[int]", "name=[name]"
]

# PORT: inputdevice.c var_input_device
const var_input_device = vardecl[
    IV(
        NAME_kind, "{mouse,pen,touch,gamepad,keyboard}", IV_GET,
        NAME_classify, "Kind of device"
    ),
    IV(NAME_id, "int", IV_GET, NAME_name, "Window system identifier of the device"),
    IV(NAME_name, "name", IV_GET, NAME_name, "Human readable name of the device"),
    IV(
        NAME_pointer, "alien:PointerState", IV_NONE,
        NAME_event, "Defaults and multiclick state for its events"
    )
]

# PORT: inputdevice.c send_input_device
const send_input_device = senddecl[
    SM(
        NAME_initialise, 3, T_initialise_inputdevice, initialiseInputDevice,
        DEFAULT, "Create from kind, id and name"
    ),
    SM(NAME_unlink, 0, nothing, unlinkInputDevice, DEFAULT, "Free the event state")
]

# PORT: inputdevice.c get_input_device
const get_input_device = nothing

# PORT: inputdevice.c rc_input_device
const rc_input_device = nothing

# PORT: inputdevice.c input_device_termnames
const input_device_termnames = Name[NAME_kind, NAME_id, NAME_name]

# PORT: inputdevice.c input_device_decls
const input_device_decls = ClassDecl(
    var_input_device,
    send_input_device,
    get_input_device,
    rc_input_device,
    3,
    input_device_termnames
)

# PORT: inputdevice.c makeClassInputDevice
@pce function makeClassInputDevice(class::Class)::status
    declareClass(class, input_device_decls)

    S_inputdevice.InputDevices = globalObject(NAME_inputDevices, GD.ClassChain)
    GD.DEVICE_mouse = globalObject(NAME_mouseDevice, GD.ClassInputDevice, NAME_mouse, ZERO)
    GD.DEVICE_keyboard = globalObject(
        NAME_keyboardDevice, GD.ClassKeyboard, NAME_keyboard, ZERO
    )
    appendChain(S_inputdevice.InputDevices, GD.DEVICE_mouse)
    appendChain(S_inputdevice.InputDevices, GD.DEVICE_keyboard)

    return SUCCEED
end

# ── class event_detail ────────────────────────────────

# PORT: inputdevice.c event_detail_decls
const event_detail_decls = ClassDecl(
    nothing, nothing, nothing, nothing, ARGC_INHERIT, nothing
)

# PORT: inputdevice.c makeClassEventDetail
"""
An event_detail holds the data that is specific for the kind of event, e.g., the pressure of a pen. Class event delegates
to its <-detail, so the methods of the detail are available on the event. This class only defines the common super class.
"""
@pce function makeClassEventDetail(class::Class)::status
    declareClass(class, event_detail_decls)

    return SUCCEED
end

# ── class drop_data ───────────────────────────────────

# PORT: inputdevice.c initialiseDropData
"""
Data of the drop_* events: the dropped file or text and the application that sent it. The getters fail if the drop does not
provide the value, e.g., <-path for a drop_text event.
"""
@pce function initialiseDropData(
    dd::DropData, path::Name, text::StringObj, source::Name
)::status
    @assign dd path (isDefault(path) ? NIL : path)
    @assign dd text (isDefault(text) ? NIL : text)
    @assign dd source (isDefault(source) ? NIL : source)

    return SUCCEED
end

# PORT: inputdevice.c getPathDropData
@pce function getPathDropData(dd::DropData)::Union{Nothing, Name}
    notNil(dd.path) && return dd.path

    return nothing
end

# PORT: inputdevice.c getTextDropData
@pce function getTextDropData(dd::DropData)::Union{Nothing, StringObj}
    notNil(dd.text) && return dd.text

    return nothing
end

# PORT: inputdevice.c getSourceDropData
@pce function getSourceDropData(dd::DropData)::Union{Nothing, Name}
    notNil(dd.source) && return dd.source

    return nothing
end

# PORT: inputdevice.c T_initialiseDropData as T_initialiseDropData_inputdevice
const T_initialiseDropData_inputdevice = [
    "path=[name]", "text=[string]", "source=[name]"
]

# PORT: inputdevice.c var_drop_data
const var_drop_data = vardecl[
    IV(NAME_path, "name*", IV_NONE, NAME_drop, "Dropped file (drop_file)"),
    IV(NAME_text, "string*", IV_NONE, NAME_drop, "Dropped text (drop_text)"),
    IV(NAME_source, "name*", IV_NONE, NAME_drop, "Application that sent the drop")
]

# PORT: inputdevice.c send_drop_data
const send_drop_data = senddecl[
    SM(
    NAME_initialise, 3, T_initialiseDropData_inputdevice, initialiseDropData,
    DEFAULT, "Create from path, text and source"
),
]

# PORT: inputdevice.c get_drop_data
const get_drop_data = getdecl[
    GM(
        NAME_path, 0, "name", nothing, getPathDropData,
        NAME_drop, "Dropped file; fails if not a file drop"
    ),
    GM(
        NAME_text, 0, "string", nothing, getTextDropData,
        NAME_drop, "Dropped text; fails if not a text drop"
    ),
    GM(
        NAME_source, 0, "name", nothing, getSourceDropData,
        NAME_drop, "Application that sent the drop; fails if unknown"
    )
]

# PORT: inputdevice.c drop_data_termnames
const drop_data_termnames = Name[NAME_path, NAME_text, NAME_source]

# PORT: inputdevice.c drop_data_decls
const drop_data_decls = ClassDecl(
    var_drop_data, send_drop_data, get_drop_data, nothing, 3, drop_data_termnames
)

# PORT: inputdevice.c makeClassDropData
@pce function makeClassDropData(class::Class)::status
    declareClass(class, drop_data_decls)

    return SUCCEED
end

# ── class wheel_data ──────────────────────────────────

# PORT: inputdevice.c initialiseWheelData
"""
Data of the wheel and horizontal_wheel events. Unlike event<-rotation, which reports whole notches in the dominant
direction, this holds the precise scroll distance of both directions since the previous wheel event, as reported by
trackpads.
"""
@pce function initialiseWheelData(
    wd::WheelData, dx::PceInt, dy::PceInt, flipped::BoolObj
)::status
    @assign wd dx dx
    @assign wd dy dy
    @assign wd flipped (isDefault(flipped) ? OFF : flipped)

    return SUCCEED
end

# PORT: inputdevice.c T_initialiseWheelData as T_initialiseWheelData_inputdevice
const T_initialiseWheelData_inputdevice = [
    "dx=num", "dy=num", "flipped=[bool]"
]

# PORT: inputdevice.c var_wheel_data
const var_wheel_data = vardecl[
    IV(
        NAME_dx, "num", IV_GET,
        NAME_scroll, "Horizontal scroll in notches; positive is to the right"
    ),
    IV(NAME_dy, "num", IV_GET, NAME_scroll, "Vertical scroll in notches; positive is up"),
    IV(
        NAME_flipped, "bool", IV_GET,
        NAME_scroll, "@on if the system uses natural scrolling"
    )
]

# PORT: inputdevice.c send_wheel_data
const send_wheel_data = senddecl[
    SM(
    NAME_initialise, 3, T_initialiseWheelData_inputdevice, initialiseWheelData,
    DEFAULT, "Create from dx, dy and flipped"
),
]

# PORT: inputdevice.c wheel_data_termnames
const wheel_data_termnames = Name[NAME_dx, NAME_dy, NAME_flipped]

# PORT: inputdevice.c wheel_data_decls
const wheel_data_decls = ClassDecl(
    var_wheel_data, send_wheel_data, nothing, nothing, 3, wheel_data_termnames
)

# PORT: inputdevice.c makeClassWheelData
@pce function makeClassWheelData(class::Class)::status
    declareClass(class, wheel_data_decls)

    return SUCCEED
end

# ── class key_data ────────────────────────────────────

# PORT: inputdevice.c initialiseKeyData
"""
Data of a key event. A key_up event is not a keyboard event, so its <-key is not computed from its id, but taken from the
key-down it releases. A key-down holds whether it is auto-repeated.
"""
@pce function initialiseKeyData(kd::KeyData, key::Name, repeat::BoolObj)::status
    @assign kd key key
    @assign kd repeat (isDefault(repeat) ? OFF : repeat)

    return SUCCEED
end

# PORT: inputdevice.c T_initialiseKeyData as T_initialiseKeyData_inputdevice
const T_initialiseKeyData_inputdevice = [
    "key=name", "repeat=[bool]"
]

# PORT: inputdevice.c var_key_data
const var_key_data = vardecl[
    IV(NAME_key, "name", IV_GET, NAME_keyboard, "event<-key of the key that went down"),
    IV(NAME_repeat, "bool", IV_GET, NAME_keyboard, "@on if the key-down is auto-repeated")
]

# PORT: inputdevice.c send_key_data
const send_key_data = senddecl[
    SM(
    NAME_initialise, 2, T_initialiseKeyData_inputdevice, initialiseKeyData,
    DEFAULT, "Create from key and repeat"
),
]

# PORT: inputdevice.c key_data_termnames
const key_data_termnames = Name[NAME_key, NAME_repeat]

# PORT: inputdevice.c key_data_decls
const key_data_decls = ClassDecl(
    var_key_data, send_key_data, nothing, nothing, 2, key_data_termnames
)

# PORT: inputdevice.c makeClassKeyData
@pce function makeClassKeyData(class::Class)::status
    declareClass(class, key_data_decls)

    return SUCCEED
end

# ── class pen_state ───────────────────────────────────

# PORT: inputdevice.c num_default
@pce function num_default(v::PceInt)::PceInt
    return isDefault(v) ? ZERO : v
end

# PORT: inputdevice.c initialisePenState
"""
The state of a pen when it generated the event: the axes reported by the tablet and the buttons on its barrel. The names
follow SDL, except for `hover_distance` and `barrel_rotation`, as an event already has a <-distance and a <-rotation. Axes
the pen does not have are 0.
"""
@pce function initialisePenState(
    ps::PenState, pressure::PceInt, xtilt::PceInt, ytilt::PceInt, hover_distance::PceInt,
    barrel_rotation::PceInt, slider::PceInt, tangential_pressure::PceInt, eraser::BoolObj,
    barrel_buttons::PceInt
)::status
    @assign ps pressure num_default(pressure)
    @assign ps xtilt num_default(xtilt)
    @assign ps ytilt num_default(ytilt)
    @assign ps hover_distance num_default(hover_distance)
    @assign ps barrel_rotation num_default(barrel_rotation)
    @assign ps slider num_default(slider)
    @assign ps tangential_pressure num_default(tangential_pressure)
    @assign ps eraser (isDefault(eraser) ? OFF : eraser)
    @assign ps barrel_buttons num_default(barrel_buttons)

    return SUCCEED
end

# PORT: inputdevice.c T_initialisePenState as T_initialisePenState_inputdevice
const T_initialisePenState_inputdevice = [
    "pressure=[num]", "xtilt=[num]", "ytilt=[num]", "hover_distance=[num]",
    "barrel_rotation=[num]", "slider=[num]", "tangential_pressure=[num]", "eraser=[bool]",
    "barrel_buttons=[int]"
]

# PORT: inputdevice.c var_pen_state
const var_pen_state = vardecl[
    IV(NAME_pressure, "num", IV_GET, NAME_pen, "Pressure of the tip, 0..1"),
    IV(
        NAME_xtilt, "num", IV_GET,
        NAME_pen, "Horizontal tilt, -90..90 degrees (left to right)"
    ),
    IV(
        NAME_ytilt, "num", IV_GET,
        NAME_pen, "Vertical tilt, -90..90 degrees (top to bottom)"
    ),
    IV(
        NAME_hoverDistance, "num", IV_GET,
        NAME_pen, "Distance of the tip to the surface, 0..1"
    ),
    IV(
        NAME_barrelRotation, "num", IV_GET,
        NAME_pen, "Rotation of the barrel, -180..180 degrees, clockwise"
    ),
    IV(
        NAME_slider, "num", IV_GET,
        NAME_pen, "Position of the finger wheel or slider, 0..1"
    ),
    IV(
        NAME_tangentialPressure, "num", IV_GET,
        NAME_pen, "Pressure from squeezing the barrel, 0..1"
    ),
    IV(NAME_eraser, "bool", IV_GET, NAME_pen, "@on if the eraser end of the pen is used"),
    IV(
        NAME_barrelButtons, "int", IV_GET,
        NAME_pen, "Mask of the barrel buttons that are down (1: first, ...)"
    )
]

# PORT: inputdevice.c send_pen_state
const send_pen_state = senddecl[
    SM(
    NAME_initialise, 9, T_initialisePenState_inputdevice, initialisePenState,
    DEFAULT, "Create from the axes and buttons"
),
]

# PORT: inputdevice.c pen_state_termnames
const pen_state_termnames = Name[
    NAME_pressure, NAME_xtilt, NAME_ytilt, NAME_hoverDistance, NAME_barrelRotation,
    NAME_slider, NAME_tangentialPressure, NAME_eraser, NAME_barrelButtons
]

# PORT: inputdevice.c pen_state_decls
const pen_state_decls = ClassDecl(
    var_pen_state, send_pen_state, nothing, nothing, 9, pen_state_termnames
)

# PORT: inputdevice.c makeClassPenState
@pce function makeClassPenState(class::Class)::status
    declareClass(class, pen_state_decls)

    return SUCCEED
end

# ── class touch_point ─────────────────────────────────

# PORT: inputdevice.c initialiseTouchPoint
"""
A finger on a touch screen. The first finger that touches the screen generates the ms_left_* events, the others the
touch_* events. <-finger identifies the finger during the time it touches the screen.
"""
@pce function initialiseTouchPoint(
    tp::TouchPoint, finger::PceInt, pressure::PceInt, dx::PceInt, dy::PceInt
)::status
    @assign tp finger finger
    @assign tp pressure num_default(pressure)
    @assign tp dx num_default(dx)
    @assign tp dy num_default(dy)

    return SUCCEED
end

# PORT: inputdevice.c T_initialiseTouchPoint as T_initialiseTouchPoint_inputdevice
const T_initialiseTouchPoint_inputdevice = [
    "finger=int", "pressure=[num]", "dx=[num]", "dy=[num]"
]

# PORT: inputdevice.c var_touch_point
const var_touch_point = vardecl[
    IV(
        NAME_finger, "int", IV_GET,
        NAME_touch, "Identifies the finger while it touches the screen"
    ),
    IV(NAME_pressure, "num", IV_GET, NAME_touch, "Pressure, 0..1"),
    IV(NAME_dx, "num", IV_GET, NAME_touch, "Horizontal motion in pixels"),
    IV(NAME_dy, "num", IV_GET, NAME_touch, "Vertical motion in pixels")
]

# PORT: inputdevice.c send_touch_point
const send_touch_point = senddecl[
    SM(
    NAME_initialise, 4, T_initialiseTouchPoint_inputdevice, initialiseTouchPoint,
    DEFAULT, "Create from finger, pressure and motion"
),
]

# PORT: inputdevice.c touch_point_termnames
const touch_point_termnames = Name[NAME_finger, NAME_pressure, NAME_dx, NAME_dy]

# PORT: inputdevice.c touch_point_decls
const touch_point_decls = ClassDecl(
    var_touch_point, send_touch_point, nothing, nothing, 4, touch_point_termnames
)

# PORT: inputdevice.c makeClassTouchPoint
@pce function makeClassTouchPoint(class::Class)::status
    declareClass(class, touch_point_decls)

    return SUCCEED
end

# ── class pinch_data ──────────────────────────────────

# PORT: inputdevice.c initialisePinchData
"""
Data of the pinch_* events: the change of scale since the previous pinch_update. A scale above 1 zooms in.
"""
@pce function initialisePinchData(pd::PinchData, scale::PceInt)::status
    @assign pd scale (isDefault(scale) ? ONE : scale)

    return SUCCEED
end

# PORT: inputdevice.c var_pinch_data
const var_pinch_data = vardecl[
    IV(
    NAME_scale, "num", IV_GET,
    NAME_pinch, "Change of scale since the last update; > 1 zooms in"
),
]

# PORT: inputdevice.c send_pinch_data
const send_pinch_data = senddecl[
    SM(
    NAME_initialise, 1, "scale=[num]", initialisePinchData,
    DEFAULT, "Create from scale"
),
]

# PORT: inputdevice.c pinch_data_termnames
const pinch_data_termnames = Name[NAME_scale]

# PORT: inputdevice.c pinch_data_decls
const pinch_data_decls = ClassDecl(
    var_pinch_data, send_pinch_data, nothing, nothing, 1, pinch_data_termnames
)

# PORT: inputdevice.c makeClassPinchData
@pce function makeClassPinchData(class::Class)::status
    declareClass(class, pinch_data_decls)

    return SUCCEED
end

# ── class keyboard ────────────────────────────────────

# PORT: inputdevice.c getKeyDownKeyboard
"""
The keyboard, @keyboard_device. Keyboard events report it as their <-device. It can be polled for keys that are held down,
which games need as there are no events for releasing a key. The window system combines all keyboards, so there is one
keyboard object.
"""
@pce function getKeyDownKeyboard(kb::Keyboard, key::Name)::Union{Nothing, BoolObj}
    down = Ref(false)

    ws_key_down(key, down) && return down[] ? ON : OFF

    errorPce(kb, NAME_unknownKey, key)
    return nothing
end

# PORT: inputdevice.c get_keyboard
const get_keyboard = getdecl[
    GM(
    NAME_keyDown, 1, "bool", "key=name", getKeyDownKeyboard,
    NAME_poll, "@on if the key is held down"
),
]

# PORT: inputdevice.c keyboard_decls
const keyboard_decls = ClassDecl(
    nothing, nothing, get_keyboard, nothing, 3, input_device_termnames
)

# PORT: inputdevice.c makeClassKeyboard
@pce function makeClassKeyboard(class::Class)::status
    declareClass(class, keyboard_decls)

    return SUCCEED
end

# ── class gamepad ─────────────────────────────────────

# PORT: inputdevice.c initialiseGamepad
"""
A gamepad (game controller). Its buttons and axes generate the gamepad_* events, delivered to the window with the keyboard
focus. It can also be polled, e.g., in a game loop, and it may be able to rumble or show a colour. The names of the
controls follow the position of the buttons rather than their label: `south` is the bottom face button (A on an Xbox
controller and the cross on a PlayStation controller).
"""
@pce function initialiseGamepad(g::Gamepad, kind::Name, id::PceInt, name::Name)::status
    @TRY initialiseInputDevice(g, kind, id, name)
    g.ws_ref = nothing

    return SUCCEED
end

# PORT: inputdevice.c getConnectedGamepad
@pce function getConnectedGamepad(g::Gamepad)::BoolObj
    return g.ws_ref !== nothing ? ON : OFF
end

# PORT: inputdevice.c getButtonGamepad
@pce function getButtonGamepad(g::Gamepad, button::Name)::Union{Nothing, BoolObj}
    down = Ref(false)

    ws_gamepad_button(g, button, down) && return down[] ? ON : OFF

    return nothing
end

# PORT: inputdevice.c getAxisGamepad
@pce function getAxisGamepad(g::Gamepad, axis::Name)::PceInt
    value = Ref(0.0)

    ws_gamepad_axis(g, axis, value) && return toNum(value[])

    return nothing
end

# PORT: inputdevice.c getTypeGamepad
@pce function getTypeGamepad(g::Gamepad)::Union{Nothing, Name}
    return ws_gamepad_type(g)
end

# PORT: inputdevice.c getPlayerIndexGamepad
@pce function getPlayerIndexGamepad(g::Gamepad)::PceInt
    i = ws_gamepad_player_index(g)

    i >= 0 && return toInt(i)

    return nothing
end

# PORT: inputdevice.c rumbleGamepad
@pce function rumbleGamepad(g::Gamepad, low::PceInt, high::PceInt, ms::PceInt)::status
    return ws_gamepad_rumble(g, valNum(low), valNum(high), valInt(ms))
end

# PORT: inputdevice.c rumbleTriggersGamepad
@pce function rumbleTriggersGamepad(
    g::Gamepad, left::PceInt, right::PceInt, ms::PceInt
)::status
    return ws_gamepad_rumble_triggers(g, valNum(left), valNum(right), valInt(ms))
end

# PORT: inputdevice.c ledGamepad
@pce function ledGamepad(g::Gamepad, c::Colour)::status
    return ws_gamepad_led(
        g, valInt(getRedColour(c)), valInt(getGreenColour(c)), valInt(getBlueColour(c))
    )
end

# PORT: inputdevice.c T_rumble as T_rumble_inputdevice
const T_rumble_inputdevice = [
    "low=0.0..1.0", "high=0.0..1.0", "milliseconds=int"
]

# PORT: inputdevice.c T_rumbleTriggers as T_rumbleTriggers_inputdevice
const T_rumbleTriggers_inputdevice = [
    "left=0.0..1.0", "right=0.0..1.0", "milliseconds=int"
]

# PORT: inputdevice.c var_gamepad
const var_gamepad = vardecl[
    IV(NAME_wsRef, "alien:WsRef", IV_NONE, NAME_internal, "SDL_Gamepad handle"),
]

# PORT: inputdevice.c send_gamepad
const send_gamepad = senddecl[
    SM(
        NAME_initialise, 3, T_initialise_inputdevice, initialiseGamepad,
        DEFAULT, "Create from kind, id and name"
    ),
    SM(
        NAME_rumble, 3, T_rumble_inputdevice, rumbleGamepad,
        NAME_output, "Rumble the low and high frequency motors"
    ),
    SM(
        NAME_rumbleTriggers, 3, T_rumbleTriggers_inputdevice, rumbleTriggersGamepad,
        NAME_output, "Rumble the motors in the triggers"
    ),
    SM(NAME_led, 1, "colour", ledGamepad, NAME_output, "Set the colour of the LED")
]

# PORT: inputdevice.c get_gamepad
const get_gamepad = getdecl[
    GM(
        NAME_connected, 0, "bool", nothing, getConnectedGamepad,
        NAME_status, "@off if the gamepad was removed"
    ),
    GM(
        NAME_button, 1, "bool", "name", getButtonGamepad,
        NAME_poll, "@on if the named button is down"
    ),
    GM(
        NAME_axis, 1, "num", "name", getAxisGamepad,
        NAME_poll, "Position of the named axis, -1..1 or 0..1 (trigger)"
    ),
    GM(
        NAME_type, 0, "name", nothing, getTypeGamepad,
        NAME_name, "Type of controller, e.g., xbox360, ps5"
    ),
    GM(
        NAME_playerIndex, 0, "int", nothing, getPlayerIndexGamepad,
        NAME_name, "Player index or fail if not set"
    )
]

# PORT: inputdevice.c gamepad_decls
const gamepad_decls = ClassDecl(
    var_gamepad, send_gamepad, get_gamepad, nothing, 3, input_device_termnames
)

# PORT: inputdevice.c makeClassGamepad
@pce function makeClassGamepad(class::Class)::status
    declareClass(class, gamepad_decls)

    return SUCCEED
end

# PORT: inputdevice.c getGamepadsDisplay
@pce function getGamepadsDisplay(d::DisplayObj)::Chain
    ch = Chain(answerObject(GD.ClassChain))

    init_input_devices()
    ws_init_gamepads()
    @for_cell cell S_inputdevice.InputDevices begin
        dev = InputDevice(cell.value)

        dev.kind == NAME_gamepad && appendChain(ch, dev)
    end

    return ch
end

# ── class gamepad_input ───────────────────────────────

# PORT: inputdevice.c initialiseGamepadInput
"""
Data of the gamepad_* events: the name of the button or axis and its value: 1 or 0 for a button and the position for an
axis.
"""
@pce function initialiseGamepadInput(gi::GamepadInput, control::Name, value::PceInt)::status
    @assign gi control control
    @assign gi value value

    return SUCCEED
end

# PORT: inputdevice.c T_initialiseGamepadInput as T_initialiseGamepadInput_inputdevice
const T_initialiseGamepadInput_inputdevice = [
    "control=name", "value=num"
]

# PORT: inputdevice.c var_gamepad_input
const var_gamepad_input = vardecl[
    IV(NAME_control, "name", IV_GET, NAME_gamepad, "Name of the button or axis"),
    IV(
        NAME_value, "num", IV_GET,
        NAME_gamepad, "1 or 0 for a button, the position of an axis"
    )
]

# PORT: inputdevice.c send_gamepad_input
const send_gamepad_input = senddecl[
    SM(
    NAME_initialise, 2, T_initialiseGamepadInput_inputdevice, initialiseGamepadInput,
    DEFAULT, "Create from control and value"
),
]

# PORT: inputdevice.c gamepad_input_termnames
const gamepad_input_termnames = Name[NAME_control, NAME_value]

# PORT: inputdevice.c gamepad_input_decls
const gamepad_input_decls = ClassDecl(
    var_gamepad_input, send_gamepad_input, nothing, nothing, 2, gamepad_input_termnames
)

# PORT: inputdevice.c makeClassGamepadInput
@pce function makeClassGamepadInput(class::Class)::status
    declareClass(class, gamepad_input_decls)

    return SUCCEED
end
